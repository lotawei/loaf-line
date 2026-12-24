extends GutTest

## view/app_shell_prewarm.gd（从 view/app_shell.gd 迁出的预热带）直测
## + AppShell 薄委托 / 源码契约。
## 行为零变化：headless 直接 done、离树/进 run 即停手、_prepare_run_node 只建一次并接信号。

const APP_SHELL := preload("res://view/app_shell.tscn")
const VIEW_SRC := "res://view/app_shell.gd"
const HELPER_SRC := "res://view/app_shell_prewarm.gd"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _attached_shell() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	return shell


func test_prewarm_run_assets_headless_marks_done_without_tree_work() -> void:
	var shell := await _attached_shell()
	assert_true(shell.prewarm_done, "headless 下 _ready 的预热直接置 done")
	assert_null(shell._run_demo, "headless 不预建 run_demo")
	var called := [0]
	await AppShellPrewarm.prewarm_run_assets(shell)
	assert_eq(int(called[0]), 0)
	assert_true(shell.prewarm_done, "headless 直接 done（不 await 帧）")


func test_prewarm_alive_and_steps_stop_when_detached() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child(shell)
	await get_tree().process_frame
	assert_true(AppShellPrewarm.prewarm_alive(shell), "挂在树上允许继续预热")
	assert_true(shell._prewarm_alive(), "薄委托同源")
	remove_child(shell)
	assert_false(AppShellPrewarm.prewarm_alive(shell), "离开场景树后必须停手")
	assert_false(shell._prewarm_alive(), "薄委托同源（离树 false）")
	var ran := [0]
	var steps: Array[Callable] = []
	steps.append(func() -> void: ran[0] += 1)
	var ok: bool = await AppShellPrewarm.prewarm_run_steps(shell, steps)
	assert_false(ok, "离树后 _prewarm_run_steps 停手返回 false")
	assert_eq(int(ran[0]), 0, "离树后不执行剩余步骤")
	shell.free()


class FakePrewarmHost:
	extends Node
	var prewarm_done: bool = false
	var in_run: bool = false

	func is_in_run() -> bool:
		return in_run


func test_prewarm_alive_false_for_freed_host_without_engine_error() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child(shell)
	await get_tree().process_frame
	remove_child(shell)
	shell.free()
	## 快速点 tab 切路由释放 AppShell 后，预热协程可能拿着 previously freed 的 host 恢复。
	## 这里必须只做 is_instance_valid 并返回 false，不能调 host.is_inside_tree() 报引擎错。
	assert_false(AppShellPrewarm.prewarm_alive(shell), "已释放 host 返回 false")


func test_prewarm_run_steps_aborts_cleanly_when_host_freed_during_await() -> void:
	var host: Node = FakePrewarmHost.new()
	add_child(host)
	var ran := [0]
	var steps: Array[Callable] = [
		func() -> void: ran[0] += 1,
		func() -> void: ran[0] += 1,
	]
	## 启动协程（跑完第 1 步后在 process_frame await）；随后模拟快速点 tab 把宿主释放。
	## 通过 Callable.call 动态启动 coroutine（GDScript 静态直接调 coroutine 必须 await）。
	var starter := func() -> void: await AppShellPrewarm.prewarm_run_steps(host, steps)
	starter.call()
	remove_child(host)
	host.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(int(ran[0]), 1, "宿主释放后协程安静结束，不再执行剩余步骤且不报 previously freed")


func test_prewarm_run_steps_stop_when_in_run() -> void:
	var shell := await _attached_shell()
	shell.prewarm_done = false
	shell._prepare_run_node()
	await get_tree().process_frame
	shell._run_host.visible = true
	assert_true(shell.is_in_run(), "进 run 成立")
	var ran := [0]
	var steps: Array[Callable] = []
	steps.append(func() -> void: ran[0] += 1)
	var ok: bool = await shell._prewarm_run_steps(steps)
	assert_false(ok, "进 run 后 _prewarm_run_steps 停手返回 false")
	assert_eq(int(ran[0]), 0, "进 run 后不预热剩余步骤")
	assert_true(shell.prewarm_done, "进 run 停手时仍置 done")
	shell._run_host.visible = false


func test_prepare_run_node_creates_once_and_wires_signals() -> void:
	var shell := await _attached_shell()
	assert_null(shell._run_demo, "初始无 run_demo")
	shell._prepare_run_node()
	await get_tree().process_frame
	var prebuilt: Node = shell._run_demo
	assert_not_null(prebuilt, "_prepare_run_node 建出 run_demo")
	if prebuilt == null:
		return
	assert_eq(str(prebuilt.name), "RunDemo")
	assert_eq(prebuilt.get_parent(), shell._run_host, "挂在隐藏 RunHost 下")
	assert_eq(shell._run_host.get_child_count(), 1, "RunHost 只有预建实例")
	if prebuilt.has_signal("exit_to_title"):
		assert_true(
			prebuilt.exit_to_title.is_connected(shell._on_exit_to_title), "exit_to_title 接到外壳"
		)
	if prebuilt.has_signal("replay_requested"):
		assert_true(
			prebuilt.replay_requested.is_connected(shell._on_replay_requested),
			"replay_requested 接到外壳"
		)
	shell._prepare_run_node()
	await get_tree().process_frame
	assert_same(shell._run_demo, prebuilt, "已存在时不重建")
	assert_eq(shell._run_host.get_child_count(), 1, "仍只有 1 个实例")


func test_thin_delegates_and_source_contract() -> void:
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(view_src, "", "读 app_shell.gd")
	assert_ne(helper_src, "", "读 app_shell_prewarm.gd")
	var view_lines := view_src.split("\n").size()
	assert_lte(view_lines, 590, "app_shell.gd 行数 ≤ 590（实际 %d）" % view_lines)
	for line in [
		"AppShellPrewarm.prewarm_run_assets(self)",
		"AppShellPrewarm.prewarm_run_steps(self, steps)",
		"AppShellPrewarm.prewarm_alive(self)",
		"AppShellPrewarm.prepare_run_node(self)",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in [
		"steps.append(Sfx.prewarm)",
		"BenchNestArt.prewarm.bind",
		"ArenaPadsDraw.prewarm.bind",
		"UiIcons.texture.bind",
		"steps.append(",
	]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 app_shell.gd：%s" % moved)
	for fn in [
		"static func prewarm_run_assets(",
		"static func prewarm_run_steps(",
		"static func prewarm_alive(",
		"static func prepare_run_node(",
	]:
		assert_true(helper_src.find(fn) >= 0, "helper 提供 %s" % fn)
	var helper_body := helper_src.replace("AppShellPrewarm", "")
	assert_true(helper_body.find("AppShell") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(helper_src.find("\nfunc ") < 0, "helper 全部为 static func")
