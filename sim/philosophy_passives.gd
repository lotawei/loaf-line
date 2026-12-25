class_name PhilosophyPassives
extends RefCounted

## 处世哲学被动触发 / 伤害修正块 —— 仅保留同名 static 薄委托（调用路径不变）：
## 行动钩子（厚积薄发 / 以静制动 / 塞翁失马 / 无为而治 / 习得性无助光环）→ sim/philosophy_action_hooks.gd
## （PhilosophyActionHooks）；被动伤害修正 / 因果（福祸相依 / 过犹不及 / 天道好轮回 / 上善若水 /
## 难得糊涂）→ sim/philosophy_karma.gd（PhilosophyKarma）。
## `host` 为 PhilosophyRuntime 实例；philosophy_runtime.gd 的 22 个同名薄委托与
## skill_runtime / battle / 测试直调路径不变。


static func on_own_action(host, actor: Combatant) -> void:
	PhilosophyActionHooks.on_own_action(host, actor)


static func on_skip_tick(host, actor: Combatant) -> void:
	PhilosophyActionHooks.on_skip_tick(host, actor)


static func attack_bonus(host, attacker: Combatant) -> int:
	return PhilosophyActionHooks.attack_bonus(host, attacker)


static func note_attack_resolved(host, attacker: Combatant, beat: int, killed: bool) -> void:
	PhilosophyActionHooks.note_attack_resolved(host, attacker, beat, killed)


static func on_wuwei_lay_turn(host, actor: Combatant) -> void:
	PhilosophyActionHooks.on_wuwei_lay_turn(host, actor)


static func skill_effect_param(
	unit: Combatant, etype: String, key: String, default_value: Variant
) -> Variant:
	return PhilosophyActionHooks.skill_effect_param(unit, etype, key, default_value)


static func find_skill_effect(unit: Combatant, etype: String) -> Dictionary:
	return PhilosophyActionHooks.find_skill_effect(unit, etype)


static func find_aura_unit(host, side: int, etype: String) -> Combatant:
	return PhilosophyActionHooks.find_aura_unit(host, side, etype)


static func buff_misstep_swing(host, fainted: Combatant) -> void:
	PhilosophyActionHooks.buff_misstep_swing(host, fainted)


static func emit_bonus_habit(host, unit: Combatant, effect_type: String, amount: int) -> void:
	PhilosophyActionHooks.emit_bonus_habit(host, unit, effect_type, amount)


static func modify_incoming(
	host, attacker: Combatant, target: Combatant, raw: int, is_dot: bool = false
) -> int:
	return PhilosophyKarma.modify_incoming(host, attacker, target, raw, is_dot)


static func account_damage(
	host, attacker: Combatant, target: Combatant, raw_incoming: int, no_ledger: bool
) -> void:
	PhilosophyKarma.account_damage(host, attacker, target, raw_incoming, no_ledger)


static func on_beat_tick(host, beat: int) -> void:
	PhilosophyKarma.on_beat_tick(host, beat)


static func note_karma_debt(host, target: Combatant, raw_incoming: int) -> void:
	PhilosophyKarma.note_karma_debt(host, target, raw_incoming)


static func on_ally_faint_after(host, fainted: Combatant) -> void:
	PhilosophyKarma.on_ally_faint_after(host, fainted)


static func resolve_enlighten_end(host, unit: Combatant) -> void:
	PhilosophyKarma.resolve_enlighten_end(host, unit)


static func roll_dodge(target: Combatant) -> bool:
	return PhilosophyKarma.roll_dodge(target)


static func roll_whiff(actor: Combatant) -> bool:
	return PhilosophyKarma.roll_whiff(actor)


static func cycle_has(hits: Variant, pos: int) -> bool:
	return PhilosophyKarma.cycle_has(hits, pos)


static func fortune_modify(host, target: Combatant, raw: int, is_dot: bool) -> int:
	return PhilosophyKarma.fortune_modify(host, target, raw, is_dot)


static func settle_karma(host, unit: Combatant) -> void:
	PhilosophyKarma.settle_karma(host, unit)


static func trigger_enlighten(host, unit: Combatant, eff: Dictionary) -> void:
	PhilosophyKarma.trigger_enlighten(host, unit, eff)
