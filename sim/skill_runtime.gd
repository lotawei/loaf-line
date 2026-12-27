class_name SkillRuntime
extends RefCounted

## 通用技能效果解释器。按 trigger / type 执行，不为单只角色打补丁。
## 主动施法 / 效果分派（on_battle_start / perform_* / after_basic_attack / on_revive / try_pounce /
## _run_effect_list / _apply_effect）在 sim/skill_cast.gd；效果 handler 在 sim/skill_effect_handlers.gd。

## 主动施法 / 效果分派块见 sim/skill_cast.gd；宿主保留同名薄委托与常量别名。
const FIRST_ACTION_TRIGGERS := SkillCast.FIRST_ACTION_TRIGGERS

const PhilosophyRuntimeScript := preload("res://sim/philosophy_runtime.gd")

var _battle: Battle
var _philosophy: RefCounted = PhilosophyRuntimeScript.new()  ## 处世哲学技能 helper（sim/philosophy_runtime.gd）


func setup(battle: Battle) -> void:
	_battle = battle
	_philosophy.setup(battle)


func on_battle_start() -> void:
	SkillCast.on_battle_start(self)


func perform_as_action(actor: Combatant) -> void:
	SkillCast.perform_as_action(self, actor)


func can_cast_priority_skill(actor: Combatant) -> bool:
	return SkillCast.can_cast_priority_skill(self, actor)


func perform_priority_skill(actor: Combatant) -> void:
	SkillCast.perform_priority_skill(self, actor)


func on_attacker_missed(attacker: Combatant) -> void:
	SkillEffectHandlers.on_attacker_missed(self, attacker)


func after_basic_attack(actor: Combatant, target: Combatant) -> void:
	SkillCast.after_basic_attack(self, actor, target)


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
	SkillCast.on_revive(self, unit)


func try_pounce(actor: Combatant) -> void:
	SkillCast.try_pounce(self, actor)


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
	SkillCast.run_effect_list(self, actor, effects, context_target, is_action, only_when)


func _apply_effect(actor: Combatant, effect: Dictionary, context_target: Combatant) -> Combatant:
	return SkillCast.apply_effect(self, actor, effect, context_target)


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
