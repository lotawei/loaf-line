class_name BattleTargets
extends RefCounted

## 战斗目标选择（原样从 sim/battle.gd 迁出，行为零变化）。
## `b` 为 Battle 实例：按动态方式读其既有字段 `_lines` / `_board` / `_focus` / `_beat` 并调既有方法
## `get_combatant`（不写 `b: Battle` 是为了避免与 Battle 的 class_name 循环引用）。
## battle.gd 保留同名薄委托方法，skill_runtime / philosophy_runtime / run_memory / 测试的调用路径不变。

## Battle.Side 枚举值（独立声明，避免循环引用）。
const SIDE_PLAYER := 0
const SIDE_ENEMY := 1


static func is_front(slot: int) -> bool:
	return slot == Board.Slot.FRONT_LEFT or slot == Board.Slot.FRONT_RIGHT


static func other_side(side: int) -> int:
	return SIDE_ENEMY if side == SIDE_PLAYER else SIDE_PLAYER


static func select_attack_target(b, attacker_side: int, attacker: Combatant = null) -> Combatant:
	var enemy_side := other_side(attacker_side)
	if attacker != null and attacker.has_fool_immunity():
		## 大智若愚：免集火/诱导，目标池 = 敌方全部可选中存活单位；确定散列 + 不连续同目标。
		return select_fool_target(b, attacker)
	var focused := focus_target(b, attacker_side)
	if focused != null:
		return focused
	if attacker != null and attacker.has_status("lured"):
		attacker.clear_status("lured")
		for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
			var lured_at: Combatant = b._lines[enemy_side][slot]
			if lured_at != null and lured_at.is_alive() and not lured_at.is_untargetable():
				return lured_at
	for slot in b._board.turn_order():
		var unit: Combatant = b._lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			return unit
	return null


static func select_fool_target(b, attacker: Combatant) -> Combatant:
	var enemy_side := other_side(attacker.side)
	var pool: Array = []
	for slot in b._board.turn_order():
		var unit: Combatant = b._lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			pool.append(unit)
	if pool.is_empty():
		return null
	var idx: int = (int(b._beat) * 7 + attacker.slot * 3 + attacker._fool_cursor) % pool.size()
	attacker._fool_cursor += 1
	if pool.size() > 1 and pool[idx].slot == attacker._fool_last_target_slot:
		idx = (idx + 1) % pool.size()
	attacker._fool_last_target_slot = pool[idx].slot
	return pool[idx]


static func select_enemy_front(b, attacker_side: int, include_play_dead: bool = false) -> Combatant:
	var enemy_side := other_side(attacker_side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = b._lines[enemy_side][slot]
		if is_selectable(unit, false):
			return unit
	if include_play_dead:
		for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
			var pd: Combatant = b._lines[enemy_side][slot]
			if is_selectable(pd, true):
				return pd
	return select_attack_target(b, attacker_side)


static func select_enemy_front_same_column(
	b, actor: Combatant, include_play_dead: bool = false
) -> Combatant:
	var enemy_side := other_side(actor.side)
	var preferred: Array[int] = []
	match actor.slot:
		Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT:
			preferred = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
		Board.Slot.FRONT_RIGHT, Board.Slot.BACK_RIGHT:
			preferred = [Board.Slot.FRONT_RIGHT, Board.Slot.FRONT_LEFT]
		_:
			preferred = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
	for slot in preferred:
		var unit: Combatant = b._lines[enemy_side][slot]
		if is_selectable(unit, false):
			return unit
	if include_play_dead:
		for slot in preferred:
			var pd: Combatant = b._lines[enemy_side][slot]
			if is_selectable(pd, true):
				return pd
	return select_enemy_front(b, actor.side, include_play_dead)


static func select_enemy_back(b, attacker_side: int) -> Combatant:
	var enemy_side := other_side(attacker_side)
	for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
		var unit: Combatant = b._lines[enemy_side][slot]
		if is_selectable(unit, false):
			return unit
	return select_attack_target(b, attacker_side)


static func select_ally_front(b, side: int) -> Combatant:
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = b._lines[side][slot]
		if unit != null and unit.is_alive() and not unit.is_play_dead() and not unit._is_hidden():
			return unit
	for slot in range(Board.SLOT_COUNT):
		var any_ally: Combatant = b._lines[side][slot]
		if any_ally != null and any_ally.is_alive() and not any_ally.is_play_dead():
			return any_ally
	return null


static func set_focus(b, side: int, target_side: int, target_slot: int, _beats: int) -> void:
	b._focus[side] = {"side": target_side, "slot": target_slot}


static func focus_target(b, side: int) -> Combatant:
	var info: Dictionary = b._focus[side]
	if info.is_empty():
		return null
	var unit: Combatant = b.get_combatant(int(info.get("side", -1)), int(info.get("slot", -1)))
	if unit != null and unit.is_alive() and not unit.is_untargetable():
		return unit
	return null


static func is_selectable(unit: Combatant, include_play_dead: bool) -> bool:
	if unit == null or unit.is_fainted() or not unit.is_alive():
		return false
	if unit._is_hidden() or unit._is_slipper():
		return false
	if unit.is_play_dead():
		return include_play_dead
	if unit.is_untargetable():
		return false
	return true


static func alive_count(b, side: int) -> int:
	var count := 0
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = b._lines[side][slot]
		if unit != null and unit.is_alive():
			count += 1
	return count
