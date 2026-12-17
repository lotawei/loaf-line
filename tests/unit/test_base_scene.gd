extends GutTest

## BaseScene 统一基类：满铺锚点 / 扁平过滤 / UI 主题、路由参数只取一次、进出钩子、
## route_id / goto / back / is_debug_page 助手；app_shell 已迁到 BaseScene。

const APP_SHELL := preload("res://view/app_shell.tscn")
const BASE_SCENE_SCRIPT := "res://view/base_scene.gd"


class ProbeScene:
	extends BaseScene

	var entered: Array = []
	var exited := 0

	func _on_route_enter(args: Dictionary) -> void:
		entered.append(args.duplicate(true))

	func _on_route_exit() -> void:
		exited += 1


func before_each() -> void:
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	GameRouter.reset_for_tests()


func test_ready_applies_shell_baseline_and_route_hooks() -> void:
	GameRouter.to_scene("debug_vfx", {"star": 3, "family": "fire"})
	var probe := ProbeScene.new()
	add_child(probe)
	assert_eq(probe.anchor_left, 0.0)
	assert_eq(probe.anchor_top, 0.0)
	assert_eq(probe.anchor_right, 1.0)
	assert_eq(probe.anchor_bottom, 1.0, "BaseScene 须满铺锚点")
	assert_eq(probe.offset_left, 0.0)
	assert_eq(probe.offset_top, 0.0)
	assert_eq(probe.offset_right, 0.0)
	assert_eq(probe.offset_bottom, 0.0)
	assert_eq(probe.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR, "扁平 UI 统一线性采样")
	assert_not_null(probe.theme, "BaseScene 须应用 UI 主题")
	assert_eq(probe.route_args, {"star": 3, "family": "fire"})
	assert_eq(probe.entered.size(), 1)
	assert_eq(probe.entered[0], {"star": 3, "family": "fire"}, "_on_route_enter 收到路由参数")
	assert_eq(GameRouter.pending_args, {}, "进入页面后参数即清空")
	remove_child(probe)
	probe.free()


func test_route_args_taken_only_once_across_pages() -> void:
	GameRouter.to_scene("debug_vfx", {"once": true})
	var first := ProbeScene.new()
	add_child(first)
	assert_eq(first.route_args, {"once": true})
	remove_child(first)
	first.free()
	var second := ProbeScene.new()
	add_child(second)
	assert_eq(second.route_args, {}, "同路由第二次进入不得再拿旧参数")
	assert_eq(second.entered[0], {})
	remove_child(second)
	second.free()


func test_exit_tree_calls_on_route_exit() -> void:
	GameRouter.to_scene("main")
	var probe := ProbeScene.new()
	add_child(probe)
	assert_eq(probe.exited, 0)
	remove_child(probe)
	assert_eq(probe.exited, 1, "离开场景树须调 _on_route_exit")
	probe.free()


func test_route_id_and_debug_flag_follow_current_route() -> void:
	GameRouter.to_scene("debug_vfx")
	var probe := ProbeScene.new()
	add_child(probe)
	assert_eq(probe.route_id(), "debug_vfx", "无 scene_file_path 时退回当前路由")
	assert_true(probe.is_debug_page(), "调试页标记来自路由表")
	probe.goto("main")
	assert_eq(GameRouter.current_route, "main")
	assert_eq(probe.route_id(), "main")
	assert_false(probe.is_debug_page())
	remove_child(probe)
	probe.free()


func test_goto_and_back_helpers_delegate_to_router() -> void:
	GameRouter.to_scene("main")
	var probe := ProbeScene.new()
	add_child(probe)
	assert_eq(probe.goto("debug_vfx", {"star": 2}), OK)
	assert_eq(GameRouter.current_route, "debug_vfx")
	assert_eq(GameRouter.history, ["main"])
	assert_eq(GameRouter.take_route_args("debug_vfx"), {"star": 2})
	assert_eq(probe.back(), OK)
	assert_eq(GameRouter.current_route, "main")
	assert_eq(GameRouter.history, [])
	remove_child(probe)
	probe.free()


func test_app_shell_and_debug_lab_extend_base_scene() -> void:
	var base_script := load(BASE_SCENE_SCRIPT) as GDScript
	assert_not_null(base_script)
	var shell_script := load("res://view/app_shell.gd") as GDScript
	assert_eq(shell_script.get_base_script(), base_script, "app_shell 须继承 BaseScene")
	var lab_script := load("res://view/debug/debug_vfx_lab.gd") as GDScript
	assert_eq(lab_script.get_base_script(), base_script, "调试页须继承 BaseScene")


func test_app_shell_instantiates_as_base_scene_on_main_route() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_true(shell is BaseScene, "app_shell 实例须是 BaseScene")
	assert_eq(shell.route_id(), "main")
	assert_false(shell.is_debug_page())
	assert_true(shell.is_on_title(), "迁到 BaseScene 后标题页行为不变")
	assert_eq(GameRouter.current_route, "main")
