extends GutTest

## 选关页 stage_select：路由注册 / 独立页渲染与锁定态 / 标题→带队人→选关→run 主流程 /
## 通关解锁后 stage_2 可选并真的用 stage_2 敌阵开跑 / 断点续玩保留 stage_2。

const APP_SHELL := preload("res://view/app_shell.tscn")
const STAGE_SELECT_SCENE := "res://view/stage_select.tscn"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _card_style_meta(card: Control) -> String:
	var card_panel := card as PanelContainer
	var style := card_panel.get_theme_stylebox("panel") if card_panel != null else null
	return str(style.get_meta("flat", "")) if style != null else ""


func test_route_registered_and_scene_exists() -> void:
	assert_true(GameRouter.has_route("stage_select"))
	assert_eq(GameRouter.ROUTE_STAGE_SELECT, "stage_select")
	assert_eq(GameRouter.scene_path("stage_select"), STAGE_SELECT_SCENE)
	assert_true(ResourceLoader.exists(STAGE_SELECT_SCENE), "stage_select 场景须存在")
	assert_false(GameRouter.is_debug_route("stage_select"), "选关页不是调试页")
	assert_eq(str(GameRouter.route_meta("stage_select").get("title", "")), "选关页")
	assert_eq(GameRouter.route_for_scene_path(STAGE_SELECT_SCENE), "stage_select")
	assert_eq(GameRouter.cli_route(PackedStringArray(["--route=stage_select"])), "stage_select")


func test_stage_select_scene_lists_stages_and_locks_stage_2() -> void:
	var packed := load(STAGE_SELECT_SCENE) as PackedScene
	assert_not_null(packed)
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	assert_eq(GameRouter.current_route, "stage_select", "直接跑场景也补记路由")
	assert_not_null(page.find_child("StageCard_stage_1", true, false), "显示第一关卡")
	assert_not_null(page.find_child("StageCard_stage_2", true, false), "显示第二关卡")
	var name1 := page.find_child("StageName_stage_1", true, false) as Label
	var name2 := page.find_child("StageName_stage_2", true, false) as Label
	assert_eq(name1.text, "午睡公园·第一站")
	assert_true(name2.text != "", "第二关显示关卡名")
	var meta1 := page.find_child("StageMeta_stage_1", true, false) as Label
	assert_true(meta1.text.find("6 回合") >= 0, "显示回合数：%s" % meta1.text)
	assert_true(meta1.text.find("5 心") >= 0, "显示心数：%s" % meta1.text)
	var meta2 := page.find_child("StageMeta_stage_2", true, false) as Label
	assert_true(meta2.text.find("事件") >= 0, "显示事件数：%s" % meta2.text)
	var lock2 := page.find_child("StageLock_stage_2", true, false) as Label
	assert_true(lock2.visible, "未解锁的第二关显示锁定提示")
	assert_true(lock2.text.find("未解锁") >= 0)
	assert_true(lock2.text.find("午睡公园·第一站") >= 0, "提示解锁条件：%s" % lock2.text)
	var lock1 := page.find_child("StageLock_stage_1", true, false) as Label
	assert_false(lock1.visible, "默认关不显示锁定")
	var go := page.find_child("BtnStageGo", true, false) as Button
	assert_true(go.disabled, "未选关不能出发")
	var card2 := page.find_child("StageCard_stage_2", true, false) as Control
	card2.gui_input.emit(_fake_click())
	await get_tree().process_frame
	assert_true(go.disabled, "点锁定卡不能选中")
	var card1 := page.find_child("StageCard_stage_1", true, false) as Control
	card1.gui_input.emit(_fake_click())
	await get_tree().process_frame
	assert_false(go.disabled, "选中已解锁关卡后可出发")
	assert_eq(_card_style_meta(card1), "card_selected", "选中换肚皮暖底（无描边）")
	go.pressed.emit()
	await get_tree().process_frame
	assert_eq(StageService.current_stage_id(), "stage_1", "出发把关卡写回 StageService")
	assert_eq(GameRouter.current_route, "main", "出发回主流程")


func test_unlocked_stage_2_selectable_in_standalone_page() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2"]})
	var packed := load(STAGE_SELECT_SCENE) as PackedScene
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	var lock2 := page.find_child("StageLock_stage_2", true, false) as Label
	assert_false(lock2.visible, "已解锁的第二关不显示锁定提示")
	var card2 := page.find_child("StageCard_stage_2", true, false) as Control
	card2.gui_input.emit(_fake_click())
	await get_tree().process_frame
	var go := page.find_child("BtnStageGo", true, false) as Button
	assert_false(go.disabled)
	go.pressed.emit()
	await get_tree().process_frame
	assert_eq(StageService.current_stage_id(), "stage_2")


func test_shell_flow_title_leader_stage_select_run() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_stage_select(), "选完带队人进选关页")
	assert_false(shell.is_in_run(), "选关前不开局")
	assert_false(shell.is_on_title())
	var screen := shell.get_node("StageSelectScreen") as Control
	assert_not_null(screen)
	assert_true(screen.visible)
	## 返回 → 带队人页（不保留上次选择）
	(shell.find_child("BtnStageBack", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "选关页返回带队人页")
	assert_false(shell.is_on_stage_select())
	## 再走一遍：选带队人 → 选关 → 选 stage_1 → 出发
	(shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var stage2_card := shell.find_child("StageCard_stage_2", true, false) as Control
	stage2_card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	assert_true((shell.find_child("BtnStageGo", true, false) as Button).disabled, "锁定关不能出发")
	(shell.find_child("StageCard_stage_1", true, false) as Control).gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnStageGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "出发后进 run")
	assert_eq(StageService.current_stage_id(), "stage_1")
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	assert_eq(str(demo._run.snapshot().get("stage_id", "")), "stage_1")
	assert_eq(str(demo._run.snapshot().get("leader_id", "")), "warm_pad_keeper")
	assert_eq(demo._run.bench_count(), 1, "带队人起始棋子仍在")


func test_unlocked_stage_2_starts_run_with_stage_2_enemies() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2"]})
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("LeaderCard_bath_lifeguard", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var card2 := shell.find_child("StageCard_stage_2", true, false) as Control
	card2.gui_input.emit(_fake_click())
	await get_tree().process_frame
	var go := shell.find_child("BtnStageGo", true, false) as Button
	assert_false(go.disabled, "已解锁 stage_2 可选")
	go.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var overlay := shell.find_child("StoryOverlay", true, false)
	if overlay != null:
		overlay.skip()
		await get_tree().process_frame
		await get_tree().process_frame
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	assert_eq(str(demo._run.snapshot().get("stage_id", "")), "stage_2", "新局跑在 stage_2 上")
	assert_eq(str(demo._run.snapshot().get("leader_id", "")), "bath_lifeguard")
	var stage2 := StageCatalog.new().load_run_stage("stage_2")
	var expect_enemy: Array = ((stage2["rounds"] as Array)[0] as Dictionary)["enemy"]
	assert_eq(
		demo._run._enemy_plan_for_round().size(),
		(expect_enemy as Array).size(),
		"stage_2 第 1 回合敌阵 3 只"
	)
	assert_eq(demo._run.bench_count(), 1, "带队人起始棋子仍在")


func test_stage_2_run_breakpoint_resumes_on_stage_2() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2"]})
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("LeaderCard_park_ranger", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("StageCard_stage_2", true, false) as Control).gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnStageGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var overlay := shell.find_child("StoryOverlay", true, false)
	if overlay != null:
		overlay.skip()
		await get_tree().process_frame
		await get_tree().process_frame
	var snap: Dictionary = GameSave.new().load_run()
	assert_true(RunSnapshot.can_resume(snap))
	assert_eq(str(snap.get("stage_id", "")), "stage_2", "落盘断点带 stage_id")

	var shell2: Node = APP_SHELL.instantiate()
	add_child_autofree(shell2)
	await get_tree().process_frame
	var cont := shell2.find_child("BtnContinueRun", true, false) as Button
	assert_not_null(cont)
	cont.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var demo2: Node = shell2.find_child("RunDemo", true, false)
	assert_not_null(demo2)
	assert_eq(str(demo2._run.snapshot().get("stage_id", "")), "stage_2", "续玩仍跑 stage_2")
	assert_eq(str(demo2._run.snapshot().get("leader_id", "")), "park_ranger")
	assert_eq(StageService.current_stage_id(), "stage_2", "续玩同步当前选关")
