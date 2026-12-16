extends GutTest

## 回归：去表单感两处：
## A) 商店货架：透明热区 + 精灵软垫横排；价格档只留软垫色/字色，不铺厚纸卡；
## B) 备战席 8 个「+」方块换成代码绘制的草窝（BenchNestArt），空格/占位/选中三态、各格形状 seed 不同、无描边。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _offer(price: int) -> Dictionary:
	return {
		"unit_id": "",
		"item_id": "warm_pad",
		"name": "暖垫",
		"price": price,
		"cost": "",
	}


func test_shop_cards_differ_by_price_tier_without_breaking_row() -> void:
	var parent := Control.new()
	add_child_autofree(parent)
	parent.size = Vector2(720, 300)
	var heights: Array = []
	var bands: Array = []
	var prices: Array = []
	for price in [1, 2, 3]:
		var btn := UnitCard.shop_offer_button(_offer(price), null, "饰品")
		parent.add_child(btn)
		heights.append(btn.custom_minimum_size.y)
		assert_eq(btn.size_flags_vertical, Control.SIZE_SHRINK_CENTER, "卡片垂直居中不拉伸")
		var band := btn.get_node_or_null("TierBand") as ColorRect
		assert_not_null(band, "%d 金卡保留价格档元数据" % price)
		if band != null:
			assert_eq(int(band.get_meta("price_tier", 0)), price, "色带记录价格档")
			var want_tex := "card_shop_normal" if price == 1 else "card_shop_t%d_normal" % price
			assert_eq(str(band.get_meta("card_texture", "")), want_tex, "价格档样式名仍按档记录")
			assert_almost_eq(band.color.a, 0.0, 0.01, "顶栏实色条已去掉（透明占位）")
		var plate := btn.find_child("SpritePlate", true, false) as Panel
		assert_not_null(plate, "%d 金槽有精灵软垫" % price)
		if plate != null:
			var psb := plate.get_theme_stylebox("panel") as StyleBoxFlat
			assert_not_null(psb, "软垫是半透明圆角底")
			if psb != null:
				bands.append(Color(psb.bg_color.r, psb.bg_color.g, psb.bg_color.b, 1.0))
				assert_lt(psb.bg_color.a, 0.45, "软垫半透明，不遮栅栏底")
				assert_gt(psb.bg_color.a, 0.1, "软垫仍可见")
				assert_eq(psb.border_width_left + psb.border_width_top, 0, "软垫无描边")
		var normal_sb := btn.get_theme_stylebox("normal")
		assert_true(
			(
				normal_sb == null
				or normal_sb is StyleBoxEmpty
				or (normal_sb is StyleBoxFlat and (normal_sb as StyleBoxFlat).bg_color.a <= 0.02)
			),
			"%d 金槽本体不铺厚纸卡" % price
		)
		var price_l := btn.find_child("Price", true, false) as Label
		assert_not_null(price_l)
		if price_l != null:
			prices.append(price_l.get_theme_color("font_color"))
			assert_eq(price_l.text, "%d 金" % price)
	assert_eq(heights[0], UnitCard.SHOP_CARD_HEIGHTS[0], "1 金卡统一高度")
	assert_eq(heights[1], heights[0], "2 金卡与 1 金卡同高（价格档不换尺寸）")
	assert_eq(heights[2], heights[0], "3 金卡与 1 金卡同高（价格档不换尺寸）")
	assert_lte(heights[0], 156.0, "货架卡不得再抢棋盘垂直空间（≤156）")
	assert_ne(bands[0], bands[1], "1/2 金软垫色不同")
	assert_ne(bands[1], bands[2], "2/3 金软垫色不同")
	assert_ne(prices[0], prices[1], "1/2 金价格颜色不同")
	assert_ne(prices[1], prices[2], "2/3 金价格颜色不同")


func test_shop_row_height_keeps_original_max_with_mixed_prices() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run._shop[0] = run._memory.make_item_offer("warm_pad")
	run._shop[0]["price"] = 1
	run._shop[1] = run._memory.make_item_offer("warm_pad")
	run._shop[1]["price"] = 3
	demo._refresh_phase()
	await get_tree().process_frame
	var row: Control = demo._shop_row as Control
	assert_not_null(row)
	if row == null:
		return
	assert_lte(row.size.y, UnitCard.SHOP_CARD_HEIGHTS[0] + 24.5, "混合价格卡片整排高度贴近统一卡高，不撑出大空带")
	var mixed := false
	for c in row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			var band := c.get_node_or_null("TierBand") as ColorRect
			if band != null and int(band.get_meta("price_tier", 0)) in [1, 2, 3]:
				mixed = true
	assert_true(mixed, "货架行里能看到价格档色带")


func test_bench_empty_slots_are_irregular_nests_not_plus_squares() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var btns: Array = []
	for c in demo._shop_bench_row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			btns.append(c)
	assert_gte(btns.size(), 8, "商店备战席画满 8 格")
	var seeds: Dictionary = {}
	for i in btns.size():
		var btn: Button = btns[i]
		var nest := btn.get_node_or_null("BenchNest") as BenchNestArt
		assert_not_null(nest, "第 %d 格是草窝而不是矩形卡片" % i)
		if nest == null:
			continue
		assert_true(nest.show_behind_parent, "草窝画在图标/文字后面")
		var is_empty := bool(btn.get_meta("bench_empty", false))
		if is_empty:
			assert_eq(nest.state, "empty", "空格是空窝态")
			assert_eq(btn.text, "+", "旧判定用文本保留")
			assert_almost_eq(btn.get_theme_color("font_color").a, 0.0, 0.01, "空格的 + 不再显示")
			seeds[nest.seed_val] = true
		var sb := btn.get_theme_stylebox("normal")
		assert_false(
			sb is StyleBoxFlat and (sb as StyleBoxFlat).border_width_left > 0, "备战席格子不套矩形描边"
		)
	assert_gte(seeds.size(), 8, "8 个空窝 seed 各不相同（形状不规则）")
	## 空窝观感契约：浅暖纸凹槽（不再 6A4338/241811 深坑黑洞），低对比、浅而扁
	var empty_pal: Dictionary = BenchNestArt.PALETTE["empty"]
	for key in ["rim", "wall", "inner", "inner_deep"]:
		var col := Color(str(empty_pal[key]))
		assert_gt(col.get_luminance(), 0.45, "空窝 %s 须是浅色（不再黑洞）" % key)
	assert_eq(str(empty_pal["inner_deep"]), "D1B184", "空窝内影只是浅一档土色")


func test_bench_occupied_and_selected_states() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	demo._refresh_phase()
	await get_tree().process_frame
	var occupied: Button = null
	for c in demo._shop_bench_row.get_children():
		if (
			c is Button
			and not c.is_queued_for_deletion()
			and not bool(c.get_meta("bench_empty", false))
		):
			occupied = c as Button
			break
	assert_not_null(occupied, "备战席有已占格")
	if occupied != null:
		var nest := occupied.get_node_or_null("BenchNest") as BenchNestArt
		assert_not_null(nest)
		if nest != null:
			assert_eq(nest.state, "occupied", "有棋子的格是草垫窝态")
	demo._selected_bench = 0
	demo._refresh_phase()
	await get_tree().process_frame
	var selected_found := false
	for c in demo._shop_bench_row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			var nest := c.get_node_or_null("BenchNest") as BenchNestArt
			if nest != null and nest.state == "selected":
				selected_found = true
	assert_true(selected_found, "选中格切换到焦糖亮窝态")
