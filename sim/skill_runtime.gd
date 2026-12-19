class_name SkillRuntime
extends RefCounted

## 通用技能效果解释器。按 trigger / type 执行，不为单只角色打补丁。

## 能在自己出手时作为主动技能结算的 trigger（创可贴「首动优先放技能」只认这些）。
## 被动反应类 on_lethal / on_hit_taken / on_front_ally_hit 只由战斗流程触发；
## 把它们当行动结算时，技能效果在 _apply_effect 里没有主动分支（play_dead / redirect_hit /
## slipper_flop 都是空转），硬走只会白丢这一拍普攻。
const FIRST_ACTION_TRIGGERS := [
	"after_basic_attack", "on_battle_start", "on_battle_start_or_ally_hurt"
]

const PhilosophyRuntimeScript := preload("res://sim/philosophy_runtime.gd")

var _battle: Battle
var _philosophy: RefCounted = PhilosophyRuntimeScript.new()  ## 处世哲学技能 helper（sim/philosophy_runtime.gd）


func setup(battle: Battle) -> void:
	_battle = battle
	_philosophy.setup(battle)


func on_battle_start() -> void:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			_run_effect_list(unit, unit.skill.get("start_effects", []), null, false)
			if str(unit.skill.get("trigger", "")) == "on_battle_start":
				_emit_skill(unit)
				_run_effect_list(unit, unit.skill.get("effects", []), null, false)


func perform_as_action(actor: Combatant) -> void:
	if actor == null:
		return
	var interval := int(actor.skill.get("act_interval", 1))
	if interval > 1 and not actor._is_charged():
		actor._set_charged(true)
		_emit_skill(actor)
		_run_effect_list(actor, actor.skill.get("effects", []), null, true, "before")
		return
	if interval > 1:
		actor._set_charged(false)
	_emit_skill(actor)
	_run_effect_list(actor, actor.skill.get("effects", []), null, true)


func can_cast_priority_skill(actor: Combatant) -> bool:
	## 创可贴首动优先技能是否成立：技能本身得是主动型 trigger。
	if actor == null:
		return false
	return FIRST_ACTION_TRIGGERS.has(str(actor.skill.get("trigger", "")))


func perform_priority_skill(actor: Combatant) -> void:
	## 创可贴首动：跳过普攻，直接按技能 effects 结算（不为单只角色分支）。
	if actor == null:
		return
	_emit_skill(actor)
	var trigger := str(actor.skill.get("trigger", ""))
	if trigger == "after_basic_attack":
		var target: Combatant = _battle._select_attack_target(actor.side, actor)
		_run_effect_list(actor, actor.skill.get("effects", []), target, false)
	elif trigger == "on_battle_start" or trigger == "on_battle_start_or_ally_hurt":
		_run_effect_list(actor, actor.skill.get("effects", []), null, false)
	else:
		_run_effect_list(actor, actor.skill.get("effects", []), null, true)


func on_attacker_missed(attacker: Combatant) -> void:
	## 通用：装死单位若带 scare_on_miss_while_play_dead，打空者下一拍犹豫。
	if attacker == null:
		return
	var enemy_side := _battle._other_side(attacker.side)
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _battle.get_combatant(enemy_side, slot)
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
			_battle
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
			_battle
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


func after_basic_attack(actor: Combatant, target: Combatant) -> void:
	if str(actor.skill.get("trigger", "")) != "after_basic_attack":
		return
	_emit_skill(actor)
	_run_effect_list(actor, actor.skill.get("effects", []), target, false)


func note_attack_resolved(attacker: Combatant, beat: int, killed: bool) -> void:
	## 习得性无助等「攻击未击杀」光环：交给 PhilosophyRuntime 结算（streak / 冷却 / hesitate）。
	_philosophy.note_attack_resolved(attacker, beat, killed)


func on_wuwei_lay_turn(actor: Combatant) -> void:
	## 无为而治躺平拍：相邻友军 +1 护盾并消耗 1 拍状态。
	_philosophy.on_wuwei_lay_turn(actor)


func on_beat_tick(beat: int) -> void:
	_philosophy.on_beat_tick(beat)


func on_damage_settled(attacker: Combatant, target: Combatant, raw_incoming: int) -> void:
	_philosophy.on_damage_settled(attacker, target, raw_incoming)


func on_unit_dead(unit: Combatant) -> void:
	_philosophy.on_unit_dead(unit)


func on_ally_faint_after(fainted: Combatant) -> void:
	_philosophy.on_ally_faint_after(fainted)


func on_own_action(actor: Combatant) -> void:
	_philosophy.on_own_action(actor)


func on_skip_tick(actor: Combatant) -> void:
	_philosophy.on_skip_tick(actor)


func attack_bonus(attacker: Combatant) -> int:
	return _philosophy.attack_bonus(attacker)


func on_enlighten_end(unit: Combatant) -> void:
	_philosophy.resolve_enlighten_end(unit)


func modify_incoming(attacker: Combatant, target: Combatant, raw: int, is_dot: bool = false) -> int:
	return _philosophy.modify_incoming(attacker, target, raw, is_dot)


func account_damage(
	attacker: Combatant, target: Combatant, raw_incoming: int, no_ledger: bool
) -> void:
	_philosophy.account_damage(attacker, target, raw_incoming, no_ledger)


func roll_dodge(_attacker: Combatant, target: Combatant) -> bool:
	return _philosophy.roll_dodge(target)


func blur_whiff(actor: Combatant) -> bool:
	return _philosophy.roll_whiff(actor)


func link_partner(unit: Combatant) -> Combatant:
	return _philosophy.link_partner(unit)


func validate_link() -> void:
	_philosophy.validate_link()


func heal_unit(
	target: Combatant, amount: int, meta: Dictionary = {}, no_relink: bool = false
) -> int:
	return _philosophy.heal_unit(target, amount, meta, no_relink)


func reduce_incoming(target: Combatant, attacker: Combatant, amount: int) -> int:
	var remaining := amount
	if target.has_status("raincoat") and attacker != null and attacker.is_alive():
		attacker.apply_status("wet", 2)
		(
			_battle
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
	_emit_skill(target)
	for effect in target.skill.get("effects", []):
		var etype := str(effect.get("type", ""))
		if etype == "drop_fur":
			_battle._habits._drop_fur(target)
		elif etype == "slipper_flop" and target._can_enter_slipper():
			var reduce := int(effect.get("damage_reduce", 1))
			remaining = maxi(0, remaining - reduce)
			target._enter_slipper(int(effect.get("beats", 1)))
			_battle._emit(
				{
					"type": "slipper",
					"side": target.side,
					"slot": target.slot,
					"unit_id": target.unit_id
				}
			)
	return remaining


func maybe_hang_play_dead(target: Combatant) -> bool:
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
	_battle._emit(
		{"type": "play_dead", "side": target.side, "slot": target.slot, "unit_id": target.unit_id}
	)
	return true


func on_revive(unit: Combatant) -> void:
	if unit == null:
		return
	var effects: Array = unit.skill.get("revive_effects", [])
	if effects.is_empty():
		return
	_emit_skill(unit)
	_run_effect_list(unit, effects, null, false)


func try_pounce(actor: Combatant) -> void:
	_emit_skill(actor)
	var target_key := "pounce_target"
	if actor._is_squeezed():
		target_key = "squeeze_pounce_target"
	var dest := "enemy_back"
	for effect in actor.skill.get("effects", []):
		if str(effect.get("type", "")) == "hide_in_box":
			dest = str(effect.get(target_key, dest))
	var target := _select_by_key(actor, dest, false)
	(
		_battle
		. _emit(
			{
				"type": "pounce",
				"side": actor.side,
				"slot": actor.slot,
				"unit_id": actor.unit_id,
				"target_side": -1 if target == null else target.side,
				"target_slot": -1 if target == null else target.slot,
			}
		)
	)
	if target != null:
		_battle._deal_skill_damage(actor, target, actor.atk)
		if actor._is_squeezed():
			_pounce_with_squeezers(actor, target)


func apply_lemon_on_lick(source: Combatant, target: Combatant) -> void:
	## 柠檬片：被舔到酸得弹起来——清 drowsy（提前醒）。装死反击仍走 friendly_interact。
	if source == null or target == null:
		return
	var sour := source.item_id() == "lemon_slice" or target.item_id() == "lemon_slice"
	if not sour:
		return
	if target.has_status("drowsy"):
		target.clear_status("drowsy")
		(
			_battle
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


func _apply_drowsy_with_items(unit: Combatant, beats: int) -> void:
	## 小被子：被哈欠时改为回 1 血（dried_fish/fluff 量）再睡 1 拍（无半拍系统）。
	if unit == null or beats <= 0:
		return
	if unit.item_id() == "small_quilt":
		_battle._heal_unit(unit, 1, {"source": "small_quilt"})
		unit.apply_status("drowsy", maxi(1, beats))
		unit._mark_just_yawned()
		(
			_battle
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
		_battle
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


func friendly_interact(source: Combatant, target: Combatant) -> bool:
	if source == null or target == null:
		return false
	apply_lemon_on_lick(source, target)
	if not target.is_play_dead():
		return false
	target._force_wake()
	(
		_battle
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
	var victim: Combatant = _battle.get_combatant(
		target._last_attacker_side, target._last_attacker_slot
	)
	if victim == null or not victim.is_alive() or victim.is_untargetable():
		victim = _battle._select_enemy_front(target.side, false)
	if victim != null:
		(
			_battle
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
		_battle._deal_skill_damage(target, victim, dmg)
	_battle._combos.on_friendly_wake(source, target)
	return true


func _run_effect_list(
	actor: Combatant,
	effects: Array,
	context_target: Combatant,
	is_action: bool,
	only_when: String = ""
) -> void:
	var skill_target: Combatant = context_target
	var damaged_enemy := false
	for effect in effects:
		var when := str(effect.get("when", ""))
		if only_when != "" and when != only_when:
			# 蓄力拍只跑带 when 的效果，避免把伤害一并打出
			continue
		var tgt := _apply_effect(actor, effect, skill_target)
		if tgt != null:
			skill_target = tgt
			if tgt.side != actor.side and str(effect.get("type", "")).begins_with("damage"):
				damaged_enemy = true
			if (
				str(effect.get("type", ""))
				in ["throw_yarn", "slide_strike", "roll_and_eat", "extra_step", "head_in_sand"]
			):
				damaged_enemy = true
		if str(effect.get("type", "")) == "invite_lively_neighbor":
			damaged_enemy = false
	if is_action and damaged_enemy and skill_target != null and skill_target.side != actor.side:
		_battle._trigger_lively_join(actor, skill_target)


func _apply_effect(actor: Combatant, effect: Dictionary, context_target: Combatant) -> Combatant:
	var etype := str(effect.get("type", ""))
	var result: Combatant = context_target
	match etype:
		"damage_enemy_front", "damage_attack_target", "damage_enemy_back":
			result = _effect_damage(actor, effect, etype, context_target)
		"leave_puddle":
			result = _effect_puddle(actor, effect)
		"delay_action", "yawn", "tangle":
			result = _effect_yawn(actor, effect, context_target)
		"miss_prone":
			result = _effect_miss_prone(effect, context_target)
		"heal_self":
			_heal_unit(actor, actor, int(effect.get("amount", 1)))
			result = actor
		"heal_lowest_ally":
			result = _effect_heal_lowest(actor, int(effect.get("amount", 1)))
		"heal_allies_with_habits":
			_effect_heal_habits(actor, effect)
			result = actor
		"nap_blanket_if_drowsy_or_yawned":
			if actor.has_status("drowsy") or actor._has_just_yawned():
				actor._add_shield(int(effect.get("shield", 1)))
				actor.apply_status("nap_blanket", 1)
			result = actor
		"drop_fur":
			_battle._habits._drop_fur(actor)
			result = actor
		"grant_raincoat":
			result = _effect_raincoat(actor, effect)
		"spawn_yarn":
			_battle._habits._register_token(
				"yarn", actor.side, actor.slot, int(effect.get("size", 1))
			)
			result = actor
		"spawn_crumbs":
			_battle._habits._register_token("crumbs", actor.side, actor.slot, 1)
			result = actor
		"throw_yarn":
			result = _effect_throw_yarn(actor, effect)
		"invite_lively_neighbor":
			var invite_at := context_target
			if invite_at == null:
				invite_at = _battle._select_enemy_front(actor.side, false)
			_invite_lively(actor, invite_at)
			result = invite_at
		"mark_focus":
			_effect_mark_focus(actor, effect)
			result = actor
		"lure_enemies_with_habit":
			_effect_lure(actor, effect)
			result = actor
		"sunbathe":
			_effect_sunbathe(actor, effect)
			result = actor
		"hug_adjacent":
			_effect_hug(actor, effect)
			result = actor
		"lend_shield":
			result = _effect_lend(actor, effect)
		"bath":
			_effect_bath(actor, effect)
			result = actor
		"slide_strike":
			result = _effect_slide(actor, effect)
		"hide_in_box":
			_effect_hide(actor, effect)
			result = actor
		"roll_and_eat":
			result = _effect_roll(actor, effect)
		"deliver_mail":
			result = _effect_mail(actor, effect)
		"apply_wet":
			result = _effect_wet(actor, effect)
		"play_dead":
			result = actor
		"grant_self_shield":
			actor._add_shield(int(effect.get("amount", 1)))
			result = actor
		"grant_self_damage_reduce":
			actor.apply_status("towel_cover", int(effect.get("beats", 1)))
			actor.set_temp_damage_reduce(int(effect.get("amount", 1)))
			result = actor
		"heal_allies_count":
			_effect_heal_count(actor, effect)
			result = actor
		"miss_prone_row":
			_effect_miss_prone_row(actor, effect)
			result = actor
		"scare_on_miss_while_play_dead":
			## 被动标记，由 on_attacker_missed 解释
			result = actor
		"redirect_hit":
			## 被动：由 battle 吸伤逻辑读 skill effects
			result = actor
		"fool_immunity", "learned_helplessness":
			## 被动标记：由 Combatant._immune_statuses / PhilosophyRuntime 解释
			result = actor
		"over_work", "karma_debt", "fortune", "enlighten", "blur_counter":
			## 处世哲学第二批被动标记：由 Battle / PhilosophyRuntime 读取 effects 解释
			## 第三批被动标记同路子：hoard_charge / misstep_swing / last_man / still_counter
			result = actor
		"hoard_charge", "misstep_swing", "last_man", "still_counter":
			result = actor
		"blend_in", "lay_flat", "curse_envy", "sacrifice_shield", "link_water":
			## 处世哲学主动 / 开场效果：统一由 PhilosophyRuntime 解释（照 docs/design/philosophy-skills.md）
			result = _philosophy.apply_effect(actor, effect, context_target)
		"head_in_sand", "extra_step":
			## 处世哲学第三批主动效果：两拍循环 / 增伤转犹豫，统一由 PhilosophyRuntime 解释
			result = _philosophy.apply_effect(actor, effect, context_target)
		_:
			result = context_target
	return result


func _effect_damage(
	actor: Combatant, effect: Dictionary, etype: String, context_target: Combatant
) -> Combatant:
	var target: Combatant = context_target
	if etype == "damage_enemy_front":
		target = _battle._select_enemy_front(actor.side, false)
	elif etype == "damage_enemy_back":
		target = _battle._select_enemy_back(actor.side)
	elif target == null or not target.is_alive() or target.is_untargetable():
		target = _battle._select_attack_target(actor.side)
	if target == null:
		return null
	_battle._deal_skill_damage(actor, target, _amount(actor, effect))
	return target


func _effect_puddle(actor: Combatant, effect: Dictionary) -> Combatant:
	var target := _select_by_key(actor, str(effect.get("target", "enemy_front")), false)
	if target != null:
		_battle._habits.register_puddle(target.side, target.slot, actor.side, actor.slot)
	return target


func _effect_yawn(actor: Combatant, effect: Dictionary, context_target: Combatant) -> Combatant:
	var key := str(effect.get("target", "enemy_front_same_column"))
	var beats := int(effect.get("beats", 1))
	if key == "enemy_front_row":
		var last: Combatant = null
		var enemy_side := _battle._other_side(actor.side)
		for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
			var unit: Combatant = _battle.get_combatant(enemy_side, slot)
			if unit == null or not unit.is_alive():
				continue
			_apply_drowsy_with_items(unit, beats)
			last = unit
		actor._mark_just_yawned()
		return last
	var target := _select_by_key(actor, key, true)
	if target == null and context_target != null:
		target = context_target
	if target == null:
		return null
	_apply_drowsy_with_items(target, beats)
	actor._mark_just_yawned()
	return target


func _effect_miss_prone(effect: Dictionary, context_target: Combatant) -> Combatant:
	if context_target == null or not context_target.is_alive() or context_target.is_play_dead():
		return context_target
	context_target.apply_status("miss_prone", int(effect.get("beats", 1)))
	(
		_battle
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


func _effect_heal_lowest(actor: Combatant, amount: int) -> Combatant:
	var lowest := _lowest_ally(actor, false)
	if lowest != null:
		_heal_unit(actor, lowest, amount)
	return lowest


func _effect_heal_habits(actor: Combatant, effect: Dictionary) -> void:
	var wanted: Array = effect.get("habits", [])
	var amount := int(effect.get("amount", 1))
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		var ok := false
		for habit_id in wanted:
			if ally.has_habit(str(habit_id)):
				ok = true
				break
		if ok:
			_heal_unit(actor, ally, amount)


func _effect_raincoat(actor: Combatant, effect: Dictionary) -> Combatant:
	var target := _battle._select_ally_front(actor.side)
	if target == null:
		return null
	target.apply_status("raincoat", 2)
	(
		_battle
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


func _effect_throw_yarn(actor: Combatant, effect: Dictionary) -> Combatant:
	var grown := _battle._habits._token_max_size("yarn") >= 2
	var target := _battle._select_enemy_back(actor.side)
	if target == null:
		target = _battle._select_enemy_front(actor.side, false)
	if target != null:
		_battle._deal_skill_damage(actor, target, _amount(actor, effect))
		target.apply_status("drowsy", int(effect.get("tangle_beats", 1)))
		target._mark_just_yawned()
		(
			_battle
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
			var enemy: Combatant = _battle.get_combatant(_battle._other_side(actor.side), slot)
			if enemy == null or not enemy.is_alive() or enemy == target:
				continue
			enemy.apply_status("drowsy", int(effect.get("tangle_beats", 1)))
	return target


func _effect_mark_focus(actor: Combatant, effect: Dictionary) -> void:
	var enemy_side := _battle._other_side(actor.side)
	var best: Combatant = null
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _battle.get_combatant(enemy_side, slot)
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			if best == null or unit.hp < best.hp:
				best = unit
	if best == null:
		best = _battle._select_attack_target(actor.side)
	# 血最低优先；若前排不是最低，改选全场最低
	for slot in range(Board.SLOT_COUNT):
		var unit2: Combatant = _battle.get_combatant(enemy_side, slot)
		if unit2 == null or not unit2.is_alive() or unit2.is_untargetable():
			continue
		if best == null or unit2.hp < best.hp:
			best = unit2
	if best == null:
		return
	_battle._set_focus(actor.side, best.side, best.slot, int(effect.get("beats", 1)))
	(
		_battle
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


func _effect_lure(actor: Combatant, effect: Dictionary) -> void:
	var habit_id := str(effect.get("habit", "glutton"))
	var beats := int(effect.get("beats", 1))
	var enemy_side := _battle._other_side(actor.side)
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _battle.get_combatant(enemy_side, slot)
		if unit != null and unit.is_alive() and unit.has_habit(habit_id):
			unit.apply_status("lured", beats)


func _effect_sunbathe(actor: Combatant, effect: Dictionary) -> void:
	if actor.has_status("wet"):
		var shield := int(effect.get("nearby_nap_shield", 1))
		for slot in _battle._habits.adjacent_slots(actor.slot):
			var ally: Combatant = _battle.get_combatant(actor.side, slot)
			if ally != null and ally.is_alive() and ally.has_habit("nap"):
				ally._add_shield(shield)
				ally.apply_status("nap_blanket", 1)
	else:
		_heal_unit(actor, actor, int(effect.get("heal", 1)))


func _effect_hug(actor: Combatant, effect: Dictionary) -> void:
	var hugged := _nearest_ally(actor)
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
		_battle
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


func _effect_lend(actor: Combatant, effect: Dictionary) -> Combatant:
	var target := _needy_adjacent(actor)
	if target == null:
		return null
	target._add_shield(int(effect.get("amount", 1)))
	if bool(effect.get("pass_among_lively", false)) and target.has_habit("lively"):
		target._add_shield(0)
	if bool(effect.get("friendly_lick", false)):
		friendly_interact(actor, target)
	return target


func _effect_bath(actor: Combatant, effect: Dictionary) -> void:
	actor._enter_bath(
		int(effect.get("damage_reduce", 2)), bool(effect.get("on_hit_puddle_enemy_row", true))
	)
	_battle._emit(
		{"type": "bath", "side": actor.side, "slot": actor.slot, "unit_id": actor.unit_id}
	)


func _effect_slide(actor: Combatant, effect: Dictionary) -> Combatant:
	var target := _battle._select_enemy_front(actor.side, false)
	if target == null:
		return null
	var amount := _amount(actor, effect)
	if _battle._habits._cell_has_puddle(target.side, target.slot):
		amount += int(effect.get("puddle_bonus", 1))
	_battle._deal_skill_damage(actor, target, amount)
	return target


func _effect_hide(actor: Combatant, effect: Dictionary) -> void:
	actor._enter_hide(int(effect.get("beats", 2)))
	_battle._emit(
		{"type": "hide", "side": actor.side, "slot": actor.slot, "unit_id": actor.unit_id}
	)
	_battle._skills.validate_link()
	var squeezed := false
	for slot in _battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
		if ally != null and ally.is_alive() and ally.has_habit("lively"):
			actor._mark_squeezed(int(effect.get("squeeze_burst_beats", 1)))
			squeezed = true
			break
	if actor.item_id() == "bell_collar":
		## 铃铛项圈代价：戴着钻纸箱更容易被挤（少躲一拍，接 box_squeeze 触发）。
		actor._mark_squeezed(int(effect.get("squeeze_burst_beats", 1)))
		squeezed = true
		(
			_battle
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
		_battle._combos.emit_combo("box_squeeze", actor.side, actor.slot)


func _effect_roll(actor: Combatant, effect: Dictionary) -> Combatant:
	var eaten: int = _battle._habits._consume_tokens(effect.get("eat_kinds", []), actor.side)
	var amount := _amount(actor, effect) + eaten * int(effect.get("bonus_per_eat", 1))
	var target := _battle._select_enemy_front(actor.side, false)
	if target == null:
		target = _battle._select_attack_target(actor.side)
	if target != null:
		_battle._deal_skill_damage(actor, target, amount)
	return target


func _effect_mail(actor: Combatant, effect: Dictionary) -> Combatant:
	var target := _battle._select_ally_front(actor.side)
	if target == null:
		return null
	target._add_shield(int(effect.get("shield", 1)))
	if bool(effect.get("hang", true)):
		actor._set_hanging(true)
	return target


func _effect_wet(actor: Combatant, effect: Dictionary) -> Combatant:
	var target := _select_by_key(actor, str(effect.get("target", "enemy_front")), true)
	if target != null:
		target.apply_status("wet", int(effect.get("beats", 2)))
	return target


func _pounce_with_squeezers(cat: Combatant, target: Combatant) -> void:
	if target == null or not target.is_alive():
		return
	for slot in _battle._habits.adjacent_slots(cat.slot):
		var ally: Combatant = _battle.get_combatant(cat.side, slot)
		if (
			ally == null
			or not ally.is_alive()
			or ally.is_play_dead()
			or not ally.has_habit("lively")
		):
			continue
		(
			_battle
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
		_battle._deal_skill_damage(ally, target, ally.atk)
		break


func _select_by_key(actor: Combatant, key: String, include_play_dead: bool) -> Combatant:
	var found: Combatant = _battle._select_enemy_front(actor.side, include_play_dead)
	match key:
		"enemy_front":
			found = _battle._select_enemy_front(actor.side, include_play_dead)
		"enemy_front_same_column":
			found = _battle._select_enemy_front_same_column(actor, include_play_dead)
		"enemy_back":
			found = _battle._select_enemy_back(actor.side)
		"attack_target":
			found = _battle._select_attack_target(actor.side)
		"ally_front":
			found = _battle._select_ally_front(actor.side)
		"self":
			found = actor
		_:
			found = _battle._select_enemy_front(actor.side, include_play_dead)
	return found


func _amount(actor: Combatant, effect: Dictionary) -> int:
	var amount := actor.atk + actor.consume_stretch_bonus()
	if str(effect.get("amount_from", "")) != "atk":
		if effect.has("amount"):
			amount = int(effect.get("amount", amount))
	return amount


func _heal_unit(source: Combatant, target: Combatant, amount: int) -> void:
	(
		_battle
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


func _lowest_ally(actor: Combatant, include_self: bool = true) -> Combatant:
	var lowest: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if not include_self and ally == actor:
			continue
		if lowest == null or ally.hp < lowest.hp:
			lowest = ally
	return lowest


func _nearest_ally(actor: Combatant) -> Combatant:
	for slot in _battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
		if ally != null and ally.is_alive() and not ally.is_play_dead() and not ally._is_hidden():
			return ally
	return null


func _invite_lively(actor: Combatant, target: Combatant) -> void:
	if target == null:
		return
	for slot in _battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if not ally.has_habit("lively") or ally == actor:
			continue
		_battle._join_one(ally, target, actor.slot)
		break


func _needy_adjacent(actor: Combatant) -> Combatant:
	var best: Combatant = null
	for slot in _battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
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
			ally.hp == best.hp and _battle._is_front(ally.slot) and not _battle._is_front(best.slot)
		):
			best = ally
	return best


func _effect_heal_count(actor: Combatant, effect: Dictionary) -> void:
	var amount := int(effect.get("amount", 1))
	var count := int(effect.get("count", 1))
	var include_self := bool(effect.get("include_self", false))
	var picks: Array = []
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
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
		_heal_unit(actor, ally2, amount)
		healed_n += 1
	if include_self and actor.is_alive() and not actor.is_play_dead():
		_heal_unit(actor, actor, amount)


func _effect_miss_prone_row(actor: Combatant, effect: Dictionary) -> void:
	var beats := int(effect.get("beats", 1))
	var enemy_side := _battle._other_side(actor.side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _battle.get_combatant(enemy_side, slot)
		if unit == null or not unit.is_alive() or unit.is_play_dead():
			continue
		unit.apply_status("miss_prone", beats)
		(
			_battle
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


func _emit_skill(unit: Combatant) -> void:
	(
		_battle
		. _emit(
			{
				"type": "skill",
				"side": unit.side,
				"slot": unit.slot,
				"skill_id": unit.skill_id,
				"unit_id": unit.unit_id,
			}
		)
	)
