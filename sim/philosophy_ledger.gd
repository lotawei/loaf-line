class_name PhilosophyLedger
extends RefCounted

## 过犹不及账本（原样从 sim/philosophy_runtime.gd 迁出，行为零变化）。
## `b` 为 Battle 实例：动态读 `_ledger` 并调 `get_combatant` / `beat_count()` / `_emit`
## （不写 `b: Battle` 以避免与 Battle 的 class_name 循环引用，同 sim/battle_targets.gd）。
## philosophy_runtime.gd 保留同名薄委托方法，skill_runtime / 测试调用路径不变。

## Battle.Side 枚举值（独立声明，避免循环引用）。
const SIDE_PLAYER := 0
const SIDE_ENEMY := 1


static func valid_slot(unit: Combatant) -> bool:
	return (
		unit != null
		and (unit.side == SIDE_PLAYER or unit.side == SIDE_ENEMY)
		and unit.slot >= 0
		and unit.slot < Board.SLOT_COUNT
	)


static func settle_damage(b, attacker: Combatant, target: Combatant, raw_incoming: int) -> void:
	## 过犹不及：全场累计面板记账（Battle._ledger[side][slot] = {dealt, taken}），每次落账重判。
	if not active(b):
		clear_over_statuses(b)
		return
	ensure_ledger(b)
	if attacker != null and attacker != target and valid_slot(attacker):
		var acell: Dictionary = b._ledger[attacker.side][attacker.slot]
		acell["dealt"] = int(acell.get("dealt", 0)) + raw_incoming
	if target != null and valid_slot(target):
		var tcell: Dictionary = b._ledger[target.side][target.slot]
		tcell["taken"] = int(tcell.get("taken", 0)) + raw_incoming
	recompute_over_statuses(b)


static func unit_dead(b, unit: Combatant) -> void:
	## 过犹不及：单位阵亡退出比较并清账。
	if unit == null:
		return
	if valid_slot(unit) and b._ledger.size() > 0:
		b._ledger[unit.side][unit.slot] = {"dealt": 0, "taken": 0}
	recompute_over_statuses(b)


static func active(b) -> bool:
	for side in [SIDE_PLAYER, SIDE_ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = b.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			if not _skill_effect(unit, "over_work").is_empty():
				return true
	return false


static func param(b, key: String, default_value: Variant) -> Variant:
	for side in [SIDE_PLAYER, SIDE_ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = b.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			var eff := _skill_effect(unit, "over_work")
			if not eff.is_empty() and eff.has(key):
				return eff[key]
	return default_value


static func ensure_ledger(b) -> void:
	for side in range(2):
		for slot in range(Board.SLOT_COUNT):
			var cell: Dictionary = b._ledger[side][slot]
			if not cell.has("dealt"):
				cell["dealt"] = 0
			if not cell.has("taken"):
				cell["taken"] = 0


static func recompute_over_statuses(b) -> void:
	if not active(b):
		clear_over_statuses(b)
		clear_dead_ledger(b)
		return
	clear_dead_ledger(b)
	var alive: Array = []
	for side in [SIDE_PLAYER, SIDE_ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = b.get_combatant(side, slot)
			if unit != null and unit.is_alive():
				alive.append(unit)
	var start_beat := int(param(b, "start_beat", 2))
	var min_alive := int(param(b, "min_alive", 2))
	if b.beat_count() < start_beat or alive.size() < min_alive:
		clear_over_statuses(b)
		return
	var work_top := unique_top(b, alive, "dealt")
	var hit_top := unique_top(b, alive, "taken")
	for unit in alive:
		toggle_over_status(b, unit, "over_work", unit == work_top)
		toggle_over_status(b, unit, "over_hit", unit == hit_top)


static func unique_top(b, alive: Array, field: String) -> Combatant:
	var best := -1
	var best_unit: Combatant = null
	var tied := false
	for unit in alive:
		var cell: Dictionary = b._ledger[unit.side][unit.slot]
		var value := int(cell.get(field, 0))
		if value > best:
			best = value
			best_unit = unit
			tied = false
		elif value == best:
			tied = true
	if best <= 0 or tied:
		return null
	return best_unit


static func toggle_over_status(b, unit: Combatant, status_name: String, on: bool) -> void:
	if unit == null:
		return
	if on:
		if unit.has_status(status_name):
			return
		unit.apply_status(status_name, 1)
		(
			b
			. _emit(
				{
					"type": "status_applied",
					"status": status_name,
					"side": unit.side,
					"slot": unit.slot,
					"beats": 1,
					"source": "over_work",
				}
			)
		)
	elif unit.has_status(status_name):
		unit.clear_status(status_name)
		(
			b
			. _emit(
				{
					"type": "status_cleared",
					"status": status_name,
					"side": unit.side,
					"slot": unit.slot,
					"source": "over_work",
				}
			)
		)


static func clear_over_statuses(b) -> void:
	for side in [SIDE_PLAYER, SIDE_ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = b.get_combatant(side, slot)
			if unit == null:
				continue
			toggle_over_status(b, unit, "over_work", false)
			toggle_over_status(b, unit, "over_hit", false)


static func clear_dead_ledger(b) -> void:
	if b._ledger.size() == 0:
		return
	for side in range(2):
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = b.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				b._ledger[side][slot] = {"dealt": 0, "taken": 0}


static func _skill_effect(unit: Combatant, etype: String) -> Dictionary:
	## 取棋子技能 effects 里第一个指定 type 的效果（与 philosophy_runtime._find_skill_effect 同规则）。
	if unit == null:
		return {}
	for effect in unit.skill.get("effects", []):
		if not (effect is Dictionary):
			continue
		if str(effect.get("type", "")) == etype:
			return effect
	return {}
