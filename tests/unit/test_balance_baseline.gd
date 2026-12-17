extends GutTest

## 平衡基线：stage_1（24 只商店池 · 6 回合 / 6 胜）seeds 1..40 固定策略，逐字节对齐入库 CSV。
## 改 stage_1 任何数字（敌阵 / 权重 / 心数）都会让本测试红。

const Runner := preload("res://scripts/balance_probe_runner.gd")
const FIXTURE_DIR := "res://tests/fixtures/balance"
const STAGE_ID := "stage_1"


func test_stage_1_seed1_40_matches_baseline_csv() -> void:
	var rows: Array = Runner.run_seeds(STAGE_ID, 40, 6, 1)
	var summary: Array = Runner.summarize(rows, 6)
	assert_eq(
		Runner.per_run_csv(rows),
		FileAccess.get_file_as_string(FIXTURE_DIR + "/stage_1_seed1_40.csv"),
		"stage_1 每局明细必须与入库基线逐字节一致"
	)
	assert_eq(
		Runner.summary_csv(summary),
		FileAccess.get_file_as_string(FIXTURE_DIR + "/stage_1_seed1_40_summary.csv"),
		"stage_1 回合汇总必须与入库基线逐字节一致"
	)
