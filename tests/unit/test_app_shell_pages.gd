extends GutTest

## view/app_shell_pages.gd（从 view/app_shell.gd 迁出的静态页构建/重建块）直测
## + AppShell 薄委托 / 源码契约。
## 行为零变化：四静态页节点名不变、hooks 接线不变、切 locale 重建保持当前可见页、局内 run 不重建。

const APP_SHELL := preload("res://view/app_shell.tscn")
const VIEW_SRC := "res://view/app_shell.gd"
const HELPER_SRC := "res://view/app_shell_pages.gd"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _attached_shell() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	return shell


func test_build_static_pages_creates_four_named_screens() -> void:
	var shell := await _attached_shell()
	assert_not_null(shell._title_screen, "标题页组件已建")
	assert_not_null(shell._settings_screen, "设置页组件已建")
	assert_not_null(shell._leader_screen, "带队人页组件已建")
	assert_not_null(shell._stage_select_screen, "选关页组件已建")
	assert_not_null(shell._title, "TitleScreen 节点在 shell 上")
	assert_not_null(shell._settings, "SettingsScreen 节点")
	assert_not_null(shell._leader, "LeaderScreen 节点")
	assert_not_null(shell._stage_select, "StageSelectScreen 节点")
	assert_eq(str(shell._title.name), "TitleScreen")
	assert_eq(str(shell._settings.name), "SettingsScreen")
	assert_eq(str(shell._leader.name), "LeaderScreen")
	assert_eq(str(shell._stage_select.name), "StageSelectScreen")
	for node in [shell._title, shell._settings, shell._leader, shell._stage_select]:
		assert_true(node.is_inside_tree(), "静态页节点在场景树里")
		assert_eq(node.get_parent(), shell, "静态页挂在 shell 下")
		assert_same(node, shell.get_node(str(node.name)), "get_node 读法与字段一致")
	assert_true(shell._title.visible, "启动显示标题页")
	assert_false(shell._settings.visible, "设置页初始隐藏")
	assert_false(shell._leader.visible, "带队人页初始隐藏")
	assert_false(shell._stage_select.visible, "选关页初始隐藏")
	assert_true(shell.is_on_title(), "is_on_title 成立")


func test_hooks_are_wired_to_shell_callbacks() -> void:
	var shell := await _attached_shell()
	var title_hooks: Dictionary = shell._title_screen._hooks
	assert_eq(title_hooks.get("on_start"), shell._on_start_adventure)
	assert_eq(title_hooks.get("on_settings"), shell._on_open_settings)
	assert_eq(title_hooks.get("on_continue"), shell._on_continue_run)
	assert_eq(title_hooks.get("on_collection"), shell._on_open_collection)
	assert_eq(title_hooks.get("on_profile"), shell._on_open_profile)
	assert_eq(title_hooks.get("on_stall"), shell._on_open_stall)
	assert_eq(title_hooks.get("on_daily"), shell._on_open_daily_challenge)
	assert_true((title_hooks.get("on_home") as Callable).is_null(), "on_home 空 Callable")
	## 设置页不存 _hooks（build 参数闭包接线）：返回 CTA 按钮真接上 on_back。
	var back_btn := shell._settings.find_child("BtnSettingsBack", true, false) as Button
	assert_not_null(back_btn, "设置页返回按钮存在")
	assert_eq(shell._leader_screen._hooks.get("on_back"), shell._on_leader_back)
	assert_eq(shell._leader_screen._hooks.get("on_depart"), shell._on_leader_depart)
	assert_eq(shell._leader_screen._hooks.get("on_continue"), shell._on_continue_run)
	assert_eq(shell._stage_select_screen._hooks.get("on_back"), shell._on_stage_back)
	assert_eq(shell._stage_select_screen._hooks.get("on_depart"), shell._on_stage_depart)
	## 回调真走通：on_settings hook 切到设置页（标题隐藏、设置显示）。
	(title_hooks.get("on_settings") as Callable).call()
	assert_false(shell._title.visible, "点设置后标题隐藏")
	assert_true(shell._settings.visible, "设置页显示")
	assert_true(shell.is_on_settings(), "is_on_settings 成立")
	(back_btn as Button).pressed.emit()
	assert_true(shell._title.visible, "点设置页返回回到标题页")
	assert_false(shell._settings.visible)


func test_locale_rebuild_keeps_visible_page_and_replaces_nodes() -> void:
	var shell := await _attached_shell()
	var old_title: Control = shell._title
	var old_title_screen = shell._title_screen
	shell._on_locale_changed({})
	await get_tree().process_frame
	assert_not_same(shell._title, old_title, "标题页重建为新节点")
	assert_not_same(shell._title_screen, old_title_screen, "标题页组件重建")
	assert_false(is_instance_valid(old_title) and old_title.is_inside_tree(), "旧标题页摘除")
	assert_true(shell._title.visible, "重建后仍停在标题页")
	assert_false(shell._settings.visible)
	assert_false(shell._leader.visible)
	assert_false(shell._stage_select.visible)
	assert_eq(shell._title.get_parent(), shell, "新标题页仍挂在 shell 下")

	## 停在设置页时重建：保持设置页可见、状态回填（refresh 走通）。
	shell._on_open_settings()
	await get_tree().process_frame
	var old_settings: Control = shell._settings
	var old_settings_screen = shell._settings_screen
	shell._on_locale_changed({})
	await get_tree().process_frame
	assert_not_same(shell._settings, old_settings, "设置页重建")
	assert_not_same(shell._settings_screen, old_settings_screen, "设置页组件重建")
	assert_true(shell._settings.visible, "重建后仍停在设置页")
	assert_false(shell._title.visible, "标题页仍隐藏")
	assert_true(shell.is_on_settings(), "is_on_settings 成立")

	## 停在带队人页时重建。
	shell._show_leader()
	await get_tree().process_frame
	shell._rebuild_static_pages()
	await get_tree().process_frame
	assert_true(shell._leader.visible, "重建后仍停在带队人页")
	assert_false(shell._settings.visible)
	assert_true(shell.is_on_leader(), "is_on_leader 成立")

	## 停在选关页时重建（refresh 读真实 meta 走通）。
	shell._show_stage_select()
	await get_tree().process_frame
	shell._rebuild_static_pages()
	await get_tree().process_frame
	assert_true(shell._stage_select.visible, "重建后仍停在选关页")
	assert_false(shell._leader.visible)
	assert_true(shell.is_on_stage_select(), "is_on_stage_select 成立")


func test_locale_rebuild_does_not_rebuild_run_in_progress() -> void:
	var shell := await _attached_shell()
	shell._prepare_run_node()
	await get_tree().process_frame
	assert_not_null(shell._run_demo, "预建 run_demo")
	var run_demo: Node = shell._run_demo
	shell._run_host.visible = true
	assert_true(shell.is_in_run(), "进 run 成立")
	var count_before: int = shell._run_host.get_child_count()
	shell._on_locale_changed({})
	await get_tree().process_frame
	assert_same(shell._run_demo, run_demo, "局内 run_demo 不重建")
	assert_true(shell._run_host.visible, "RunHost 仍可见")
	assert_eq(shell._run_host.get_child_count(), count_before, "RunHost 子节点不变")
	assert_false(shell._title.visible, "局内不显示静态页")
	assert_false(shell._settings.visible)
	assert_false(shell._leader.visible)
	assert_false(shell._stage_select.visible)
	shell._run_host.visible = false


func test_detach_control_is_safe_for_null_parentless_and_attached() -> void:
	var shell := await _attached_shell()
	shell._detach_control(null)
	AppShellPages.detach_control(null)
	var orphan := Control.new()
	AppShellPages.detach_control(orphan)
	assert_true(orphan.is_queued_for_deletion(), "无父节点的控件直接 queue_free")
	var host := Control.new()
	add_child_autofree(host)
	var child := Control.new()
	child.name = "Child"
	host.add_child(child)
	AppShellPages.detach_control(child)
	assert_eq(host.get_child_count(), 0, "有父节点：先从父节点摘除")
	assert_true(child.is_queued_for_deletion(), "再 queue_free")


func test_thin_delegates_and_source_contract() -> void:
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(view_src, "", "读 app_shell.gd")
	assert_ne(helper_src, "", "读 app_shell_pages.gd")
	var view_lines := view_src.split("\n").size()
	assert_lte(view_lines, 520, "app_shell.gd 行数 ≤ 520（实际 %d）" % view_lines)
	for line in [
		"AppShellPages.build_static_pages(self)",
		"AppShellPages.on_locale_changed(self, payload)",
		"AppShellPages.rebuild_static_pages(self)",
		"AppShellPages.detach_control(node)",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in [
		"TitleScreen.new()",
		"SettingsScreen.new()",
		"LeaderScreen.new()",
		"StageSelectScreen.new()",
		"host._title",
	]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 app_shell.gd：%s" % moved)
	for moved in ["TitleScreen.new()", "StageSelectScreen.new()", "_stage_select_screen.build("]:
		assert_true(helper_src.find(moved) >= 0, "helper 承接：%s" % moved)
	for fn in [
		"static func build_static_pages(",
		"static func on_locale_changed(",
		"static func rebuild_static_pages(",
		"static func detach_control(",
	]:
		assert_true(helper_src.find(fn) >= 0, "helper 提供 %s" % fn)
	var helper_body := helper_src.replace("AppShellPages", "")
	assert_true(helper_body.find("AppShell") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(helper_src.find("\nfunc ") < 0, "helper 全部为 static func")
