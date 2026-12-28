extends GutTest

## 战斗双方羁绊 2/2：BattleSynergyStrip（BATTLE 相位简洁条：图标 + 个数，点图标才弹面板）。
## 覆盖：相位显隐 / 快照冻结 / 双方 chip 节点名与数字 / 每侧 ≤4 + 溢出 +N / 详情面板复用
## SynergyDetailCard + DetailSideTag / 遮罩关闭 / 布局矩形 / en_US 无中文残留 / 无描边 / run_demo 接线。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const STRIP_SRC := "res://view/battle_synergy_strip.gd"
const CJK_PATTERN := "[\\x{4e00}-\\x{9fff}]"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _run() -> RunLoop:
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	return run


func _place(run: RunLoop, unit_id: String, slot: int, star: int = 1) -> void:
	assert_true(
		bool(run.debug("add_bench", {"unit_id": unit_id, "star": star})), "加备战 %s" % unit_id
	)
	assert_true(run.place_from_bench(run.bench_count() - 1, slot), "上阵 %s" % unit_id)


func _advance_to_round(run: RunLoop, target: int) -> void:
	## 用 debug finish_battle 推回合（上阵阶段即可读预定敌阵）。
	var guard := 0
	while int(run.snapshot().get("round_index", 0)) < target and guard < 32:
		guard += 1
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			_place(run, "hamster_cheek", Board.Slot.FRONT_LEFT, 3)
		if str(run.shop_event().get("state", "")) == "pending":
			run.skip_shop_event()
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
			run.go_to_lineup()
		if int(run.snapshot()["phase"]) == RunLoop.Phase.LINEUP:
			run.begin_battle()
		if int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
			run.return_to_shop()
	assert_eq(int(run.snapshot().get("round_index", 0)), target, "推进到第 %d 回合" % target)


func _round2_both_active() -> RunLoop:
	## 第 2 回合：我方呼噜棉棉 + 猫头鹰歪头 = 午睡 2 档已激活；
	## 敌方预定敌阵有 午睡 / 毛茸茸 / 天命人 各 2 只（3 条已激活）。
	var run := _run()
	_advance_to_round(run, 2)
	_place(run, "snore_cotton", Board.Slot.BACK_LEFT)
	_place(run, "owl_tilt", Board.Slot.BACK_MIDDLE)
	return run


func _strip() -> BattleSynergyStrip:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var strip := BattleSynergyStrip.new()
	strip.setup(host, _catalog())
	return strip


func _texts(node: Node) -> Array:
	## 条 / 面板上所有玩家可见文案（HabitBadge 圆标是数据图标 glyph，不算文案）。
	var out: Array = []
	_walk_texts(node, out)
	return out


func _walk_texts(node: Node, out: Array) -> void:
	if node is Label:
		if not str(node.name).begins_with("HabitDot"):
			out.append((node as Label).text)
	elif node is Button:
		out.append((node as Button).text)
	for c in node.get_children():
		_walk_texts(c, out)


func _expect_no_border(sb: StyleBox, what: String) -> void:
	var flat := sb as StyleBoxFlat
	assert_not_null(flat, "%s 是 StyleBoxFlat" % what)
	if flat == null:
		return
	assert_eq(flat.border_width_left, 0, "%s 左无描边" % what)
	assert_eq(flat.border_width_top, 0, "%s 上无描边" % what)
	assert_eq(flat.border_width_right, 0, "%s 右无描边" % what)
	assert_eq(flat.border_width_bottom, 0, "%s 下无描边" % what)


func test_strip_visible_in_battle_and_hidden_with_panel_on_leave() -> void:
	var strip := _strip()
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.SHOP, false)
	assert_false(strip.is_strip_visible(), "商店相位不显示")
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	assert_true(strip.is_strip_visible(), "BATTLE 相位显示")
	assert_false(strip.chip_ids(Battle.Side.PLAYER).is_empty(), "我方有已激活 chip")
	assert_false(strip.chip_ids(Battle.Side.ENEMY).is_empty(), "敌方有已激活 chip")
	strip.open_detail(Battle.Side.PLAYER, "nap")
	assert_true(strip.is_detail_open(), "点开面板")
	strip.sync_phase(run, RunLoop.Phase.SETTLE, false)
	assert_false(strip.is_strip_visible(), "离开 BATTLE 隐藏条")
	assert_false(strip.is_detail_open(), "离开 BATTLE 清面板")
	assert_false(strip._mask.visible, "遮罩隐藏")
	assert_false(strip._detail_card.visible, "详情卡隐藏")
	assert_true(strip.active_ids(Battle.Side.PLAYER).is_empty(), "快照清空")


func test_strip_hidden_when_no_side_has_active_entries() -> void:
	var strip := _strip()
	var run := _run()
	## 我方只有 1 只猫头鹰歪头（nap 差 1）；R1 敌阵各 1 只 → 双方都没有已激活
	_place(run, "owl_tilt", Board.Slot.FRONT_LEFT)
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	assert_true(strip.active_ids(Battle.Side.PLAYER).is_empty(), "我方只有差 1")
	assert_true(strip.active_ids(Battle.Side.ENEMY).is_empty(), "R1 敌方无已激活")
	assert_false(strip.is_strip_visible(), "双方都无已激活 → 整条隐藏")
	assert_false(strip._side_hosts[Battle.Side.PLAYER].visible, "我方组不画")
	assert_false(strip._side_hosts[Battle.Side.ENEMY].visible, "敌方组不画")


func test_both_sides_chip_names_counts_and_side_labels() -> void:
	var strip := _strip()
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	var player_ids := strip.active_ids(Battle.Side.PLAYER)
	var enemy_ids := strip.active_ids(Battle.Side.ENEMY)
	assert_eq(player_ids, ["nap"], "我方只有 nap 已激活")
	for hid in ["nap", "fluffy", "tianmingren"]:
		assert_true(enemy_ids.has(hid), "敌方 R2 已激活含 %s（实际 %s）" % [hid, str(enemy_ids)])
	assert_eq(strip.chip_ids(Battle.Side.PLAYER), player_ids, "chip 顺序 = 激活条目顺序")
	assert_eq(strip.chip_ids(Battle.Side.ENEMY), enemy_ids, "敌方 chip = 敌方激活条目")
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		var host: HBoxContainer = strip._side_hosts[side]
		assert_true(host.visible, "有激活的一侧显示")
		var side_label := host.get_node_or_null("BattleSynergySideLabel") as Label
		assert_not_null(side_label, "侧标签")
		if side_label != null:
			assert_eq(side_label.text, I18n.t(BattleSynergyStrip.side_label_key(side)))
		for habit_id in strip.chip_ids(side):
			var chip := host.get_node_or_null(
				"BattleSynergyChip_%s_%s" % [BattleSynergyStrip.side_key(side), habit_id]
			)
			assert_not_null(chip, "chip 节点名 BattleSynergyChip_<side>_<habit_id>：%s" % habit_id)
			if chip == null:
				continue
			var count_l := chip.find_child("CountLabel", true, false) as Label
			assert_not_null(count_l, "chip 带数字 label")
			var entry: Dictionary = (strip._by_habit[side] as Dictionary)[habit_id]
			if count_l != null:
				assert_eq(count_l.text, str(int(entry.get("count", 0))), "数字 = count（不重复 unit_id）")
			assert_not_null(
				chip.find_child("HabitDot_%s" % habit_id, true, false), "chip 带 HabitBadge 圆标"
			)


func test_each_side_caps_at_four_chips_with_overflow_tag() -> void:
	var strip := _strip()
	var run := _run()
	## 5 只组合：nap / fluffy / glutton / tangpingxue / laoyoutiao 共 5 条已激活
	_place(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	_place(run, "shiba_sigh", Board.Slot.FRONT_RIGHT)
	_place(run, "raccoon_balance", Board.Slot.BACK_LEFT)
	_place(run, "mole_blur", Board.Slot.BACK_MIDDLE)
	_place(run, "squirrel_hoard", Board.Slot.BACK_RIGHT)
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	assert_eq(strip.active_ids(Battle.Side.PLAYER).size(), 5, "我方 5 条已激活")
	assert_eq(strip.chip_ids(Battle.Side.PLAYER).size(), 4, "每侧最多 4 枚")
	assert_eq(strip.hidden_count(Battle.Side.PLAYER), 1, "溢出 1 枚")
	var more := (
		strip._side_hosts[Battle.Side.PLAYER].get_node_or_null("BattleSynergyMore_player") as Label
	)
	assert_not_null(more, "尾部 +N 小标")
	if more != null:
		assert_eq(more.text, "+1")
		assert_false(more.has_method("pressed"), "+N 不可点")
		assert_eq(more.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		_expect_no_border(more.get_theme_stylebox("normal"), "+N 小标")
	assert_true(strip.chip_ids(Battle.Side.ENEMY).is_empty(), "R1 敌方无已激活")
	assert_false(strip._side_hosts[Battle.Side.ENEMY].visible, "无激活的一侧不画")
	## 双方都有 4 chip 时整条仍在 696 宽内（不溢出条）
	var both := _strip()
	var run2 := _round2_both_active()
	both.sync_phase(run2, RunLoop.Phase.BATTLE, true)
	await get_tree().process_frame
	assert_true(
		both._panel.get_combined_minimum_size().x <= RunDemoLayout.BATTLE_SYNERGY_RECT.size.x,
		"条最小宽不越 696：%s" % str(both._panel.get_combined_minimum_size())
	)


func test_open_player_detail_shows_side_tag_tiers_and_player_units() -> void:
	var strip := _strip()
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	var chip := (
		strip._side_hosts[Battle.Side.PLAYER].get_node("BattleSynergyChip_player_nap") as Button
	)
	assert_not_null(chip, "我方 nap chip 是按钮")
	if chip == null:
		return
	chip.pressed.emit()
	await get_tree().process_frame
	assert_true(strip.is_detail_open(), "点 chip 打开面板")
	assert_eq(strip.detail_side(), Battle.Side.PLAYER)
	assert_true(strip._mask.visible, "遮罩显示")
	assert_true(strip._detail_card.visible, "详情卡显示")
	var body: VBoxContainer = strip._detail_body
	var side_tag := body.find_child("DetailSideTag", true, false) as Label
	assert_not_null(side_tag, "头部有侧标胶囊 DetailSideTag")
	if side_tag != null:
		assert_eq(side_tag.text, "我方")
		_expect_no_border(side_tag.get_theme_stylebox("normal"), "DetailSideTag")
	var title := body.find_child("DetailTitle", true, false) as Label
	assert_not_null(title, "习性名")
	if title != null:
		assert_eq(title.text, "午睡俱乐部")
	assert_not_null(body.find_child("TierDesc_2", true, false) as Label, "2 档效果行")
	assert_not_null(body.find_child("TierDesc_4", true, false) as Label, "4 档效果行")
	var units_l := body.find_child("DetailUnits", true, false) as Label
	assert_not_null(units_l, "携带棋子行")
	if units_l != null:
		var cat := _catalog()
		assert_true(
			units_l.text.find(RunNames.unit(cat, "snore_cotton")) >= 0,
			"我方携带棋子含呼噜棉棉：%s" % units_l.text
		)
		assert_true(units_l.text.find(RunNames.unit(cat, "owl_tilt")) >= 0, "含猫头鹰歪头")
		assert_true(units_l.text.find(RunNames.unit(cat, "capybara_drift")) < 0, "不混敌方棋子")
	assert_eq(str(strip.detail_entry().get("side_tag", "")), "synergy.side_player")


func test_open_enemy_detail_uses_enemy_units() -> void:
	var strip := _strip()
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	var chip := (
		strip._side_hosts[Battle.Side.ENEMY].get_node("BattleSynergyChip_enemy_nap") as Button
	)
	assert_not_null(chip, "敌方 nap chip")
	if chip == null:
		return
	chip.pressed.emit()
	await get_tree().process_frame
	assert_eq(strip.detail_side(), Battle.Side.ENEMY, "面板记着是哪一侧")
	var side_tag := strip._detail_body.find_child("DetailSideTag", true, false) as Label
	assert_not_null(side_tag)
	if side_tag != null:
		assert_eq(side_tag.text, "敌方")
	var units_l := strip._detail_body.find_child("DetailUnits", true, false) as Label
	assert_not_null(units_l)
	if units_l != null:
		var cat := _catalog()
		assert_true(
			units_l.text.find(RunNames.unit(cat, "capybara_drift")) >= 0,
			"敌方 nap 携带棋子取敌方：%s" % units_l.text
		)
		assert_true(units_l.text.find(RunNames.unit(cat, "owl_tilt")) < 0, "不混我方棋子")


func test_mask_click_closes_detail_and_close_api() -> void:
	var strip := _strip()
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	strip.open_detail(Battle.Side.PLAYER, "nap")
	assert_true(strip.is_detail_open())
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	strip._on_mask_input(ev)
	assert_false(strip.is_detail_open(), "点遮罩关闭")
	assert_false(strip._mask.visible, "遮罩隐藏")
	assert_false(strip._detail_card.visible, "详情卡隐藏")
	assert_true(strip.is_strip_visible(), "关面板不改条显隐")
	strip.open_detail(Battle.Side.ENEMY, "nap")
	assert_true(strip.is_detail_open(), "换敌方再开")
	strip.close_detail()
	assert_false(strip.is_detail_open(), "close_detail() 关闭")
	assert_true(strip.is_strip_visible(), "条仍显示")
	strip.open_detail(Battle.Side.PLAYER, "no_such_habit")
	assert_false(strip.is_detail_open(), "未知羁绊 id 不打开")


func test_rect_avoids_hud_and_stage_and_stays_inside_canvas() -> void:
	var rect := RunDemoLayout.BATTLE_SYNERGY_RECT
	assert_eq(rect, Rect2(12.0, 98.0, 696.0, 40.0), "固定逻辑矩形")
	assert_false(rect.intersects(RunDemoLayout.HUD_RECT), "不压 HUD")
	assert_true(rect.position.y >= RunDemoLayout.HUD_RECT.end.y, "落在 HUD 之下")
	var stage := ArenaLayout.stage_rect(false)
	assert_false(rect.intersects(stage), "不与战斗舞台相交")
	assert_true(rect.end.y <= stage.position.y, "在舞台之上")
	assert_true(rect.position.x >= 0.0 and rect.end.x <= 720.0, "不越 720 宽")
	var strip := _strip()
	assert_eq(strip._panel.position, rect.position, "条落位 = BATTLE_SYNERGY_RECT")
	assert_eq(strip._panel.size, rect.size, "条尺寸 = BATTLE_SYNERGY_RECT")
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	strip.open_detail(Battle.Side.PLAYER, "nap")
	await get_tree().process_frame
	await get_tree().process_frame
	var card := strip._detail_card
	assert_true(card.visible)
	assert_true(card.position.y >= rect.end.y + 8.0 - 0.5, "详情卡在条下方 8px")
	assert_true(card.position.x >= -0.5 and card.position.x + card.size.x <= 720.5, "卡不越 720")
	assert_true(card.size.x >= SynergyBarParts.DETAIL_WIDTH - 0.5, "卡宽 ≥ DETAIL_WIDTH")
	## 遮罩只盖到战斗底栏上沿，不拦暂停 / 倍速 / 日志
	assert_true(
		strip._mask.size.y <= RunDemoLayout.BATTLE_DOCK_RECT.position.y + 0.5,
		"遮罩不盖战斗底栏：%s" % str(strip._mask.size)
	)


func test_en_us_labels_and_detail_have_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"), "切到 en_US")
	var strip := _strip()
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	var enemy_label := (
		strip._side_hosts[Battle.Side.ENEMY].get_node("BattleSynergySideLabel") as Label
	)
	var player_label := (
		strip._side_hosts[Battle.Side.PLAYER].get_node("BattleSynergySideLabel") as Label
	)
	assert_eq(enemy_label.text, "Enemy", "敌方侧标签英文")
	assert_eq(player_label.text, "Ally", "我方侧标签英文")
	strip.open_detail(Battle.Side.ENEMY, "nap")
	await get_tree().process_frame
	var side_tag := strip._detail_body.find_child("DetailSideTag", true, false) as Label
	assert_not_null(side_tag)
	if side_tag != null:
		assert_eq(side_tag.text, "Enemy", "DetailSideTag 英文")
	var cjk := RegEx.new()
	assert_eq(cjk.compile(CJK_PATTERN), OK)
	for text in _texts(strip):
		var s := str(text)
		assert_null(cjk.search(s), "en_US 条/面板无中文残留：%s" % s)
	assert_false(str(_texts(strip)).find("Nap Club") < 0, "习性名走内容覆写英文")


func test_bar_chip_detail_and_tags_have_no_border() -> void:
	var strip := _strip()
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	_expect_no_border(strip._panel.get_theme_stylebox("panel"), "条")
	var chip := (
		strip._side_hosts[Battle.Side.PLAYER].get_node("BattleSynergyChip_player_nap") as Button
	)
	for state in ["normal", "hover", "pressed"]:
		_expect_no_border(chip.get_theme_stylebox(state), "chip %s" % state)
	_expect_no_border(
		chip.find_child("HabitDot_nap", true, false).get_theme_stylebox("normal"), "圆标"
	)
	strip.open_detail(Battle.Side.PLAYER, "nap")
	await get_tree().process_frame
	_expect_no_border(strip._detail_card.get_theme_stylebox("panel"), "详情卡")
	var side_tag := strip._detail_body.find_child("DetailSideTag", true, false) as Label
	_expect_no_border(side_tag.get_theme_stylebox("normal"), "DetailSideTag")
	for child in strip._detail_body.get_children():
		if child is PanelContainer:
			_expect_no_border((child as PanelContainer).get_theme_stylebox("panel"), "详情内部块")


func test_battle_banner_sits_below_strip_so_no_overlap() -> void:
	## 我方顶条「首次凑成」横幅在 BATTLE 相位下移到简洁条下沿 +6，不再压在 98~138 带上。
	var bar_parent := Control.new()
	bar_parent.size = Vector2(720, 1560)
	add_child_autofree(bar_parent)
	var bar := SynergyBar.new()
	bar.setup(bar_parent, _catalog())
	var run := _round2_both_active()
	bar.refresh(run, RunLoop.Phase.BATTLE)
	assert_true(bar.is_banner_active(), "进入战斗时首次凑成横幅在播")
	var wrap := bar._banner_wrap as CenterContainer
	var strip_rect := RunDemoLayout.BATTLE_SYNERGY_RECT
	assert_true(wrap.position.y >= strip_rect.end.y, "横幅在简洁条下沿之下")
	assert_false(Rect2(wrap.position, wrap.size).intersects(strip_rect), "不与简洁条重叠")
	assert_eq(wrap.position, Vector2(12.0, strip_rect.end.y + 6.0))


func test_snapshot_frozen_during_battle_refresh() -> void:
	var strip := _strip()
	var run := _round2_both_active()
	strip.sync_phase(run, RunLoop.Phase.BATTLE, true)
	var before := JSON.stringify(strip.active_ids(Battle.Side.PLAYER))
	## 模拟战斗中途：场上棋子阵亡 / 被创可贴送走（直接清空 run 的场上格）
	run._field[Board.Slot.BACK_LEFT] = null
	run._field[Board.Slot.BACK_MIDDLE] = null
	strip.sync_phase(run, RunLoop.Phase.BATTLE, false)
	assert_eq(JSON.stringify(strip.active_ids(Battle.Side.PLAYER)), before, "非进入刷新不改整场快照")
	assert_true(strip.is_strip_visible(), "条保持显示")
	assert_false(strip.chip_ids(Battle.Side.PLAYER).is_empty(), "chip 不重建清空")


func test_run_demo_battle_phase_wiring_and_leave_hides() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	var strip: BattleSynergyStrip = demo._battle_synergy
	assert_not_null(strip, "run_demo 挂上 BattleSynergyStrip")
	if strip == null:
		return
	assert_eq(strip.get_parent(), demo._root, "覆盖层挂在 SafeRoot")
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	_advance_to_round(run, 2)
	_place(run, "snore_cotton", Board.Slot.BACK_LEFT)
	_place(run, "owl_tilt", Board.Slot.BACK_MIDDLE)
	demo._refresh_phase()
	assert_false(strip.is_strip_visible(), "商店相位不显示战斗羁绊条")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	assert_true(run.go_to_lineup(), "进上阵")
	assert_true(run.begin_battle(), "开战")
	demo._refresh_phase()
	assert_true(strip.is_strip_visible(), "BATTLE 相位显示双方羁绊条")
	assert_true(strip.chip_ids(Battle.Side.PLAYER).has("nap"), "我方 nap 已激活")
	assert_true(strip.chip_ids(Battle.Side.ENEMY).has("nap"), "敌方 nap 已激活")
	## 暂停（同相位刷新）仍显示条
	demo._paused = true
	demo._refresh_phase()
	assert_true(strip.is_strip_visible(), "暂停仍显示条")
	demo._paused = false
	## 真打完这一场 → 结算：条隐藏
	var guard := 0
	while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 300:
		run.step_battle()
		guard += 1
	demo._refresh_phase()
	assert_false(strip.is_strip_visible(), "SETTLE 相位隐藏战斗羁绊条")


func test_wiring_source_contracts() -> void:
	var demo_src: String = (load("res://view/run_demo.gd") as Script).source_code
	var phase_src: String = (load("res://view/run_demo_phase.gd") as Script).source_code
	var boot_src: String = (load("res://view/run_demo_boot.gd") as Script).source_code
	assert_true(demo_src.contains("var _battle_synergy: BattleSynergyStrip"), "run_demo 一行字段")
	assert_true(boot_src.contains("demo._battle_synergy = BattleSynergyStrip.new()"), "boot 建组件")
	assert_true(
		boot_src.contains("demo._battle_synergy.setup(demo._root, demo._catalog)"), "boot setup"
	)
	assert_true(
		phase_src.contains("_demo._battle_synergy.sync_phase(_demo._run, phase, entering_battle)"),
		"phase 每次 refresh 同步"
	)
	assert_true(phase_src.contains("_demo._synergy_bar.refresh(_demo._run, phase)"), "商店/布阵顶条保持现状")
	var strip_src: String = (load(STRIP_SRC) as Script).source_code
	assert_false(strip_src.contains("run._"), "纯表现：不直接改 RunLoop 内部字段")
	assert_false(strip_src.contains("step_battle"), "纯表现：不推进战斗")
	assert_true(strip_src.contains("class_name BattleSynergyStrip"), "新组件 class_name")
