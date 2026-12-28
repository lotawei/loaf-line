extends GutTest

## stage-rule-stage2：第二关专属规则「夕照阵雨」（data/stages/runs/stage_2.json 的 modifier 段）：
## ① schema 接受 stage_2 modifier / 拒绝坏值；stage_1 与 stage_1_hard 无规则；
## ② sim/stage_modifiers.gd 在指定回合开战给双方全场挂「湿」并在后排登记水洼（复用现有原语）；
## ③ 非触发回合不触发、已有湿不重复刷新、事件提示优先；
## ④ 选关页 stage_2 卡显示专属规则摘要（zh/en 双表、720×1560 不溢出）。

const STAGE_2_PATH := "res://data/stages/runs/stage_2.json"
const MODIFIERS_SRC := "res://sim/stage_modifiers.gd"
const SELECT_PARTS_SRC := "res://view/stage_select_parts.gd"
const CJK_RE := "[\\x{4e00}-\\x{9fff}]"


func before_each() -> void:
	I18n.reset()
	StageService.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	I18n.reset()
	StageService.reset_for_tests()
	StageService.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _stage_2_copy() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAGE_2_PATH))
	assert_true(typeof(parsed) == TYPE_DICTIONARY)
	return (parsed as Dictionary).duplicate(true)


func _stage_2_errors(modifier: Variant) -> Array[String]:
	var stage := _stage_2_copy()
	if modifier == null:
		stage.erase("modifier")
	else:
		stage["modifier"] = modifier
	return StageSchema.validate_stage(stage, "stage_2.json", StageSchema.context())


func _has_error(errors: Array[String], needle: String) -> bool:
	for err in errors:
		if err.find(needle) >= 0:
			return true
	return false


func _stage_2_run(seed_value: int = 1) -> RunLoop:
	var run := RunLoop.new(_catalog(), "stage_2")
	run.start_run(seed_value)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _ready_battle(run: RunLoop, round_index: int, unit_id: String = "otter_towel") -> bool:
	run.debug("add_bench", {"unit_id": unit_id, "star": 1})
	if not run.place_from_bench(0, Board.Slot.FRONT_LEFT):
		return false
	run._round_index = round_index
	if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
		if not run.go_to_lineup():
			return false
	return run.begin_battle()


func _count_events(battle: Battle, type_name: String, source: String = "") -> int:
	var count := 0
	for ev in battle.events():
		if str(ev.get("type", "")) != type_name:
			continue
		if source != "" and str(ev.get("source", "")) != source:
			continue
		count += 1
	return count


func _puddle_slots(battle: Battle) -> Array:
	var out: Array = []
	for ev in battle.events():
		if str(ev.get("type", "")) == "puddle":
			out.append("%d:%d" % [int(ev.get("side", -1)), int(ev.get("slot", -1))])
	out.sort()
	return out


func _alive_units(battle: Battle) -> Array:
	var out: Array = []
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = battle.get_combatant(side, slot)
			if unit != null and unit.is_alive():
				out.append(unit)
	return out


func test_stage_2_data_declares_modifier_and_other_stages_stay_clean() -> void:
	assert_eq(StageSchema.validate_all().size(), 0, "仓库关卡数据 0 错")
	var stage2 := StageCatalog.new().load_run_stage("stage_2")
	assert_false(stage2.is_empty())
	var modifier: Dictionary = stage2.get("modifier", {})
	assert_eq(str(modifier.get("type", "")), "evening_shower", "stage_2 专属规则类型")
	var params: Dictionary = modifier.get("params", {})
	assert_eq(StageModifiers.rounds_of(modifier), [2, 6], "触发回合（JSON 浮点转整数）")
	assert_eq(StageModifiers.wet_beats_of(modifier), 1, "湿拍数")
	assert_eq(params.get("rounds", []).size(), 2, "params.rounds 原样在数据里")
	for stage_id in ["stage_1", "stage_1_hard"]:
		var stage := StageCatalog.new().load_run_stage(stage_id)
		assert_false(stage.is_empty())
		assert_false(stage.has("modifier"), "%s 不带专属规则" % stage_id)
	var t1 := StageTables.new()
	t1.load_stage(StageCatalog.new().load_run_stage("stage_1"))
	assert_eq(t1.modifier(), {}, "stage_1 StageTables.modifier() 为空")
	var t2 := StageTables.new()
	t2.load_stage(stage2)
	assert_eq(t2.modifier(), modifier, "StageTables.modifier() 原样给关卡规则")
	assert_eq(StageModifiers.TYPES, ["evening_shower"], "已支持规则类型白名单")


func test_schema_accepts_modifier_and_rejects_bad_values() -> void:
	assert_eq(_stage_2_errors(_stage_2_copy().get("modifier", {})).size(), 0, "合法 modifier 0 错")
	for bad in [
		"evening_shower",
		{"type": "evening_shower"},
		{"params": {"rounds": [3], "wet_beats": 1}},
		{"type": "ghost_rule", "params": {"rounds": [3], "wet_beats": 1}},
		{"type": "evening_shower", "params": {"rounds": [], "wet_beats": 1}},
		{"type": "evening_shower", "params": {"rounds": [3, 3], "wet_beats": 1}},
		{"type": "evening_shower", "params": {"rounds": [7], "wet_beats": 1}},
		{"type": "evening_shower", "params": {"rounds": [0], "wet_beats": 1}},
		{"type": "evening_shower", "params": {"rounds": ["3"], "wet_beats": 1}},
		{"type": "evening_shower", "params": {"rounds": "3", "wet_beats": 1}},
		{"type": "evening_shower", "params": {"rounds": [3], "wet_beats": 0}},
		{"type": "evening_shower", "params": {"rounds": [3], "wet_beats": 4}},
		{"type": "evening_shower", "params": {"rounds": [3], "wet_beats": "1"}},
		{"type": "evening_shower", "params": {"rounds": [3], "wet_beats": 1, "foo": true}},
	]:
		var errors := _stage_2_errors(bad)
		assert_gt(errors.size(), 0, "坏 modifier 必须报错：%s" % str(bad))
	# 报错定位到 modifier 路径与字段名
	assert_true(_has_error(_stage_2_errors("evening_shower"), "modifier 必须是对象"))
	assert_true(
		_has_error(
			_stage_2_errors({"type": "ghost_rule", "params": {}}), "modifier.type=ghost_rule"
		)
	)
	assert_true(
		_has_error(
			_stage_2_errors(
				{"type": "evening_shower", "params": {"rounds": [3, 3], "wet_beats": 1}}
			),
			"重复"
		)
	)
	assert_true(
		_has_error(
			_stage_2_errors({"type": "evening_shower", "params": {"rounds": [7], "wet_beats": 1}}),
			"超出"
		)
	)
	assert_true(
		_has_error(
			_stage_2_errors({"type": "evening_shower", "params": {"rounds": [3], "wet_beats": 4}}),
			"wet_beats"
		)
	)
	# 触发回合必须落在本关回合数内
	var short_stage := _stage_2_copy()
	(short_stage["rounds"] as Array).resize(4)
	short_stage["modifier"] = {"type": "evening_shower", "params": {"rounds": [5], "wet_beats": 1}}
	var short_errors := StageSchema.validate_stage(
		short_stage, "stage_2.json", StageSchema.context()
	)
	assert_true(
		_has_error(short_errors, "modifier.params.rounds") and _has_error(short_errors, "超出"),
		"回合数缩短后规则回合 5 越界必须报错"
	)


func test_rule_triggers_on_configured_rounds_only() -> void:
	## 第 1 回合（不在 rounds）不触发。
	var run1 := _stage_2_run(3)
	assert_true(_ready_battle(run1, 1))
	var battle1 := run1.battle()
	assert_eq(_count_events(battle1, "puddle"), 0, "非触发回合不登记水洼")
	assert_eq(_count_events(battle1, "status_applied", "stage_evening_shower"), 0)
	for unit in _alive_units(battle1):
		assert_false(unit.has_status("wet"), "非触发回合不挂湿")
	assert_eq(str(run1._battle_event_notice), "", "非触发回合不设关卡提示")
	## 第 2 回合触发：全场带湿 1 拍 + 双方后排 3 格水洼。
	var run3 := _stage_2_run(3)
	assert_true(_ready_battle(run3, 2))
	var battle3 := run3.battle()
	var alive := _alive_units(battle3)
	assert_eq(alive.size(), 6, "我方 1 只 + 敌方第 2 回合 5 只")
	for unit in alive:
		assert_true(unit.has_status("wet"), "全场开场带湿：%s" % unit.unit_id)
	assert_eq(
		_count_events(battle3, "status_applied", "stage_evening_shower"),
		alive.size(),
		"每只存活单位一条 status_applied 事件"
	)
	for ev in battle3.events():
		if (
			str(ev.get("type", "")) == "status_applied"
			and str(ev.get("source", "")) == "stage_evening_shower"
		):
			assert_eq(str(ev.get("status", "")), "wet")
			assert_eq(int(ev.get("beats", 0)), 1, "湿拍数来自数据 wet_beats")
	var expected: Array = []
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
			expected.append("%d:%d" % [side, slot])
	expected.sort()
	assert_eq(_puddle_slots(battle3), expected, "双方后排 3 格登记水洼")
	var notice := str(run3._battle_event_notice)
	assert_true(notice.find("关卡规则") >= 0 and notice.find("夕照阵雨") >= 0, "开战提示带关卡规则：%s" % notice)
	assert_true(notice.find("1 拍") >= 0, "提示带湿拍数：%s" % notice)
	## 第 6 回合也触发，第 3 回合不触发。
	var run4 := _stage_2_run(3)
	assert_true(_ready_battle(run4, 3))
	assert_eq(_count_events(run4.battle(), "puddle"), 0, "第 3 回合不触发")
	var run5 := _stage_2_run(3)
	assert_true(_ready_battle(run5, 6))
	assert_eq(_count_events(run5.battle(), "puddle"), 6, "第 6 回合触发")
	assert_eq(I18n.missing_keys(), [], "规则文案全部有中文 key")


func test_existing_wet_not_refreshed_and_event_notice_wins() -> void:
	## 同一回合若商店事件已给全场挂湿（2 拍），规则不把湿改小、也不重复发状态事件；
	## 战斗提示优先保留事件提示。
	var run := _stage_2_run(3)
	run._pending_battle_flags["open_wet_all"] = true
	assert_true(_ready_battle(run, 2))
	var battle := run.battle()
	assert_eq(
		_count_events(battle, "status_applied", "stage_evening_shower"),
		0,
		"已有湿的单位不重复刷 status_applied"
	)
	assert_eq(_count_events(battle, "puddle"), 6, "水洼仍照常登记")
	for unit in _alive_units(battle):
		assert_true(unit.has_status("wet"))
	var notice := str(run._battle_event_notice)
	assert_true(notice.find("事件生效") >= 0, "事件提示优先：%s" % notice)
	assert_false(notice.find("关卡规则") >= 0, "不覆盖事件提示")


func test_stage_modifiers_source_contract_and_thin_hook() -> void:
	var src := FileAccess.get_file_as_string(MODIFIERS_SRC)
	assert_true(src.contains("class_name StageModifiers"))
	assert_true(src.contains("static func apply_battle_opening(host) -> bool:"))
	assert_true(src.contains("static func card_text("))
	for raw in src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.begins_with("func "), "StageModifiers 只能有 static func：%s" % code)
	## 不新增随机流：规则纯确定性（无 RngStreams 调用）
	for raw in src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.find("stage_id") >= 0, "规则不按 stage_id 写分支：%s" % code)
		assert_false(code.find("RngStreams") >= 0, "确定性规则不消耗随机流：%s" % code)
	var flow_src := FileAccess.get_file_as_string("res://sim/run_battle_flow.gd")
	assert_true(flow_src.contains("StageModifiers.apply_battle_opening(host)"), "开战处薄接入一行")
	assert_eq(flow_src.count("StageModifiers."), 1, "Battle/RunLoop 只有一处薄接入，不散落分支")


func test_stage_select_card_shows_modifier_summary_zh_and_en() -> void:
	I18n.reset()
	var host := Control.new()
	add_child_autofree(host)
	host.size = Vector2(720, 1560)
	var screen := StageSelectScreen.new()
	var root := screen.build(
		host, {"on_back": func() -> void: pass, "on_depart": func(_id: String) -> void: pass}
	)
	root.visible = true
	screen.refresh({"unlocked_stages": ["stage_2", "stage_1_hard"]})
	await get_tree().process_frame
	await get_tree().process_frame
	var zh_label := root.find_child("StageModifier_stage_2", true, false) as Label
	assert_not_null(zh_label, "stage_2 卡有专属规则摘要标签")
	assert_true(zh_label.visible)
	assert_true(zh_label.text.find("专属规则") >= 0, "中文摘要：%s" % zh_label.text)
	assert_true(zh_label.text.find("夕照阵雨") >= 0)
	assert_true(zh_label.text.find("2 / 6") >= 0)
	assert_true(zh_label.text.find("1 拍") >= 0)
	for stage_id in ["stage_1", "stage_1_hard"]:
		var other := root.find_child("StageModifier_%s" % stage_id, true, false) as Label
		if other != null:
			assert_false(other.visible, "%s 无规则摘要" % stage_id)
	_assert_card_layout(root, "zh_CN")
	assert_eq(I18n.missing_keys(), [], "中文无缺 key")
	## 切英文重建：英文摘要无中文残留、不溢出。
	I18n.set_locale("en_US")
	var screen_en := StageSelectScreen.new()
	var root_en := screen_en.build(
		host, {"on_back": func() -> void: pass, "on_depart": func(_id: String) -> void: pass}
	)
	root_en.visible = true
	screen_en.refresh({"unlocked_stages": ["stage_2", "stage_1_hard"]})
	await get_tree().process_frame
	await get_tree().process_frame
	var en_label := root_en.find_child("StageModifier_stage_2", true, false) as Label
	assert_not_null(en_label)
	assert_true(en_label.visible)
	assert_true(en_label.text.find("Stage rule") >= 0, "英文摘要：%s" % en_label.text)
	assert_true(en_label.text.find("Sunset Shower") >= 0)
	var cjk := RegEx.new()
	assert_eq(cjk.compile(CJK_RE), OK)
	assert_null(cjk.search(en_label.text), "英文摘要无中文残留：%s" % en_label.text)
	_assert_card_layout(root_en, "en_US")
	assert_eq(I18n.missing_keys(), [], "英文无缺 key")
	var select_src := FileAccess.get_file_as_string(SELECT_PARTS_SRC)
	assert_true(select_src.contains("StageModifier_%s"), "选关卡构建专属规则标签")
	assert_true(select_src.contains("StageModifiers.card_text("), "文案取自 StageModifiers")


func _assert_card_layout(root: Control, locale_id: String) -> void:
	var card := root.find_child("StageCard_stage_2", true, false) as Control
	assert_not_null(card)
	var rect := card.get_global_rect()
	assert_true(rect.end.x <= 720.5, "%s stage_2 卡不出屏右缘" % locale_id)
	assert_true(rect.end.y <= 1560.5, "%s stage_2 卡不出屏下缘" % locale_id)
	var label := root.find_child("StageModifier_stage_2", true, false) as Label
	if label == null or not label.visible:
		assert_true(false, "%s stage_2 规则摘要不可见" % locale_id)
		return
	var min_size := label.get_combined_minimum_size()
	assert_true(
		min_size.x <= label.size.x + 1.5,
		"%s 规则摘要宽不溢出（min %.1f ≤ size %.1f）" % [locale_id, min_size.x, label.size.x]
	)
	assert_true(
		min_size.y <= label.size.y + 1.5,
		"%s 规则摘要高不溢出（min %.1f ≤ size %.1f）" % [locale_id, min_size.y, label.size.y]
	)
	var lr := label.get_global_rect()
	assert_true(lr.end.x <= rect.end.x + 1.0, "%s 规则摘要不出卡右缘" % locale_id)
	assert_true(lr.end.y <= rect.end.y + 1.0, "%s 规则摘要不出卡下缘" % locale_id)
	assert_lte(rect.size.y, 260.0, "%s stage_2 卡高不撑爆列表" % locale_id)
