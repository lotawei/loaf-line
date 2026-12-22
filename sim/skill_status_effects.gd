class_name SkillStatusEffects
extends RefCounted

## 状态 / 姿态类辅助效果处理（原样从 sim/skill_runtime.gd 的 _effect_* 私有函数迁出，行为零变化）。
## `b` 为 Battle 实例：动态读 `_skills` / `_habits` / `_combos` 并调 `get_combatant` / `_emit` 等
## （不写 `b: Battle` 以避免与 Battle 的 class_name 循环引用，同 sim/battle_targets.gd / philosophy_ledger.gd）。
## skill_runtime._apply_effect 的 match 分支直接调这里；不碰伤害 / 治疗 / 目标选择 helper，不改 RNG。


static func miss_prone(b, effect: Dictionary, context_target: Combatant) -> Combatant:
	if context_target == null or not context_target.is_alive() or context_target.is_play_dead():
		return context_target
	context_target.apply_status("miss_prone", int(effect.get("beats", 1)))
	(
		b
		. _emit(
			{
				"type": "status_applied",
				"status": "miss_prone",
				"side": context_target.side,
				"slot": context_target.slot,
				"beats": int(effect.get("beats", 1)),
			}
		)
	)
	return context_target


static func raincoat(b, actor: Combatant, effect: Dictionary) -> Combatant:
	var target: Combatant = b._select_ally_front(actor.side)
	if target == null:
		return null
	target.apply_status("raincoat", 2)
	(
		b
		. _emit(
			{
				"type": "status_applied",
				"status": "raincoat",
				"side": target.side,
				"slot": target.slot,
				"beats": int(effect.get("slip_immunity", 1)),
			}
		)
	)
	return target


static func mark_focus(b, actor: Combatant, effect: Dictionary) -> void:
	var enemy_side: int = b._other_side(actor.side)
	var best: Combatant = null
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = b.get_combatant(enemy_side, slot)
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			if best == null or unit.hp < best.hp:
				best = unit
	if best == null:
		best = b._select_attack_target(actor.side)
	# 血最低优先；若前排不是最低，改选全场最低
	for slot in range(Board.SLOT_COUNT):
		var unit2: Combatant = b.get_combatant(enemy_side, slot)
		if unit2 == null or not unit2.is_alive() or unit2.is_untargetable():
			continue
		if best == null or unit2.hp < best.hp:
			best = unit2
	if best == null:
		return
	b._set_focus(actor.side, best.side, best.slot, int(effect.get("beats", 1)))
	(
		b
		. _emit(
			{
				"type": "focus",
				"side": actor.side,
				"slot": actor.slot,
				"target_side": best.side,
				"target_slot": best.slot,
				"unit_id": actor.unit_id,
			}
		)
	)


static func lure(b, actor: Combatant, effect: Dictionary) -> void:
	var habit_id := str(effect.get("habit", "glutton"))
	var beats := int(effect.get("beats", 1))
	var enemy_side: int = b._other_side(actor.side)
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = b.get_combatant(enemy_side, slot)
		if unit != null and unit.is_alive() and unit.has_habit(habit_id):
			unit.apply_status("lured", beats)


static func hug(b, actor: Combatant, effect: Dictionary) -> void:
	var hugged := nearest_ally(b, actor)
	if hugged == null:
		return
	var beats := int(effect.get("sleep_beats", 1))
	var shield := int(effect.get("shield", 1))
	for unit in [actor, hugged]:
		unit.apply_status("drowsy", beats)
		unit._add_shield(shield)
		unit.apply_status("nap_blanket", 1)
	if bool(effect.get("stretch_hugged", false)):
		hugged._mark_stretch_ready()
	(
		b
		. _emit(
			{
				"type": "hug",
				"side": actor.side,
				"slot": actor.slot,
				"target_slot": hugged.slot,
				"unit_id": actor.unit_id,
			}
		)
	)


static func bath(b, actor: Combatant, effect: Dictionary) -> void:
	actor._enter_bath(
		int(effect.get("damage_reduce", 2)), bool(effect.get("on_hit_puddle_enemy_row", true))
	)
	b._emit({"type": "bath", "side": actor.side, "slot": actor.slot, "unit_id": actor.unit_id})


static func hide(b, actor: Combatant, effect: Dictionary) -> void:
	actor._enter_hide(int(effect.get("beats", 2)))
	b._emit({"type": "hide", "side": actor.side, "slot": actor.slot, "unit_id": actor.unit_id})
	b._skills.validate_link()
	var squeezed := false
	for slot in b._habits.adjacent_slots(actor.slot):
		var ally: Combatant = b.get_combatant(actor.side, slot)
		if ally != null and ally.is_alive() and ally.has_habit("lively"):
			actor._mark_squeezed(int(effect.get("squeeze_burst_beats", 1)))
			squeezed = true
			break
	if actor.item_id() == "bell_collar":
		## 铃铛项圈代价：戴着钻纸箱更容易被挤（少躲一拍，接 box_squeeze 触发）。
		actor._mark_squeezed(int(effect.get("squeeze_burst_beats", 1)))
		squeezed = true
		(
			b
			. _emit(
				{
					"type": "item_proc",
					"item_id": "bell_collar",
					"side": actor.side,
					"slot": actor.slot,
					"unit_id": actor.unit_id,
				}
			)
		)
	if squeezed:
		b._combos.emit_combo("box_squeeze", actor.side, actor.slot)


static func mail(b, actor: Combatant, effect: Dictionary) -> Combatant:
	var target: Combatant = b._select_ally_front(actor.side)
	if target == null:
		return null
	target._add_shield(int(effect.get("shield", 1)))
	if bool(effect.get("hang", true)):
		actor._set_hanging(true)
	return target


static func nearest_ally(b, actor: Combatant) -> Combatant:
	for slot in b._habits.adjacent_slots(actor.slot):
		var ally: Combatant = b.get_combatant(actor.side, slot)
		if ally != null and ally.is_alive() and not ally.is_play_dead() and not ally._is_hidden():
			return ally
	return null


static func miss_prone_row(b, actor: Combatant, effect: Dictionary) -> void:
	var beats := int(effect.get("beats", 1))
	var enemy_side: int = b._other_side(actor.side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = b.get_combatant(enemy_side, slot)
		if unit == null or not unit.is_alive() or unit.is_play_dead():
			continue
		unit.apply_status("miss_prone", beats)
		(
			b
			. _emit(
				{
					"type": "status_applied",
					"status": "miss_prone",
					"side": unit.side,
					"slot": unit.slot,
					"beats": beats,
				}
			)
		)
