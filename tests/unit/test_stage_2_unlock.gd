extends GutTest

## stage_2 解锁 + 存档 + 断点快照：
## GameSave meta.unlocked_stages 往返/归一化；通关按关卡索引解锁下一关（失败不解锁、末关不越界）；
## RunSnapshot 记 stage_id，恢复时换回对应关卡表（旧快照缺字段回落 stage_1、坏 id 不崩）。

const APP_SHELL := preload("res://view/app_shell.tscn")

var _save: GameSave


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	StageService.reset_for_tests()
	_save = GameSave.new()


func after_each() -> void:
	StageService.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func test_meta_default_and_unlocked_stages_roundtrip() -> void:
	var meta := _save.load_meta()
	assert_eq(meta.get("unlocked_stages", []), [], "默认没有额外解锁关卡")
	assert_false(_save.is_stage_unlocked("stage_2"), "第二关默认锁定")
	assert_true(_save.is_stage_unlocked("stage_1"), "默认关始终可选")
	assert_eq(_save.save_meta({"unlocked_stages": ["stage_2", "stage_2", "", "  "]}), OK)
	assert_eq(_save.load_meta().get("unlocked_stages", []), ["stage_2"], "去重并忽略空串")
	assert_true(_save.is_stage_unlocked("stage_2"))


func test_meta_garbage_unlocked_stages_falls_back_to_empty() -> void:
	var store := MemorySaveStore.new()
	var raw := GameSave.new(store)
	raw.store.save(GameSave.SLOT_META, {"unlocked_stages": "stage_2"})
	assert_eq(raw.load_meta().get("unlocked_stages", []), [], "非数组字段回落空列表")
	raw.store.save(GameSave.SLOT_META, {"tutorial_done": true})
	assert_eq(raw.load_meta().get("unlocked_stages", []), [], "旧存档缺字段回落空列表")
	assert_true(raw.tutorial_done(), "旧字段照常读")


func test_finish_run_clear_unlocks_next_stage_only_on_clear() -> void:
	_save.finish_run(false, 6, "stage_1")
	assert_eq(_save.load_meta().get("unlocked_stages", []), [], "失败不解锁")
	_save.finish_run(true, 6, "stage_1")
	assert_eq(
		_save.load_meta().get("unlocked_stages", []),
		["stage_2", "stage_1_hard"],
		"通关 stage_1 解锁 stage_2 与困难关 stage_1_hard（unlock_after）"
	)
	_save.finish_run(true, 6, "stage_1")
	assert_eq(
		_save.load_meta().get("unlocked_stages", []), ["stage_2", "stage_1_hard"], "重复通关不重复追加"
	)
	_save.finish_run(true, 6, "stage_2")
	assert_eq(
		_save.load_meta().get("unlocked_stages", []),
		["stage_2", "stage_1_hard"],
		"通关 stage_2 不误解锁别的关卡"
	)
	_save.finish_run(true, 6)
	assert_eq(_save.load_meta().get("unlocked_stages", []), ["stage_2", "stage_1_hard"], "旧两参调用不解锁")


func test_snapshot_records_stage_id_and_restores_stage_tables() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog, "stage_2")
	run.start_run(3)
	assert_true(run.apply_leader("park_ranger"))
	var snap := RunSnapshot.capture(run)
	assert_eq(str(snap.get("stage_id", "")), "stage_2", "快照记下关卡 id")
	assert_eq(str(run.snapshot().get("stage_id", "")), "stage_2", "公开 snapshot 也带 stage_id")
	assert_true(RunSnapshot.can_resume(snap), "新字段不影响可续玩判定")

	var fresh := RunLoop.new(catalog)
	assert_eq(fresh._stage_tables.stage_id(), "stage_1", "新 RunLoop 默认 stage_1")
	assert_true(RunSnapshot.restore(fresh, snap), "stage_2 快照可恢复")
	assert_eq(fresh._stage_tables.stage_id(), "stage_2", "恢复时切回 stage_2 数据表")
	assert_eq(fresh._round_cap(), 6)
	var stage2 := StageCatalog.new().load_run_stage("stage_2")
	var expect_enemy: Array = (stage2["rounds"] as Array)[0]["enemy"]
	assert_eq(
		fresh._enemy_plan_for_round().size(),
		(expect_enemy as Array).size(),
		"恢复后第 1 回合敌阵来自 stage_2（3 只）"
	)
	assert_eq(int(fresh.snapshot()["round_index"]), int(snap["round_index"]))


func test_legacy_snapshot_without_stage_id_resumes_on_stage_1() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(5)
	assert_true(run.apply_leader("park_ranger"))
	var snap := RunSnapshot.capture(run)
	snap.erase("stage_id")
	var fresh := RunLoop.new(catalog, "stage_2")
	assert_true(RunSnapshot.restore(fresh, snap), "旧快照（无 stage_id）仍可恢复")
	assert_eq(fresh._stage_tables.stage_id(), "stage_2", "缺字段不强行换表，保持当前关")


func test_snapshot_with_unknown_stage_id_does_not_crash() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(5)
	assert_true(run.apply_leader("park_ranger"))
	var snap := RunSnapshot.capture(run)
	snap["stage_id"] = "stage_ghost"
	var fresh := RunLoop.new(catalog)
	assert_true(RunSnapshot.restore(fresh, snap), "非法关卡 id 不阻断恢复")
	assert_eq(fresh._stage_tables.stage_id(), "stage_1", "非法 id 保持原表")


func test_clearing_stage_1_in_shell_writes_unlocked_meta() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var card: Control = shell.find_child("LeaderCard_park_ranger", true, false) as Control
	card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var stage_card: Control = shell.find_child("StageCard_stage_1", true, false) as Control
	assert_not_null(stage_card, "选关页应出现 stage_1 卡")
	stage_card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnStageGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var overlay := shell.find_child("StoryOverlay", true, false)
	if overlay != null:
		overlay.skip()
		await get_tree().process_frame
		await get_tree().process_frame
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	_force_run_clear(demo)
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(
		GameSave.new().load_meta().get("unlocked_stages", []),
		["stage_2", "stage_1_hard"],
		"壳层通关 stage_1 解锁 stage_2 与困难关"
	)


func _force_run_clear(demo: Node) -> void:
	var run: RunLoop = demo._run
	var guard := 0
	while int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR:
		guard += 1
		if guard > 64:
			assert_true(false, "run did not reach RUN_CLEAR within 64 transitions")
			return
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			assert_true(run.go_to_lineup())
		elif phase == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle())
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		else:
			assert_true(false, "unexpected phase %d" % phase)
			return


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev
