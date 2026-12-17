extends GutTest

## data/balance 系数层：字段存在性 / 范围 / 缺值兜底 / 乘区顺序 / 经济表与常量一致。
## 这里守的是「表能改、公式只有一条、缺数据不会静默改玩法」。

const ECONOMY_KEYS := [
	"starting_gold",
	"gold_per_round",
	"gold_per_win",
	"interest_per_stack",
	"interest_cap",
	"reroll_cost",
	"sell_refund_floor",
	"merge_copies",
	"starting_hearts",
	"shop_slot_count",
	"bench_slot_count",
]

const RARITIES := ["common", "uncommon", "rare"]


func before_each() -> void:
	Balance.load_tables(true)


func after_each() -> void:
	## 静态表是进程级状态：测试里塞过的假表必须还原，别污染其他测试。
	Balance.load_tables(true)


func test_economy_json_has_every_field() -> void:
	for key in ECONOMY_KEYS:
		assert_ne(Balance.economy_value(key), null, "economy.json 缺 %s" % key)
	for rarity in RARITIES:
		assert_gt(Balance.rarity_price(rarity, 0), 0, "economy.json 缺 rarity_price.%s" % rarity)
	assert_eq(
		typeof(Balance.economy_value("sell_refund_multiplier")),
		TYPE_DICTIONARY,
		"economy.json 缺 sell_refund_multiplier"
	)
	for star in [1, 2, 3]:
		assert_gt(Balance.sell_refund_multiplier(star, 0), 0, "缺 sell_refund_multiplier.%d" % star)


func test_tuning_json_has_every_field() -> void:
	for star in [1, 2, 3]:
		assert_almost_eq(
			Balance.star_multiplier(star), float(Balance.FALLBACK_STAR_MULT[star]), 0.0001
		)
	for rarity in RARITIES:
		assert_almost_eq(Balance.rarity_multiplier(rarity), 1.0, 0.0001)
	assert_almost_eq(Balance.global_multiplier(), 1.0, 0.0001)


func test_economy_values_are_in_sane_range() -> void:
	assert_between(Balance.economy_int("starting_gold", -1), 1, 60)
	assert_between(Balance.economy_int("gold_per_round", -1), 1, 30)
	assert_between(Balance.economy_int("gold_per_win", -1), 0, 10)
	assert_between(Balance.economy_int("interest_per_stack", -1), 1, 20)
	assert_between(Balance.economy_int("interest_cap", -1), 0, 20)
	assert_between(Balance.economy_int("reroll_cost", -1), 1, 5)
	assert_between(Balance.economy_int("sell_refund_floor", -1), 1, 5)
	assert_between(Balance.economy_int("merge_copies", -1), 2, 4)
	assert_between(Balance.economy_int("starting_hearts", -1), 1, 20)
	assert_between(Balance.economy_int("shop_slot_count", -1), 1, 10)
	assert_between(Balance.economy_int("bench_slot_count", -1), 1, 12)


func test_star_multiplier_band_is_monotonic() -> void:
	var one := Balance.star_multiplier(1)
	var two := Balance.star_multiplier(2)
	var three := Balance.star_multiplier(3)
	assert_almost_eq(one, 1.0, 0.0001, "1★ 不吃乘区")
	assert_gt(two, one, "2★ 必须比 1★ 强")
	assert_gt(three, two, "3★ 必须比 2★ 强")
	assert_between(three, 2.0, 12.0, "3★ 倍率不能离谱：4.2× 是策划给的验收值")


func test_economy_table_matches_fallback_constants() -> void:
	## 表与常量必须同值，否则「读表」这一刀就顺手改了玩法。
	assert_eq(Balance.economy_int("starting_gold", -1), RunEconomy.STARTING_GOLD)
	assert_eq(Balance.economy_int("gold_per_round", -1), RunEconomy.GOLD_PER_ROUND)
	assert_eq(Balance.economy_int("gold_per_win", -1), RunEconomy.GOLD_PER_WIN)
	assert_eq(Balance.economy_int("interest_per_stack", -1), RunEconomy.INTEREST_PER_STACK)
	assert_eq(Balance.economy_int("interest_cap", -1), RunEconomy.INTEREST_CAP)
	assert_eq(Balance.economy_int("reroll_cost", -1), RunEconomy.REROLL_COST)
	assert_eq(Balance.economy_int("sell_refund_floor", -1), RunEconomy.SELL_REFUND)
	assert_eq(Balance.economy_int("merge_copies", -1), RunEconomy.MERGE_COPIES)
	for star in [1, 2, 3]:
		assert_eq(
			Balance.sell_refund_multiplier(star, -1),
			int(RunEconomy.SELL_REFUND_MULTIPLIER[star]),
			"sell_refund_multiplier.%d 与常量一致" % star
		)
	assert_eq(Balance.economy_int("starting_hearts", -1), RunEconomy.STARTING_HEARTS)
	assert_eq(Balance.economy_int("shop_slot_count", -1), RunEconomy.SHOP_SLOT_COUNT)
	assert_eq(Balance.economy_int("bench_slot_count", -1), RunEconomy.BENCH_SLOT_COUNT)


func test_rarity_price_table_matches_economy_api() -> void:
	assert_eq(Balance.rarity_price("common", -1), RunEconomy.price_for_rarity("common"))
	assert_eq(Balance.rarity_price("uncommon", -1), RunEconomy.price_for_rarity("uncommon"))
	assert_eq(Balance.rarity_price("rare", -1), RunEconomy.price_for_rarity("rare"))
	assert_eq(RunEconomy.price_for_rarity("common"), 1)
	assert_eq(RunEconomy.price_for_rarity("uncommon"), 2)
	assert_eq(RunEconomy.price_for_rarity("rare"), 3)


func test_interest_math_still_reads_the_table() -> void:
	assert_eq(RunEconomy.interest_for_gold(0), 0)
	assert_eq(RunEconomy.interest_for_gold(4), 0)
	assert_eq(RunEconomy.interest_for_gold(5), 1)
	assert_eq(RunEconomy.interest_for_gold(25), 5)
	assert_eq(RunEconomy.interest_for_gold(99), 5, "利息仍有上限")


func test_final_stat_applies_star_multiplier_in_order() -> void:
	## 基底 × 星级 × 稀有度 × 全局 × 其它：表里稀有度/全局都是 1.0，所以只看星级。
	assert_almost_eq(Balance.final_stat(10.0, 1, "common"), 10.0, 0.0001, "1★ = ×1")
	assert_almost_eq(Balance.final_stat(10.0, 2, "common"), 19.0, 0.0001, "2★ = ×1.9")
	assert_almost_eq(Balance.final_stat(10.0, 3, "common"), 42.0, 0.0001, "3★ = ×4.2")


func test_final_stat_is_commutative_over_extra_multiplier() -> void:
	var base := Balance.final_stat(10.0, 2, "rare")
	assert_almost_eq(Balance.final_stat(10.0, 2, "rare", 2.0), base * 2.0, 0.0001)
	assert_almost_eq(Balance.final_stat(10.0, 2, "rare", 1.0), base, 0.0001)


func test_final_stat_clamps_star_outside_range() -> void:
	assert_almost_eq(Balance.final_stat(10.0, 0, "common"), 10.0, 0.0001, "0★ 按 1★ 算")
	assert_almost_eq(Balance.final_stat(10.0, 9, "common"), 42.0, 0.0001, "超出按 3★ 算")


func test_run_loop_star_multiplier_comes_from_the_table() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	assert_almost_eq(run._star_multiplier(1), 1.0, 0.0001)
	assert_almost_eq(run._star_multiplier(2), 1.9, 0.0001)
	assert_almost_eq(run._star_multiplier(3), 4.2, 0.0001)


func test_missing_table_falls_back_to_constants() -> void:
	## 缺文件 / 缺字段：不崩、不静默改数，退回常量并给出同样的值。
	Balance.override_tables({}, {})
	assert_eq(Balance.economy_int("gold_per_round", RunEconomy.GOLD_PER_ROUND), 6)
	assert_eq(RunEconomy.merge_copies(), RunEconomy.MERGE_COPIES, "缺表回退 2 合 1")
	assert_eq(RunEconomy.sell_refund_multiplier(3), 2, "缺表回退 3★ 回收 2 份")
	assert_lt(RunEconomy.sell_refund(3, 3), 3 * RunEconomy.merge_cost_copies(3), "卖价低于成本")
	assert_eq(Balance.economy_int("bench_slot_count", RunEconomy.BENCH_SLOT_COUNT), 8)
	assert_almost_eq(Balance.star_multiplier(2), 1.9, 0.0001)
	assert_almost_eq(Balance.rarity_multiplier("rare"), 1.0, 0.0001)
	assert_almost_eq(Balance.global_multiplier(), 1.0, 0.0001)
	assert_almost_eq(Balance.final_stat(10.0, 3, "common"), 42.0, 0.0001)
	assert_eq(Balance.rarity_price("rare", 3), 3, "缺 rarity_price 表时回退调用方兜底")
	assert_eq(Balance.economy_int("no_such_field", 7), 7, "未知字段返回调用方兜底")


func test_partial_table_only_overrides_present_fields() -> void:
	Balance.override_tables({"gold_per_round": 9}, {"star_multiplier": {"2": 2.5}})
	assert_eq(Balance.economy_int("gold_per_round", RunEconomy.GOLD_PER_ROUND), 9)
	assert_eq(Balance.economy_int("starting_gold", RunEconomy.STARTING_GOLD), 10, "缺字段回退常量")
	assert_almost_eq(Balance.star_multiplier(2), 2.5, 0.0001)
	assert_almost_eq(Balance.star_multiplier(3), 4.2, 0.0001, "缺的星级回退兜底")


func test_scaled_hp_in_battle_follows_final_stat() -> void:
	## 开战落位用同一套乘区：3★ 的血量 = round(基底 × 4.2)，不是另算一份。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	if not run.shop_event_resolved():
		assert_true(run.skip_shop_event())
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
	assert_true(run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_not_null(unit)
	var def := catalog.get_unit("hamster_cheek")
	var want := maxi(
		1,
		int(
			round(
				Balance.final_stat(
					float(int(def.get("hp", 1))), 3, str(def.get("rarity", "common"))
				)
			)
		)
	)
	assert_eq(unit.max_hp, want)
	assert_eq(unit.max_hp, maxi(1, int(round(float(int(def.get("hp", 1))) * 4.2))))
