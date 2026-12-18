extends GutTest

## balance_probe 事件策略（--event-policy=skip|accept|random）：
## 默认 skip 与历史基线一致；accept 扣 accept_cost 并真实触发事件效果（金不够退回跳过，事件有终态）；
## random 用独立派生 seed，同 seed 两次一致；非法策略报错且不跑局。

const Runner := preload("res://scripts/balance_probe_runner.gd")
const FIXTURE_DIR := "res://tests/fixtures/balance"
const STAGE_ID := "stage_1"
const ROUNDS := 6
const SMALL_LIMIT := 6
## data/balance/README.md 的 R2~R6 验收带（无带队人）。
const BANDS := {
	2: [0.45, 0.70],
	3: [0.40, 0.62],
	4: [0.38, 0.62],
	5: [0.35, 0.60],
	6: [0.40, 0.62],
}


func _loop(seed_value: int = 7) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	return run


func test_event_policy_whitelist() -> void:
	for policy in ["skip", "accept", "random"]:
		assert_true(Runner.is_valid_event_policy(policy), "%s 应合法" % policy)
	for policy in ["", "always", "SKIP", "bogus"]:
		assert_false(Runner.is_valid_event_policy(policy), "%s 应非法" % policy)


func test_invalid_policy_pushes_error_and_runs_nothing() -> void:
	var rows: Array = Runner.run_seeds(STAGE_ID, 1, ROUNDS, 1, "", "bogus")
	assert_push_error("未知 --event-policy=bogus")
	assert_eq(rows, [], "非法策略直接报错返回空，不静默退回 skip")


func test_default_policy_is_skip_and_matches_explicit_skip() -> void:
	var default_rows: Array = Runner.run_seeds(STAGE_ID, SMALL_LIMIT, ROUNDS, 1)
	var skip_rows: Array = Runner.run_seeds(STAGE_ID, SMALL_LIMIT, ROUNDS, 1, "", "skip")
	assert_eq(Runner.per_run_csv(skip_rows), Runner.per_run_csv(default_rows), "缺省策略 = skip，逐字节一致")


func test_accept_policy_matches_fixture_summary() -> void:
	var rows: Array = Runner.run_seeds(STAGE_ID, 40, ROUNDS, 1, "", "accept")
	assert_eq(
		Runner.summary_csv(Runner.summarize(rows, ROUNDS)),
		FileAccess.get_file_as_string(FIXTURE_DIR + "/stage_1_seed1_40_accept_summary.csv"),
		"accept 策略 40 局汇总与入库基线逐字节一致"
	)


func test_random_policy_matches_fixture_summary() -> void:
	var rows: Array = Runner.run_seeds(STAGE_ID, 40, ROUNDS, 1, "", "random")
	assert_eq(
		Runner.summary_csv(Runner.summarize(rows, ROUNDS)),
		FileAccess.get_file_as_string(FIXTURE_DIR + "/stage_1_seed1_40_random_summary.csv"),
		"random 策略 40 局汇总与入库基线逐字节一致"
	)


func test_random_policy_is_deterministic_per_seed() -> void:
	var first: Array = Runner.run_seeds(STAGE_ID, SMALL_LIMIT, ROUNDS, 1, "", "random")
	var second: Array = Runner.run_seeds(STAGE_ID, SMALL_LIMIT, ROUNDS, 1, "", "random")
	assert_eq(Runner.per_run_csv(second), Runner.per_run_csv(first), "同 seed 两次 random 结果必须一致")


func test_accept_and_random_differ_from_skip() -> void:
	var limit := 10
	var skip_csv := Runner.per_run_csv(Runner.run_seeds(STAGE_ID, limit, ROUNDS, 1, "", "skip"))
	var accept_csv := Runner.per_run_csv(Runner.run_seeds(STAGE_ID, limit, ROUNDS, 1, "", "accept"))
	var random_csv := Runner.per_run_csv(Runner.run_seeds(STAGE_ID, limit, ROUNDS, 1, "", "random"))
	assert_ne(accept_csv, skip_csv, "accept 真的改动局内结果（事件效果生效）")
	assert_ne(random_csv, skip_csv, "random 会接受一部分事件")


func test_accept_and_random_fixture_summaries_stay_in_bands() -> void:
	for policy in ["accept", "random"]:
		var path := "%s/stage_1_seed1_40_%s_summary.csv" % [FIXTURE_DIR, policy]
		var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
		assert_eq(lines[0], "round,games,win_rate,avg_power_ratio")
		for i in range(1, lines.size()):
			var cols := str(lines[i]).split(",")
			var round_index := int(cols[0])
			var win_rate := float(cols[2])
			if not BANDS.has(round_index):
				continue
			var band: Array = BANDS[round_index]
			assert_true(
				win_rate >= float(band[0]) - 0.0001 and win_rate <= float(band[1]) + 0.0001,
				(
					"%s R%d 胜率 %.3f 应在验收带 %.2f~%.2f"
					% [policy, round_index, win_rate, float(band[0]), float(band[1])]
				)
			)


func test_accept_policy_pays_cost_and_triggers_shower() -> void:
	var run := _loop()
	run.debug("force_shop_event", {"id": "shower"})
	var gold_before := int(run.snapshot()["gold"])
	Runner.resolve_shop_event(run, "accept", 7, 1)
	assert_eq(int(run.snapshot()["gold"]), gold_before - 1, "accept 扣 accept_cost 1 金")
	assert_eq(str(run.shop_event().get("state", "")), "accepted")
	assert_true(bool(run.snapshot().get("event_applied", false)))
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.has_status("wet"), "接受阵雨后我方开局带湿")
	assert_true(
		str(run.snapshot().get("battle_notice", "")).contains("阵雨"), "开战提示来自事件数据 battle_notice"
	)
	assert_true(run._pending_battle_flags.is_empty(), "事件旗标开战时消费完，不残留到下一场")


func test_accept_policy_triggers_box_delivery_and_treat_sale() -> void:
	var box_run := _loop()
	box_run.debug("force_shop_event", {"id": "box_delivery"})
	Runner.resolve_shop_event(box_run, "accept", 7, 1)
	var has_old_box := false
	for offer in box_run.shop_offers():
		if str(offer.get("item_id", "")) == "old_box":
			has_old_box = true
	assert_true(has_old_box, "接受纸箱到货后货架出现旧纸箱")
	var sale_run := _loop()
	sale_run.debug("force_shop_event", {"id": "treat_sale"})
	Runner.resolve_shop_event(sale_run, "accept", 7, 1)
	assert_eq(sale_run.shop_price_modifier_for_unit("hamster_cheek"), -1, "小鱼干打折：贪吃单位本回合减 1 金")
	assert_eq(sale_run.shop_price_modifier_for_unit("otter_towel"), 0, "非贪吃单位不减价")


func test_accept_policy_skips_when_gold_is_short() -> void:
	var run := _loop()
	run.debug("force_shop_event", {"id": "shower"})
	run.debug("set_gold", {"amount": 0})
	Runner.resolve_shop_event(run, "accept", 7, 1)
	assert_eq(int(run.snapshot()["gold"]), 0)
	assert_eq(str(run.shop_event().get("state", "")), "skipped", "金不够时退回跳过，事件必须有终态")
	assert_true(run.shop_event_resolved())
	assert_true(run.go_to_lineup(), "买不起也能离开商店")


func test_random_policy_mixes_accept_and_skip() -> void:
	var seen: Dictionary = {}
	for seed_value in range(1, 21):
		for round_number in range(1, ROUNDS + 1):
			var run := _loop(seed_value)
			run.debug("force_shop_event", {"id": "shower"})
			Runner.resolve_shop_event(run, "random", seed_value, round_number)
			seen[str(run.shop_event().get("state", ""))] = true
	assert_true(seen.has("accepted"), "random 会接受")
	assert_true(seen.has("skipped"), "random 会跳过")
