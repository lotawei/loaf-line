extends RefCounted

## 处世哲学技能线的通用效果解释器（拍子制）。Sim 层纯规则，无节点依赖。
## 由 SkillRuntime 在 `_apply_effect` 里转交：blend_in / lay_flat / curse_envy / sacrifice_shield
## 与被动光环 learned_helplessness；这里的每个数值都从 data/skills/*.json 的 effect 字段读，不为单只棋子分支。
## 具体实现已拆出：主动效果 → sim/philosophy_effects.gd；端水链接 → sim/philosophy_link.gd；
## 过犹不及账本 → sim/philosophy_ledger.gd；被动触发/伤害修正 → sim/philosophy_passives.gd。
## 本文件只留 setup / apply_effect 与同名薄委托（调用路径不变）。

var _battle: Battle
var _helpless_streak: Array = [0, 0]  ## 习得性无助：按「攻击方阵营」计连续未击杀次数
var _helpless_last_beat: Dictionary = {}  ## 习得性无助：每攻击者上次触发 beat（防连控）


func setup(battle: Battle) -> void:
	_battle = battle
	_helpless_streak = [0, 0]
	_helpless_last_beat.clear()
	PhilosophyLink.reset_battle_state(self)


func apply_effect(actor: Combatant, effect: Dictionary, context_target: Combatant) -> Combatant:
	var etype := str(effect.get("type", ""))
	var result: Combatant = context_target
	match etype:
		"blend_in":
			_effect_blend(actor, effect)
			result = actor
		"lay_flat":
			_effect_lay_flat(actor, effect)
			result = actor
		"curse_envy":
			result = _effect_curse(actor, effect)
		"sacrifice_shield":
			result = _effect_sacrifice(actor, effect)
		"link_water":
			_effect_link_water(actor, effect)
			result = actor
		"head_in_sand":
			result = _effect_head_in_sand(actor, effect)
		"extra_step":
			result = _effect_extra_step(actor, effect)
	return result


func on_damage_settled(attacker: Combatant, target: Combatant, raw_incoming: int) -> void:
	## 过犹不及账本（实现见 sim/philosophy_ledger.gd）。
	PhilosophyLedger.settle_damage(_battle, attacker, target, raw_incoming)


func on_unit_dead(unit: Combatant) -> void:
	PhilosophyLedger.unit_dead(_battle, unit)


## ==== 端水大师链接块（实现见 sim/philosophy_link.gd）====


func _effect_link_water(actor: Combatant, effect: Dictionary) -> void:
	PhilosophyLink.effect_link_water(self, actor, effect)


func link_partner(unit: Combatant) -> Combatant:
	return PhilosophyLink.link_partner(self, unit)


func validate_link() -> void:
	PhilosophyLink.validate_link(self)


func heal_unit(
	target: Combatant, amount: int, meta: Dictionary = {}, no_relink: bool = false
) -> int:
	return PhilosophyLink.heal_unit(self, target, amount, meta, no_relink)


## ==== 护盾获取事件（effects / link / passives 共用）====


func _emit_shield_gain(unit: Combatant, amount: int, source: String) -> void:
	if unit == null or amount <= 0:
		return
	(
		_battle
		. _emit(
			{
				"type": "shield_gain",
				"side": unit.side,
				"slot": unit.slot,
				"unit_id": unit.unit_id,
				"amount": amount,
				"source": source,
			}
		)
	)


## ==== 处世哲学被动触发 / 伤害修正块（实现见 sim/philosophy_passives.gd）====


func on_own_action(actor: Combatant) -> void:
	PhilosophyPassives.on_own_action(self, actor)


func on_skip_tick(actor: Combatant) -> void:
	PhilosophyPassives.on_skip_tick(self, actor)


func attack_bonus(attacker: Combatant) -> int:
	return PhilosophyPassives.attack_bonus(self, attacker)


func note_attack_resolved(attacker: Combatant, beat: int, killed: bool) -> void:
	PhilosophyPassives.note_attack_resolved(self, attacker, beat, killed)


func on_wuwei_lay_turn(actor: Combatant) -> void:
	PhilosophyPassives.on_wuwei_lay_turn(self, actor)


func _skill_effect_param(
	unit: Combatant, etype: String, key: String, default_value: Variant
) -> Variant:
	return PhilosophyPassives.skill_effect_param(unit, etype, key, default_value)


func _find_skill_effect(unit: Combatant, etype: String) -> Dictionary:
	return PhilosophyPassives.find_skill_effect(unit, etype)


func modify_incoming(attacker: Combatant, target: Combatant, raw: int, is_dot: bool = false) -> int:
	return PhilosophyPassives.modify_incoming(self, attacker, target, raw, is_dot)


func account_damage(
	attacker: Combatant, target: Combatant, raw_incoming: int, no_ledger: bool
) -> void:
	PhilosophyPassives.account_damage(self, attacker, target, raw_incoming, no_ledger)


func on_beat_tick(beat: int) -> void:
	PhilosophyPassives.on_beat_tick(self, beat)


func note_karma_debt(target: Combatant, raw_incoming: int) -> void:
	PhilosophyPassives.note_karma_debt(self, target, raw_incoming)


func on_ally_faint_after(fainted: Combatant) -> void:
	PhilosophyPassives.on_ally_faint_after(self, fainted)


func resolve_enlighten_end(unit: Combatant) -> void:
	PhilosophyPassives.resolve_enlighten_end(self, unit)


func roll_dodge(target: Combatant) -> bool:
	return PhilosophyPassives.roll_dodge(target)


func roll_whiff(actor: Combatant) -> bool:
	return PhilosophyPassives.roll_whiff(actor)


func _cycle_has(hits: Variant, pos: int) -> bool:
	return PhilosophyPassives.cycle_has(hits, pos)


func _fortune_modify(target: Combatant, raw: int, is_dot: bool) -> int:
	return PhilosophyPassives.fortune_modify(self, target, raw, is_dot)


func _settle_karma(unit: Combatant) -> void:
	PhilosophyPassives.settle_karma(self, unit)


func _trigger_enlighten(unit: Combatant, eff: Dictionary) -> void:
	PhilosophyPassives.trigger_enlighten(self, unit, eff)


func _find_aura_unit(side: int, etype: String) -> Combatant:
	return PhilosophyPassives.find_aura_unit(self, side, etype)


func _buff_misstep_swing(fainted: Combatant) -> void:
	PhilosophyPassives.buff_misstep_swing(self, fainted)


func _emit_bonus_habit(unit: Combatant, effect_type: String, amount: int) -> void:
	PhilosophyPassives.emit_bonus_habit(self, unit, effect_type, amount)


## ==== 处世哲学主动效果块（实现见 sim/philosophy_effects.gd）====


func _effect_blend(actor: Combatant, effect: Dictionary) -> void:
	PhilosophyEffects.effect_blend(self, actor, effect)


func _effect_lay_flat(actor: Combatant, effect: Dictionary) -> void:
	PhilosophyEffects.effect_lay_flat(self, actor, effect)


func _effect_curse(actor: Combatant, effect: Dictionary) -> Combatant:
	return PhilosophyEffects.effect_curse(self, actor, effect)


func _select_curse_target(actor: Combatant) -> Combatant:
	return PhilosophyEffects.select_curse_target(self, actor)


func _effect_sacrifice(actor: Combatant, effect: Dictionary) -> Combatant:
	return PhilosophyEffects.effect_sacrifice(self, actor, effect)


func _fallback_shield(actor: Combatant, fallback: int) -> void:
	PhilosophyEffects.fallback_shield(self, actor, fallback)


func _nearest_ally(actor: Combatant) -> Combatant:
	return PhilosophyEffects.nearest_ally(self, actor)


func _effect_head_in_sand(actor: Combatant, effect: Dictionary) -> Combatant:
	return PhilosophyEffects.effect_head_in_sand(self, actor, effect)


func _effect_extra_step(actor: Combatant, effect: Dictionary) -> Combatant:
	return PhilosophyEffects.effect_extra_step(self, actor, effect)


func _select_front_or_attack(actor: Combatant) -> Combatant:
	return PhilosophyEffects.select_front_or_attack(self, actor)
