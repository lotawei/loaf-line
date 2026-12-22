class_name PhilosophyLink
extends RefCounted

## 端水大师链接块 + 治疗平摊（原样从 sim/philosophy_runtime.gd 迁出，行为零变化）。
## `host` 为 PhilosophyRuntime 实例：动态读 `host._battle` 并调 `host._emit_shield_gain`
## （不反向引用 PhilosophyRuntime 以避免 class_name 循环，同 sim/philosophy_ledger.gd）。
## philosophy_runtime.gd 保留同名薄委托方法，skill_runtime / battle / 测试调用路径不变。

## Battle.Side 枚举值（独立声明，避免循环引用）。
const SIDE_PLAYER := 0
const SIDE_ENEMY := 1


static func effect_link_water(host, actor: Combatant, effect: Dictionary) -> void:
	## 端水大师：取己方存活中 hp 最高与最低的两只不同单位（并列按出手顺序靠前），每场仅 1 对。
	## 3★ 可选 open_shield（链接双方开场各 +N 护盾）与 split_round_up（平摊两半都向上取整）。
	if actor == null or not host._battle._links.is_empty():
		return
	var high: Combatant = null
	var low: Combatant = null
	for slot in host._battle._board.turn_order():
		var unit: Combatant = host._battle.get_combatant(actor.side, slot)
		if unit == null or not unit.is_alive() or unit.is_play_dead() or unit._is_hidden():
			continue
		if high == null or unit.hp > high.hp:
			high = unit
		if low == null or unit.hp < low.hp:
			low = unit
	if high == null or low == null or high == low:
		return
	create_link(host, actor.side, high.slot, low.slot, effect)


static func create_link(host, side: int, slot_a: int, slot_b: int, effect: Dictionary = {}) -> void:
	## 端水大师：每场仅 1 对链接，双向记录 slot 伙伴；3★ 参数同步落 Battle。
	if not host._battle._links.is_empty():
		return
	host._battle._links["%d:%d" % [side, slot_a]] = slot_b
	host._battle._links["%d:%d" % [side, slot_b]] = slot_a
	host._battle._link_side = side
	host._battle._link_a = slot_a
	host._battle._link_b = slot_b
	host._battle._link_round_up = bool(effect.get("split_round_up", false))
	host._battle._emit({"type": "link", "side": side, "slot_a": slot_a, "slot_b": slot_b})
	var open_shield := int(effect.get("open_shield", 0))
	if open_shield > 0:
		for slot in [slot_a, slot_b]:
			var unit: Combatant = host._battle.get_combatant(side, slot)
			if unit == null:
				continue
			unit._add_shield(open_shield)
			host._emit_shield_gain(unit, open_shield, "link_water")


static func reset_battle_state(host) -> void:
	## 处世哲学第二批：每场重置账本 / 链接 / 上阵数。
	for side in range(2):
		for slot in range(Board.SLOT_COUNT):
			host._battle._ledger[side][slot] = {"dealt": 0, "taken": 0}
	host._battle._links.clear()
	host._battle._link_side = -1
	host._battle._link_a = -1
	host._battle._link_b = -1
	host._battle._link_round_up = false
	host._battle._deployed_counts = [0, 0]
	for side in [SIDE_PLAYER, SIDE_ENEMY]:
		var count := 0
		for slot in range(Board.SLOT_COUNT):
			if host._battle._lines[side][slot] != null:
				count += 1
		host._battle._deployed_counts[side] = count


static func link_partner(host, unit: Combatant) -> Combatant:
	## 端水大师：取链接伙伴；任一方阵亡 / 装死 / 隐藏则链接立即永久解除。
	if unit == null or host._battle._links.is_empty():
		return null
	validate_link(host)
	if host._battle._links.is_empty():
		return null
	var key := "%d:%d" % [unit.side, unit.slot]
	if not host._battle._links.has(key):
		return null
	var partner_slot := int(host._battle._links[key])
	var partner: Combatant = host._battle.get_combatant(unit.side, partner_slot)
	if partner == null or not partner.is_alive() or partner.is_play_dead() or partner._is_hidden():
		break_link(host, "unavailable")
		return null
	return partner


static func validate_link(host) -> void:
	if host._battle._links.is_empty():
		return
	var a: Combatant = host._battle.get_combatant(host._battle._link_side, host._battle._link_a)
	var b: Combatant = host._battle.get_combatant(host._battle._link_side, host._battle._link_b)
	var reason := ""
	if a == null or b == null or not a.is_alive() or not b.is_alive():
		reason = "faint"
	elif a.is_play_dead() or b.is_play_dead():
		reason = "play_dead"
	elif a._is_hidden() or b._is_hidden():
		reason = "hidden"
	if reason != "":
		break_link(host, reason)


static func break_link(host, reason: String) -> void:
	if host._battle._links.is_empty():
		return
	var side: int = host._battle._link_side
	var slot_a: int = host._battle._link_a
	var slot_b: int = host._battle._link_b
	host._battle._links.clear()
	host._battle._link_side = -1
	host._battle._link_a = -1
	host._battle._link_b = -1
	host._battle._link_round_up = false
	(
		host
		. _battle
		. _emit(
			{
				"type": "link_broken",
				"side": side,
				"slot_a": slot_a,
				"slot_b": slot_b,
				"reason": reason,
			}
		)
	)


static func heal_unit(
	host, target: Combatant, amount: int, meta: Dictionary = {}, no_relink: bool = false
) -> int:
	## 治疗统一入口：端水大师链接双方 50/50 平摊（主目标 ceil、伙伴 floor），no_relink 防递归。
	if target == null:
		return 0
	if not no_relink and amount > 0:
		var partner := link_partner(host, target)
		if partner != null:
			var main_amount := (amount + 1) / 2
			var other_amount := (amount + 1) / 2 if host._battle._link_round_up else amount / 2
			var healed_main := _heal_single(host, target, main_amount, meta)
			if other_amount > 0:
				_heal_single(host, partner, other_amount, meta)
			return healed_main
	return _heal_single(host, target, amount, meta)


static func _heal_single(host, target: Combatant, amount: int, meta: Dictionary) -> int:
	var healed := target.heal(amount)
	if bool(meta.get("silent", false)):
		return healed
	var event := {
		"type": "heal",
		"side": target.side,
		"slot": target.slot,
		"amount": healed,
	}
	for key in meta.keys():
		if str(key) == "silent":
			continue
		event[key] = meta[key]
	host._battle._emit(event)
	return healed
