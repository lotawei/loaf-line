class_name AppShellPrewarm
extends RefCounted

## 外壳预热带（从 view/app_shell.gd 原样迁出）：标题 / 带队人页空闲时把首次进 run_demo
## 才会现场算的重资产逐帧预热（每帧一件），并预建隐藏的 RunDemo 节点。
## 全 static：host 为 app_shell.gd 外壳实例，动态读写 host._run_demo / host._run_host /
## host.prewarm_done 并调 host.is_in_run() / host._on_exit_to_title /
## host._on_replay_requested / host.is_inside_tree() / host.get_tree()；
## 不写 host: 宿类型也不反向引用 app_shell 的类名（避免 class_name 循环）。
## 行为 / 预热顺序 / 信号接线逐字不变。

const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")


static func prewarm_run_assets(host) -> void:
	## 标题 / 带队人页空闲时，把首次进 run_demo 才会现场算的重资产逐帧预热（每帧一件）。
	## 不预热的话这些全压在点「出发」那一帧：实测同步 0.24s + 首帧 1.6s
	## （草墩 10 张 1.2s、草窝 8 张 0.36s，另有按钮图标的 SDF 光栅化 ~0.1s；探针 scripts/probe_start_hitch.gd）。
	## 顺序按「首屏先用到 → 后面相位才用到」排；进了 run 就停手（剩下的照旧按需现算，不影响正确性）；
	## headless 无绘制，单测不预热。
	if not prewarm_alive(host):
		return
	if DisplayServer.get_name() == "headless":
		host.prewarm_done = true
		return
	await host.get_tree().process_frame
	if not prewarm_alive(host):
		return
	var steps: Array[Callable] = []
	steps.append(Sfx.prewarm)
	steps.append(ArenaBoard.arena_texture)
	steps.append(ArenaBoard.feather_material)
	for unit_id in RunLoop.lean_unit_ids():
		steps.append(UnitSprites.load_idle_texture.bind(str(unit_id)))
	## 首屏（商店）真正要用的先排：紧凑舞台 10 张草墩 → 空窝 / 有棋子的草窝。
	var compact_stage := ArenaLayout.stage_rect(true).size
	var normal_stage := ArenaLayout.stage_rect(false).size
	for side in ArenaPadsDraw.SIDES:
		for slot in ArenaLayout.pad_slots(str(side)):
			steps.append(ArenaPadsDraw.prewarm.bind(str(side), int(slot), compact_stage))
	for slot in RunEconomy.bench_slot_count():
		steps.append(BenchNestArt.prewarm.bind("empty", int(slot)))
		steps.append(BenchNestArt.prewarm.bind("occupied", int(slot)))
	## 按钮图标（首用现场 SDF 光栅化，单张可达几十 ms）+ 上阵 / 战斗要用的标准舞台草墩。
	for icon_name in UiIcons.names():
		steps.append(UiIcons.texture.bind(str(icon_name)))
	steps.append(UiIcons.texture.bind("coin", UiArt.COL_ACCENT))
	steps.append(UiIcons.texture.bind("interest", UiArt.COL_ACCENT))
	for side in ArenaPadsDraw.SIDES:
		for slot in ArenaLayout.pad_slots(str(side)):
			steps.append(ArenaPadsDraw.prewarm.bind(str(side), int(slot), normal_stage))
	for slot in RunEconomy.bench_slot_count():
		steps.append(BenchNestArt.prewarm.bind("selected", int(slot)))
	if not await prewarm_run_steps(host, steps):
		return
	if not host.is_in_run():
		prepare_run_node(host)
	host.prewarm_done = true


static func prewarm_run_steps(host, steps: Array[Callable]) -> bool:
	## 逐帧预热一步；外壳中途离开场景树/被释放（如标题页点「图鉴」切路由）立即停手返回 false，
	## 不再对空 tree 调 await（曾报 app_shell.gd:229 Parameter "data.tree" is null）。
	for step in steps:
		if not prewarm_alive(host):
			return false
		if host.is_in_run():
			host.prewarm_done = true
			return false
		step.call()
		if not prewarm_alive(host):
			return false
		await host.get_tree().process_frame
	return prewarm_alive(host)


static func prewarm_alive(host) -> bool:
	## 预热协程每一帧都要确认：外壳还在场景树里且有 tree 可 await。拆成纯函数便于单测。
	## 必须先 is_instance_valid：快速点 tab/切路由会释放外壳节点，协程恢复时 host 可能已是
	## previously freed，直接调 host.is_inside_tree() 会报引擎错。对已释放对象只允许做静态有效性判断。
	if not is_instance_valid(host):
		return false
	return host.is_inside_tree() and host.get_tree() != null


static func prepare_run_node(host) -> void:
	## 预建 run_demo 并挂进隐藏的 RunHost：add_child 时 _ready 一次跑完（搭整棵 UI 树 + start_run(1) +
	## 首次相位），留在标题页空闲时付掉。此时还没带队人，点「出发」时再 apply_leader + 重画相位。
	if host._run_demo != null and is_instance_valid(host._run_demo):
		return
	host._run_demo = RUN_DEMO_SCENE.instantiate()
	host._run_demo.name = "RunDemo"
	if host._run_demo.has_signal("exit_to_title"):
		host._run_demo.exit_to_title.connect(host._on_exit_to_title)
	if host._run_demo.has_signal("replay_requested"):
		host._run_demo.replay_requested.connect(host._on_replay_requested)
	host._run_host.add_child(host._run_demo)
