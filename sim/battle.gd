class_name Battle
extends RefCounted

## 拍子制自动战斗。确定性；事件单向交给表现层（tick / hit / cancel 及技能/系伤事件）。

enum Side { PLAYER, ENEMY }

var _catalog: UnitCatalog
var _board: Board
var _habits: HabitRuntime
var _skills: SkillRuntime
var _combos: ComboRuntime
var _lines: Array = []
var _focus: Array = [{}, {}]
var _events: Array = []
var _action_queue: Array = []
var _queue_index: int = 0
var _beat: int = 0
var _finished: bool = false
var _winner: StringName = &""
var _started: bool = false


func _init(catalog: UnitCatalog) -> void:
	_catalog = catalog
	_board = Board.new()
	_lines = [[null, null, null, null, null], [null, null, null, null, null]]
	_habits = HabitRuntime.new()
	_skills = SkillRuntime.new()
	_combos = ComboRuntime.new()
	_habits.setup(_catalog, _lines, Callable(self, "_emit"), Callable(self, "_deal_direct"))
	_skills.setup(self)
	_combos.setup(self)
	_rebuild_queue()


func place(side: int, slot: int, unit_id: String, hp_override: int = -1) -> void:
	var def := _catalog.get_unit(unit_id)
	var skill_def := _catalog.get_skill(str(def.get("skill_id", "")))
	place_with_skill(side, slot, unit_id, hp_override, skill_def)


func place_with_skill(
	side: int, slot: int, unit_id: String, hp_override: int, skill_def: Dictionary
) -> void:
	assert(side == Side.PLAYER or side == Side.ENEMY)
	assert(slot >= 0 and slot < Board.SLOT_COUNT)
	var def := _catalog.get_unit(unit_id)
	assert(not def.is_empty(), "unknown unit %s" % unit_id)
	var unit := Combatant.new()
	var skill := (
		skill_def if not skill_def.is_empty() else _catalog.get_skill(str(def.get("skill_id", "")))
	)
	unit.setup(def, side, slot, skill)
	if hp_override > 0:
		unit.hp = mini(hp_override, unit.max_hp)
	_lines[side][slot] = unit
	_habits.recompute()


func habit_count(side: int, habit_id: String) -> int:
	_habits.recompute()
	return _habits.habit_count(side, habit_id)


func active_habit_tier(side: int, habit_id: String) -> int:
	_habits.recompute()
	return _habits.active_tier(side, habit_id)


func start() -> void:
	_events.clear()
	_beat = 0
	_finished = false
	_winner = &""
	_queue_index = 0
	_started = true
	_rebuild_queue()
	_focus = [{}, {}]
	_habits.setup(_catalog, _lines, Callable(self, "_emit"), Callable(self, "_deal_direct"))
	_skills.setup(self)
	_combos.setup(self)
	_habits.recompute()
	_emit({"type": "battle_start"})
	_habits.on_battle_start()
	_skills.on_battle_start()
	_trigger_battle_start_heals()
	_combos.on_battle_start()
	_notify_wets()
	_check_finished()


func step() -> bool:
	if not _started:
		start()
	if _finished:
		return false
	while true:
		if _action_queue.is_empty() or _queue_index >= _action_queue.size():
			_queue_index = 0
			_rebuild_queue()
		var item: Dictionary = _action_queue[_queue_index]
		_queue_index += 1
		var side: int = int(item["side"])
		var slot: int = int(item["slot"])
		var actor: Combatant = get_combatant(side, slot)
		if actor == null or not actor.is_alive():
			if _finished:
				return false
			continue
		_beat += 1
		_emit(
			{
				"type": "tick",
				"side": side,
				"slot": slot,
				"beat": _beat,
				"unit_id": actor.unit_id,
			}
		)
		_resolve_actor_turn(actor)
		_check_finished()
		return not _finished
	return false


func _resolve_actor_turn(actor: Combatant) -> void:
	if actor.is_play_dead():
		_skip(actor, "play_dead")
		if actor.tick_play_dead():
			_emit(
				{
					"type": "revive",
					"side": actor.side,
					"slot": actor.slot,
					"hp": actor.hp,
					"unit_id": actor.unit_id,
				}
			)
			_skills.on_revive(actor)
		return
	if actor._is_hidden():
		_skip(actor, "hide")
		if actor._tick_hide():
			_skills.try_pounce(actor)
		return
	if actor._is_slipper():
		_skip(actor, "slipper")
		actor._tick_slipper()
		return
	if actor._is_bathing() and not actor._bath_skipped:
		_skip(actor, "bath")
		actor._mark_bath_skipped()
		return
	if actor._is_bathing() and actor._bath_skipped:
		actor._end_bath()
	var skip_reason := actor.consume_status_for_action()
	if skip_reason != "":
		_skip(actor, skip_reason)
		return
	_perform_action(actor)
	_habits.after_action(actor)
	_notify_wets()


func _skip(actor: Combatant, reason: String) -> void:
	_emit(
		{
			"type": "skip",
			"side": actor.side,
			"slot": actor.slot,
			"reason": reason,
			"unit_id": actor.unit_id,
		}
	)


func run_until_end(max_beats: int = 100) -> StringName:
	if not _started:
		start()
	var guard := 0
	while not _finished and guard < max_beats:
		if not step():
			break
		guard += 1
	if not _finished:
		_finish(&"draw")
	return _winner


func beat_count() -> int:
	return _beat


func hp_total(side: int) -> int:
	var total := 0
	for slot in Board.SLOT_COUNT:
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive() and not unit.is_play_dead():
			total += unit.hp
	return total


func force_finish() -> StringName:
	## 打满拍数上限时按剩余血量判胜负；血量相同算平（平局对玩家算负）。
	if _finished:
		return _winner
	var player_hp := hp_total(Side.PLAYER)
	var enemy_hp := hp_total(Side.ENEMY)
	_emit({"type": "timeout", "player_hp": player_hp, "enemy_hp": enemy_hp})
	if player_hp > enemy_hp:
		_finish(&"player")
	elif enemy_hp > player_hp:
		_finish(&"enemy")
	else:
		_finish(&"draw")
	return _winner


func events() -> Array:
	return _events.duplicate(true)


## 增量取事件：只返回 from 之后的切片（浅引用，给表现层热路径用，避免每次全量 duplicate(true)）。
func events_since(from: int) -> Array:
	if from <= 0:
		return _events.duplicate(false)
	if from >= _events.size():
		return []
	return _events.slice(from)


func is_finished() -> bool:
	return _finished


func winner() -> StringName:
	return _winner


func get_combatant(side: int, slot: int) -> Combatant:
	return _lines[side][slot]


func _rebuild_queue() -> void:
	_action_queue.clear()
	for slot in _board.turn_order():
		_action_queue.append({"side": Side.PLAYER, "slot": slot})
		_action_queue.append({"side": Side.ENEMY, "slot": slot})


func _perform_action(actor: Combatant) -> void:
	if actor.has_status("miss_prone"):
		actor.clear_status("miss_prone")
		_emit(
			{
				"type": "miss",
				"side": actor.side,
				"slot": actor.slot,
				"unit_id": actor.unit_id,
			}
		)
		## 装死吓一跳：对面打空时由技能效果钩子处理
		_skills.on_attacker_missed(actor)
		return
	var trigger := str(actor.skill.get("trigger", ""))
	## 创可贴：无失败判定时首动优先放技能（跳过本次普攻，直接结算技能效果）。
	## 只对主动型技能 trigger 成立：被动触发类技能（on_lethal / on_front_ally_hit 等）
	## 当行动结算不出任何效果，硬走会消费掉创可贴还白丢这一拍，所以照常普攻。
	if actor.has_bandage_first_skill() and _skills.can_cast_priority_skill(actor):
		actor.consume_bandage_first_skill()
		_skills.perform_priority_skill(actor)
		return
	if trigger == "as_action":
		if actor.has_bandage_first_skill():
			actor.consume_bandage_first_skill()
		_perform_as_action_skill(actor)
		return
	_perform_basic_attack(actor)


func _perform_basic_attack(actor: Combatant) -> void:
	var target := _select_attack_target(actor.side, actor)
	if target == null:
		_emit(
			{
				"type": "cancel",
				"side": actor.side,
				"slot": actor.slot,
				"reason": &"no_target",
				"unit_id": actor.unit_id,
			}
		)
		return
	var damage := actor.atk + actor.consume_stretch_bonus()
	_emit(
		{
			"type": "basic_attack",
			"side": actor.side,
			"slot": actor.slot,
			"target_side": target.side,
			"target_slot": target.slot,
			"damage": damage,
			"unit_id": actor.unit_id,
		}
	)
	_apply_damage(actor, target, damage)
	_habits.note_target_hit(actor, target, _beat)
	_trigger_lively_join(actor, target)
	_trigger_after_basic_attack(actor, target)
	_combos.after_attack_statuses(target)


func _perform_as_action_skill(actor: Combatant) -> void:
	_skills.perform_as_action(actor)


func _trigger_lively_join(actor: Combatant, target: Combatant) -> void:
	if target == null or not target.is_alive():
		return
	var joiners: Array = _habits.try_join_attack(actor, target)
	for joiner in joiners:
		var mate: Combatant = joiner
		if mate == null or not mate.is_alive():
			continue
		_emit(
			{
				"type": "habit_join",
				"side": mate.side,
				"slot": mate.slot,
				"target_side": target.side,
				"target_slot": target.slot,
				"unit_id": mate.unit_id,
				"source_slot": actor.slot,
			}
		)
		_emit(
			{
				"type": "habit",
				"effect": "join_single_target_action",
				"side": mate.side,
				"slot": mate.slot,
			}
		)
		_apply_damage(mate, target, mate.atk)
		_habits.note_target_hit(mate, target, _beat)


func _trigger_after_basic_attack(actor: Combatant, target: Combatant) -> void:
	_skills.after_basic_attack(actor, target)


func _trigger_battle_start_heals() -> void:
	for side in [Side.PLAYER, Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _lines[side][slot]
			if unit == null or not unit.is_alive():
				continue
			if str(unit.skill.get("trigger", "")) != "on_battle_start_or_ally_hurt":
				continue
			_do_heal_lowest_ally(unit)


func _do_heal_lowest_ally(healer: Combatant) -> void:
	## 优先走通用效果列表（含 3 星 heal_allies_count），否则回退单奶最低。
	for effect in healer.skill.get("effects", []):
		var et := str(effect.get("type", ""))
		if et == "heal_allies_count":
			_skills._effect_heal_count(healer, effect)
			return
	var amount := 1
	for effect2 in healer.skill.get("effects", []):
		if str(effect2.get("type", "")) == "heal_lowest_ally":
			amount = int(effect2.get("amount", 1))
			break
	var lowest: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = _lines[healer.side][slot]
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if lowest == null or ally.hp < lowest.hp:
			lowest = ally
	if lowest == null:
		return
	var healed := lowest.heal(amount)
	_emit(
		{
			"type": "heal",
			"side": lowest.side,
			"slot": lowest.slot,
			"amount": healed,
			"source_side": healer.side,
			"source_slot": healer.slot,
			"skill_id": healer.skill_id,
		}
	)


func _apply_damage(attacker: Combatant, target: Combatant, amount: int) -> void:
	if target == null or not target.is_alive() or target.is_untargetable():
		return
	var remaining := amount
	remaining = _skills.reduce_incoming(target, attacker, remaining)
	remaining = _habits.before_damage(target, remaining, attacker)
	if remaining <= 0:
		_habits.on_hit_resolved(attacker, target, 0, false)
		_combos.on_fur_block(target, attacker)
		_notify_wets()
		return
	if _is_front(target.slot):
		var guard := _find_tail_guard(target.side)
		if guard != null and guard != target:
			var absorb_ratio := 0.5
			var reflect_ratio := 0.0
			for effect in guard.skill.get("effects", []):
				if str(effect.get("type", "")) == "redirect_hit":
					absorb_ratio = float(effect.get("absorb_ratio", 0.5))
					reflect_ratio = float(effect.get("reflect_ratio", 0.0))
					break
			## 蝴蝶结：同一击再吸一轮（沿用 absorb_ratio，不新造数值）。
			var absorb_times := _tail_guard_absorb_times(guard)
			var absorbed := 0
			var front_part := remaining
			for _i in absorb_times:
				if front_part <= 0:
					break
				var chunk: int = int(round(float(front_part) * absorb_ratio))
				if chunk <= 0:
					chunk = (front_part + 1) / 2
				chunk = mini(chunk, front_part)
				absorbed += chunk
				front_part -= chunk
			_emit(
				{
					"type": "skill",
					"side": guard.side,
					"slot": guard.slot,
					"skill_id": guard.skill_id,
					"unit_id": guard.unit_id,
				}
			)
			if front_part > 0:
				_deal_direct(attacker, target, front_part)
			if absorbed > 0:
				var guard_dmg := absorbed
				if guard_dmg > 0:
					_deal_direct(attacker, guard, guard_dmg)
				else:
					_habits.on_hit_resolved(attacker, guard, 0)
				if reflect_ratio > 0.0 and attacker != null and attacker.is_alive():
					var reflected := maxi(1, int(round(float(absorbed) * reflect_ratio)))
					_deal_direct(guard, attacker, reflected)
			_combos.on_tail_guard(guard, target)
			return
	_deal_direct(attacker, target, remaining)


func _deal_direct(attacker: Combatant, target: Combatant, amount: int) -> void:
	if target == null or amount <= 0 or target.is_untargetable():
		return
	if attacker != null:
		target._set_last_attacker(attacker.side, attacker.slot)
	if target._is_bathing() and target._does_bath_spill():
		_spill_bath(target)
	var before := target.hp
	var new_hp := before - amount
	if new_hp > 0 and target._is_hanging():
		# 先结算本次伤害，再由命中后逻辑装死挂着
		pass
	if new_hp <= 0 and target.can_trigger_play_dead():
		target.enter_play_dead()
		_emit(
			{
				"type": "hit",
				"side": target.side,
				"slot": target.slot,
				"amount": before,
				"hp_after": 0,
				"unit_id": target.unit_id,
			}
		)
		_emit(
			{
				"type": "play_dead",
				"side": target.side,
				"slot": target.slot,
				"unit_id": target.unit_id,
			}
		)
		_emit({"type": "cancel", "side": target.side, "slot": target.slot, "reason": &"play_dead"})
		_habits.on_hit_resolved(attacker, target, before)
		_combos.on_play_dead(target)
		_on_ally_hurt(target.side, target)
		_notify_wets()
		return
	if new_hp <= 0:
		target.mark_fainted()
		_emit(
			{
				"type": "hit",
				"side": target.side,
				"slot": target.slot,
				"amount": amount,
				"hp_after": 0,
				"unit_id": target.unit_id,
			}
		)
		_emit(
			{
				"type": "faint",
				"side": target.side,
				"slot": target.slot,
				"unit_id": target.unit_id,
			}
		)
		_habits.on_hit_resolved(attacker, target, amount)
		_habits.on_faint(target)
		_on_ally_hurt(target.side, target)
		return
	target.hp = new_hp
	_emit(
		{
			"type": "hit",
			"side": target.side,
			"slot": target.slot,
			"amount": amount,
			"hp_after": target.hp,
			"unit_id": target.unit_id,
		}
	)
	_habits.on_hit_resolved(attacker, target, amount)
	if target._is_hanging():
		_skills.maybe_hang_play_dead(target)
	_on_ally_hurt(target.side, target)
	_notify_wets()


func _on_ally_hurt(side: int, hurt: Combatant) -> void:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit == null or not unit.is_alive() or unit == hurt:
			continue
		if str(unit.skill.get("trigger", "")) != "on_battle_start_or_ally_hurt":
			continue
		_do_heal_lowest_ally(unit)


func _tail_guard_absorb_times(guard: Combatant) -> int:
	## 蝴蝶结选「摇尾巴多吸一次」：默认 1 次，戴蝴蝶结 2 次；比例仍用 redirect_hit.absorb_ratio。
	if guard != null and guard.item_id() == "bow":
		return 2
	return 1


func _find_tail_guard(side: int) -> Combatant:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit == null or not unit.is_alive() or unit.is_play_dead():
			continue
		if str(unit.skill.get("trigger", "")) == "on_front_ally_hit":
			return unit
	return null


func _is_front(slot: int) -> bool:
	return slot == Board.Slot.FRONT_LEFT or slot == Board.Slot.FRONT_RIGHT


func _select_attack_target(attacker_side: int, attacker: Combatant = null) -> Combatant:
	var enemy_side := _other_side(attacker_side)
	var focused := _focus_target(attacker_side)
	if focused != null:
		return focused
	if attacker != null and attacker.has_status("lured"):
		attacker.clear_status("lured")
		for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
			var lured_at: Combatant = _lines[enemy_side][slot]
			if lured_at != null and lured_at.is_alive() and not lured_at.is_untargetable():
				return lured_at
	for slot in _board.turn_order():
		var unit: Combatant = _lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			return unit
	return null


func _select_enemy_front(attacker_side: int, include_play_dead: bool = false) -> Combatant:
	var enemy_side := _other_side(attacker_side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _lines[enemy_side][slot]
		if _is_selectable(unit, false):
			return unit
	if include_play_dead:
		for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
			var pd: Combatant = _lines[enemy_side][slot]
			if _is_selectable(pd, true):
				return pd
	return _select_attack_target(attacker_side)


func _select_enemy_front_same_column(
	actor: Combatant, include_play_dead: bool = false
) -> Combatant:
	var enemy_side := _other_side(actor.side)
	var preferred: Array[int] = []
	match actor.slot:
		Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT:
			preferred = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
		Board.Slot.FRONT_RIGHT, Board.Slot.BACK_RIGHT:
			preferred = [Board.Slot.FRONT_RIGHT, Board.Slot.FRONT_LEFT]
		_:
			preferred = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
	for slot in preferred:
		var unit: Combatant = _lines[enemy_side][slot]
		if _is_selectable(unit, false):
			return unit
	if include_play_dead:
		for slot in preferred:
			var pd: Combatant = _lines[enemy_side][slot]
			if _is_selectable(pd, true):
				return pd
	return _select_enemy_front(actor.side, include_play_dead)


func _other_side(side: int) -> int:
	return Side.ENEMY if side == Side.PLAYER else Side.PLAYER


func _alive_count(side: int) -> int:
	var count := 0
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive():
			count += 1
	return count


func _check_finished() -> void:
	if _finished:
		return
	var player_alive := _alive_count(Side.PLAYER)
	var enemy_alive := _alive_count(Side.ENEMY)
	if player_alive == 0 and enemy_alive == 0:
		_finish(&"draw")
	elif enemy_alive == 0:
		_finish(&"player")
	elif player_alive == 0:
		_finish(&"enemy")


func _finish(who: StringName) -> void:
	_finished = true
	_winner = who
	_emit({"type": "battle_end", "winner": str(who)})


func _emit(event: Dictionary) -> void:
	_events.append(event)


func _deal_skill_damage(actor: Combatant, target: Combatant, amount: int) -> void:
	_apply_damage(actor, target, amount)
	if target != null:
		_habits.note_target_hit(actor, target, _beat)


func _join_one(mate: Combatant, target: Combatant, source_slot: int) -> void:
	if mate == null or target == null or not target.is_alive():
		return
	_emit(
		{
			"type": "habit_join",
			"side": mate.side,
			"slot": mate.slot,
			"target_side": target.side,
			"target_slot": target.slot,
			"unit_id": mate.unit_id,
			"source_slot": source_slot,
		}
	)
	_apply_damage(mate, target, mate.atk)
	_habits.note_target_hit(mate, target, _beat)


func _select_enemy_back(attacker_side: int) -> Combatant:
	var enemy_side := _other_side(attacker_side)
	for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
		var unit: Combatant = _lines[enemy_side][slot]
		if _is_selectable(unit, false):
			return unit
	return _select_attack_target(attacker_side)


func _select_ally_front(side: int) -> Combatant:
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive() and not unit.is_play_dead() and not unit._is_hidden():
			return unit
	for slot in range(Board.SLOT_COUNT):
		var any_ally: Combatant = _lines[side][slot]
		if any_ally != null and any_ally.is_alive() and not any_ally.is_play_dead():
			return any_ally
	return null


func _set_focus(side: int, target_side: int, target_slot: int, _beats: int) -> void:
	_focus[side] = {"side": target_side, "slot": target_slot}


func _focus_target(side: int) -> Combatant:
	var info: Dictionary = _focus[side]
	if info.is_empty():
		return null
	var unit: Combatant = get_combatant(int(info.get("side", -1)), int(info.get("slot", -1)))
	if unit != null and unit.is_alive() and not unit.is_untargetable():
		return unit
	return null


func _is_selectable(unit: Combatant, include_play_dead: bool) -> bool:
	if unit == null or unit.is_fainted() or not unit.is_alive():
		return false
	if unit._is_hidden() or unit._is_slipper():
		return false
	if unit.is_play_dead():
		return include_play_dead
	if unit.is_untargetable():
		return false
	return true


func _spill_bath(bather: Combatant) -> void:
	var enemy_side := _other_side(bather.side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		_habits.register_puddle(enemy_side, slot, bather.side, bather.slot)
	bather._end_bath()


func _notify_wets() -> void:
	for side in [Side.PLAYER, Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _lines[side][slot]
			if unit != null and unit.has_status("wet"):
				_combos.on_unit_wet(unit)
