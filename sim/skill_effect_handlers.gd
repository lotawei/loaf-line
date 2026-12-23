class_name SkillEffectHandlers
extends RefCounted

## 通用技能效果 handler 块（原样从 sim/skill_runtime.gd 的 _effect_* 私有函数迁出，行为零变化）：
## damage / puddle / yawn / heal_lowest / heal_habits / throw_yarn / sunbathe / lend / slide / roll / wet，
## 以及它们依赖的目标选择 / 治疗 / 数量 helper。
## `host` 为 SkillRuntime 实例：动态读 `host._battle` 并调既有 helper（`host._apply_drowsy_with_items` /
## `host.friendly_interact`）；不反向引用 SkillRuntime 以避免 class_name 循环
## （同 sim/philosophy_effects.gd / skill_status_effects.gd）。
## skill_runtime.gd 保留同名薄委托方法，_apply_effect match / Battle / 测试调用路径不变。


static func effect_damage(
	host, actor: Combatant, effect: Dictionary, etype: String, context_target: Combatant
) -> Combatant:
	var target: Combatant = context_target
	if etype == "damage_enemy_front":
		target = host._battle._select_enemy_front(actor.side, false)
	elif etype == "damage_enemy_back":
		target = host._battle._select_enemy_back(actor.side)
	elif target == null or not target.is_alive() or target.is_untargetable():
		target = host._battle._select_attack_target(actor.side)
	if target == null:
		return null
	host._battle._deal_skill_damage(actor, target, SkillEffectHandlers.amount(host, actor, effect))
	return target


static func effect_puddle(host, actor: Combatant, effect: Dictionary) -> Combatant:
	var target := SkillEffectHandlers.select_by_key(
		host, actor, str(effect.get("target", "enemy_front")), false
	)
	if target != null:
		host._battle._habits.register_puddle(target.side, target.slot, actor.side, actor.slot)
	return target


static func effect_yawn(
	host, actor: Combatant, effect: Dictionary, context_target: Combatant
) -> Combatant:
	var key := str(effect.get("target", "enemy_front_same_column"))
	var beats := int(effect.get("beats", 1))
	if key == "enemy_front_row":
		var last: Combatant = null
		var enemy_side: int = host._battle._other_side(actor.side)
		for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
			var unit: Combatant = host._battle.get_combatant(enemy_side, slot)
			if unit == null or not unit.is_alive():
				continue
			SkillEffectHandlers.apply_drowsy_with_items(host, unit, beats)
			last = unit
		actor._mark_just_yawned()
		return last
	var target := SkillEffectHandlers.select_by_key(host, actor, key, true)
	if target == null and context_target != null:
		target = context_target
	if target == null:
		return null
	SkillEffectHandlers.apply_drowsy_with_items(host, target, beats)
	actor._mark_just_yawned()
	return target


static func effect_heal_lowest(host, actor: Combatant, amount: int) -> Combatant:
	var lowest := SkillEffectHandlers.lowest_ally(host, actor, false)
	if lowest != null:
		SkillEffectHandlers.heal_unit(host, actor, lowest, amount)
	return lowest


static func effect_heal_habits(host, actor: Combatant, effect: Dictionary) -> void:
	var wanted: Array = effect.get("habits", [])
	var amount := int(effect.get("amount", 1))
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = host._battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		var ok := false
		for habit_id in wanted:
			if ally.has_habit(str(habit_id)):
				ok = true
				break
		if ok:
			SkillEffectHandlers.heal_unit(host, actor, ally, amount)


static func effect_throw_yarn(host, actor: Combatant, effect: Dictionary) -> Combatant:
	var grown: bool = host._battle._habits._token_max_size("yarn") >= 2
	var target: Combatant = host._battle._select_enemy_back(actor.side)
	if target == null:
		target = host._battle._select_enemy_front(actor.side, false)
	if target != null:
		host._battle._deal_skill_damage(
			actor, target, SkillEffectHandlers.amount(host, actor, effect)
		)
		target.apply_status("drowsy", int(effect.get("tangle_beats", 1)))
		target._mark_just_yawned()
		(
			host
			. _battle
			. _emit(
				{
					"type": "status_applied",
					"status": "drowsy",
					"side": target.side,
					"slot": target.slot,
					"beats": int(effect.get("tangle_beats", 1)),
				}
			)
		)
	if grown:
		for slot in range(Board.SLOT_COUNT):
			var enemy: Combatant = host._battle.get_combatant(
				host._battle._other_side(actor.side), slot
			)
			if enemy == null or not enemy.is_alive() or enemy == target:
				continue
			enemy.apply_status("drowsy", int(effect.get("tangle_beats", 1)))
	return target


static func effect_sunbathe(host, actor: Combatant, effect: Dictionary) -> void:
	if actor.has_status("wet"):
		var shield := int(effect.get("nearby_nap_shield", 1))
		for slot in host._battle._habits.adjacent_slots(actor.slot):
			var ally: Combatant = host._battle.get_combatant(actor.side, slot)
			if ally != null and ally.is_alive() and ally.has_habit("nap"):
				ally._add_shield(shield)
				ally.apply_status("nap_blanket", 1)
	else:
		SkillEffectHandlers.heal_unit(host, actor, actor, int(effect.get("heal", 1)))


static func effect_lend(host, actor: Combatant, effect: Dictionary) -> Combatant:
	var target := SkillEffectHandlers.needy_adjacent(host, actor)
	if target == null:
		return null
	target._add_shield(int(effect.get("amount", 1)))
	if bool(effect.get("pass_among_lively", false)) and target.has_habit("lively"):
		target._add_shield(0)
	if bool(effect.get("friendly_lick", false)):
		SkillEffectHandlers.friendly_interact(host, actor, target)
	return target


static func effect_slide(host, actor: Combatant, effect: Dictionary) -> Combatant:
	var target: Combatant = host._battle._select_enemy_front(actor.side, false)
	if target == null:
		return null
	var amount := SkillEffectHandlers.amount(host, actor, effect)
	if host._battle._habits._cell_has_puddle(target.side, target.slot):
		amount += int(effect.get("puddle_bonus", 1))
	host._battle._deal_skill_damage(actor, target, amount)
	return target


static func effect_roll(host, actor: Combatant, effect: Dictionary) -> Combatant:
	var eaten: int = host._battle._habits._consume_tokens(effect.get("eat_kinds", []), actor.side)
	var amount := (
		SkillEffectHandlers.amount(host, actor, effect)
		+ eaten * int(effect.get("bonus_per_eat", 1))
	)
	var target: Combatant = host._battle._select_enemy_front(actor.side, false)
	if target == null:
		target = host._battle._select_attack_target(actor.side)
	if target != null:
		host._battle._deal_skill_damage(actor, target, amount)
	return target


static func effect_wet(host, actor: Combatant, effect: Dictionary) -> Combatant:
	var target := SkillEffectHandlers.select_by_key(
		host, actor, str(effect.get("target", "enemy_front")), true
	)
	if target != null:
		target.apply_status("wet", int(effect.get("beats", 2)))
	return target


static func pounce_with_squeezers(host, cat: Combatant, target: Combatant) -> void:
	if target == null or not target.is_alive():
		return
	for slot in host._battle._habits.adjacent_slots(cat.slot):
		var ally: Combatant = host._battle.get_combatant(cat.side, slot)
		if (
			ally == null
			or not ally.is_alive()
			or ally.is_play_dead()
			or not ally.has_habit("lively")
		):
			continue
		(
			host
			. _battle
			. _emit(
				{
					"type": "pounce",
					"side": ally.side,
					"slot": ally.slot,
					"unit_id": ally.unit_id,
					"target_side": target.side,
					"target_slot": target.slot,
				}
			)
		)
		host._battle._deal_skill_damage(ally, target, ally.atk)
		break


static func select_by_key(
	host, actor: Combatant, key: String, include_play_dead: bool
) -> Combatant:
	var found: Combatant = host._battle._select_enemy_front(actor.side, include_play_dead)
	match key:
		"enemy_front":
			found = host._battle._select_enemy_front(actor.side, include_play_dead)
		"enemy_front_same_column":
			found = host._battle._select_enemy_front_same_column(actor, include_play_dead)
		"enemy_back":
			found = host._battle._select_enemy_back(actor.side)
		"attack_target":
			found = host._battle._select_attack_target(actor.side)
		"ally_front":
			found = host._battle._select_ally_front(actor.side)
		"self":
			found = actor
		_:
			found = host._battle._select_enemy_front(actor.side, include_play_dead)
	return found


static func amount(_host, actor: Combatant, effect: Dictionary) -> int:
	var amount := actor.atk + actor.consume_stretch_bonus()
	if str(effect.get("amount_from", "")) != "atk":
		if effect.has("amount"):
			amount = int(effect.get("amount", amount))
	return amount


static func heal_unit(host, source: Combatant, target: Combatant, amount: int) -> void:
	(
		host
		. _battle
		. _heal_unit(
			target,
			amount,
			{
				"source_side": source.side,
				"source_slot": source.slot,
				"skill_id": source.skill_id,
			}
		)
	)


static func lowest_ally(host, actor: Combatant, include_self: bool = true) -> Combatant:
	var lowest: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = host._battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if not include_self and ally == actor:
			continue
		if lowest == null or ally.hp < lowest.hp:
			lowest = ally
	return lowest


static func invite_lively(host, actor: Combatant, target: Combatant) -> void:
	if target == null:
		return
	for slot in host._battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = host._battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if not ally.has_habit("lively") or ally == actor:
			continue
		host._battle._join_one(ally, target, actor.slot)
		break


static func needy_adjacent(host, actor: Combatant) -> Combatant:
	var best: Combatant = null
	for slot in host._battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = host._battle.get_combatant(actor.side, slot)
		if ally == null or ally.is_fainted():
			continue
		if ally.is_play_dead():
			return ally
		if not ally.is_alive():
			continue
		if best == null:
			best = ally
		elif ally.hp < best.hp:
			best = ally
		elif (
			ally.hp == best.hp
			and host._battle._is_front(ally.slot)
			and not host._battle._is_front(best.slot)
		):
			best = ally
	return best


static func effect_heal_count(host, actor: Combatant, effect: Dictionary) -> void:
	var amount := int(effect.get("amount", 1))
	var count := int(effect.get("count", 1))
	var include_self := bool(effect.get("include_self", false))
	var picks: Array = []
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = host._battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if not include_self and ally == actor:
			continue
		picks.append(ally)
	picks.sort_custom(func(a, b): return a.hp < b.hp)
	var healed_n := 0
	for ally2 in picks:
		if healed_n >= count:
			break
		if ally2 == actor:
			continue
		SkillEffectHandlers.heal_unit(host, actor, ally2, amount)
		healed_n += 1
	if include_self and actor.is_alive() and not actor.is_play_dead():
		SkillEffectHandlers.heal_unit(host, actor, actor, amount)


static func on_attacker_missed(host, attacker: Combatant) -> void:
	## 通用：装死单位若带 scare_on_miss_while_play_dead，打空者下一拍犹豫。
	if attacker == null:
		return
	var enemy_side: int = host._battle._other_side(attacker.side)
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._battle.get_combatant(enemy_side, slot)
		if unit == null or not unit.is_play_dead():
			continue
		var scare := false
		var hesitate := 1
		for effect in unit.skill.get("effects", []):
			if str(effect.get("type", "")) == "scare_on_miss_while_play_dead":
				scare = true
				hesitate = int(effect.get("hesitate_beats", 1))
				break
		if not scare:
			continue
		unit._force_wake()
		(
			host
			. _battle
			. _emit(
				{
					"type": "revive",
					"side": unit.side,
					"slot": unit.slot,
					"hp": unit.hp,
					"unit_id": unit.unit_id,
					"source": "scare",
				}
			)
		)
		attacker.apply_status("hesitate", hesitate)
		(
			host
			. _battle
			. _emit(
				{
					"type": "status_applied",
					"status": "hesitate",
					"side": attacker.side,
					"slot": attacker.slot,
					"beats": hesitate,
				}
			)
		)
		break


static func reduce_incoming(host, target: Combatant, attacker: Combatant, amount: int) -> int:
	var remaining := amount
	if target.has_status("raincoat") and attacker != null and attacker.is_alive():
		attacker.apply_status("wet", 2)
		(
			host
			. _battle
			. _emit(
				{
					"type": "status_applied",
					"status": "wet",
					"side": attacker.side,
					"slot": attacker.slot,
					"beats": 2,
				}
			)
		)
	if str(target.skill.get("trigger", "")) != "on_hit_taken":
		return remaining
	host._emit_skill(target)
	for effect in target.skill.get("effects", []):
		var etype := str(effect.get("type", ""))
		if etype == "drop_fur":
			host._battle._habits._drop_fur(target)
		elif etype == "slipper_flop" and target._can_enter_slipper():
			var reduce := int(effect.get("damage_reduce", 1))
			remaining = maxi(0, remaining - reduce)
			target._enter_slipper(int(effect.get("beats", 1)))
			host._battle._emit(
				{
					"type": "slipper",
					"side": target.side,
					"slot": target.slot,
					"unit_id": target.unit_id
				}
			)
	return remaining


static func maybe_hang_play_dead(host, target: Combatant) -> bool:
	if target == null or not target._is_hanging():
		return false
	if not target.can_trigger_play_dead() and target._play_dead_used:
		# 送信挂着被打：即使没有 on_lethal，也装死一拍
		pass
	if target.is_play_dead() or target.is_fainted():
		return false
	var beats := 1
	for effect in target.skill.get("effects", []):
		if str(effect.get("type", "")) == "deliver_mail":
			beats = int(effect.get("on_hit_play_dead_beats", 1))
	target.enter_play_dead(beats, 1)
	host._battle._emit(
		{"type": "play_dead", "side": target.side, "slot": target.slot, "unit_id": target.unit_id}
	)
	return true


static func apply_lemon_on_lick(host, source: Combatant, target: Combatant) -> void:
	## 柠檬片：被舔到酸得弹起来——清 drowsy（提前醒）。装死反击仍走 friendly_interact。
	if source == null or target == null:
		return
	var sour := source.item_id() == "lemon_slice" or target.item_id() == "lemon_slice"
	if not sour:
		return
	if target.has_status("drowsy"):
		target.clear_status("drowsy")
		(
			host
			. _battle
			. _emit(
				{
					"type": "status_cleared",
					"status": "drowsy",
					"side": target.side,
					"slot": target.slot,
					"source": "lemon_slice",
				}
			)
		)
	if source.has_status("drowsy"):
		source.clear_status("drowsy")


static func apply_drowsy_with_items(host, unit: Combatant, beats: int) -> void:
	## 小被子：被哈欠时改为回 1 血（dried_fish/fluff 量）再睡 1 拍（无半拍系统）。
	if unit == null or beats <= 0:
		return
	if unit.item_id() == "small_quilt":
		host._battle._heal_unit(unit, 1, {"source": "small_quilt"})
		unit.apply_status("drowsy", maxi(1, beats))
		unit._mark_just_yawned()
		(
			host
			. _battle
			. _emit(
				{
					"type": "status_applied",
					"status": "drowsy",
					"side": unit.side,
					"slot": unit.slot,
					"beats": maxi(1, beats),
					"source": "small_quilt",
				}
			)
		)
		return
	unit.apply_status("drowsy", beats)
	unit._mark_just_yawned()
	(
		host
		. _battle
		. _emit(
			{
				"type": "status_applied",
				"status": "drowsy",
				"side": unit.side,
				"slot": unit.slot,
				"beats": beats,
			}
		)
	)


static func friendly_interact(host, source: Combatant, target: Combatant) -> bool:
	if source == null or target == null:
		return false
	SkillEffectHandlers.apply_lemon_on_lick(host, source, target)
	if not target.is_play_dead():
		return false
	target._force_wake()
	(
		host
		. _battle
		. _emit(
			{
				"type": "revive",
				"side": target.side,
				"slot": target.slot,
				"hp": target.hp,
				"unit_id": target.unit_id,
				"source": "friendly",
			}
		)
	)
	var dmg := target.atk + 1
	var victim: Combatant = host._battle.get_combatant(
		target._last_attacker_side, target._last_attacker_slot
	)
	if victim == null or not victim.is_alive() or victim.is_untargetable():
		victim = host._battle._select_enemy_front(target.side, false)
	if victim != null:
		(
			host
			. _battle
			. _emit(
				{
					"type": "counter",
					"side": target.side,
					"slot": target.slot,
					"target_side": victim.side,
					"target_slot": victim.slot,
					"damage": dmg,
					"unit_id": target.unit_id,
				}
			)
		)
		host._battle._deal_skill_damage(target, victim, dmg)
	host._battle._combos.on_friendly_wake(source, target)
	return true
