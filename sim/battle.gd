class_name Battle
extends RefCounted

## 拍子制自动战斗。确定性；事件单向交给表现层（tick / hit / cancel 及技能/系伤事件）。

enum Side { PLAYER, ENEMY }

var _catalog: UnitCatalog
var _board: Board
var _habits: HabitRuntime
var _lines: Array = []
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
	_habits.setup(_catalog, _lines, Callable(self, "_emit"))
	_rebuild_queue()


func place(side: int, slot: int, unit_id: String) -> void:
	assert(side == Side.PLAYER or side == Side.ENEMY)
	assert(slot >= 0 and slot < Board.SLOT_COUNT)
	var def := _catalog.get_unit(unit_id)
	assert(not def.is_empty(), "unknown unit %s" % unit_id)
	var skill_def := _catalog.get_skill(str(def.get("skill_id", "")))
	var unit := Combatant.new()
	unit.setup(def, side, slot, skill_def)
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
	_habits.setup(_catalog, _lines, Callable(self, "_emit"))
	_habits.recompute()
	_emit({"type": "battle_start"})
	_habits.on_battle_start()
	_trigger_battle_start_heals()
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
		if actor.is_play_dead():
			_emit(
				{
					"type": "skip",
					"side": side,
					"slot": slot,
					"reason": "play_dead",
					"unit_id": actor.unit_id,
				}
			)
			if actor.tick_play_dead():
				_emit(
					{
						"type": "revive",
						"side": side,
						"slot": slot,
						"hp": actor.hp,
						"unit_id": actor.unit_id,
					}
				)
			_check_finished()
			return not _finished
		var skip_reason := actor.consume_status_for_action()
		if skip_reason != "":
			_emit(
				{
					"type": "skip",
					"side": side,
					"slot": slot,
					"reason": skip_reason,
					"unit_id": actor.unit_id,
				}
			)
			_check_finished()
			return not _finished
		_perform_action(actor)
		_habits.after_action(actor)
		_check_finished()
		return not _finished
	return false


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


func events() -> Array:
	return _events.duplicate(true)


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
		return
	var trigger := str(actor.skill.get("trigger", ""))
	if trigger == "as_action":
		_perform_as_action_skill(actor)
		return
	_perform_basic_attack(actor)


func _perform_basic_attack(actor: Combatant) -> void:
	var target := _select_attack_target(actor.side)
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


func _perform_as_action_skill(actor: Combatant) -> void:
	var effects: Array = actor.skill.get("effects", [])
	_emit(
		{
			"type": "skill",
			"side": actor.side,
			"slot": actor.slot,
			"skill_id": actor.skill_id,
			"unit_id": actor.unit_id,
		}
	)
	var skill_target: Combatant = null
	for effect in effects:
		var etype := str(effect.get("type", ""))
		if etype == "damage_enemy_front":
			var target := _select_enemy_front(actor.side)
			if target == null:
				continue
			skill_target = target
			var amount := actor.atk + actor.consume_stretch_bonus()
			if str(effect.get("amount_from", "")) != "atk":
				amount = int(effect.get("amount", actor.atk))
			_apply_damage(actor, target, amount)
			_habits.note_target_hit(actor, target, _beat)
		elif etype == "leave_puddle":
			var puddle_target := _select_enemy_front(actor.side)
			if puddle_target != null:
				_habits.register_puddle(
					puddle_target.side, puddle_target.slot, actor.side, actor.slot
				)
	if skill_target != null:
		_trigger_lively_join(actor, skill_target)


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
	if str(actor.skill.get("trigger", "")) != "after_basic_attack":
		return
	_emit(
		{
			"type": "skill",
			"side": actor.side,
			"slot": actor.slot,
			"skill_id": actor.skill_id,
			"unit_id": actor.unit_id,
		}
	)
	for effect in actor.skill.get("effects", []):
		var etype := str(effect.get("type", ""))
		if etype == "delay_action":
			var delayed := _select_enemy_front_same_column(actor)
			if delayed != null:
				delayed.apply_status("drowsy", int(effect.get("beats", 1)))
				_emit(
					{
						"type": "status_applied",
						"status": "drowsy",
						"side": delayed.side,
						"slot": delayed.slot,
						"beats": int(effect.get("beats", 1)),
					}
				)
		elif etype == "miss_prone":
			if target != null and target.is_alive() and not target.is_play_dead():
				target.apply_status("miss_prone", int(effect.get("beats", 1)))
				_emit(
					{
						"type": "status_applied",
						"status": "miss_prone",
						"side": target.side,
						"slot": target.slot,
						"beats": int(effect.get("beats", 1)),
					}
				)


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
	var amount := 1
	for effect in healer.skill.get("effects", []):
		if str(effect.get("type", "")) == "heal_lowest_ally":
			amount = int(effect.get("amount", 1))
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
	remaining = _habits.before_damage(target, remaining, attacker)
	if remaining <= 0:
		_habits.on_hit_resolved(attacker, target, 0)
		return
	if _is_front(target.slot):
		var guard := _find_tail_guard(target.side)
		if guard != null and guard != target:
			var absorbed: int = (remaining + 1) / 2
			absorbed = mini(absorbed, remaining)
			var front_part := remaining - absorbed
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
				var guard_dmg := _habits.before_damage(guard, absorbed, attacker)
				if guard_dmg > 0:
					_deal_direct(attacker, guard, guard_dmg)
				else:
					_habits.on_hit_resolved(attacker, guard, 0)
			return
	_deal_direct(attacker, target, remaining)


func _deal_direct(attacker: Combatant, target: Combatant, amount: int) -> void:
	if target == null or amount <= 0 or target.is_untargetable():
		return
	var before := target.hp
	var new_hp := before - amount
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
		_on_ally_hurt(target.side, target)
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
	_on_ally_hurt(target.side, target)


func _on_ally_hurt(side: int, hurt: Combatant) -> void:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit == null or not unit.is_alive() or unit == hurt:
			continue
		if str(unit.skill.get("trigger", "")) != "on_battle_start_or_ally_hurt":
			continue
		_do_heal_lowest_ally(unit)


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


func _select_attack_target(attacker_side: int) -> Combatant:
	var enemy_side := _other_side(attacker_side)
	for slot in _board.turn_order():
		var unit: Combatant = _lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			return unit
	return null


func _select_enemy_front(attacker_side: int) -> Combatant:
	var enemy_side := _other_side(attacker_side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			return unit
	return _select_attack_target(attacker_side)


func _select_enemy_front_same_column(actor: Combatant) -> Combatant:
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
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			return unit
	return _select_enemy_front(actor.side)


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
