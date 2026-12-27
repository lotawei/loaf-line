class_name BattleLoop
extends RefCounted

## 开战/推进循环块（原样从 sim/battle.gd 迁出，行为零变化）。
## `host` 为 Battle 实例：动态读 `host._catalog` / `host._board` / `host._lines` / `host._habits` /
## `host._skills` / `host._combos` / `host._events` / `host._action_queue` / `host._queue_index` /
## `host._beat` / `host._finished` / `host._winner` / `host._started` / `host._focus` / `host._stats` /
## `host._current_actor` / `host._turn_attack` / `host._faint_serial` 并调 `host._emit` /
## `host._resolve_actor_turn` / `host._check_finished` / `host._finish` 等既有方法
## （不写 `host: Battle` 也不反向引用 Battle 以避免 class_name 循环，同 sim/battle_turn.gd）。
## battle.gd 保留 `start` / `step` / `run_until_end` / `force_finish` / `hp_total` / `beat_count` /
## `_rebuild_queue` 同名薄委托。

## 对齐 Battle.Side（独立声明，避免引用 Battle 触发 class_name 循环）。
const SIDE_PLAYER := 0
const SIDE_ENEMY := 1


static func start(host) -> void:
	host._events.clear()
	host._beat = 0
	host._finished = false
	host._winner = &""
	host._queue_index = 0
	host._started = true
	host._current_actor = null
	host._turn_attack = false
	host._faint_serial = 0
	BattleStats.reset_stats(host._stats, host._lines)
	rebuild_queue(host)
	host._focus = [{}, {}]
	host._habits.setup(
		host._catalog,
		host._lines,
		Callable(host, "_emit"),
		Callable(host, "_deal_direct"),
		Callable(host, "_heal_unit")
	)
	host._skills.setup(host)
	host._combos.setup(host)
	host._habits.recompute()
	host._emit({"type": "battle_start"})
	host._habits.on_battle_start()
	host._skills.on_battle_start()
	host._trigger_battle_start_heals()
	host._combos.on_battle_start()
	host._notify_wets()
	host._check_finished()


static func step(host) -> bool:
	if not host._started:
		start(host)
	if host._finished:
		return false
	while true:
		if host._action_queue.is_empty() or host._queue_index >= host._action_queue.size():
			host._queue_index = 0
			rebuild_queue(host)
		var item: Dictionary = host._action_queue[host._queue_index]
		host._queue_index += 1
		var side: int = int(item["side"])
		var slot: int = int(item["slot"])
		var actor: Combatant = host.get_combatant(side, slot)
		if actor == null or not actor.is_alive():
			if host._finished:
				return false
			continue
		host._beat += 1
		host._habits.set_beat(host._beat)
		host._skills.on_beat_tick(host._beat)
		if not actor.is_alive():
			host._check_finished()
			return not host._finished
		(
			host
			. _emit(
				{
					"type": "tick",
					"side": side,
					"slot": slot,
					"beat": host._beat,
					"unit_id": actor.unit_id,
				}
			)
		)
		host._resolve_actor_turn(actor)
		host._check_finished()
		return not host._finished
	return false


static func run_until_end(host, max_beats: int = 100) -> StringName:
	if not host._started:
		start(host)
	var guard := 0
	while not host._finished and guard < max_beats:
		if not step(host):
			break
		guard += 1
	if not host._finished:
		host._finish(&"draw")
	return host._winner


static func beat_count(host) -> int:
	return host._beat


static func hp_total(host, side: int) -> int:
	var total := 0
	for slot in Board.SLOT_COUNT:
		var unit: Combatant = host._lines[side][slot]
		if unit != null and unit.is_alive() and not unit.is_play_dead():
			total += unit.hp
	return total


static func force_finish(host) -> StringName:
	## 打满拍数上限时按剩余血量判胜负；血量相同算平（平局对玩家算负）。
	if host._finished:
		return host._winner
	var player_hp := hp_total(host, SIDE_PLAYER)
	var enemy_hp := hp_total(host, SIDE_ENEMY)
	host._emit({"type": "timeout", "player_hp": player_hp, "enemy_hp": enemy_hp})
	if player_hp > enemy_hp:
		host._finish(&"player")
	elif enemy_hp > player_hp:
		host._finish(&"enemy")
	else:
		host._finish(&"draw")
	return host._winner


static func rebuild_queue(host) -> void:
	host._action_queue.clear()
	for slot in host._board.turn_order():
		host._action_queue.append({"side": SIDE_PLAYER, "slot": slot})
		host._action_queue.append({"side": SIDE_ENEMY, "slot": slot})
