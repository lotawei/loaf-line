extends GutTest

## 饰品「代价」三处表现：货架 / 备战席饰品卡、买入提示条、手动选散件说明。
## 不加描边；无代价不渲染代价行；长文案换行但不遮价格。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _settle() -> void:
	for _i in 4:
		await get_tree().process_frame


func _put_offer(demo: Node, item_id: String) -> Button:
	var run: RunLoop = demo._run
	run._shop[0] = run._memory.make_item_offer(item_id)
	run._memory.ensure_shop_frozen_flags()
	demo._refresh_phase()
	await _settle()
	return demo._shop_row.get_child(0) as Button


func _live_buttons(row: Container) -> Array:
	var out: Array = []
	for c in row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _collect_labels(node: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	_walk_labels(node, parts)
	return "\n".join(parts)


func _walk_labels(node: Node, parts: PackedStringArray) -> void:
	if node is Label:
		parts.append((node as Label).text)
	for c in node.get_children():
		_walk_labels(c, parts)


func test_shop_card_shows_cost_line_from_json_without_border() -> void:
	var demo := _demo()
	var btn := await _put_offer(demo, "mini_boots")
	var cost_l := btn.find_child("CostLine", true, false) as Label
	assert_not_null(cost_l, "有代价的货架卡应渲染 CostLine")
	if cost_l == null:
		return
	assert_eq(cost_l.text, "代价：走路必留水洼", "文案应与 JSON 的 cost 一致")
	var name_l := btn.find_child("Name", true, false) as Label
	assert_not_null(name_l)
	assert_lt(
		cost_l.get_theme_font_size("font_size"),
		name_l.get_theme_font_size("font_size"),
		"代价字号应比名字小一档"
	)
	assert_eq(cost_l.get_theme_color("font_color"), UiArt.COL_PINK, "代价用低饱和玫瑰色 #B8485C")
	var sb := cost_l.get_theme_stylebox("normal")
	assert_false(sb is StyleBoxFlat and (sb as StyleBoxFlat).border_width_left > 0, "代价行不加描边/底框")
	var price_l := btn.find_child("Price", true, false) as Label
	assert_not_null(price_l)
	var br := btn.get_global_rect()
	var cr := cost_l.get_global_rect()
	var pr := price_l.get_global_rect()
	assert_true(br.encloses(cr), "代价行不得超出卡片：%s vs %s" % [cr, br])
	assert_lte(cr.end.y, pr.position.y + 0.5, "代价行不得盖住价格：%s vs %s" % [cr, pr])


func test_shop_card_without_cost_has_no_cost_line() -> void:
	var demo := _demo()
	var btn := await _put_offer(demo, "dried_fish")
	assert_null(btn.find_child("CostLine", true, false), "无代价的饰品不显示代价行")


func test_long_cost_wraps_without_overflow_or_covering_price() -> void:
	var parent := Control.new()
	add_child_autofree(parent)
	parent.size = Vector2(360, 320)
	var offer := {
		"unit_id": "",
		"item_id": "warm_pad",
		"name": "暖垫",
		"price": 2,
		"cost": "开场更慢而且会拖到下一拍才慢吞吞地动起来",
	}
	var btn := UnitCard.shop_offer_button(offer, null, "饰品")
	parent.add_child(btn)
	await _settle()
	var cost_l := btn.find_child("CostLine", true, false) as Label
	assert_not_null(cost_l)
	if cost_l == null:
		return
	var price_l := btn.find_child("Price", true, false) as Label
	var br := btn.get_global_rect()
	var cr := cost_l.get_global_rect()
	var pr := price_l.get_global_rect()
	assert_true(br.encloses(cr), "超长代价仍应在卡片内：%s vs %s" % [cr, br])
	assert_lte(cr.end.y, pr.position.y + 0.5, "超长代价换行后不得遮价格：%s vs %s" % [cr, pr])


func test_bench_loose_item_shows_cost_line_and_no_cost_hides_it() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run._memory.receive_item("lemon_slice")
	demo._refresh_phase()
	await _settle()
	var btns := _live_buttons(demo._shop_bench_row)
	assert_gt(btns.size(), 0)
	var btn: Button = btns[0]
	var cost_l := btn.find_child("CostLine", true, false) as Label
	assert_not_null(cost_l, "备战席纯饰品格也显示代价")
	if cost_l != null:
		assert_eq(cost_l.text, "代价：可能误伤，让人提前醒")
		assert_eq(cost_l.get_theme_color("font_color"), UiArt.COL_PINK)
		assert_true(btn.get_global_rect().encloses(cost_l.get_global_rect()), "代价行不超出备战席格子")
		assert_true(btn.text.find("柠檬片") >= 0, "原有名字仍在")
	demo.queue_free()

	var demo2 := _demo()
	demo2._run._memory.receive_item("dried_fish")
	demo2._refresh_phase()
	await _settle()
	var btns2 := _live_buttons(demo2._shop_bench_row)
	assert_gt(btns2.size(), 0)
	assert_null((btns2[0] as Button).find_child("CostLine", true, false), "无代价散件不渲染代价行")


func _buy_first_offer(demo: Node, item_id: String) -> void:
	var run: RunLoop = demo._run
	run.debug("set_gold", {"amount": 20})
	run._shop[0] = run._memory.make_item_offer(item_id)
	run._memory.ensure_shop_frozen_flags()
	demo._refresh_phase()
	await _settle()
	var btn: Button = demo._shop_row.get_child(0) as Button
	btn.pressed.emit()
	await _settle()


func test_equip_toast_shows_cost_line_and_hides_when_no_cost() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	demo._refresh_phase()
	await _settle()
	await _buy_first_offer(demo, "mini_boots")
	var toast: ItemEquipToast = demo._toast
	assert_eq(toast.line_text(), "迷你雨靴 → 水獭毛巾")
	assert_eq(toast.cost_line_text(), "代价：走路必留水洼", "提示条第二行写代价")
	var cl := toast.find_child("ItemEquipCost", true, false) as Label
	assert_not_null(cl)
	assert_true(cl.visible)
	assert_eq(cl.get_theme_color("font_color"), UiArt.COL_PINK)
	assert_lt(
		cl.get_theme_font_size("font_size"),
		toast.find_child("ItemEquipText", true, false).get_theme_font_size("font_size")
	)
	demo.queue_free()

	var demo2 := _demo()
	var run2: RunLoop = demo2._run
	run2.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run2.place_from_bench(0, Board.Slot.FRONT_LEFT)
	demo2._refresh_phase()
	await _settle()
	await _buy_first_offer(demo2, "dried_fish")
	var toast2: ItemEquipToast = demo2._toast
	assert_eq(toast2.line_text(), "小鱼干 → 水獭毛巾")
	assert_eq(toast2.cost_line_text(), "", "无代价不追加第二行")
	var cl2 := toast2.find_child("ItemEquipCost", true, false) as Label
	assert_true(cl2 == null or not cl2.visible)


func test_manual_loose_item_info_shows_cost_line() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run._memory.receive_item("lemon_slice")
	demo._refresh_phase()
	await _settle()
	demo._skill_info.open_bench_slot(0)  ## 短按只选中；散件详情走长按 / 「?」
	await _settle()
	var panel: SkillInfoPanel = demo._skill_info.panel
	assert_true(panel.is_open(), "长按散件应打开只读说明面板")
	var text := _collect_labels(panel.get_card())
	assert_true(text.find("代价：可能误伤，让人提前醒") >= 0, "手动选散件说明要摆出代价：%s" % text)
