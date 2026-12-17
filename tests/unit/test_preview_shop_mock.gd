extends GutTest

## 本地预览货架 mock：只影响显式 set_preview_shop_mock 的 RunLoop；第 1 回合固定、第 2 回合起随机。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	return run


func test_preview_mock_fills_round_one_shop_and_keeps_reroll() -> void:
	var run := _loop()
	var ids := ["otter_towel", "corgi_wiggle", "snore_cotton", "whale_float", "hamster_cheek"]
	run._stage_tables.set_preview_shop_mock(ids)
	run.start_run(1)
	var offers := run.shop_offers()
	assert_eq(offers.size(), 5)
	for i in ids.size():
		assert_eq(str(offers[i].get("unit_id", "")), ids[i])
		assert_false(bool(offers[i].get("sold", false)))
	assert_eq(int(offers[3].get("price", 0)), 3, "鲸鱼浮浮按 rare 定价 3 金")
	assert_true(run.reroll_shop(), "第 1 回合刷新后仍是预览货架")
	var again := run.shop_offers()
	for i in ids.size():
		assert_eq(str(again[i].get("unit_id", "")), ids[i])


func test_without_mock_shop_stays_random() -> void:
	var run := _loop()
	run.start_run(1)
	var ids: Array = []
	for offer in run.shop_offers():
		ids.append(str(offer.get("unit_id", "")))
	assert_ne(ids, ["otter_towel", "corgi_wiggle", "snore_cotton", "whale_float", "hamster_cheek"])
