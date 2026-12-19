extends GutTest

## 饰品「好处 / 代价」数据结构契约：每件都有 benefit 与 cost（可为空串），summary 保留作长描述。


func test_every_item_has_benefit_and_cost_fields_without_placeholders() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	var ids: Array = items.all_ids()
	assert_eq(ids.size(), 12, "M2.5 十二件零食/饰品都要覆盖")
	for item_id in ids:
		var d := items.get_item(str(item_id))
		assert_true(d.has("benefit"), "%s 缺 benefit" % item_id)
		assert_true(d.has("cost"), "%s 缺 cost" % item_id)
		assert_eq(typeof(d.get("cost", null)), TYPE_STRING, "%s 的 cost 必须是字符串" % item_id)
		var benefit := str(d.get("benefit", ""))
		var cost := str(d.get("cost", ""))
		assert_false(benefit.strip_edges().is_empty(), "%s 的 benefit 不能为空" % item_id)
		assert_false(
			str(d.get("summary", "")).strip_edges().is_empty(), "%s 的 summary 不能删" % item_id
		)
		for text in [benefit, cost]:
			for bad in ["{", "}", "TODO", "TBD", "placeholder", "PLACEHOLDER"]:
				assert_eq(text.find(bad), -1, "%s 的文案不应含占位符 %s：%s" % [item_id, bad, text])


func test_known_costs_match_implemented_behavior_copy() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	# 暖垫实测只有正收益（护盾 1 + 午睡被），sim 里没有任何“变慢”的机制，代价必须为空。
	assert_eq(str(items.get_item("warm_pad").get("cost", "")), "")
	assert_eq(str(items.get_item("mini_boots").get("cost", "")), "走路必留水洼")
	assert_eq(str(items.get_item("yarn_ball").get("cost", "")), "轻微缠脚")
	assert_eq(str(items.get_item("lemon_slice").get("cost", "")), "可能误伤，让人提前醒")
	assert_eq(str(items.get_item("small_quilt").get("cost", "")), "仍会犯困 1 拍")
	assert_eq(str(items.get_item("bell_collar").get("cost", "")), "让纸箱更容易被挤")


func test_m2_5_new_trinkets_have_real_cost_and_price_2() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	for item_id in ["park_bench", "morning_fan"]:
		var d := items.get_item(item_id)
		assert_false(d.is_empty(), "%s 应入库" % item_id)
		assert_eq(str(d.get("kind", "")), "trinket", "%s 是饰品" % item_id)
		assert_eq(int(d.get("price", 0)), 2, "%s 价格沿用 2 金" % item_id)
		assert_false(str(d.get("benefit", "")).is_empty(), "%s 必须有好处" % item_id)
		assert_false(str(d.get("cost", "")).is_empty(), "%s 必须有明确代价，不做纯白给" % item_id)
		assert_true(items.shopable_ids().has(item_id), "%s 应进普通货架池" % item_id)


func test_every_trinket_except_warm_pad_declares_cost() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	for item_id in items.all_ids():
		var d := items.get_item(str(item_id))
		if str(d.get("kind", "")) != "trinket":
			continue
		if str(item_id) == "warm_pad":
			assert_eq(str(d.get("cost", "")), "", "暖垫只有正收益，代价为空")
			continue
		assert_false(str(d.get("cost", "")).is_empty(), "%s 是饰品，应写明代价或明确例外" % item_id)
