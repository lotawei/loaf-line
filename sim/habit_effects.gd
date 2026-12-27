class_name HabitEffects
extends RefCounted

## 习性系触发的受击 / 跳过 / 连携效果块（薄委托层）：受击结算与承伤修正在 sim/habit_hit_effects.gd
## （HabitHitEffects），跳过 / 阵亡 / 命硬 / 甩锅 / 凑热闹记点在 sim/habit_skip_effects.gd
## （HabitSkipEffects）。调用路径不变；`LAY_FLAT_SKIP_REASONS` 常量真值在 HabitSkipEffects。

## 躺平学「跳过行动」计入的 skip 原因（hide / bath 明确不计，避免白嫖护盾）
const LAY_FLAT_SKIP_REASONS := HabitSkipEffects.LAY_FLAT_SKIP_REASONS


static func on_hit_resolved(
	host, attacker: Combatant, target: Combatant, _amount: int, allow_fur_drop: bool = true
) -> void:
	HabitHitEffects.on_hit_resolved(host, attacker, target, _amount, allow_fur_drop)


static func before_damage(host, target: Combatant, amount: int, attacker: Combatant) -> int:
	return HabitHitEffects.before_damage(host, target, amount, attacker)


static func on_faint(host, fainted: Combatant) -> void:
	HabitSkipEffects.on_faint(host, fainted)


static func try_cheat_death(host, target: Combatant) -> bool:
	return HabitSkipEffects.try_cheat_death(host, target)


static func on_unit_skipped(host, actor: Combatant, reason: String) -> void:
	HabitSkipEffects.on_unit_skipped(host, actor, reason)


static func try_pass_buck(host, attacker: Combatant, target: Combatant) -> void:
	HabitSkipEffects.try_pass_buck(host, attacker, target)


static func try_join_attack(host, actor: Combatant, target: Combatant) -> Array:
	return HabitSkipEffects.try_join_attack(host, actor, target)


static func side_has_item(host, side: int, item_id: String) -> bool:
	return HabitSkipEffects.side_has_item(host, side, item_id)


static func note_target_hit(host, actor: Combatant, target: Combatant, beat: int) -> void:
	HabitSkipEffects.note_target_hit(host, actor, target, beat)
