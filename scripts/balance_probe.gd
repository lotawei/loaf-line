extends SceneTree

## 平衡探针：跑 N 局 × 8 回合的固定策略，打印 / 落盘两张表，用来证明「改系数前后
## 没有数值漂移」。
##
## 用法：
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --limit=5
##   "$GODOT_BIN" --headless --path . -s scripts/balance_probe.gd -- --out=/tmp/probe.csv
##
## stdout 两张 CSV 块（供脚本抓取）：
##   ## per-run / seed,round,win,my_power,enemy_power
##   ## summary / round,win_rate,avg_power_ratio
## 同时写 <out>（每局明细）与 <out 去掉 .csv>_summary.csv（回合汇总）。
##
## 策略固定：事件一律跳过（不花钱），货架从第一格起买得起就买，买完一键上阵，
## 场上有人就开战、打到底。同 seed 走同一串 rng 调用，所以结果可完全复现。

const DEFAULT_OUT := "/Users/work/loaf-line-artifacts/balance/probe.csv"
const DEFAULT_LIMIT := 40
const DEFAULT_ROUNDS := 8

var _limit := DEFAULT_LIMIT
var _rounds := DEFAULT_ROUNDS
var _seed_start := 1
var _out := DEFAULT_OUT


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

	var catalog := UnitCatalog.new()
	catalog.load_all()
	var rows: Array = []
	for i in _limit:
		var seed_value := _seed_start + i
		rows.append_array(_play_run(catalog, seed_value))

	var summary := _summarize(rows, _rounds)
	_print_table(rows, summary)
	_write_files(rows, summary)
	quit(0)


func _play_run(catalog: UnitCatalog, seed_value: int) -> Array:
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	var rows: Array = []
	for round_index in _rounds:
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
			_shop_phase(run)
		if not run.can_begin_battle():
			break
		var my_power := _field_power(run, true)
		var enemy_power := _field_power(run, false)
		run.begin_battle()
		while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			run.step_battle()
		var won := bool(run.settle_info().get("won", false))
		(
			rows
			. append(
				{
					"seed": seed_value,
					"round": round_index + 1,
					"win": 1 if won else 0,
					"my_power": my_power,
					"enemy_power": enemy_power,
				}
			)
		)
		if int(run.snapshot()["phase"]) != RunLoop.Phase.SETTLE:
			break
		run.return_to_shop()
	return rows


func _shop_phase(run: RunLoop) -> void:
	if not run.shop_event_resolved():
		run.skip_shop_event()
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
	run.auto_place_best()
	run.go_to_lineup()


func _field_power(run: RunLoop, player_side: bool) -> float:
	var total := 0.0
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = (
			run.field_piece(slot) if player_side else run.enemy_field_piece(slot)
		)
		if piece.is_empty():
			continue
		total += run.piece_power(piece)
	return total


func _summarize(rows: Array, rounds: int) -> Array:
	var out: Array = []
	for round_index in rounds:
		var games := 0
		var wins := 0
		var ratio_sum := 0.0
		var ratio_count := 0
		for row in rows:
			if int(row["round"]) != round_index + 1:
				continue
			games += 1
			wins += int(row["win"])
			var enemy_power := float(row["enemy_power"])
			if enemy_power > 0.0:
				ratio_sum += float(row["my_power"]) / enemy_power
				ratio_count += 1
		var win_rate := 0.0 if games == 0 else float(wins) / float(games)
		var avg_ratio := 0.0 if ratio_count == 0 else ratio_sum / float(ratio_count)
		(
			out
			. append(
				{
					"round": round_index + 1,
					"games": games,
					"win_rate": win_rate,
					"avg_power_ratio": avg_ratio,
				}
			)
		)
	return out


func _print_table(rows: Array, summary: Array) -> void:
	print("## per-run")
	print("seed,round,win,my_power,enemy_power")
	for row in rows:
		print(
			(
				"%d,%d,%d,%.2f,%.2f"
				% [
					int(row["seed"]),
					int(row["round"]),
					int(row["win"]),
					float(row["my_power"]),
					float(row["enemy_power"]),
				]
			)
		)
	print("## summary")
	print("round,games,win_rate,avg_power_ratio")
	for line in summary:
		print(
			(
				"%d,%d,%.3f,%.3f"
				% [
					int(line["round"]),
					int(line["games"]),
					float(line["win_rate"]),
					float(line["avg_power_ratio"]),
				]
			)
		)


func _write_files(rows: Array, summary: Array) -> void:
	var dir := _out.get_base_dir()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var lines: PackedStringArray = ["seed,round,win,my_power,enemy_power"]
	for row in rows:
		(
			lines
			. append(
				(
					"%d,%d,%d,%.2f,%.2f"
					% [
						int(row["seed"]),
						int(row["round"]),
						int(row["win"]),
						float(row["my_power"]),
						float(row["enemy_power"]),
					]
				)
			)
		)
	_save(_out, "\n".join(lines) + "\n")
	var summary_path := _out.replace(".csv", "_summary.csv")
	if summary_path == _out:
		summary_path += "_summary.csv"
	var summary_lines: PackedStringArray = ["round,games,win_rate,avg_power_ratio"]
	for line in summary:
		(
			summary_lines
			. append(
				(
					"%d,%d,%.3f,%.3f"
					% [
						int(line["round"]),
						int(line["games"]),
						float(line["win_rate"]),
						float(line["avg_power_ratio"]),
					]
				)
			)
		)
	_save(summary_path, "\n".join(summary_lines) + "\n")


func _save(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("写不了 %s" % path)
		return
	file.store_string(text)
	file.close()
	print("[probe] wrote ", path)
