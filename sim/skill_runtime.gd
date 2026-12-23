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
	SkillEffectHandlers.on_attacker_missed(self, attacker)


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
	return SkillEffectHandlers.reduce_incoming(self, target, attacker, amount)


func maybe_hang_play_dead(target: Combatant) -> bool:
	return SkillEffectHandlers.maybe_hang_play_dead(self, target)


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
	SkillEffectHandlers.apply_lemon_on_lick(self, source, target)


func _apply_drowsy_with_items(unit: Combatant, beats: int) -> void:
	SkillEffectHandlers.apply_drowsy_with_items(self, unit, beats)


func friendly_interact(source: Combatant, target: Combatant) -> bool:
	return SkillEffectHandlers.friendly_interact(self, source, target)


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
			result = SkillStatusEffects.miss_prone(_battle, effect, context_target)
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
			result = SkillStatusEffects.raincoat(_battle, actor, effect)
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
			SkillStatusEffects.mark_focus(_battle, actor, effect)
			result = actor
		"lure_enemies_with_habit":
			SkillStatusEffects.lure(_battle, actor, effect)
			result = actor
		"sunbathe":
			_effect_sunbathe(actor, effect)
			result = actor
		"hug_adjacent":
			SkillStatusEffects.hug(_battle, actor, effect)
			result = actor
		"lend_shield":
			result = _effect_lend(actor, effect)
		"bath":
			SkillStatusEffects.bath(_battle, actor, effect)
			result = actor
		"slide_strike":
			result = _effect_slide(actor, effect)
		"hide_in_box":
			SkillStatusEffects.hide(_battle, actor, effect)
			result = actor
		"roll_and_eat":
			result = _effect_roll(actor, effect)
		"deliver_mail":
			result = SkillStatusEffects.mail(_battle, actor, effect)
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
			SkillStatusEffects.miss_prone_row(_battle, actor, effect)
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
	return SkillEffectHandlers.effect_damage(self, actor, effect, etype, context_target)


func _effect_puddle(actor: Combatant, effect: Dictionary) -> Combatant:
	return SkillEffectHandlers.effect_puddle(self, actor, effect)


func _effect_yawn(actor: Combatant, effect: Dictionary, context_target: Combatant) -> Combatant:
	return SkillEffectHandlers.effect_yawn(self, actor, effect, context_target)


func _effect_heal_lowest(actor: Combatant, amount: int) -> Combatant:
	return SkillEffectHandlers.effect_heal_lowest(self, actor, amount)


func _effect_heal_habits(actor: Combatant, effect: Dictionary) -> void:
	SkillEffectHandlers.effect_heal_habits(self, actor, effect)


func _effect_throw_yarn(actor: Combatant, effect: Dictionary) -> Combatant:
	return SkillEffectHandlers.effect_throw_yarn(self, actor, effect)


func _effect_sunbathe(actor: Combatant, effect: Dictionary) -> void:
	SkillEffectHandlers.effect_sunbathe(self, actor, effect)


func _effect_lend(actor: Combatant, effect: Dictionary) -> Combatant:
	return SkillEffectHandlers.effect_lend(self, actor, effect)


func _effect_slide(actor: Combatant, effect: Dictionary) -> Combatant:
	return SkillEffectHandlers.effect_slide(self, actor, effect)


func _effect_roll(actor: Combatant, effect: Dictionary) -> Combatant:
	return SkillEffectHandlers.effect_roll(self, actor, effect)


func _effect_wet(actor: Combatant, effect: Dictionary) -> Combatant:
	return SkillEffectHandlers.effect_wet(self, actor, effect)


func _pounce_with_squeezers(cat: Combatant, target: Combatant) -> void:
	SkillEffectHandlers.pounce_with_squeezers(self, cat, target)


func _select_by_key(actor: Combatant, key: String, include_play_dead: bool) -> Combatant:
	return SkillEffectHandlers.select_by_key(self, actor, key, include_play_dead)


func _amount(actor: Combatant, effect: Dictionary) -> int:
	return SkillEffectHandlers.amount(self, actor, effect)


func _heal_unit(source: Combatant, target: Combatant, amount: int) -> void:
	SkillEffectHandlers.heal_unit(self, source, target, amount)


func _lowest_ally(actor: Combatant, include_self: bool = true) -> Combatant:
	return SkillEffectHandlers.lowest_ally(self, actor, include_self)


func _invite_lively(actor: Combatant, target: Combatant) -> void:
	SkillEffectHandlers.invite_lively(self, actor, target)


func _needy_adjacent(actor: Combatant) -> Combatant:
	return SkillEffectHandlers.needy_adjacent(self, actor)


func _effect_heal_count(actor: Combatant, effect: Dictionary) -> void:
	SkillEffectHandlers.effect_heal_count(self, actor, effect)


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
