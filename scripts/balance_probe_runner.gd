extends RefCounted

## 平衡探针固定策略与 CSV 行生成：scripts/balance_probe.gd 与基线比对测试共用同一份。
## 策略固定：货架从第一格起买得起就买，买完一键上阵，场上有人就开战、打到底。
## 事件策略 `event_policy`（--event-policy=）：
##   skip   — 一律跳过（默认；与历史基线逐字节一致）
##   accept — 一律接受（扣 accept_cost；金不够则退回跳过，事件已决、可重放）
##   random — 独立派生 rng 每回合决定接受/跳过（同 seed 两次一致；金不够同样退回跳过）
## 同 seed 走同一串 rng 调用，所以结果可完全复现。

## 探针事件策略白名单；默认 skip。
const EVENT_POLICIES := ["skip", "accept", "random"]


static func is_valid_event_policy(policy: String) -> bool:
	return policy in EVENT_POLICIES


static func run_seeds(
	stage_id: String,
	limit: int,
	rounds: int,
	seed_start: int,
	leader_id: String = "",
	event_policy: String = "skip"
) -> Array:
	if not is_valid_event_policy(event_policy):
		push_error(
			"balance_probe_runner: 未知 --event-policy=%s（只支持 skip|accept|random）" % event_policy
		)
		return []
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var rows: Array = []
	for i in limit:
		var seed_value := seed_start + i
		rows.append_array(_play_run(catalog, stage_id, rounds, seed_value, leader_id, event_policy))
	return rows


static func summarize(rows: Array, rounds: int) -> Array:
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


static func print_table(rows: Array, summary: Array) -> void:
	print("## per-run")
	print("seed,round,win,my_power,enemy_power")
	for row in rows:
		print(_per_run_line(row))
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


static func per_run_csv(rows: Array) -> String:
	var lines := PackedStringArray(["seed,round,win,my_power,enemy_power"])
	for row in rows:
		lines.append(_per_run_line(row))
	return "\n".join(lines) + "\n"


static func summary_csv(summary: Array) -> String:
	var lines := PackedStringArray(["round,games,win_rate,avg_power_ratio"])
	for line in summary:
		lines.append(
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
	return "\n".join(lines) + "\n"


static func _per_run_line(row: Dictionary) -> String:
	return (
		"%d,%d,%d,%.2f,%.2f"
		% [
			int(row["seed"]),
			int(row["round"]),
			int(row["win"]),
			float(row["my_power"]),
			float(row["enemy_power"]),
		]
	)


static func _play_run(
	catalog: UnitCatalog,
	stage_id: String,
	rounds: int,
	seed_value: int,
	leader_id: String,
	event_policy: String
) -> Array:
	var run := RunLoop.new(catalog, stage_id)
	run.start_run(seed_value)
	if leader_id != "":
		run.apply_leader(leader_id)
	var rows: Array = []
	for round_index in rounds:
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
			_shop_phase(run, event_policy, seed_value, round_index + 1)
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
		## 探针只记录前 rounds 回合；最后一回合后不再推下一家商店（避免超出关卡数据范围）。
		if round_index + 1 < rounds:
			run.return_to_shop()
	return rows


static func _shop_phase(
	run: RunLoop, event_policy: String, seed_value: int, round_number: int
) -> void:
	if not run.shop_event_resolved():
		resolve_shop_event(run, event_policy, seed_value, round_number)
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


static func resolve_shop_event(
	run: RunLoop, event_policy: String, seed_value: int, round_number: int
) -> void:
	## 事件决策统一出口：skip / accept / random。
	match event_policy:
		"accept":
			_accept_or_skip(run)
		"random":
			if _event_choice_rng(seed_value, round_number).randi_range(0, 1) == 1:
				_accept_or_skip(run)
			else:
				run.skip_shop_event()
		_:
			run.skip_shop_event()


static func _accept_or_skip(run: RunLoop) -> void:
	## 接受事件（扣 accept_cost）；金不够时 accept_shop_event 返回 false，退回跳过——
	## 事件必须有终态（pending 不能过），买不起就 skip，保证可重放。
	if not run.accept_shop_event():
		run.skip_shop_event()


static func _event_choice_rng(seed_value: int, round_number: int) -> RandomNumberGenerator:
	## random 策略的独立派生 rng：不消费 run 的商店/战斗 rng 流，
	## 同 seed 下 skip 与 random 的货架、敌阵、战斗抽签完全一致，只差「接不接受」。
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 1009 + round_number * 31 + 17
	return rng


static func _field_power(run: RunLoop, player_side: bool) -> float:
	var total := 0.0
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = (
			run.field_piece(slot) if player_side else run.enemy_field_piece(slot)
		)
		if piece.is_empty():
			continue
		total += run.piece_power(piece)
	return total
