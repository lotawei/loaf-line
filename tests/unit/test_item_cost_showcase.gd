extends GutTest

## 饰品「代价」可见化 + 结算「本局代价」回顾（不改规则/数值/随机）：
## ① 货架饰品卡 / 技能说明面板 / 获得·装备提示条三处代价行统一走 ItemCostTag 警示层
##   （浅玫瑰圆角小标签、0 描边、警示色文字，文案逐字不变，与收益行区分）；
## ② 结算弹窗 RunItemCosts 回顾本局获得/装备过的饰品：name + 代价（去重、只列有代价、最多 4 条、
##   无则隐藏不占位、不挡主按钮、zh/en 都不溢出）；
## ③ 只读展示：refresh 不改 run 快照 / 随机 / 金币，卖掉带饰品棋子后仍记在本局代价里。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const COST_IDS := ["mini_boots", "lemon_slice", "yarn_ball", "old_box", "bandage", "bow"]


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _frames() -> void:
	for _i in 4:
		await get_tree().process_frame


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _put_offer(demo: Node, item_id: String) -> Button:
	var run: RunLoop = demo._run
	run._shop[0] = run._memory.make_item_offer(item_id)
	run._memory.ensure_shop_frozen_flags()
	demo._refresh_phase()
	await _frames()
	return demo._shop_row.get_child(0) as Button


func _texts(node: Node) -> Array:
	var out: Array = []
	_walk_texts(node, out)
	return out


func _walk_texts(node: Node, out: Array) -> void:
	if node is Label:
		out.append((node as Label).text)
	for c in node.get_children():
		_walk_texts(c, out)


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func test_shop_item_card_cost_line_is_warning_layer() -> void:
	var demo := _demo()
	var btn := await _put_offer(demo, "mini_boots")
	var cost_l := btn.find_child("CostLine", true, false) as Label
	assert_not_null(cost_l, "有代价的货架饰品卡应渲染 CostLine")
	if cost_l == null:
		return
	assert_eq(cost_l.text, "代价：走路必留水洼", "文案仍走 I18n.content_text 逐字不变")
	assert_true(ItemCostTag.is_warning_layer(cost_l), "代价行套上统一警示层（meta + 0 描边）")
	var sb := cost_l.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(sb, "警示层是小标签底（StyleBoxFlat）")
	if sb != null:
		assert_eq(sb.bg_color, Color(UiArt.COL_PINK, ItemCostTag.WARNING_ALPHA), "浅玫瑰警示底")
		assert_eq(sb.corner_radius_top_left, ItemCostTag.CHIP_RADIUS, "圆角小标签")
		assert_eq(sb.border_width_left, 0, "无描边")
		assert_eq(sb.border_width_top, 0, "无描边")
	assert_eq(cost_l.get_theme_color("font_color"), UiArt.COL_PINK, "警示色文字")
	var price_l := btn.find_child("Price", true, false) as Label
	assert_true(btn.get_global_rect().encloses(cost_l.get_global_rect()), "代价行不超出货架卡")
	assert_lte(
		cost_l.get_global_rect().end.y, price_l.get_global_rect().position.y + 0.5, "警示层不盖住价格"
	)


func test_shop_card_without_cost_still_has_no_cost_line() -> void:
	var demo := _demo()
	var btn := await _put_offer(demo, "dried_fish")
	assert_null(btn.find_child("CostLine", true, false), "无代价饰品仍不渲染代价行")


func test_skill_info_panel_and_toast_share_same_warning_layer() -> void:
	var panel := SkillInfoPanel.new()
	add_child_autofree(panel)
	SkillInfoPaint.paint(
		panel, {"unit_id": "", "skill_body": "散件说明文本", "item_cost": "走路必留水洼"}, null
	)
	await _frames()
	var cost := panel.find_child("CostLine", true, false) as Label
	assert_not_null(cost, "技能说明面板显示散件代价行")
	if cost == null:
		return
	assert_eq(cost.text, "代价：走路必留水洼", "面板代价文案不变")
	assert_true(ItemCostTag.is_warning_layer(cost), "面板代价行同一警示层")
	var toast := ItemEquipToast.make()
	add_child_autofree(toast)
	toast.show_line("迷你雨靴 → 水獭毛巾", -1.0, "代价：走路必留水洼")
	var tc := toast.find_child("ItemEquipCost", true, false) as Label
	assert_not_null(tc, "获得/装备提示条代价行")
	if tc == null:
		return
	assert_true(tc.visible)
	assert_true(ItemCostTag.is_warning_layer(tc), "提示条代价行同一警示层")
	for label in [cost, tc]:
		var sb := (label as Label).get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(sb, "同一警示底")
		if sb == null:
			continue
		assert_eq(sb.bg_color, Color(UiArt.COL_PINK, ItemCostTag.WARNING_ALPHA), "同一配色")
		assert_eq(sb.corner_radius_top_left, ItemCostTag.CHIP_RADIUS, "同一圆角")
		assert_eq(sb.border_width_left, 0, "无描边")


func test_settle_review_hidden_without_items_then_lists_name_and_cost() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	var box := RunItemCosts.build(demo._settle_panel)
	assert_not_null(box, "结算卡内建 RunItemCosts 区")
	assert_false(box.visible, "无饰品不渲染不占位")
	run._memory.receive_item("mini_boots")
	run._memory.receive_item("lemon_slice")
	RunItemCosts.refresh(demo._settle_panel, run)
	await _frames()
	assert_true(box.visible, "本局获得过饰品 → 回顾区可见")
	var rows := box.get_node_or_null("RunItemCostsRows") as VBoxContainer
	assert_not_null(rows)
	assert_eq(rows.get_child_count(), 2, "逐条列出本局获得过的饰品")
	var row_texts := _texts(rows)
	for expected in ["迷你雨靴", "代价：走路必留水洼", "柠檬片", "代价：可能误伤，让人提前醒"]:
		assert_true(row_texts.has(expected), "回顾行含 %s：%s" % [expected, str(row_texts)])
	var title := box.find_child("RunItemCostsTitle", true, false) as Label
	assert_eq(title.text, "本局代价")
	var detail := rows.find_child("ItemCostDetail", true, false) as Label
	assert_true(ItemCostTag.is_warning_layer(detail), "回顾里的代价也走警示层")


func test_settle_review_skips_costless_items_and_caps_at_four_rows() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	var box := RunItemCosts.build(demo._settle_panel)
	run._memory.receive_item("warm_pad")
	run._memory.receive_item("dried_fish")
	RunItemCosts.refresh(demo._settle_panel, run)
	assert_false(box.visible, "只有无代价饰品（cost 为空）→ 整块隐藏")
	var demo2 := _demo()
	var run2: RunLoop = demo2._run
	var box2 := RunItemCosts.build(demo2._settle_panel)
	for id in COST_IDS:
		run2._memory.receive_item(id)
	run2._memory.receive_item("mini_boots")
	RunItemCosts.refresh(demo2._settle_panel, run2)
	await _frames()
	assert_true(box2.visible)
	var rows := box2.get_node("RunItemCostsRows") as VBoxContainer
	assert_eq(rows.get_child_count(), RunItemCosts.MAX_ROWS, "最多 4 条")
	assert_eq(RunItemCosts.MAX_ROWS, 4)
	var ids: Array = []
	for entry in RunItemCosts.rows_for(run2, RunItemCosts.default_items()):
		ids.append(str(entry.get("id", "")))
	assert_eq(ids, ["mini_boots", "lemon_slice", "yarn_ball", "old_box"], "按获得顺序去重取前 4 条")


func test_settle_review_read_only_and_remembers_sold_items() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	var got: Dictionary = run._memory.receive_item("mini_boots")
	assert_true(bool(got.get("equipped", false)), "开局有场上的棋 → 饰品自动穿上")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "mini_boots")
	var box := RunItemCosts.build(demo._settle_panel)
	var before := JSON.stringify(run.snapshot())
	RunItemCosts.refresh(demo._settle_panel, run)
	assert_eq(JSON.stringify(run.snapshot()), before, "回顾只读：不改 run 快照/随机/金币")
	assert_true(box.visible)
	assert_true(run.sell_field(Board.Slot.FRONT_LEFT), "卖掉带饰品的棋子")
	RunItemCosts.refresh(demo._settle_panel, run)
	assert_true(box.visible, "卖掉后仍记在「本局获得过」里")
	var texts := _texts(box)
	assert_true(texts.has("迷你雨靴"), "回顾仍列出迷你雨靴")
	## 新开一局清空记录
	run.start_run(5)
	RunItemCosts.refresh(demo._settle_panel, run)
	assert_false(box.visible, "新开一局不继承上局回顾")


func test_settle_review_en_us_and_layout_720x1560() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	RunItemCosts.build(panel)
	for id in ["mini_boots", "morning_fan", "park_bench", "bandage"]:
		run._memory.receive_item(id)
	RunItemCosts.refresh(panel, run)
	await _frames()
	var box := panel.get_node("RunItemCosts") as Control
	assert_true(box.visible)
	var zh_texts := _texts(box)
	var box_rect := box.get_global_rect()
	assert_true(
		(
			box_rect.position.x >= panel.get_global_rect().position.x - 1.0
			and box_rect.end.x <= panel.get_global_rect().end.x + 1.0
		),
		"中文 4 行在 540 卡宽内不溢出：%s" % str(box_rect)
	)
	assert_lte(box_rect.size.y, 220.0, "4 行回顾区高度可控（不挤掉结算按钮）：%s" % str(box_rect))
	I18n.set_locale("en_US")
	RunItemCosts.refresh(panel, run)
	await _frames()
	var box_rect_en := box.get_global_rect()
	assert_true(
		(
			box_rect_en.position.x >= panel.get_global_rect().position.x - 1.0
			and box_rect_en.end.x <= panel.get_global_rect().end.x + 1.0
		),
		"英文 4 行在 540 卡宽内不溢出：%s" % str(box_rect_en)
	)
	assert_lte(box_rect_en.size.y, 220.0, "英文回顾区高度也受控：%s" % str(box_rect_en))
	## 每行代价小标签要真渲染出文字（HBox 里 clip_text 会把宽度压成 0 → 空标签，这里守住）
	var rows := box.get_node("RunItemCostsRows") as VBoxContainer
	for row in rows.get_children():
		var detail := (row as Node).find_child("ItemCostDetail", true, false) as Label
		assert_not_null(detail, "每行带代价标签")
		if detail == null:
			continue
		var dr := detail.get_global_rect()
		assert_gt(dr.size.x, 40.0, "英文代价文字有宽（非空标签）：%s" % str(dr))
		assert_true((row as Control).get_global_rect().encloses(dr), "代价标签不出行框：%s" % str(dr))
	var en_texts := _texts(box)
	var title := box.find_child("RunItemCostsTitle", true, false) as Label
	assert_eq(title.text, "Run Costs", "英文标题")
	for t in en_texts:
		var s := str(t)
		assert_false(_has_cjk(s), "en_US 回顾区无中文残留：%s" % s)
	assert_true(str(en_texts).find("Cost.") >= 0 or str(en_texts).find("Cost:") >= 0, "英文代价行")
	assert_true(str(zh_texts).find("本局代价") >= 0, "中文标题在 zh 下")
	I18n.reset()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func test_real_settle_flow_shows_review_box() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run._memory.receive_item("mini_boots")
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var guard := 0
	while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 200:
		run.step_battle()
		guard += 1
	demo._refresh_phase()
	await _frames()
	var box := demo._settle_panel.get_node_or_null("RunItemCosts") as Control
	assert_not_null(box, "结算卡内建 RunItemCosts 区")
	if box == null:
		return
	assert_true(box.visible, "show_settle 刷新出本局代价回顾")
	var rows := box.get_node("RunItemCostsRows") as VBoxContainer
	assert_eq(rows.get_child_count(), 1, "本局只获得过迷你雨靴")
	assert_true(_texts(rows).has("迷你雨靴"), "真实结算流程列出饰品名")
	assert_true(_texts(rows).has("代价：走路必留水洼"), "并列出代价")
	var card := demo._settle_card as Control
	var btn := demo._settle_btn as Control
	assert_true(card.get_global_rect().encloses(box.get_global_rect()), "回顾区在结算卡内")
	assert_true(
		box.get_global_rect().end.y <= btn.get_global_rect().position.y + 0.5,
		"回顾区不挡结算主按钮：%s vs %s" % [str(box.get_global_rect()), str(btn.get_global_rect())]
	)
