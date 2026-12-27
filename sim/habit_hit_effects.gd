class_name HabitHitEffects
extends RefCounted

## 习性受击结算半块：受击结算（毛茸茸掉毛 / 湿漉漉水洼 + 滑倒 / 4 档打喷嚏 / 老油条 4 档甩锅）与
## 承伤修正链（脸皮厚 / 湿毛垫 / 护盾吸收 / 毛团挡伤 / 毛墙分摊）。原样从 sim/habit_effects.gd 迁出（行为零变化）。
## 全 static，`host` 为习性运行时实例：动态读 `_lines` 等字段并调 host 既有薄委托与 active_tier / effect_param /
## has_effect / _emit_habit（不写具体类型以避免 class_name 循环引用，同 sim/habit_field_objects.gd）。
## 甩锅复用 HabitSkipEffects.try_pass_buck（单向依赖 hit → skip，skip 不引用 HabitHitEffects）。


static func on_hit_resolved(
	host, attacker: Combatant, target: Combatant, _amount: int, allow_fur_drop: bool = true
) -> void:
	if target == null:
		return
	if (
		allow_fur_drop
		and target.has_habit("fluffy")
		and host.active_tier(target.side, "fluffy") >= 2
	):
		host._drop_fur(target)
	if target.has_habit("soggy") and host.active_tier(target.side, "soggy") >= 2:
		host._leave_puddle(target.side, target.slot, target)
	if (
		attacker != null
		and host._cell_has_puddle(target.side, target.slot)
		and host._any_soggy_synergy()
	):
		host._apply_slip(attacker, target)
	if (
		attacker != null
		and target.has_habit("fluffy")
		and host.active_tier(target.side, "fluffy") >= 4
		and host.has_effect(target.side, "attacker_sneeze")
	):
		attacker.apply_status("miss_prone", 1)
		(
			host
			. _emit_habit(
				"attacker_sneeze",
				{
					"side": attacker.side,
					"slot": attacker.slot,
					"status": "miss_prone",
				}
			)
		)
	# 老油条 4 档「甩锅」：老油条单位受击后（实际造成伤害），攻击者下一次行动犹豫 N 拍。
	# allow_fur_drop=false 是「被减伤/护盾完全挡掉」的分支，不算受击，不触发。
	if (
		allow_fur_drop
		and attacker != null
		and attacker != target
		and attacker.is_alive()
		and target.has_habit("laoyoutiao")
		and host.active_tier(target.side, "laoyoutiao") >= 4
		and host.has_effect(target.side, "pass_buck_on_hit")
	):
		HabitSkipEffects.try_pass_buck(host, attacker, target)


static func before_damage(host, target: Combatant, amount: int, attacker: Combatant) -> int:
	var remaining := amount
	if target == null:
		return remaining
	# 老油条 2 档「脸皮厚」：每只老油条单位每场前 N 次受伤各 −damage_reduce（在护盾吸收之前）
	if (
		remaining > 0
		and target.has_habit("laoyoutiao")
		and host.active_tier(target.side, "laoyoutiao") >= 2
		and host.has_effect(target.side, "thick_skin_first_hits")
		and (
			target._thick_skin_used
			< int(host.effect_param(target.side, "thick_skin_first_hits", "charges", 2))
		)
	):
		var skin_reduce := int(
			host.effect_param(target.side, "thick_skin_first_hits", "damage_reduce", 1)
		)
		target._thick_skin_used += 1
		remaining = maxi(0, remaining - skin_reduce)
		(
			host
			. _emit_habit(
				"thick_skin_first_hits",
				{
					"side": target.side,
					"slot": target.slot,
					"reduce": skin_reduce,
					"remaining": remaining,
				}
			)
		)
	# 湿毛垫减伤
	if (
		target.has_status("wet")
		and target.has_habit("fluffy")
		and host.has_effect(target.side, "wet_fur_cushion")
	):
		var reduce := int(host.effect_param(target.side, "wet_fur_cushion", "damage_reduce", 1))
		remaining = maxi(0, remaining - reduce)
	var bath_reduce := target._damage_reduce()
	if bath_reduce > 0:
		remaining = maxi(0, remaining - bath_reduce)
	# 午睡被护盾
	remaining = target._absorb_with_shield(remaining)
	# 毛团替相邻挡一次
	if remaining > 0:
		remaining = host._try_fur_block(target, remaining)
	# 毛墙分摊
	if (
		remaining > 0
		and host.has_effect(target.side, "wool_wall_share")
		and target.has_habit("fluffy")
	):
		remaining = host._wool_wall_share(target, remaining, attacker)
	return remaining
