extends GutTest

## 路由管理器：路由表 / 静态跳转状态机 / 参数取一次即清 / back 不循环 / CLI 解析。
## 不真的切场景（scene_switch_enabled = false），避免把 GUT runner 从树上换掉。

const MAIN_SCENE := "res://view/app_shell.tscn"
const DEBUG_VFX_SCENE := "res://view/debug/debug_vfx_lab.tscn"


func before_each() -> void:
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	GameRouter.reset_for_tests()


func test_routes_include_main_and_debug_vfx_and_scenes_exist() -> void:
	assert_true(GameRouter.has_route("main"))
	assert_true(GameRouter.has_route("debug_vfx"))
	assert_eq(GameRouter.scene_path("main"), MAIN_SCENE)
	assert_eq(GameRouter.scene_path("debug_vfx"), DEBUG_VFX_SCENE)
	assert_true(ResourceLoader.exists(MAIN_SCENE), "main 场景文件须存在")
	assert_true(ResourceLoader.exists(DEBUG_VFX_SCENE), "debug_vfx 场景文件须存在")
	assert_true(GameRouter.routes().has("main"))
	assert_true(GameRouter.routes().has("debug_vfx"))


func test_route_meta_marks_only_debug_pages_as_debug() -> void:
	assert_true(GameRouter.is_debug_route("debug_vfx"), "调试页路由表里须标记 debug")
	assert_false(GameRouter.is_debug_route("main"), "主流程不是调试页")
	assert_false(GameRouter.is_debug_route("nope"))
	assert_eq(str(GameRouter.route_meta("debug_vfx").get("title", "")), "技能特效调试台 · 24 只")
	assert_eq(GameRouter.route_meta("nope"), {})
	assert_eq(GameRouter.scene_path("nope"), "")


func test_route_for_scene_path_round_trips() -> void:
	assert_eq(GameRouter.route_for_scene_path(MAIN_SCENE), "main")
	assert_eq(GameRouter.route_for_scene_path(DEBUG_VFX_SCENE), "debug_vfx")
	assert_eq(GameRouter.route_for_scene_path("res://view/run_demo.tscn"), "")
	assert_eq(GameRouter.route_for_scene_path(""), "")


func test_unknown_route_returns_error_and_leaves_state_untouched() -> void:
	assert_eq(GameRouter.to_scene("main"), OK)
	assert_eq(GameRouter.current_route, "main")
	var before_args := GameRouter.pending_args.duplicate(true)
	var err := GameRouter.to_scene("no_such_route", {"leak": true})
	assert_push_error("未知路由")
	assert_eq(err, ERR_DOES_NOT_EXIST)
	assert_eq(GameRouter.current_route, "main", "未知路由不得改 current_route")
	assert_eq(GameRouter.pending_args, before_args, "未知路由不得污染 pending_args")
	assert_eq(GameRouter.history.size(), 0)


func test_to_scene_sets_pending_args_route_and_history() -> void:
	assert_eq(GameRouter.to_scene("main"), OK)
	assert_eq(GameRouter.current_route, "main")
	assert_eq(GameRouter.history.size(), 0, "首个路由没有上一页")
	assert_eq(GameRouter.to_scene("debug_vfx", {"star": 3, "family": "fire"}), OK)
	assert_eq(GameRouter.current_route, "debug_vfx")
	assert_eq(GameRouter.pending_args, {"star": 3, "family": "fire"})
	assert_eq(GameRouter.history, ["main"], "切路由须把上一页压进历史")
	## 同路由再进不重复压历史，只换参数
	assert_eq(GameRouter.to_scene("debug_vfx", {"star": 1}), OK)
	assert_eq(GameRouter.history, ["main"])
	assert_eq(GameRouter.pending_args, {"star": 1})


func test_route_args_for_reads_without_consuming() -> void:
	GameRouter.to_scene("debug_vfx", {"star": 2})
	assert_eq(GameRouter.route_args_for(DEBUG_VFX_SCENE), {"star": 2})
	assert_eq(GameRouter.route_args_for("debug_vfx"), {"star": 2})
	assert_eq(GameRouter.pending_args, {"star": 2}, "读参数不消费")
	assert_eq(GameRouter.route_args_for(MAIN_SCENE), {}, "别的页面读不到这次参数")


func test_take_route_args_returns_once_then_clears() -> void:
	GameRouter.to_scene("debug_vfx", {"star": 3})
	assert_eq(GameRouter.take_route_args("debug_vfx"), {"star": 3})
	assert_eq(GameRouter.pending_args, {})
	assert_eq(GameRouter.route_args_for(DEBUG_VFX_SCENE), {})
	assert_eq(GameRouter.take_route_args("debug_vfx"), {}, "第二次取只能是空")
	assert_eq(GameRouter.consume_args("debug_vfx"), {})
	GameRouter.to_scene("debug_vfx", {"a": 1})
	assert_eq(GameRouter.consume_args("debug_vfx"), {"a": 1}, "consume_args 是取参数的别名")


func test_take_route_args_accepts_scene_path() -> void:
	GameRouter.to_scene("debug_vfx", {"x": 1})
	assert_eq(GameRouter.take_route_args(DEBUG_VFX_SCENE), {"x": 1})


func test_back_returns_to_previous_route_without_ping_pong() -> void:
	GameRouter.to_scene("main")
	GameRouter.to_scene("debug_vfx")
	assert_eq(GameRouter.back(), OK)
	assert_eq(GameRouter.current_route, "main")
	assert_eq(GameRouter.history, [], "back 后历史清空")
	## 再 back：历史为空就回 main，停在 main 不来回弹
	assert_eq(GameRouter.back(), OK)
	assert_eq(GameRouter.current_route, "main")
	assert_eq(GameRouter.history, [])
	assert_eq(GameRouter.back({"k": 1}), OK)
	assert_eq(GameRouter.current_route, "main")
	assert_eq(GameRouter.pending_args, {"k": 1}, "back 也能带参数")


func test_back_with_empty_history_goes_main() -> void:
	GameRouter.to_scene("debug_vfx", {"from": "direct"})
	assert_eq(GameRouter.history, [])
	assert_eq(GameRouter.back(), OK)
	assert_eq(GameRouter.current_route, "main")


func test_reset_for_tests_clears_everything() -> void:
	GameRouter.to_scene("main")
	GameRouter.to_scene("debug_vfx", {"a": 1})
	GameRouter.scene_switch_enabled = false
	GameRouter.reset_for_tests()
	assert_eq(GameRouter.current_route, "")
	assert_eq(GameRouter.pending_args, {})
	assert_eq(GameRouter.history, [])
	assert_true(GameRouter.scene_switch_enabled, "reset 同时恢复切场景开关")
	assert_eq(GameRouter.take_route_args("debug_vfx"), {})


func test_cli_route_parses_route_flag() -> void:
	assert_eq(GameRouter.cli_route(PackedStringArray(["--route=debug_vfx"])), "debug_vfx")
	assert_eq(GameRouter.cli_route(PackedStringArray(["--route", "debug_vfx"])), "debug_vfx")
	assert_eq(GameRouter.cli_route(["--foo", "--route=main", "--bar"]), "main")
	assert_eq(GameRouter.cli_route(PackedStringArray(["--other=1"])), "")
	assert_eq(GameRouter.cli_route([]), "")


func test_to_scene_is_runner_safe_with_default_switch_enabled() -> void:
	## 不给测试开后门（开关保持默认 true）：在 GUT runner 下也只记状态、不真的换场景。
	GameRouter.reset_for_tests()
	assert_true(GameRouter.scene_switch_enabled)
	assert_eq(GameRouter.to_scene("debug_vfx", {"from": "gut"}), OK)
	assert_eq(GameRouter.current_route, "debug_vfx")
	assert_eq(GameRouter.pending_args, {"from": "gut"})
	await get_tree().process_frame
	assert_not_null(GameRouter.current_route)
	assert_eq(GameRouter.current_route, "debug_vfx", "runner 没被换掉，路由状态完整")
