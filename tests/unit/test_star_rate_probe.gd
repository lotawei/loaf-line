extends GutTest

## 3★ 达成率探针（scripts/star_rate_probe.gd）：
## ① 统计口径正确（场上 + 备战席的 2★ / 3★ 计数、汇总公式、重抽计数）；
## ② 当前配置（stage_1 · 24 池 · 2 合 1 · 6 回合 / 6 胜 / 5 心）满足 M2.2 硬指标 3★ 出现率 ≥30%。
## 当前基线（seed 1~40，skip，无带队人）：3★ 出现率 0.900（36/40），人均峰值 3★ 1.725、2★ 7.750；
## seed 1~80 = 0.888；320 局（无带队人 + 3 位带队人 × seed 1~40 / 41~80）= 0.797（255/320）。

const Probe := preload("res://scripts/star_rate_probe.gd")
const STAGE_ID := "stage_1"
const M2_STAR3_FLOOR := 0.30
const BASELINE_STAR3_RATE_40 := 0.9


func _loop(seed_value: int = 7) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog, STAGE_ID)
	run.start_run(seed_value)
	return run


func _assert_stat_shape(row: Dictionary) -> void:
	for key in [
		"seed",
		"policy",
		"leader",
		"cleared",
		"rounds",
		"wins",
		"lives_lost",
		"appeared_2star",
		"appeared_3star",
		"peak_2star",
		"peak_3star",
		"max_star",
		"first_2star_round",
		"first_3star_round",
		"rerolls",
		"reroll_gold",
	]:
		assert_true(row.has(key), "每局统计缺字段 %s" % key)
	assert_eq(int(row["appeared_3star"]), 1 if int(row["peak_3star"]) > 0 else 0)
	assert_eq(int(row["appeared_2star"]), 1 if int(row["peak_2star"]) > 0 else 0)
	assert_true(int(row["rounds"]) >= int(row["wins"]), "到达回合数不能小于胜场")
	if int(row["cleared"]) == 1:
		assert_eq(int(row["wins"]), 6, "通关 = 6 胜")
		assert_lt(int(row["lives_lost"]), 5, "通关时心没掉光")
	else:
		assert_eq(int(row["lives_lost"]), 5, "失败 = 5 心掉光")
	if int(row["appeared_3star"]) == 1:
		assert_between(int(row["first_3star_round"]), 1, int(row["rounds"]))
		assert_between(int(row["max_star"]), 3, 3)
	else:
		assert_eq(int(row["first_3star_round"]), 0)
		assert_lt(int(row["max_star"]), 3)


func test_reroll_policy_whitelist() -> void:
	assert_true(Probe.is_valid_reroll_policy("none"))
	assert_true(Probe.is_valid_reroll_policy("spend"))
	for policy in ["", "always", "smart", "SPEND"]:
		assert_false(Probe.is_valid_reroll_policy(policy), "%s 应非法" % policy)


func test_invalid_policies_push_error_and_run_nothing() -> void:
	assert_eq(Probe.run_star_seeds(STAGE_ID, 1, 1, "", "bogus"), [])
	assert_push_error("未知 --event-policy=bogus")
	assert_eq(Probe.run_star_seeds(STAGE_ID, 1, 1, "", "skip", "bogus"), [])
	assert_push_error("未知 --reroll-policy=bogus")


func test_star_counts_reads_field_and_bench() -> void:
	var run := _loop()
	## 场上 1 只 2★，备战席 1 只 2★ + 1 只 3★ + 1 只 1★（不同名非同星，不会自动合并）。
	assert_true(run.debug("add_bench", {"unit_id": "possum_flop", "star": 2, "skip_merge": true}))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2, "skip_merge": true}))
	assert_true(run.debug("add_bench", {"unit_id": "mole_blur", "star": 3, "skip_merge": true}))
	assert_true(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true}))
	assert_eq(Probe._star_counts(run), [2, 1, 3], "2★ 两只（场上一 + 备战一）、3★ 一只、最高 3★")


func test_star_counts_ignores_loose_items() -> void:
	var run := _loop()
	assert_true(run.debug("add_bench", {"unit_id": "possum_flop", "star": 1, "skip_merge": true}))
	## 纯饰品不是棋子：unit_id 为空，不应计入星级分布。
	(
		run
		. _bench
		. append(
			{
				"unit_id": "",
				"star": 0,
				"uid": 9999,
				"item_id": "old_box",
				"bandage": false,
				"mood_fed": false,
				"mood_yawned": false,
			}
		)
	)
	assert_eq(Probe._star_counts(run), [0, 0, 1])


func test_run_star_seeds_is_deterministic_and_internally_consistent() -> void:
	var first: Array = Probe.run_star_seeds(STAGE_ID, 4, 1)
	var second: Array = Probe.run_star_seeds(STAGE_ID, 4, 1)
	assert_eq(Probe.per_run_csv(second), Probe.per_run_csv(first), "同 seed 两次输出逐字节一致")
	assert_eq(first.size(), 4)
	for row in first:
		_assert_stat_shape(row)
		assert_eq(int(row["rerolls"]), 0, "默认 reroll-policy=none：探针不重抽")
		assert_eq(int(row["reroll_gold"]), 0)


func test_policy_and_leader_are_echoed_in_rows() -> void:
	var rows: Array = Probe.run_star_seeds(STAGE_ID, 2, 41, "park_ranger", "accept")
	assert_eq(rows.size(), 2)
	for row in rows:
		_assert_stat_shape(row)
		assert_eq(str(row["policy"]), "accept")
		assert_eq(str(row["leader"]), "park_ranger")
	assert_eq(int(rows[0]["seed"]), 41, "seed-start 起点生效")
	assert_eq(int(rows[1]["seed"]), 42)


func test_spend_policy_counts_rerolls_and_gold() -> void:
	var rows: Array = Probe.run_star_seeds(STAGE_ID, 3, 1, "", "skip", "spend")
	assert_eq(rows.size(), 3)
	var cost := RunEconomy.reroll_cost()
	for row in rows:
		_assert_stat_shape(row)
		assert_gt(int(row["rerolls"]), 0, "spend 策略会重抽")
		assert_eq(int(row["reroll_gold"]), int(row["rerolls"]) * cost, "重抽金币 = 次数 × 单价")


func test_summarize_math() -> void:
	var stats: Array = [
		{
			"peak_3star": 2,
			"peak_2star": 3,
			"appeared_3star": 1,
			"appeared_2star": 1,
			"rounds": 6,
			"wins": 6,
			"cleared": 1,
			"rerolls": 1,
			"reroll_gold": 1,
			"first_3star_round": 4,
		},
		{
			"peak_3star": 0,
			"peak_2star": 5,
			"appeared_3star": 0,
			"appeared_2star": 1,
			"rounds": 8,
			"wins": 4,
			"cleared": 0,
			"rerolls": 3,
			"reroll_gold": 3,
			"first_3star_round": 0,
		},
	]
	var summary: Dictionary = Probe.summarize(stats)
	assert_eq(int(summary["games"]), 2)
	assert_almost_eq(float(summary["star3_rate"]), 0.5, 0.0001)
	assert_almost_eq(float(summary["star2_rate"]), 1.0, 0.0001)
	assert_almost_eq(float(summary["avg_star3"]), 1.0, 0.0001)
	assert_almost_eq(float(summary["avg_star2"]), 4.0, 0.0001)
	assert_almost_eq(float(summary["avg_rounds"]), 7.0, 0.0001)
	assert_almost_eq(float(summary["avg_wins"]), 5.0, 0.0001)
	assert_almost_eq(float(summary["clear_rate"]), 0.5, 0.0001)
	assert_almost_eq(float(summary["avg_rerolls"]), 2.0, 0.0001)
	assert_eq(summary["first_3star_by_round"], {4: 1})


func test_current_config_meets_m2_star3_rate() -> void:
	## M2.2 硬指标：一局中出现至少一只 3★ 棋子的比例 ≥30%（40 局 seed 1~40，skip，无带队人）。
	var stats: Array = Probe.run_star_seeds(STAGE_ID, 40, 1)
	var summary: Dictionary = Probe.summarize(stats)
	assert_true(
		float(summary["star3_rate"]) >= M2_STAR3_FLOOR,
		"3★ 出现率 %.3f 必须 ≥ %.2f" % [float(summary["star3_rate"]), M2_STAR3_FLOOR]
	)
	assert_almost_eq(
		float(summary["star3_rate"]),
		BASELINE_STAR3_RATE_40,
		0.0001,
		"当前基线 3★ 出现率 36/40 = 0.900（改平衡数据后请同步 data/balance/README.md 与本常量）"
	)
	assert_almost_eq(float(summary["star2_rate"]), 1.0, 0.0001, "当前配置每局都出 2★")
	assert_gt(float(summary["avg_star2"]), float(summary["avg_star3"]), "2★ 是 3★ 的垫脚石")
	for row in stats:
		_assert_stat_shape(row)
