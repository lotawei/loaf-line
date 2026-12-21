extends GutTest

## 可选困难关 stage_1_hard：数据契约（hard / unlock_after / 更硬敌阵与权重）、
## 数据驱动解锁规则（通关 stage_1 解锁 stage_2 + stage_1_hard；通关 stage_2 不误解锁）、
## 断点快照恢复、选关页困难标识与锁定提示、壳层可选并真的用 hard 敌阵开跑。

const APP_SHELL := preload("res://view/app_shell.tscn")
const STAGE_SELECT_SCENE := "res://view/stage_select.tscn"
const STAGE_ID := "stage_1_hard"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _stage_copy() -> Dictionary:
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/stages/runs/%s.json" % STAGE_ID)
	)
	assert_true(typeof(parsed) == TYPE_DICTIONARY)
	return (parsed as Dictionary).duplicate(true)


func _has_error(errors: Array[String], needle: String) -> bool:
	for err in errors:
		if err.find(needle) >= 0:
			return true
	return false


func _star_sum(enemy: Array) -> int:
	var total := 0
	for entry in enemy:
		var star := int((entry as Dictionary).get("star", 1))
		total += star
	return total


func test_stage_1_hard_data_and_index() -> void:
	assert_eq(
		StageCatalog.new().load_stage_index(),
		["stage_1", "stage_2", STAGE_ID],
		"index 追加 stage_1_hard（order 3）"
	)
	var stage := StageCatalog.new().load_run_stage(STAGE_ID)
	assert_false(stage.is_empty(), "stage_1_hard 应通过校验并加载")
	assert_eq(str(stage.get("id", "")), STAGE_ID)
	assert_eq(int(stage.get("order", 0)), 3)
	assert_eq(bool(stage.get("hard", false)), true, "标 hard=true")
	assert_eq(str(stage.get("unlock_after", "")), "stage_1", "通关 stage_1 解锁")
	assert_eq(str(stage.get("unit_pool", "")), "pool_24")
	assert_eq((stage.get("rounds", []) as Array).size(), 6, "6 回合")
	var overrides: Dictionary = (stage.get("economy", {}) as Dictionary).get("overrides", {})
	assert_eq(int(overrides.get("starting_hearts", 0)), 5, "5 心")
	var events: Dictionary = stage.get("events", {})
	assert_eq((events.get("enabled", []) as Array).size(), 3, "5 条事件裁 2 条留 3 条")
	assert_eq(StageSchema.validate_all().size(), 0, "仓内关卡数据 0 错")


func test_stage_1_hard_is_harder_than_stage_1_every_round() -> void:
	var base := StageCatalog.new().load_run_stage("stage_1")
	var hard := StageCatalog.new().load_run_stage(STAGE_ID)
	var base_rounds: Array = base.get("rounds", [])
	var hard_rounds: Array = hard.get("rounds", [])
	assert_eq(hard_rounds.size(), base_rounds.size())
	var base_total := 0
	var hard_total := 0
	for i in base_rounds.size():
		var b: Dictionary = base_rounds[i]
		var h: Dictionary = hard_rounds[i]
		var bw: Array = b["shop_weights"]
		var hw: Array = h["shop_weights"]
		assert_gte(int(hw[0]), int(bw[0]), "R%d common 权重不更低" % (i + 1))
		assert_lte(int(hw[2]), int(bw[2]), "R%d rare 权重不更高" % (i + 1))
		var be: Array = b["enemy"]
		var he: Array = h["enemy"]
		assert_gte(he.size(), be.size(), "R%d 敌方数量不少" % (i + 1))
		var bs := _star_sum(be)
		var hs := _star_sum(he)
		assert_gte(hs, bs, "R%d 敌方总星数不比 stage_1 软" % (i + 1))
		base_total += bs
		hard_total += hs
	assert_gt(hard_total, base_total, "6 回合敌方总星数整体比 stage_1 更硬")
	assert_gt(
		_star_sum((hard_rounds[0] as Dictionary)["enemy"]),
		_star_sum((base_rounds[0] as Dictionary)["enemy"]),
		"R1 就比 stage_1 多一只（3 只 vs 2 只）"
	)


func test_schema_rejects_bad_hard_and_unlock_after() -> void:
	var stage := _stage_copy()
	stage["hard"] = "yes"
	assert_true(
		_has_error(StageSchema.validate_stage(stage, "stage_1_hard.json"), "hard"), "hard 非布尔必须报错"
	)
	stage = _stage_copy()
	stage["unlock_after"] = ""
	assert_true(
		_has_error(StageSchema.validate_stage(stage, "stage_1_hard.json"), "unlock_after"),
		"unlock_after 空串必须报错"
	)
	stage = _stage_copy()
	stage["unlock_after"] = "stage_ghost"
	assert_true(
		_has_error(StageSchema.validate_stage(stage, "stage_1_hard.json"), "stage_ghost"),
		"unlock_after 指向不存在的关卡必须报错"
	)
	stage = _stage_copy()
	stage["unlock_after"] = STAGE_ID
	assert_true(
		_has_error(StageSchema.validate_stage(stage, "stage_1_hard.json"), "自己"),
		"unlock_after 不能指向自己"
	)


func test_unlock_rules_are_data_driven() -> void:
	assert_eq(
		StageService.stages_unlocked_by("stage_1"),
		["stage_2", "stage_1_hard"],
		"通关 stage_1 解锁线性下一关 + unlock_after 指向它的困难关"
	)
	assert_eq(
		StageService.stages_unlocked_by("stage_2"),
		[],
		"通关 stage_2 不再误解锁困难关（困难关的解锁条件是数据的 unlock_after）"
	)
	assert_eq(StageService.stages_unlocked_by("stage_1_hard"), [])
	assert_eq(StageService.next_stage_id("stage_1"), "stage_2")
	assert_eq(StageService.next_stage_id("stage_2"), "", "困难关不在线性主线链里")
	assert_eq(StageService.unlock_after_of(STAGE_ID), "stage_1")
	assert_eq(StageService.unlock_after_of("stage_2"), "")
	assert_false(StageService.is_unlocked(STAGE_ID, {}), "困难关默认锁定")
	var metas := StageService.all_stage_meta({})
	assert_eq(metas.size(), 3)
	assert_eq(metas[2]["id"], STAGE_ID)
	assert_eq(metas[2]["order"], 3)
	assert_eq(metas[2]["hard"], true, "meta 带 hard 标识供选关页读")
	assert_eq(metas[2]["unlock_after"], "stage_1")
	assert_eq(metas[2]["unlocked"], false)


func test_finish_run_clear_stage_1_unlocks_stage_2_and_hard() -> void:
	var save := GameSave.new()
	save.finish_run(false, 6, "stage_1")
	assert_eq(save.load_meta().get("unlocked_stages", []), [], "失败不解锁")
	save.finish_run(true, 6, "stage_1")
	assert_eq(
		save.load_meta().get("unlocked_stages", []),
		["stage_2", "stage_1_hard"],
		"通关 stage_1 同时解锁第二关与困难关（index 顺序）"
	)
	assert_true(save.is_stage_unlocked("stage_1_hard"))
	save.finish_run(true, 6, "stage_2")
	assert_eq(
		save.load_meta().get("unlocked_stages", []),
		["stage_2", "stage_1_hard"],
		"通关 stage_2 不重复追加、也不解锁别的"
	)
	save.finish_run(true, 6, STAGE_ID)
	assert_eq(
		save.load_meta().get("unlocked_stages", []), ["stage_2", "stage_1_hard"], "通关困难关不自解锁、不重复"
	)


func test_clearing_stage_2_only_does_not_unlock_hard() -> void:
	var save := GameSave.new(MemorySaveStore.new())
	save.finish_run(true, 6, "stage_2")
	assert_eq(save.load_meta().get("unlocked_stages", []), [], "stage_2 不是困难关的解锁条件")


func test_snapshot_restores_stage_1_hard() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog, STAGE_ID)
	run.start_run(7)
	assert_true(run.apply_leader("park_ranger"))
	var snap := RunSnapshot.capture(run)
	assert_eq(str(snap.get("stage_id", "")), STAGE_ID, "快照记下困难关 id")
	var fresh := RunLoop.new(catalog)
	assert_true(RunSnapshot.restore(fresh, snap), "困难关快照可恢复")
	assert_eq(fresh._stage_tables.stage_id(), STAGE_ID, "恢复时切回 stage_1_hard 数据表")
	assert_eq(fresh._round_cap(), 6)
	var stage := StageCatalog.new().load_run_stage(STAGE_ID)
	var expect_enemy: Array = (stage["rounds"] as Array)[0]["enemy"]
	assert_eq(
		fresh._enemy_plan_for_round().size(),
		(expect_enemy as Array).size(),
		"恢复后第 1 回合敌阵来自 stage_1_hard"
	)


func test_stage_select_shows_hard_card_locked_with_hint() -> void:
	var packed := load(STAGE_SELECT_SCENE) as PackedScene
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	var card := page.find_child("StageCard_stage_1_hard", true, false) as Control
	assert_not_null(card, "选关页显示困难关卡卡")
	var meta := page.find_child("StageMeta_stage_1_hard", true, false) as Label
	assert_not_null(meta)
	assert_true(meta.text.find("困难") >= 0, "困难关元信息带困难标识：%s" % meta.text)
	assert_true(meta.text.find("6 回合") >= 0, "显示回合数：%s" % meta.text)
	assert_true(meta.text.find("5 心") >= 0, "显示心数：%s" % meta.text)
	var lock := page.find_child("StageLock_stage_1_hard", true, false) as Label
	assert_not_null(lock)
	assert_true(lock.visible, "未解锁时显示锁定提示")
	assert_true(lock.text.find("午睡公园·第一站") >= 0, "锁定提示读 unlock_after 指向的关卡名：%s" % lock.text)
	var go := page.find_child("BtnStageGo", true, false) as Button
	card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	assert_true(go.disabled, "锁定困难关不能选中")


func test_unlocked_hard_stage_selectable_in_standalone_page() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2", "stage_1_hard"]})
	var packed := load(STAGE_SELECT_SCENE) as PackedScene
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	var lock := page.find_child("StageLock_stage_1_hard", true, false) as Label
	assert_false(lock.visible, "已解锁困难关不显示锁定提示")
	var card := page.find_child("StageCard_stage_1_hard", true, false) as Control
	card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	var go := page.find_child("BtnStageGo", true, false) as Button
	assert_false(go.disabled, "已解锁困难关可选中")
	go.pressed.emit()
	await get_tree().process_frame
	assert_eq(StageService.current_stage_id(), STAGE_ID, "出发把关卡写回 StageService")


func test_shell_can_start_hard_stage_with_hard_enemies() -> void:
	GameSave.new().save_meta({"unlocked_stages": ["stage_2", "stage_1_hard"]})
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var leader_card := shell.find_child("LeaderCard_park_ranger", true, false) as Control
	assert_not_null(leader_card)
	leader_card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var card := shell.find_child("StageCard_stage_1_hard", true, false) as Control
	assert_not_null(card, "选关页应出现 stage_1_hard 卡")
	card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	var go := shell.find_child("BtnStageGo", true, false) as Button
	assert_false(go.disabled, "已解锁困难关可选")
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
	assert_eq(str(demo._run.snapshot().get("stage_id", "")), STAGE_ID, "新局跑在 stage_1_hard 上")
	var stage := StageCatalog.new().load_run_stage(STAGE_ID)
	var expect_enemy: Array = ((stage["rounds"] as Array)[0] as Dictionary)["enemy"]
	assert_eq(
		demo._run._enemy_plan_for_round().size(),
		expect_enemy.size(),
		"第 1 回合敌阵来自 stage_1_hard（3 只，不是 stage_1 的 2 只）"
	)
