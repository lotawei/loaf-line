extends GutTest

## 饰品「好处 / 代价」数据结构契约：每件都有 benefit 与 cost（可为空串），summary 保留作长描述。


func test_every_item_has_benefit_and_cost_fields_without_placeholders() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	var ids: Array = items.all_ids()
	assert_eq(ids.size(), 10, "货架里的十件零食/饰品都要覆盖")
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
