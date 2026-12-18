extends SceneTree

## 平衡探针：跑 N 局 × 关卡回合数的固定策略，打印 / 落盘两张表，用来证明「改系数前后
## 没有数值漂移」。默认回合数跟关卡 rounds.length（--rounds= 可显式覆盖）。
##
## 用法：
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --limit=5
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --out=/tmp/probe.csv
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --stage=stage_1
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --leader=bath_lifeguard
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --event-policy=accept
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --event-policy=random
##
## stdout 两张 CSV 块（供脚本抓取）：
##   ## per-run / seed,round,win,my_power,enemy_power
##   ## summary / round,win_rate,avg_power_ratio
## 同时写 <out>（每局明细）与 <out 去掉 .csv>_summary.csv（回合汇总）。
##
## 策略固定：货架从第一格起买得起就买，买完一键上阵，场上有人就开战、打到底。
## 事件策略 --event-policy=skip|accept|random（默认 skip，输出与历史基线逐字节一致）：
##   skip 一律跳过；accept 一律接受（扣 accept_cost，金不够退回跳过）；
##   random 由独立派生 rng 每回合决定接不接受（同 seed 两次一致）。
## 同 seed 走同一串 rng 调用，所以结果可完全复现。

const Runner := preload("res://scripts/balance_probe_runner.gd")
const DEFAULT_OUT := "/Users/work/loaf-line-artifacts/balance/probe.csv"
const DEFAULT_LIMIT := 40
## 0 = 跟关卡 rounds.length 走（stage_1 当前 6 回合）
const DEFAULT_ROUNDS := 0
const DEFAULT_EVENT_POLICY := "skip"

var _limit := DEFAULT_LIMIT
var _rounds := DEFAULT_ROUNDS
var _seed_start := 1
var _out := DEFAULT_OUT
var _stage := "stage_1"
var _leader := ""
var _event_policy := DEFAULT_EVENT_POLICY


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--limit="):
			_limit = maxi(1, int(arg.substr("--limit=".length())))
		elif arg.begins_with("--rounds="):
			_rounds = maxi(1, int(arg.substr("--rounds=".length())))
		elif arg.begins_with("--seed-start="):
			_seed_start = maxi(1, int(arg.substr("--seed-start=".length())))
		elif arg.begins_with("--out="):
			_out = arg.substr("--out=".length())
		elif arg.begins_with("--stage="):
			_stage = arg.substr("--stage=".length())
		elif arg.begins_with("--leader="):
			_leader = arg.substr("--leader=".length())
		elif arg.begins_with("--event-policy="):
			_event_policy = arg.substr("--event-policy=".length())

	if not Runner.is_valid_event_policy(_event_policy):
		push_error("[probe] 未知 --event-policy=%s（只支持 skip|accept|random）" % _event_policy)
		print("[probe] invalid --event-policy: ", _event_policy)
		quit(1)
		return

	if _rounds <= 0:
		_rounds = _stage_round_cap(_stage)

	var rows: Array = Runner.run_seeds(_stage, _limit, _rounds, _seed_start, _leader, _event_policy)
	var summary: Array = Runner.summarize(rows, _rounds)
	Runner.print_table(rows, summary)
	_write_files(rows, summary)
	quit(0)


func _stage_round_cap(stage_id: String) -> int:
	## 不写死回合数：关长度 = 关卡数据 rounds.length。
	var tables := StageTables.new()
	tables.load_stage(StageCatalog.new().load_run_stage(stage_id))
	return maxi(1, tables.round_cap())


func _write_files(rows: Array, summary: Array) -> void:
	var dir := _out.get_base_dir()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	_save(_out, Runner.per_run_csv(rows))
	var summary_path := _out.replace(".csv", "_summary.csv")
	if summary_path == _out:
		summary_path += "_summary.csv"
	_save(summary_path, Runner.summary_csv(summary))


func _save(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("写不了 %s" % path)
		return
	file.store_string(text)
	file.close()
	print("[probe] wrote ", path)
