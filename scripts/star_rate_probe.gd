extends SceneTree

## 3★ 达成率探针（M2.2 硬指标：3★ 出现率 ≥30%）：
## 每局完整打到通关（RUN_CLEAR）或失败（RUN_OVER），统计每局是否出现 ≥2★ / ≥3★、
## 峰值 2★ / 3★ 棋子数、最高星、达成回合、到达回合 / 胜场、重抽次数与金币开销。
##
## 跑局策略与 scripts/balance_probe_runner.gd 完全同源：同样的 skip/accept/random 事件策略、
## 同样的「从第一格起买得起就买 → auto_place_best → go_to_lineup → 打到底」；
## 区别只有两处：① 不按关卡回合数截断，一路打到胜/败；② 额外扫描棋盘 + 备战席的星级分布。
##
## 用法：
##   "$GODOT_BIN" --headless --path . -s scripts/star_rate_probe.gd
##   "$GODOT_BIN" --headless --path . -s scripts/star_rate_probe.gd -- --limit=40 --seed-start=1
##   "$GODOT_BIN" --headless --path . -s scripts/star_rate_probe.gd -- --event-policy=accept
##   "$GODOT_BIN" --headless --path . -s scripts/star_rate_probe.gd -- --leader=park_ranger
##   "$GODOT_BIN" --headless --path . -s scripts/star_rate_probe.gd -- --out=/tmp/star.csv
##   "$GODOT_BIN" --headless --path . -s scripts/star_rate_probe.gd -- --reroll-policy=spend
##
## --reroll-policy=none（默认，与 balance_probe 完全一致，不重抽）| spend（买完继续重抽把金花光，
## 用来量化「重抽次数 / 重抽金币开销」这条杠杆；同 seed 仍确定）。
##
## stdout：## per-run（每局一行）、## summary（汇总一行）、## by-round（首次达成回合分布）。
## 落盘：<out> 每局明细 + <out 去掉 .csv>_summary.csv 汇总（默认 /Users/work/loaf-line-artifacts/star-rate/star_rate_probe.csv）。
## 同 seed / 同策略 / 同带队人 → 两次输出逐字节一致。

const Runner := preload("res://scripts/balance_probe_runner.gd")
const DEFAULT_OUT := "/Users/work/loaf-line-artifacts/star-rate/star_rate_probe.csv"
const DEFAULT_LIMIT := 40
const DEFAULT_EVENT_POLICY := "skip"
const DEFAULT_REROLL_POLICY := "none"
const REROLL_POLICIES := ["none", "spend"]
const PER_RUN_HEADER := (
	"seed,policy,leader,cleared,rounds,wins,lives_lost,appeared_2star,appeared_3star,"
	+ "peak_2star,peak_3star,max_star,first_2star_round,first_3star_round,rerolls,reroll_gold"
)
const SUMMARY_HEADER := (
	"games,star3_rate,star2_rate,avg_star3,avg_star2,avg_rounds,avg_wins,clear_rate,"
	+ "avg_rerolls,avg_reroll_gold"
)
## 败场推进超过关卡回合数时仍要往下打（最多打到心耗尽）：给个硬上限防死循环。
const MAX_ROUNDS_PER_RUN := 32

var _limit := DEFAULT_LIMIT
var _seed_start := 1
var _out := DEFAULT_OUT
var _stage := "stage_1"
var _leader := ""
var _event_policy := DEFAULT_EVENT_POLICY
var _reroll_policy := DEFAULT_REROLL_POLICY


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--limit="):
			_limit = maxi(1, int(arg.substr("--limit=".length())))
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
		elif arg.begins_with("--reroll-policy="):
			_reroll_policy = arg.substr("--reroll-policy=".length())

	if not Runner.is_valid_event_policy(_event_policy):
		push_error("[star-probe] 未知 --event-policy=%s（只支持 skip|accept|random）" % _event_policy)
		print("[star-probe] invalid --event-policy: ", _event_policy)
		quit(1)
		return
	if not is_valid_reroll_policy(_reroll_policy):
		push_error("[star-probe] 未知 --reroll-policy=%s（只支持 none|spend）" % _reroll_policy)
		print("[star-probe] invalid --reroll-policy: ", _reroll_policy)
		quit(1)
		return

	var stats: Array = run_star_seeds(
		_stage, _limit, _seed_start, _leader, _event_policy, _reroll_policy
	)
	var summary: Dictionary = summarize(stats)
	print_tables(stats, summary)
	_write_files(stats, summary)
	quit(0)


## —— 跑局：完整打到 RUN_CLEAR / RUN_OVER，逐回合扫描星级 ——
static func is_valid_reroll_policy(policy: String) -> bool:
	return policy in REROLL_POLICIES


static func run_star_seeds(
	stage_id: String,
	limit: int,
	seed_start: int,
	leader_id: String = "",
	event_policy: String = "skip",
	reroll_policy: String = "none"
) -> Array:
	if not Runner.is_valid_event_policy(event_policy):
		push_error("star_rate_probe: 未知 --event-policy=%s（只支持 skip|accept|random）" % event_policy)
		return []
	if not is_valid_reroll_policy(reroll_policy):
		push_error("star_rate_probe: 未知 --reroll-policy=%s（只支持 none|spend）" % reroll_policy)
		return []
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var out: Array = []
	for i in limit:
		out.append(
			_play_full_run(
				catalog, stage_id, seed_start + i, leader_id, event_policy, reroll_policy
			)
		)
	return out


static func _play_full_run(
	catalog: UnitCatalog,
	stage_id: String,
	seed_value: int,
	leader_id: String,
	event_policy: String,
	reroll_policy: String = "none"
) -> Dictionary:
	var run := RunLoop.new(catalog, stage_id)
	run.start_run(seed_value)
	if leader_id != "":
		run.apply_leader(leader_id)
	var heart_max := int(run.snapshot().get("max_hearts", 1))
	var guard := 0
	var rounds_played := 0
	var start_gold_sum := 0
	var start_gold_rounds := 0
	var peak2 := 0
	var peak3 := 0
	var max_star := 0
	var first2_round := 0
	var first3_round := 0
	var rerolls_total := 0
	var reroll_gold_total := 0
	while guard < MAX_ROUNDS_PER_RUN:
		guard += 1
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
			break
		if phase == RunLoop.Phase.SETTLE:
			run.return_to_shop()
			continue
		if phase != RunLoop.Phase.SHOP:
			break
		var round_no := int(run.snapshot()["round_index"])
		start_gold_sum += int(run.snapshot()["gold"])
		start_gold_rounds += 1
		var spent := _shop_phase(run, event_policy, seed_value, round_no, reroll_policy)
		rerolls_total += int(spent[0])
		reroll_gold_total += int(spent[1])
		## 买完 / 一键上阵 / 合成之后扫一次场上 + 备战席的星级分布。
		var counts := _star_counts(run)
		if counts[0] > peak2:
			peak2 = counts[0]
		if counts[1] > peak3:
			peak3 = counts[1]
		if counts[2] > max_star:
			max_star = counts[2]
		if first2_round == 0 and counts[0] > 0:
			first2_round = round_no
		if first3_round == 0 and counts[1] > 0:
			first3_round = round_no
		## _shop_phase 末尾已经 auto_place_best → go_to_lineup；没上成（场上无棋）直接收尾。
		if not run.can_begin_battle():
			break
		run.begin_battle()
		while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			run.step_battle()
		rounds_played += 1
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
			run.return_to_shop()
		elif (
			int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR
			and int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_OVER
		):
			break
	var final_phase := int(run.snapshot()["phase"])
	var snap := run.snapshot()
	var cleared := final_phase == RunLoop.Phase.RUN_CLEAR
	var hearts := int(snap.get("hearts", 0))
	var lives_lost := maxi(0, heart_max - hearts)
	return {
		"seed": seed_value,
		"policy": event_policy,
		"leader": leader_id,
		"cleared": 1 if cleared else 0,
		"rounds": rounds_played,
		"wins": int(snap.get("wins", 0)),
		"lives_lost": lives_lost,
		"appeared_2star": 1 if peak2 > 0 else 0,
		"appeared_3star": 1 if peak3 > 0 else 0,
		"peak_2star": peak2,
		"peak_3star": peak3,
		"max_star": max_star,
		"first_2star_round": first2_round,
		"first_3star_round": first3_round,
		"rerolls": rerolls_total,
		"reroll_gold": reroll_gold_total,
		"gold_at_round_start_avg":
		0.0 if start_gold_rounds == 0 else float(start_gold_sum) / float(start_gold_rounds),
	}


## 与 balance_probe_runner._shop_phase 同一套流程（resolve 事件 → 从第一格起买得起就买 →
## auto_place_best → go_to_lineup）；reroll_policy=spend 时买完再重抽把余金花光。
## 返回 [重抽次数, 重抽花掉的金]。
static func _shop_phase(
	run: RunLoop,
	event_policy: String,
	seed_value: int,
	round_number: int,
	reroll_policy: String = "none"
) -> Array:
	if not run.shop_event_resolved():
		Runner.resolve_shop_event(run, event_policy, seed_value, round_number)
	_buy_all(run)
	var rerolls := 0
	var reroll_gold := 0
	if reroll_policy == "spend":
		var cost := RunEconomy.reroll_cost()
		while int(run.snapshot()["gold"]) >= cost:
			if not run.reroll_shop():
				break
			rerolls += 1
			reroll_gold += cost
			_buy_all(run)
	run.auto_place_best()
	run.go_to_lineup()
	return [rerolls, reroll_gold]


static func _buy_all(run: RunLoop) -> void:
	## 买得起就买：每轮从第一格重新扫，卖出/冻结都不碰，保证同 seed 同路径。
	var bought := true
	while bought:
		bought = false
		for i in run.shop_offers().size():
			var offer: Dictionary = run.shop_offers()[i]
			var unit_id := str(offer.get("unit_id", ""))
			var item_id := str(offer.get("item_id", ""))
			if unit_id == "" and item_id == "":
				continue
			if bool(offer.get("sold", false)):
				continue
			if int(run.snapshot()["gold"]) < run.shop_price_for_offer(offer):
				continue
			if run.buy_shop_slot(i):
				bought = true
				break


## 返回 [2★ 数, 3★ 数, 最高星]：场上 + 备战席（纯饰品不是棋子，跳过）。
static func _star_counts(run: RunLoop) -> Array:
	var n2 := 0
	var n3 := 0
	var max_star := 0
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = run.field_piece(slot)
		if piece.is_empty():
			continue
		var star := int(piece.get("star", 1))
		if star >= 3:
			n3 += 1
		elif star == 2:
			n2 += 1
		if star > max_star:
			max_star = star
	for i in run.bench_count():
		var piece2: Dictionary = run.bench_piece(i)
		if str(piece2.get("unit_id", "")) == "":
			continue
		var star2 := int(piece2.get("star", 1))
		if star2 >= 3:
			n3 += 1
		elif star2 == 2:
			n2 += 1
		if star2 > max_star:
			max_star = star2
	return [n2, n3, max_star]


## —— 汇总 ——
static func summarize(stats: Array) -> Dictionary:
	var games := stats.size()
	var sum3 := 0
	var sum2 := 0
	var appeared3 := 0
	var appeared2 := 0
	var sum_rounds := 0
	var sum_wins := 0
	var cleared := 0
	var sum_rerolls := 0
	var sum_reroll_gold := 0
	var by_round: Dictionary = {}
	for s in stats:
		sum3 += int(s["peak_3star"])
		sum2 += int(s["peak_2star"])
		appeared3 += int(s["appeared_3star"])
		appeared2 += int(s["appeared_2star"])
		sum_rounds += int(s["rounds"])
		sum_wins += int(s["wins"])
		cleared += int(s["cleared"])
		sum_rerolls += int(s["rerolls"])
		sum_reroll_gold += int(s["reroll_gold"])
		var fr := int(s["first_3star_round"])
		if fr > 0:
			by_round[fr] = int(by_round.get(fr, 0)) + 1
	var f := func(total: float, n: int) -> float: return 0.0 if n == 0 else total / float(n)
	return {
		"games": games,
		"star3_rate": f.call(float(appeared3), games),
		"star2_rate": f.call(float(appeared2), games),
		"avg_star3": f.call(float(sum3), games),
		"avg_star2": f.call(float(sum2), games),
		"avg_rounds": f.call(float(sum_rounds), games),
		"avg_wins": f.call(float(sum_wins), games),
		"clear_rate": f.call(float(cleared), games),
		"avg_rerolls": f.call(float(sum_rerolls), games),
		"avg_reroll_gold": f.call(float(sum_reroll_gold), games),
		"first_3star_by_round": by_round,
	}


static func print_tables(stats: Array, summary: Dictionary) -> void:
	print("## per-run")
	print(PER_RUN_HEADER)
	for s in stats:
		print(per_run_line(s))
	print("## summary")
	print(SUMMARY_HEADER)
	print(summary_line(summary))
	print("## by-round")
	print("first_3star_round,games")
	var keys: Array = summary["first_3star_by_round"].keys()
	keys.sort()
	for k in keys:
		print("%d,%d" % [int(k), int(summary["first_3star_by_round"][k])])


static func per_run_line(s: Dictionary) -> String:
	return (
		"%d,%s,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"
		% [
			int(s["seed"]),
			str(s["policy"]),
			str(s["leader"]),
			int(s["cleared"]),
			int(s["rounds"]),
			int(s["wins"]),
			int(s["lives_lost"]),
			int(s["appeared_2star"]),
			int(s["appeared_3star"]),
			int(s["peak_2star"]),
			int(s["peak_3star"]),
			int(s["max_star"]),
			int(s["first_2star_round"]),
			int(s["first_3star_round"]),
			int(s["rerolls"]),
			int(s["reroll_gold"]),
		]
	)


static func summary_line(summary: Dictionary) -> String:
	return (
		"%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f"
		% [
			int(summary["games"]),
			float(summary["star3_rate"]),
			float(summary["star2_rate"]),
			float(summary["avg_star3"]),
			float(summary["avg_star2"]),
			float(summary["avg_rounds"]),
			float(summary["avg_wins"]),
			float(summary["clear_rate"]),
			float(summary["avg_rerolls"]),
			float(summary["avg_reroll_gold"]),
		]
	)


static func per_run_csv(stats: Array) -> String:
	var lines := PackedStringArray([PER_RUN_HEADER])
	for s in stats:
		lines.append(per_run_line(s))
	return "\n".join(lines) + "\n"


static func summary_csv(summary: Dictionary) -> String:
	return "%s\n%s\n" % [SUMMARY_HEADER, summary_line(summary)]


func _write_files(stats: Array, summary: Dictionary) -> void:
	var dir := _out.get_base_dir()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	_save(_out, per_run_csv(stats))
	var summary_path := _out.replace(".csv", "_summary.csv")
	if summary_path == _out:
		summary_path += "_summary.csv"
	_save(summary_path, summary_csv(summary))


func _save(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("写不了 %s" % path)
		return
	file.store_string(text)
	file.close()
	print("[star-probe] wrote ", path)
