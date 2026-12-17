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
	# 2 合 1 下同名同星会立刻合成 → 第二只带 2★ 上阵（不同星不合并）
	var snore_stars := [1, 2]
	for i in 2:
		var slot: int = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT][i]
		assert_true(
			bool(run.debug("add_bench", {"unit_id": "snore_cotton", "star": snore_stars[i]}))
		)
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


func _channel(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


func _luminance(c: Color) -> float:
	return 0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b)


func _contrast_ratio(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _composite(fg: Color, bg: Color) -> Color:
	var a := fg.a
	return Color(
		fg.r * a + bg.r * (1.0 - a), fg.g * a + bg.g * (1.0 - a), fg.b * a + bg.b * (1.0 - a), 1.0
	)


func _place_four(demo: Node) -> void:
	## 4 条：老油条 2 / 午睡俱乐部 2 已激活；爱凑热闹 1/2、天命人 1/2 差 1。
	_place(demo, "owl_tilt", Board.Slot.FRONT_LEFT)
	_place(demo, "fox_envy", Board.Slot.FRONT_RIGHT)
	_place(demo, "capybara_drift", Board.Slot.BACK_LEFT)


func _chip_of(bar: SynergyBar, habit_id: String) -> PanelContainer:
	var path := "SynergyBarPanel/BarRow/Chips/Chip_%s" % habit_id
	return bar.get_node_or_null(path) as PanelContainer


func _inside(child: Control, host: Control) -> bool:
	return (
		child != null
		and host != null
		and host.get_global_rect().grow(0.5).encloses(child.get_global_rect())
	)


func test_active_chip_solid_dark_near_chip_light_with_high_contrast() -> void:
	var demo := _demo()
	_place_four(demo)
	demo._refresh_phase()
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: SynergyBar = demo._synergy_bar
	assert_not_null(bar)
	if bar == null:
		return
	var active_chip := _chip_of(bar, "laoyoutiao")
	var near_chip := _chip_of(bar, "lively")
	assert_not_null(active_chip, "2 只老油条 = 已激活 chip")
	assert_not_null(near_chip, "1 只爱凑热闹 = 差 1 chip")
	if active_chip == null or near_chip == null:
		return
	var act_sb := active_chip.get_theme_stylebox("panel") as StyleBoxFlat
	var near_sb := near_chip.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(act_sb, "已激活 chip 是 StyleBoxFlat")
	assert_not_null(near_sb, "差 1 chip 是 StyleBoxFlat")
	if act_sb == null or near_sb == null:
		return
	## 已激活：不透明实心深木底；差 1：低饱和半透明淡底；两者无描边、胶囊圆角
	assert_almost_eq(act_sb.bg_color.a, 1.0, 0.01, "已激活 chip 是实心底（不透明）")
	assert_lt(_luminance(act_sb.bg_color), 0.15, "已激活 chip 是深色实心底")
	assert_lt(near_sb.bg_color.a, 0.7, "差 1 chip 是淡底（半透明）")
	assert_gt(_luminance(near_sb.bg_color), 0.8, "差 1 chip 底色是浅纸色")
	var near_eff := _composite(near_sb.bg_color, UiArt.COL_PAPER)
	assert_gte(
		_contrast_ratio(act_sb.bg_color, near_eff),
		4.5,
		"已激活深底 vs 差 1 淡底明度差 ≥ 4.5:1（实得 %.2f）" % _contrast_ratio(act_sb.bg_color, near_eff)
	)
	for sb in [act_sb, near_sb]:
		var borders: int = (
			sb.border_width_left
			+ sb.border_width_top
			+ sb.border_width_right
			+ sb.border_width_bottom
		)
		assert_eq(borders, 0, "chip 不描边")
		assert_eq(sb.corner_radius_top_left, int(SynergyBar.CHIP_HEIGHT * 0.5), "chip 沿用胶囊圆角")
	## 已激活：亮纸字 + 亮黄「✓档位」，字底对比 ≥ 4.5:1
	var act_name := active_chip.find_child("NameLabel", true, false) as Label
	var act_state := active_chip.find_child("StateLabel", true, false) as Label
	assert_not_null(act_name, "已激活 chip 有名字")
	assert_not_null(act_state, "已激活 chip 有档位")
	if act_name != null and act_state != null:
		assert_eq(act_name.get_theme_color("font_color"), UiArt.COL_PAPER_HI, "已激活名字用亮纸字")
		assert_gte(
			_contrast_ratio(act_name.get_theme_color("font_color"), act_sb.bg_color),
			4.5,
			"已激活名字对比 ≥ 4.5:1"
		)
		assert_eq(act_state.text, "✓2", "已激活档位带 ✓")
		assert_eq(act_state.get_theme_color("font_color"), UiArt.COL_YELLOW, "✓档位用亮黄")
		assert_gte(
			_contrast_ratio(act_state.get_theme_color("font_color"), act_sb.bg_color),
			4.5,
			"✓档位对比 ≥ 4.5:1"
		)
	## 差 1：橙「差1」胶囊实心、深墨字、对比 ≥ 4.5:1
	var near_tag := near_chip.find_child("NearTag", true, false) as Label
	assert_not_null(near_tag, "差 1 chip 带「差1」胶囊")
	if near_tag != null:
		assert_eq(near_tag.text, "差1")
		var tag_sb := near_tag.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(tag_sb, "「差1」胶囊是 StyleBoxFlat")
		if tag_sb != null:
			assert_almost_eq(tag_sb.bg_color.a, 1.0, 0.01, "「差1」胶囊实心不透明")
			assert_gt(tag_sb.bg_color.s, 0.6, "「差1」胶囊是高饱和橙")
			assert_eq(tag_sb.border_width_left + tag_sb.border_width_top, 0, "「差1」胶囊无描边")
			var tag_fg := near_tag.get_theme_color("font_color")
			assert_gte(
				_contrast_ratio(tag_fg, tag_sb.bg_color),
				4.5,
				"「差1」对比 ≥ 4.5:1（实得 %.2f）" % _contrast_ratio(tag_fg, tag_sb.bg_color)
			)
			assert_gte(tag_sb.content_margin_left, 5.0, "「差1」胶囊有横向内边距不贴字")
	var near_name := near_chip.find_child("NameLabel", true, false) as Label
	assert_not_null(near_name, "差 1 chip 有名字")
	if near_name != null:
		assert_gte(
			_contrast_ratio(
				_composite(near_name.get_theme_color("font_color"), near_eff), near_eff
			),
			4.5,
			"差 1 名字在淡底上对比 ≥ 4.5:1"
		)
	## 4 条时不出「+N」，4 个 chip 和「+N」前一样排满且不越条
	var bar_panel := bar.get_node("SynergyBarPanel") as Control
	assert_null(bar._chips_host.get_node_or_null("More"), "4 条时没有 +N")
	assert_eq(bar.chip_ids().size(), 4, "4 条都摆出来")
	for child in bar._chips_host.get_children():
		if child is Control:
			assert_true(_inside(child as Control, bar_panel), "chip 不超出顶条：%s" % child.name)
	assert_lte(bar_panel.get_combined_minimum_size().x, SynergyBar.SHOP_RECT.size.x + 0.5)


func test_detail_status_echoes_active_solid_and_near_orange_tag() -> void:
	var demo := _demo()
	_place_four(demo)
	demo._refresh_phase()
	await get_tree().process_frame
	var bar: SynergyBar = demo._synergy_bar
	assert_not_null(bar)
	if bar == null:
		return
	## 已激活详情：当前队伍横条是实心深木底 + 亮纸字 + 亮黄 ✓
	bar.open_detail("laoyoutiao")
	await get_tree().process_frame
	await get_tree().process_frame
	var box := bar._detail_card.find_child("DetailStatusBox", true, false) as PanelContainer
	assert_not_null(box, "详情有当前队伍横条")
	if box != null:
		var box_sb := box.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(box_sb)
		if box_sb != null:
			assert_almost_eq(box_sb.bg_color.a, 1.0, 0.01, "已激活当前队伍横条是实心底")
			assert_eq(box_sb.bg_color, UiArt.COL_WOOD_DK, "已激活横条和已激活 chip 同深木底")
			assert_gte(_contrast_ratio(UiArt.COL_PAPER_HI, box_sb.bg_color), 4.5)
	var status := bar._detail_card.find_child("DetailStatus", true, false) as Label
	assert_not_null(status, "详情有当前队伍文案")
	if status != null:
		assert_eq(status.get_theme_color("font_color"), UiArt.COL_PAPER_HI, "已激活当前队伍用亮纸字")
		assert_true(status.text.find("当前队伍 2 只") >= 0)
		assert_true(status.text.find("已激活 2 档") >= 0)
	var check := bar._detail_card.find_child("DetailStatusCheck", true, false) as Label
	assert_not_null(check, "已激活详情带 ✓")
	if check != null:
		assert_eq(check.text, "✓")
		assert_eq(check.get_theme_color("font_color"), UiArt.COL_YELLOW)
	bar.close_detail()
	## 差 1 详情：淡底 + 橙「差1」胶囊，和顶条差 1 chip 同一读法
	bar.open_detail("lively")
	await get_tree().process_frame
	await get_tree().process_frame
	box = bar._detail_card.find_child("DetailStatusBox", true, false) as PanelContainer
	var near_tag := bar._detail_card.find_child("DetailNearTag", true, false) as Label
	status = bar._detail_card.find_child("DetailStatus", true, false) as Label
	assert_not_null(box)
	assert_not_null(near_tag, "差 1 详情带橙「差1」胶囊")
	assert_not_null(status)
	if box != null:
		var near_sb := box.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(near_sb)
		if near_sb != null:
			assert_lt(near_sb.bg_color.a, 0.8, "差 1 当前队伍横条是淡底")
	if near_tag != null:
		assert_eq(near_tag.text, "差1")
		var tag_sb := near_tag.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(tag_sb)
		if tag_sb != null:
			assert_gte(
				_contrast_ratio(near_tag.get_theme_color("font_color"), tag_sb.bg_color), 4.5
			)
	if status != null:
		assert_true(status.text.find("当前队伍 1/2") >= 0, "差 1 详情保留 x/2 文案")
		assert_true(status.text.find("差 1 只激活") >= 0)
	bar.close_detail()
	assert_false(bar.is_detail_open())


func test_overflow_more_button_expands_all_entries_and_opens_detail() -> void:
	var demo := _demo()
	_place_four(demo)
	demo._refresh_phase()
	await get_tree().process_frame
	var bar: SynergyBar = demo._synergy_bar
	assert_not_null(bar)
	if bar == null:
		return
	var bar_panel := bar.get_node("SynergyBarPanel") as Control
	assert_eq(bar.chip_ids().size(), 4, "4 条全显示")
	assert_null(bar._chips_host.get_node_or_null("More"), "4 条时没有 +N")
	## 加到 5 只 → 7 条：仍只摆 4 个 chip，右侧「+3」可点
	_place(demo, "otter_towel", Board.Slot.BACK_MIDDLE)
	_place(demo, "shiba_sigh", Board.Slot.BACK_RIGHT)
	demo._refresh_phase()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq((bar._analysis["entries"] as Array).size(), 7, "场上共 7 条羁绊")
	assert_eq(bar.chip_ids().size(), SynergyBar.MAX_CHIPS, "条上最多 4 个 chip")
	var more := bar._chips_host.get_node_or_null("More") as Button
	assert_not_null(more, "溢出时右侧有可点「+N」按钮")
	if more == null:
		return
	assert_eq(more.text, "+3", "隐藏 3 条显示 +3")
	assert_true(
		_inside(more, bar_panel),
		"+N 不超出顶条：%s vs %s" % [more.get_global_rect(), bar_panel.get_global_rect()]
	)
	for child in bar._chips_host.get_children():
		if child is Control:
			assert_true(_inside(child as Control, bar_panel), "chip 不超出顶条：%s" % child.name)
	assert_lte(bar_panel.get_combined_minimum_size().x, SynergyBar.SHOP_RECT.size.x + 0.5)
	assert_false(bar.is_all_open(), "默认不展开")
	more.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(bar.is_all_open(), "点 +N 展开全部")
	var all_ids := bar.all_chip_ids()
	assert_eq(all_ids.size(), 7, "展开卡里 7 条都在，不被截断")
	for entry in bar._analysis["entries"]:
		var hid := str((entry as Dictionary).get("id", ""))
		assert_true(all_ids.has(hid), "展开卡含 %s" % hid)
		var chip := bar._all_flow.get_node_or_null("Chip_%s" % hid) as PanelContainer
		assert_not_null(chip, "展开卡有 %s chip" % hid)
		if chip != null:
			assert_eq(str(chip.get_meta("state", "")), str((entry as Dictionary).get("state", "")))
	var all_card := bar.get_node("SynergyAllCard") as Control
	assert_true(all_card.visible, "展开卡可见")
	assert_gte(all_card.global_position.x, 0.0, "展开卡在画布内")
	assert_lte(all_card.global_position.x + all_card.size.x, 720.5, "展开卡不越右边界")
	assert_gte(
		all_card.global_position.y, bar_panel.global_position.y + bar_panel.size.y, "展开卡不压顶条"
	)
	## 点展开卡里的隐藏项 → 关掉展开卡并打开它的详情
	var hidden_chip := bar._all_flow.get_node_or_null("Chip_soggy") as PanelContainer
	assert_not_null(hidden_chip, "展开卡里有被隐藏的 soggy")
	if hidden_chip != null:
		(hidden_chip.get_node("Hit") as Button).pressed.emit()
		await get_tree().process_frame
		assert_true(bar.is_detail_open(), "点展开卡 chip 打开详情")
		assert_eq(str(bar.detail_entry().get("id", "")), "soggy")
		assert_false(bar.is_all_open(), "打开详情后展开卡收起")
		bar.close_detail()
		assert_false(bar.is_detail_open())
		assert_false((bar._detail_mask as Control).visible, "关掉后遮罩也收起")


func test_overflow_worst_case_all_near_shrinks_without_clipping() -> void:
	## 最坏情况：全是不成组的差 1、名字偏长，4 个 chip + 「+N」原本会挤爆顶条。
	var demo := _demo()
	_place(demo, "capybara_drift", Board.Slot.FRONT_LEFT)
	_place(demo, "fox_envy", Board.Slot.FRONT_RIGHT)
	_place(demo, "otter_towel", Board.Slot.BACK_LEFT)
	_place(demo, "shiba_sigh", Board.Slot.BACK_MIDDLE)
	_place(demo, "possum_flop", Board.Slot.BACK_RIGHT)
	demo._refresh_phase()
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: SynergyBar = demo._synergy_bar
	assert_not_null(bar)
	if bar == null:
		return
	var bar_panel := bar.get_node("SynergyBarPanel") as Control
	assert_eq((bar._analysis["entries"] as Array).size(), 8, "8 条全是差 1 / 未成组")
	var shown := bar.chip_ids().size()
	assert_gte(shown, 2, "仍至少摆 2 个 chip")
	assert_lte(shown, SynergyBar.MAX_CHIPS, "最多 4 个 chip")
	var more := bar._chips_host.get_node_or_null("More") as Button
	assert_not_null(more, "溢出有 +N")
	if more != null:
		assert_eq(more.text, "+%d" % (8 - shown))
		assert_true(
			_inside(more, bar_panel),
			"+N 不能被挤出顶条：%s vs %s" % [more.get_global_rect(), bar_panel.get_global_rect()]
		)
	for child in bar._chips_host.get_children():
		if child is Control:
			assert_true(_inside(child as Control, bar_panel), "chip 不超出顶条：%s" % child.name)
	assert_lte(bar_panel.get_combined_minimum_size().x, SynergyBar.SHOP_RECT.size.x + 0.5, "顶条不被撑宽")
	assert_lte(bar_panel.size.x, SynergyBar.SHOP_RECT.size.x + 0.5)
	assert_lte(bar_panel.size.y, SynergyBar.SHOP_RECT.size.y + 0.5, "顶条不被撑高")
