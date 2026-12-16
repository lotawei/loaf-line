extends GutTest

## 货架同名上限：一屏 5 张里同一个单位最多 2 张。
## 有放回抽卡在 6 只的小池子里很容易「5 张一模一样的负鼠翻车」，读起来像 bug；
## 但严格不重复又会把攒 3★ 的唯一路径掐死，所以只封顶、不禁止重复。

const LEAN_IDS := [
	"snore_cotton",
	"possum_flop",
	"hamster_cheek",
	"corgi_wiggle",
	"otter_towel",
	"sparrow_chorus",
	"shiba_sigh",
	"snakehead_guard",
	"capybara_drift",
	"fox_envy",
	"owl_tilt",
	"whale_float",
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _run() -> RunLoop:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	return run


func _ids(run: RunLoop) -> Array:
	var ids := []
	for offer in run.shop_offers():
		ids.append(str(offer.get("unit_id", "")))
	return ids


func _counts(ids: Array) -> Dictionary:
	var counts := {}
	for unit_id in ids:
		counts[unit_id] = int(counts.get(unit_id, 0)) + 1
	return counts


func _max_copies(ids: Array) -> int:
	var top := 0
	for unit_id in _counts(ids).keys():
		top = maxi(top, int(_counts(ids)[unit_id]))
	return top


func test_opening_shelf_caps_copies_at_two() -> void:
	var run := _run()
	var ids := _ids(run)
	assert_eq(ids.size(), 5, "货架 5 格")
	assert_lte(_max_copies(ids), RunLoop.SHOP_MAX_COPIES, "开局货架同名不得超过 2 张：%s" % str(ids))


func test_reroll_never_stacks_more_than_two_copies() -> void:
	var run := _run()
	run.debug("set_gold", {"amount": 300})
	var saw_pair := false
	for i in 50:
		assert_true(run.reroll_shop(), "第 %d 次刷新应成功（金币充足）" % i)
		var ids := _ids(run)
		assert_eq(ids.size(), 5, "第 %d 次刷新仍是 5 格" % i)
		assert_lte(_max_copies(ids), RunLoop.SHOP_MAX_COPIES, "第 %d 次货架同名超过 2 张：%s" % [i, str(ids)])
		for count in _counts(ids).values():
			if int(count) == 2:
				saw_pair = true
		for unit_id in ids:
			if unit_id == "":
				continue  # 零食/饰品格（如小鱼干）unit_id 为空
			assert_true(unit_id in LEAN_IDS, "货架只出池内 12 只：%s" % unit_id)
	assert_true(saw_pair, "50 次刷新里应出现过同名 2 张（封顶不是禁重复）")


func test_shelf_offers_keep_price_by_rarity() -> void:
	var run := _run()
	var catalog := _catalog()
	run.debug("set_gold", {"amount": 300})
	for _i in 20:
		run.reroll_shop()
		for offer in run.shop_offers():
			if str(offer.get("item_id", "")) != "":
				assert_gte(int(offer.get("price", -1)), 1, "饰品/零食应有售价")
				continue
			var unit_id := str(offer.get("unit_id", ""))
			var def := catalog.get_unit(unit_id)
			var rarity := str(def.get("rarity", "common"))
			assert_eq(
				int(offer.get("price", -1)),
				RunEconomy.price_for_rarity(rarity),
				"售价按稀有度：%s（%s）" % [unit_id, rarity]
			)
			assert_eq(int(offer.get("star", 0)), 1)
