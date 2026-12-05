class_name ComboRuntime
extends RefCounted

## 八个组合的触发检测。条件来自 data/combos，效果做成通用钩子。

var _battle: Battle
var _catalog: ComboCatalog
var _fired: Dictionary = {}


func setup(battle: Battle) -> void:
	_battle = battle
	_catalog = ComboCatalog.new()
	_catalog.load_all()
	_fired.clear()


func emit_combo(combo_id: String, side: int = 0, slot: int = -1) -> bool:
	if _fired.get(combo_id, false):
		return false
	if not _catalog.has_combo(combo_id):
		return false
	_fired[combo_id] = true
	var def := _catalog.get_combo(combo_id)
	(
		_battle
		. _emit(
			{
				"type": "combo",
				"combo_id": combo_id,
				"name": str(def.get("name", combo_id)),
				"side": side,
				"slot": slot,
			}
		)
	)
	return true


func on_battle_start() -> void:
	_check_group_nap()
	_check_treat_party()
	_check_yarn_pasta()


func on_friendly_wake(source: Combatant, target: Combatant) -> void:
	if target == null:
		return
	emit_combo("lick_wake", target.side, target.slot)
	(
		_battle
		. _emit(
			{
				"type": "habit",
				"effect": "friendly_wake_counter",
				"side": target.side,
				"slot": target.slot,
				"source_slot": -1 if source == null else source.slot,
			}
		)
	)


func on_unit_wet(unit: Combatant) -> void:
	if unit == null or not unit.has_habit("fluffy") or not unit.has_status("wet"):
		return
	if not _battle._habits._is_shake_dry_done(unit.side):
		return
	if emit_combo("wet_sponge", unit.side, unit.slot):
		# 湿毛垫挡伤更高：给毛茸茸一层额外护盾，并把毛团视为会砸滑的海绵
		for slot in range(Board.SLOT_COUNT):
			var ally: Combatant = _battle.get_combatant(unit.side, slot)
			if (
				ally != null
				and ally.is_alive()
				and ally.has_habit("fluffy")
				and ally.has_status("wet")
			):
				ally._add_shield(1)


func on_fur_block(target: Combatant, attacker: Combatant) -> void:
	if not _fired.get("wet_sponge", false):
		return
	if attacker != null and target != null:
		_battle._habits._slip_attacker(attacker, target)


func on_tail_guard(guard: Combatant, _target: Combatant) -> void:
	if guard == null:
		return
	if _front_play_dead(guard.side):
		emit_combo("tail_cover", guard.side, guard.slot)


func on_play_dead(unit: Combatant) -> void:
	if unit == null:
		return
	if _battle.active_habit_tier(unit.side, "playdead") < 2:
		return
	if unit.has_status("drowsy") or unit._has_just_yawned():
		if emit_combo("yawn_playdead", unit.side, unit.slot):
			unit._extend_play_dead(1)


func after_attack_statuses(target: Combatant) -> void:
	## 同一击里先致死装死、再被哈欠传到时补检。
	if target != null and target.is_play_dead():
		on_play_dead(target)
	if target != null and target.has_status("wet"):
		on_unit_wet(target)


func _check_group_nap() -> void:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		if _battle.active_habit_tier(side, "nap") < 4:
			continue
		if not _side_has_skill(side, ["yawn", "heavy_yawn"]):
			continue
		emit_combo("group_nap", side, -1)


func _check_treat_party() -> void:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		if _habit_count(side, "lively") < 1:
			continue
		if not _has_treat_share(side):
			continue
		# 凑热闹围过来分食：每位凑热闹再治 1
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive() or unit.is_play_dead():
				continue
			if unit.has_habit("lively"):
				var healed := unit.heal(1)
				(
					_battle
					. _emit(
						{
							"type": "heal",
							"side": unit.side,
							"slot": unit.slot,
							"amount": healed,
							"source": "combo",
							"skill_id": "treat_party",
						}
					)
				)
		emit_combo("treat_party", side, -1)


func _check_yarn_pasta() -> void:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		if not _battle._habits._has_token("yarn"):
			continue
		if not _has_glutton(side):
			continue
		# 开场把一次「吃」用在毛线球上，毛线球变大
		var grown := _battle._habits._grow_token("yarn", 1)
		if grown <= 0:
			continue
		emit_combo("yarn_pasta", side, -1)


func _has_treat_share(side: int) -> bool:
	if _battle.active_habit_tier(side, "glutton") >= 2:
		return true
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _battle.get_combatant(side, slot)
		if unit == null:
			continue
		if str(unit.skill.get("trigger", "")) == "on_battle_start_or_ally_hurt":
			return true
	return false


func _has_glutton(side: int) -> bool:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _battle.get_combatant(side, slot)
		if unit != null and unit.is_alive() and unit.has_habit("glutton"):
			return true
	return false


func _side_has_skill(side: int, skill_ids: Array) -> bool:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _battle.get_combatant(side, slot)
		if unit != null and str(unit.skill_id) in skill_ids:
			return true
	return false


func _habit_count(side: int, habit_id: String) -> int:
	return _battle.habit_count(side, habit_id)


func _front_play_dead(side: int) -> bool:
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _battle.get_combatant(side, slot)
		if unit != null and unit.is_play_dead():
			return true
	return false
