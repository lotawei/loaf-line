extends GutTest

## stage-select-route-depart 契约：选关路由页「出发」接通主壳开局（结算「下一关」→选关页预选→出发
## 不再只回标题断头）——
## - `view/stage_select.gd:_on_depart(stage_id)` 仍校验 has_stage + is_unlocked 并 `StageService.select`，
##   改走 `GameRouter.to_scene(GameRouter.ROUTE_MAIN, {"action": "depart", "stage_id": stage_id})`；
## - `view/app_shell_run_wiring.gd:apply_route_action(host, args)` 增 `action == "depart"` 分支 →
##   `begin_stage_depart(host, stage_id)`（校验关卡存在且已解锁，锁定/未知/空安全 no-op；
##   置 `_pending_stage_id` / `_pending_leader_id = ""` / `_pending_daily_date = ""` /
##   `_pending_resume_snapshot = {}` / `_daily_mode = false` / `StageService.select(stage_id)`，再 `_show_leader()`）；
## - `view/app_shell.gd:_on_leader_depart(leader_id)`：`_daily_mode` 原逻辑优先 → 否则 `_pending_stage_id != ""`
##   直接 `_on_stage_depart(_pending_stage_id)`（跳二次选关，走既有校验 + record_run_started + story intro），
##   否则 `_show_stage_select()` 原样；
## - `_on_leader_back` / `_on_stage_back` 清 `_pending_stage_id` 不残留；主流程与每日支路零变化；
## - 0 新 i18n key、不改 sim / 存档字段 / 平衡。

const APP_SHELL := preload("res://view/app_shell.tscn")
const STAGE_SELECT_SCENE := "res://view/stage_select.tscn"
const ROUTE_SRC := "res://view/stage_select.gd"
const WIRING_SRC := "res://view/app_shell_run_wiring.gd"
const SHELL_SRC := "res://view/app_shell.gd"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	I18n.reset()
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _frames(count := 4) -> void:
	for _i in count:
		await get_tree().process_frame


func test_source_contract_wiring() -> void:
	var route := FileAccess.get_file_as_string(ROUTE_SRC)
	var wiring := FileAccess.get_file_as_string(WIRING_SRC)
	var shell := FileAccess.get_file_as_string(SHELL_SRC)
	assert_true(
		(
			(
				route
				. find(
					'GameRouter.to_scene(GameRouter.ROUTE_MAIN, {"action": "depart", "stage_id": stage_id})'
				)
			)
			>= 0
		),
		"stage_select._on_depart 带 depart 动作回 main"
	)
	assert_true(route.find("StageService.select(stage_id)") >= 0, "出发仍写回 StageService")
	assert_true(
		wiring.find("static func begin_stage_depart(host, stage_id: String)") >= 0,
		"wiring 有 begin_stage_depart"
	)
	assert_true(wiring.find('action == "depart"') >= 0, "apply_route_action 有 depart 分支")
	assert_true(
		wiring.find('str(args.get("stage_id", ""))') >= 0, "apply_route_action 读 args.stage_id"
	)
	assert_true(shell.find("_pending_stage_id !=") >= 0, "app_shell._on_leader_depart 判 pending 关")
	assert_true(
		shell.find("_on_stage_depart(_pending_stage_id)") >= 0,
		"app_shell 直开 pending 关走既有 _on_stage_depart"
	)


func test_route_page_depart_routes_to_main_with_depart_action() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2"]})
	var packed := load(STAGE_SELECT_SCENE) as PackedScene
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	var card2 := page.find_child("StageCard_stage_2", true, false) as Control
	assert_not_null(card2, "已解锁第二关卡卡")
	if card2 == null:
		return
	card2.gui_input.emit(_fake_click())
	await get_tree().process_frame
	var go := page.find_child("BtnStageGo", true, false) as Button
	assert_false(go.disabled, "选已解锁关后可出发")
	go.pressed.emit()
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "main", "出发回主壳路由")
	assert_eq(StageService.current_stage_id(), "stage_2", "出发把关卡写回 StageService")
	var args := GameRouter.route_args_for("main")
	assert_eq(str(args.get("action", "")), "depart", "带 action=depart")
	assert_eq(str(args.get("stage_id", "")), "stage_2", "带 stage_id=stage_2")


func test_apply_route_action_depart_sets_pending_and_shows_leader() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2"]})
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "初始在标题页")
	AppShellRunWiring.apply_route_action(shell, {"action": "depart", "stage_id": "stage_2"})
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "depart 动作进带队人页")
	assert_false(shell.is_on_title(), "标题隐藏")
	assert_false(shell.is_in_run(), "还没开局")
	assert_eq(shell._pending_stage_id, "stage_2", "记下要开的关")
	assert_eq(shell._pending_leader_id, "", "带队人待选")
	assert_eq(shell._pending_daily_date, "", "不是每日挑战")
	assert_false(shell._daily_mode, "非每日模式")
	assert_true(shell._pending_resume_snapshot.is_empty(), "无续玩快照")
	assert_eq(StageService.current_stage_id(), "stage_2", "StageService 已选 stage_2")


func test_leader_pick_departs_pending_stage_directly_with_story_intro() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2"]})
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	AppShellRunWiring.apply_route_action(shell, {"action": "depart", "stage_id": "stage_2"})
	await get_tree().process_frame
	shell._on_leader_depart("park_ranger")
	await _frames(6)
	assert_true(shell.is_in_run(), "选完带队人直接开局")
	assert_false(shell.is_on_stage_select(), "跳二次选关")
	var demo: Node = shell._run_demo
	assert_not_null(demo, "run_demo 已建")
	if demo == null:
		return
	assert_eq(str(demo._run.snapshot().get("stage_id", "")), "stage_2", "开的就是 pending 的 stage_2")
	assert_eq(str(demo._run.snapshot().get("leader_id", "")), "park_ranger", "带队人应用")
	assert_not_null(shell.find_child("StoryOverlay", true, false), "开场叙事浮层仍弹")
	assert_eq(int(GameSave.new().load_meta().get("runs_started", 0)), 1, "记一局开局")


func test_locked_unknown_empty_stage_noop() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	AppShellRunWiring.apply_route_action(shell, {"action": "depart", "stage_id": "stage_2"})
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "未解锁 stage_2 → 留标题页")
	assert_eq(shell._pending_stage_id, "", "不记 pending")
	for bad in ["", "bogus_stage"]:
		AppShellRunWiring.apply_route_action(shell, {"action": "depart", "stage_id": bad})
		await get_tree().process_frame
		assert_true(shell.is_on_title(), "关卡 %s → no-op" % bad)
		assert_eq(shell._pending_stage_id, "", "关卡 %s 不记 pending" % bad)
	assert_false(shell.is_on_leader(), "始终未进带队人页")


func test_leader_back_clears_pending_and_stage_back_clears_pending() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2"]})
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	AppShellRunWiring.apply_route_action(shell, {"action": "depart", "stage_id": "stage_2"})
	await get_tree().process_frame
	assert_true(shell.is_on_leader())
	shell._on_leader_back()
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "带队人页返回 → 标题")
	assert_eq(shell._pending_stage_id, "", "返回清掉 pending 关")
	assert_eq(shell._pending_leader_id, "")
	shell._pending_stage_id = "stage_2"
	shell._on_stage_back()
	await get_tree().process_frame
	assert_eq(shell._pending_stage_id, "", "选关页返回也清 pending 关")


func test_main_flow_without_pending_still_goes_stage_select() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	shell._on_start_adventure()
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "开始冒险进带队人页")
	shell._on_leader_depart("warm_pad_keeper")
	await get_tree().process_frame
	assert_true(shell.is_on_stage_select(), "主流程无 pending → 仍走选关页")
	assert_false(shell.is_in_run(), "选关前不开局")
	assert_eq(shell._pending_stage_id, "", "无 pending 关")


func test_unknown_action_noop_and_daily_action_unchanged() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	AppShellRunWiring.apply_route_action(shell, {})
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "空 args no-op")
	AppShellRunWiring.apply_route_action(shell, {"action": "bogus"})
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "未知 action no-op")
	AppShellRunWiring.apply_route_action(shell, {"action": "daily"})
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "daily 仍进带队人页")
	assert_true(shell._daily_mode, "daily 仍置每日模式")
	assert_eq(shell._pending_stage_id, "", "daily 不设 pending 关")
