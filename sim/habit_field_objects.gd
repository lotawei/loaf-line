class_name HabitFieldObjects
extends RefCounted

## 习性系场上物（水洼 / 毛团 / token 毛线·碎屑）的登记、查询与消耗。
## 原样从 sim/habit_runtime.gd 迁出（行为零变化）。全 static，`host` 为 HabitRuntime 实例：
## 动态读 `_puddles` / `_fur_balls` / `_tokens` / `_lines` / `_emit` 并调 `active_tier` / `effect_param` /
## `adjacent_slots` / `_emit_habit`（不写 `host: HabitRuntime` 以避免 class_name 循环引用，
## 同 sim/battle_targets.gd / sim/philosophy_ledger.gd）。habit_runtime.gd 保留同名薄委托，调用路径不变。

## 每个毛团最多吸收这么多伤害（原版是全免，配合「受击掉毛」= 永久无敌）
const FUR_BLOCK_CAP := 2
## 每侧同时最多存在几个毛团
const MAX_FUR_BALLS := 4


static func register_puddle(
	host, side: int, slot: int, source_side: int = -1, source_slot: int = -1
) -> void:
	var key := "%d:%d" % [side, slot]
	if not host._puddles.has(key):
		host._puddles.append(key)
	(
		host
		. _emit
		. call(
			{
				"type": "puddle",
				"side": side,
				"slot": slot,
				"source_side": source_side,
				"source_slot": source_slot,
			}
		)
	)
	if any_soggy_synergy(host):
		var occupant: Combatant = host._lines[side][slot]
		if occupant != null and occupant.is_alive() and not occupant.is_play_dead():
			occupant.apply_status("wet", 2)


static func leave_puddle(host, side: int, slot: int, source: Combatant) -> void:
	register_puddle(host, side, slot, source.side, source.slot)


static func cell_has_puddle(host, side: int, slot: int) -> bool:
	return host._puddles.has("%d:%d" % [side, slot])


static func any_soggy_synergy(host) -> bool:
	return host.active_tier(0, "soggy") >= 2 or host.active_tier(1, "soggy") >= 2


static func try_puddle_slip_on_actor(host, actor: Combatant) -> void:
	if not cell_has_puddle(host, actor.side, actor.slot):
		return
	if not any_soggy_synergy(host):
		return
	apply_slip(host, actor, actor)


static func apply_slip(host, who: Combatant, at_cell_of: Combatant) -> void:
	if who == null:
		return
	if who.has_status("raincoat"):
		who.clear_status("raincoat")
		host._emit.call(
			{"type": "status_cleared", "status": "raincoat", "side": who.side, "slot": who.slot}
		)
		return
	who.apply_status("drowsy", 1)
	who.apply_status("wet", 2)
	(
		host
		. _emit
		. call(
			{
				"type": "slip",
				"side": who.side,
				"slot": who.slot,
				"cell_side": at_cell_of.side,
				"cell_slot": at_cell_of.slot,
			}
		)
	)
	host._emit_habit("puddle_slip", {"side": who.side, "slot": who.slot})


static func slip_attacker(host, attacker: Combatant, at_cell: Combatant) -> void:
	if attacker != null:
		apply_slip(host, attacker, at_cell)


static func drop_fur(host, unit: Combatant) -> void:
	var entry := {"side": unit.side, "slot": unit.slot, "blocks": 1}
	var mine := 0
	for ball in host._fur_balls:
		if int(ball["side"]) == unit.side:
			mine += 1
	if mine >= MAX_FUR_BALLS:
		return
	host._fur_balls.append(entry)
	(
		host
		. _emit
		. call(
			{
				"type": "fur_drop",
				"side": unit.side,
				"slot": unit.slot,
				"unit_id": unit.unit_id,
			}
		)
	)
	host._emit_habit("drop_fur_on_hit", {"side": unit.side, "slot": unit.slot})


static func try_fur_block(host, target: Combatant, amount: int) -> int:
	## 相邻毛茸茸掉的毛团可替自己挡一次。
	for i in range(host._fur_balls.size() - 1, -1, -1):
		var ball: Dictionary = host._fur_balls[i]
		if int(ball["side"]) != target.side:
			continue
		var ball_slot := int(ball["slot"])
		if ball_slot == target.slot:
			continue
		if not host.adjacent_slots(ball_slot).has(target.slot):
			continue
		host._fur_balls.remove_at(i)
		var cap := int(host.effect_param(target.side, "drop_fur_on_hit", "blocks", FUR_BLOCK_CAP))
		var blocked := mini(amount, maxi(cap, 0))
		(
			host
			. _emit
			. call(
				{
					"type": "fur_block",
					"side": target.side,
					"slot": target.slot,
					"from_slot": ball_slot,
					"amount": blocked,
				}
			)
		)
		host._emit_habit(
			"drop_fur_on_hit", {"blocked": true, "side": target.side, "slot": target.slot}
		)
		return maxi(amount - blocked, 0)
	return amount


static func wool_wall_share(host, target: Combatant, amount: int, attacker: Combatant) -> int:
	var neighbors: Array = []
	for slot in host.adjacent_slots(target.slot):
		var ally: Combatant = host._lines[target.side][slot]
		if (
			ally != null
			and ally.is_alive()
			and not ally.is_play_dead()
			and ally.has_habit("fluffy")
		):
			neighbors.append(ally)
	if neighbors.is_empty():
		return amount
	var share: int = amount / 2
	var remain: int = amount - share
	var each: int = share / neighbors.size()
	var leftover: int = share - each * neighbors.size()
	for i in neighbors.size():
		var dmg: int = each + (leftover if i == 0 else 0)
		if dmg <= 0:
			continue
		var ally: Combatant = neighbors[i]
		if host._deal_damage.is_valid():
			host._deal_damage.call(attacker, ally, dmg)
		host._emit_habit(
			"wool_wall_share_apply",
			{"side": target.side, "slot": target.slot, "to_slot": ally.slot, "amount": dmg}
		)
	host._emit_habit(
		"wool_wall_share",
		{"side": target.side, "slot": target.slot, "shared": share, "remain": remain}
	)
	return remain


static func register_token(host, kind: String, side: int, slot: int, size: int = 1) -> void:
	host._tokens.append({"kind": kind, "side": side, "slot": slot, "size": size})
	host._emit.call({"type": kind, "side": side, "slot": slot, "size": size})


static func has_token(host, kind: String, side: int = -1, slot: int = -1) -> bool:
	for token in host._tokens:
		if str(token.get("kind", "")) != kind:
			continue
		if side >= 0 and int(token.get("side", -1)) != side:
			continue
		if slot >= 0 and int(token.get("slot", -1)) != slot:
			continue
		return true
	return false


static func token_max_size(host, kind: String) -> int:
	var best := 0
	for token in host._tokens:
		if str(token.get("kind", "")) == kind:
			best = maxi(best, int(token.get("size", 1)))
	return best


static func grow_token(host, kind: String, inc: int = 1) -> int:
	var grown := 0
	for token in host._tokens:
		if str(token.get("kind", "")) != kind:
			continue
		token["size"] = int(token.get("size", 1)) + inc
		grown = int(token["size"])
		(
			host
			. _emit
			. call(
				{
					"type": kind,
					"side": int(token.get("side", 0)),
					"slot": int(token.get("slot", 0)),
					"size": grown,
					"grown": true,
				}
			)
		)
		break
	return grown


static func consume_tokens(host, kinds: Array, side: int) -> int:
	var eaten := 0
	var kept: Array = []
	for token in host._tokens:
		var kind := str(token.get("kind", ""))
		if kind in kinds and int(token.get("side", -1)) == side:
			eaten += 1
		else:
			kept.append(token)
	host._tokens = kept
	return eaten
