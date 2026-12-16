extends GutTest

## 羁绊可见性：不重复 unit_id 计数 / 差 1 状态 / 详情读数据 / 技能面板进度 / 首次提示只出一次。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _place(demo: Node, unit_id: String, slot: int) -> void:
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": unit_id, "star": 1})), "加备战 %s" % unit_id)
	assert_true(run.place_from_bench(run.bench_count() - 1, slot), "上阵 %s" % unit_id)


func _habit_of(analysis: Dictionary, habit_id: String) -> Dictionary:
	return (analysis["by_habit"] as Dictionary).get(habit_id, {})


func test_synergy_counts_unique_unit_ids_and_marks_near() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	# 两张同名呼噜棉棉只算 1 点 nap（与 HabitRuntime 一致），状态是差 1
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		assert_true(bool(run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})))
		assert_true(run.place_from_bench(run.bench_count() - 1, slot))
	var analysis := SynergyModel.analyze(catalog, run)
	var nap := _habit_of(analysis, "nap")
	assert_eq(int(nap.get("count", 0)), 1, "同名两只只算 1 点")
	assert_eq(int(nap.get("active_tier", -1)), 0, "1 只凑不出 2 档")
	assert_eq(str(nap.get("state", "")), SynergyModel.STATE_NEAR, "差 1 只就成")
	assert_eq(int(nap.get("first_need", 0)), 2)
	# 再加猫头鹰歪头（nap + laoyoutiao）：nap 成 2 档，laoyoutiao 差 1
	assert_true(bool(run.debug("add_bench", {"unit_id": "owl_tilt", "star": 1})))
	assert_true(run.place_from_bench(run.bench_count() - 1, Board.Slot.BACK_MIDDLE))
	analysis = SynergyModel.analyze(catalog, run)
	nap = _habit_of(analysis, "nap")
	assert_eq(int(nap.get("count", 0)), 2)
	assert_eq(int(nap.get("active_tier", 0)), 2)
	assert_eq(str(nap.get("state", "")), SynergyModel.STATE_ACTIVE)
	assert_eq(int(nap.get("next_tier", 0)), 4, "下一档是 4 只")
	var units: Array = nap.get("units", [])
	assert_eq(units.size(), 2, "携带棋子只列不重复 unit_id")
	assert_true(str(units[0]).find("呼噜棉棉") >= 0)
	assert_true(str(units[1]).find("猫头鹰歪头") >= 0)
	var lao := _habit_of(analysis, "laoyoutiao")
	assert_eq(int(lao.get("count", 0)), 1)
	assert_eq(str(lao.get("state", "")), SynergyModel.STATE_NEAR)
	var entries: Array = analysis["entries"]
	assert_eq(str((entries[0] as Dictionary).get("id", "")), "nap", "已激活排在前面")
	var near_ids: Array = []
	for e in entries:
		if str((e as Dictionary).get("state", "")) == SynergyModel.STATE_NEAR:
			near_ids.append(str((e as Dictionary).get("id", "")))
	assert_true(near_ids.has("laoyoutiao"))


func test_synergy_bar_chips_detail_and_skill_panel_progress() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	var bar: SynergyBar = demo._synergy_bar
	assert_not_null(bar, "run_demo 顶条应挂上 SynergyBar")
	if bar == null:
		return
	assert_true(bar._bar_panel.visible, "商店相位顶条可见")
	assert_true(bar.chip_ids().is_empty(), "空阵容不列羁绊")
	_place(demo, "owl_tilt", Board.Slot.FRONT_LEFT)
	_place(demo, "fox_envy", Board.Slot.FRONT_RIGHT)
	demo._refresh_phase()
	await get_tree().process_frame
	var ids: Array = bar.chip_ids()
	assert_true(ids.has("laoyoutiao"), "2 只老油条成已激活")
	assert_true(ids.has("nap"), "1 只午睡是差 1")
	var lao_chip := bar.get_node_or_null("SynergyBarPanel/BarRow/Chips/Chip_laoyoutiao")
	assert_not_null(lao_chip, "已激活老油条有 chip")
	if lao_chip != null:
		assert_eq(str(lao_chip.get_meta("state", "")), SynergyModel.STATE_ACTIVE)
	var nap_chip := bar.get_node_or_null("SynergyBarPanel/BarRow/Chips/Chip_nap")
	assert_not_null(nap_chip, "差 1 午睡有 chip")
	if nap_chip != null:
		assert_eq(str(nap_chip.get_meta("state", "")), SynergyModel.STATE_NEAR)
		assert_not_null(nap_chip.find_child("NearTag", true, false), "差 1 带「差1」小标")
	# 点 chip 打开详情：名称 / 当前档 / 两档 desc 从 data 读 / 携带棋子
	var hit := lao_chip.get_node("Hit") as Button
	hit.pressed.emit()
	await get_tree().process_frame
	assert_true(bar.is_detail_open())
	var entry: Dictionary = bar.detail_entry()
	assert_eq(str(entry.get("name", "")), "老油条")
	var hdef: Dictionary = _catalog().get_habit("laoyoutiao")
	var tiers: Array = entry.get("tiers", [])
	var data_tiers: Array = hdef.get("tiers", [])
	assert_eq(tiers.size(), data_tiers.size())
	for i in tiers.size():
		assert_eq(
			str((tiers[i] as Dictionary).get("desc", "")),
			str((data_tiers[i] as Dictionary).get("desc", ""))
		)
		assert_false(str((tiers[i] as Dictionary).get("name", "")).is_empty())
	var desc_label := bar._detail_card.find_child("TierDesc_2", true, false) as Label
	assert_not_null(desc_label, "详情显示 2 档描述")
	if desc_label != null:
		assert_eq(desc_label.text, str((data_tiers[0] as Dictionary).get("desc", "")))
	var units_label := bar._detail_card.find_child("DetailUnits", true, false) as Label
	assert_not_null(units_label)
	if units_label != null:
		assert_true(units_label.text.find("猫头鹰歪头") >= 0)
		assert_true(units_label.text.find("狐狸眼红") >= 0)
	var status_label := bar._detail_card.find_child("DetailStatus", true, false) as Label
	assert_not_null(status_label)
	if status_label != null:
		assert_true(status_label.text.find("已激活 2 档") >= 0)
	bar.close_detail()
	# 技能说明面板：两条习性处显示当前队伍进度（差1 / 已激活）
	demo._skill_info.open_field_slot(Board.Slot.FRONT_LEFT)
	await get_tree().process_frame
	var panel: SkillInfoPanel = demo._skill_info.panel
	assert_true(panel.is_open())
	var nap_prog := panel.get_card().find_child("HabitProgress_nap", true, false) as Label
	assert_not_null(nap_prog, "说明面板应有 nap 进度")
	if nap_prog != null:
		assert_eq(nap_prog.text, "当前队伍：1/2 · 差1")
	var lao_prog := panel.get_card().find_child("HabitProgress_laoyoutiao", true, false) as Label
	assert_not_null(lao_prog)
	if lao_prog != null:
		assert_eq(lao_prog.text, "当前队伍：2/2 · 已激活")
	panel.close_panel()


func test_first_completion_banner_shows_once() -> void:
	var demo := _demo()
	var bar: SynergyBar = demo._synergy_bar
	assert_not_null(bar)
	if bar == null:
		return
	_place(demo, "owl_tilt", Board.Slot.FRONT_LEFT)
	demo._refresh_phase()
	await get_tree().process_frame
	assert_false(bar.is_banner_active(), "只有 1 只不弹横幅")
	assert_eq(bar.pending_banner_count(), 0)
	_place(demo, "fox_envy", Board.Slot.FRONT_RIGHT)
	demo._refresh_phase()
	await get_tree().process_frame
	assert_true(bar.is_banner_active(), "凑成 2 档应弹首次横幅")
	var text := bar.banner_text()
	assert_true(text.find("老油条 2 生效") >= 0, "横幅带名字与档位：%s" % text)
	var low_desc := str(
		(
			(SynergyModel.analyze(_catalog(), demo._run)["by_habit"] as Dictionary)["laoyoutiao"]["tiers"][0]
			as Dictionary
		)["desc"]
	)
	assert_true(text.find(low_desc) >= 0, "横幅带 data desc：%s" % text)
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(bar.pending_banner_count(), 0, "同状态重复刷新不排队")
	# 自动淡出后再刷新同一羁绊，也不重复提示
	bar._process(SynergyBar.BANNER_HOLD_SEC + 0.1)
	assert_false(bar.is_banner_active())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_false(bar.is_banner_active(), "每局同一羁绊只提示一次")
