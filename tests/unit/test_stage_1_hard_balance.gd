extends GutTest

## 平衡基线：stage_1_hard（可选困难关 · 6 回合 / 5 心 / 3 事件）seeds 1..40 固定策略，
## 逐字节对齐入库 CSV（skip 每局明细 + 回合汇总；accept / random 汇总）。
## 验收带（无带队人 · 困难关温和版）：R2~R3 略低于普通关，R4~R6 中后期 0.30~0.55。

const Runner := preload("res://scripts/balance_probe_runner.gd")
const FIXTURE_DIR := "res://tests/fixtures/balance"
const STAGE_ID := "stage_1_hard"
const ROUNDS := 6
const BANDS := {
	1: [0.90, 1.00],
	2: [0.45, 0.70],
	3: [0.35, 0.62],
	4: [0.30, 0.55],
	5: [0.30, 0.55],
	6: [0.30, 0.55],
}


func test_stage_1_hard_seed1_40_skip_matches_baseline_csv() -> void:
	var rows: Array = Runner.run_seeds(STAGE_ID, 40, ROUNDS, 1)
	assert_eq(
		Runner.per_run_csv(rows),
		FileAccess.get_file_as_string(FIXTURE_DIR + "/stage_1_hard_seed1_40.csv"),
		"stage_1_hard 每局明细必须与入库基线逐字节一致"
	)
	assert_eq(
		Runner.summary_csv(Runner.summarize(rows, ROUNDS)),
		FileAccess.get_file_as_string(FIXTURE_DIR + "/stage_1_hard_seed1_40_summary.csv"),
		"stage_1_hard skip 回合汇总必须与入库基线逐字节一致"
	)


func test_stage_1_hard_accept_and_random_match_fixture_summaries() -> void:
	for policy in ["accept", "random"]:
		var rows: Array = Runner.run_seeds(STAGE_ID, 40, ROUNDS, 1, "", str(policy))
		assert_eq(
			Runner.summary_csv(Runner.summarize(rows, ROUNDS)),
			FileAccess.get_file_as_string(
				FIXTURE_DIR + "/stage_1_hard_seed1_40_%s_summary.csv" % str(policy)
			),
			"stage_1_hard %s 汇总必须与入库基线逐字节一致" % str(policy)
		)


func test_stage_1_hard_fixture_summaries_stay_in_bands() -> void:
	for policy in ["", "accept", "random"]:
		var file_name := "stage_1_hard_seed1_40_summary.csv"
		if str(policy) != "":
			file_name = "stage_1_hard_seed1_40_%s_summary.csv" % str(policy)
		var lines := (
			FileAccess.get_file_as_string(FIXTURE_DIR + "/" + file_name).strip_edges().split("\n")
		)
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
					"stage_1_hard %s R%d 胜率 %.3f 应在验收带 %.2f~%.2f"
					% [
						"skip" if str(policy) == "" else str(policy),
						round_index,
						win_rate,
						float(band[0]),
						float(band[1]),
					]
				)
			)
