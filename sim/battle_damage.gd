class_name BattleDamage
extends RefCounted

## 伤害结算管线（原样从 sim/battle.gd 迁出，行为零变化）。
## `host` 为 Battle 实例：动态读 `host._skills` / `host._habits` / `host._combos` / `host._stats` /
## `host._beat` / `host._faint_serial` / `host._link_round_up` 并调 `host._emit` 等既有 helper
## （不写 `host: Battle` 也不反向引用 Battle 以避免 class_name 循环，同 sim/battle_targets.gd / battle_stats.gd）。
## battle.gd 保留 `_apply_damage` / `_prepare_incoming` / `_deal_direct` 同名薄委托，
## `Callable(self, "_deal_direct")` 接线与全部调用路径不变。


static func apply_damage(
	host, attacker: Combatant, target: Combatant, amount: int, link_split: bool = false
) -> bool:
	if target == null or not target.is_alive() or target.is_untargetable():
		return true
	## 难得糊涂：单体受击周期 5 取 2 闪避（在护盾/减伤之前；闪了不掉盾、不触发受击）。
	if not link_split and host._skills.roll_dodge(attacker, target):
		(
			host
			. _emit(
				{
					"type": "avoided",
					"side": target.side,
					"slot": target.slot,
					"unit_id": target.unit_id,
					"attacker_side": -1 if attacker == null else attacker.side,
					"attacker_slot": -1 if attacker == null else attacker.slot,
				}
			)
		)
		return false
	## 端水大师：伤害 50/50 平摊（主目标 ceil、伙伴 floor），两半各自过完整管线；link_split 防递归。
	if not link_split:
		var partner: Combatant = host._skills.link_partner(target)
		if partner != null:
			var main_amount := (amount + 1) / 2
			var other_amount := (amount + 1) / 2 if host._link_round_up else amount / 2
			var settled := apply_damage(host, attacker, target, main_amount, true)
			if other_amount > 0:
				apply_damage(host, attacker, partner, other_amount, true)
			return settled
	amount = prepare_incoming(host, attacker, target, amount, false, false)
	var remaining := amount
	remaining = host._skills.reduce_incoming(target, attacker, remaining)
	var shield_before := target._shield_value()
	remaining = host._habits.before_damage(target, remaining, attacker)
	var shield_absorbed := shield_before - target._shield_value()
	if shield_absorbed > 0:
		BattleStats.record_shield_absorb(host._stats, attacker, target, shield_absorbed)
	if remaining <= 0:
		host._habits.on_hit_resolved(attacker, target, 0, false)
		host._combos.on_fur_block(target, attacker)
		host._notify_wets()
		return true
	if host._is_front(target.slot):
		var guard: Combatant = host._find_tail_guard(target.side)
		if guard != null and guard != target:
			var absorb_ratio := 0.5
			var reflect_ratio := 0.0
			for effect in guard.skill.get("effects", []):
				if str(effect.get("type", "")) == "redirect_hit":
					absorb_ratio = float(effect.get("absorb_ratio", 0.5))
					reflect_ratio = float(effect.get("reflect_ratio", 0.0))
					break
			## 蝴蝶结：同一击再吸一轮（沿用 absorb_ratio，不新造数值）。
			var absorb_times: int = host._tail_guard_absorb_times(guard)
			var absorbed := 0
			var front_part := remaining
			for _i in absorb_times:
				if front_part <= 0:
					break
				var chunk: int = int(round(float(front_part) * absorb_ratio))
				if chunk <= 0:
					chunk = (front_part + 1) / 2
				chunk = mini(chunk, front_part)
				absorbed += chunk
				front_part -= chunk
			(
				host
				. _emit(
					{
						"type": "skill",
						"side": guard.side,
						"slot": guard.slot,
						"skill_id": guard.skill_id,
						"unit_id": guard.unit_id,
					}
				)
			)
			if front_part > 0:
				deal_direct(host, attacker, target, front_part, false, false, false, false, true)
			if absorbed > 0:
				var guard_dmg := absorbed
				if guard_dmg > 0:
					deal_direct(host, attacker, guard, guard_dmg, false, false, false, false, true)
					if absorb_times > 1 and guard.item_id() == "bow":
						## 蝴蝶结代价真实发生：多吸一口 → 柯基多扛一份伤害。
						(
							host
							. _emit(
								{
									"type": "item_proc",
									"item_id": "bow",
									"side": guard.side,
									"slot": guard.slot,
									"unit_id": guard.unit_id,
								}
							)
						)
				else:
					host._habits.on_hit_resolved(attacker, guard, 0)
				if reflect_ratio > 0.0 and attacker != null and attacker.is_alive():
					var reflected := maxi(1, int(round(float(absorbed) * reflect_ratio)))
					deal_direct(host, guard, attacker, reflected)
			host._combos.on_tail_guard(guard, target)
			return true
	deal_direct(host, attacker, target, remaining, false, false, false, false, true)
	return true


static func prepare_incoming(
	host, attacker: Combatant, target: Combatant, amount: int, is_dot: bool, no_ledger: bool
) -> int:
	## 一次伤害结算的前置：福祸相依/过犹不及改数（用出手前状态），并按原始 incoming 入账。
	var raw := amount
	var modified: int = host._skills.modify_incoming(attacker, target, raw, is_dot)
	host._skills.account_damage(attacker, target, raw, no_ledger)
	return modified


static func deal_direct(
	host,
	attacker: Combatant,
	target: Combatant,
	amount: int,
	no_habit_triggers: bool = false,
	row_hit: bool = false,
	no_ledger: bool = false,
	is_dot: bool = false,
	from_pipeline: bool = false
) -> void:
	## no_habit_triggers=true：真伤/DoT，不触发受击类羁绊（老油条 4 档甩锅等）。
	## row_hit=true：横排/全体效果可命中 blend / enlighten（不可被选 ≠ 无敌），仍跳过装死/隐藏/阵亡。
	## no_ledger=true：DoT / 自残 / 轮回真伤不记入过犹不及账本。
	## is_dot=true：DoT 不触发福祸相依重击判定。
	## from_pipeline=true：伤害已由 _apply_damage 入口完成修正与入账，这里只结算扣血。
	if target == null or amount <= 0:
		return
	if target.is_fainted():
		return
	if target.is_untargetable():
		if not (
			row_hit
			and (
				target.has_status("blend")
				or target.has_status("enlighten")
				or target.has_status("bury_head")
			)
		):
			return
	if not from_pipeline:
		amount = prepare_incoming(host, attacker, target, amount, is_dot, no_ledger)
	if attacker != null:
		target._set_last_attacker(attacker.side, attacker.slot)
	if target._is_bathing() and target._does_bath_spill():
		host._spill_bath(target)
	var before := target.hp
	var new_hp := before - amount
	# 天命人 2 档「命硬」：首次致命伤害保留 1 血、不进装死、不跳过行动（优先于装死消耗）。
	if new_hp <= 0 and host._habits.try_cheat_death(target):
		new_hp = maxi(1, target.hp)
	if new_hp > 0 and target._is_hanging():
		# 先结算本次伤害，再由命中后逻辑装死挂着
		pass
	if new_hp <= 0 and target.can_trigger_play_dead():
		target.enter_play_dead()
		(
			host
			. _emit(
				{
					"type": "hit",
					"side": target.side,
					"slot": target.slot,
					"amount": before,
					"hp_after": 0,
					"unit_id": target.unit_id,
				}
			)
		)
		(
			host
			. _emit(
				{
					"type": "play_dead",
					"side": target.side,
					"slot": target.slot,
					"unit_id": target.unit_id,
				}
			)
		)
		host._emit(
			{"type": "cancel", "side": target.side, "slot": target.slot, "reason": &"play_dead"}
		)
		BattleStats.record_hp_damage(host._stats, attacker, target, before)
		if not no_habit_triggers:
			host._habits.on_hit_resolved(attacker, target, before)
		host._combos.on_play_dead(target)
		host._skills.validate_link()
		host._on_ally_hurt(target.side, target)
		host._notify_wets()
		return
	if new_hp <= 0:
		host._faint_serial += 1
		target.mark_fainted()
		BattleStats.record_hp_damage(host._stats, attacker, target, before)
		BattleStats.record_kill(host._stats, attacker, target, host._beat)
		(
			host
			. _emit(
				{
					"type": "hit",
					"side": target.side,
					"slot": target.slot,
					"amount": amount,
					"hp_after": 0,
					"unit_id": target.unit_id,
				}
			)
		)
		(
			host
			. _emit(
				{
					"type": "faint",
					"side": target.side,
					"slot": target.slot,
					"unit_id": target.unit_id,
				}
			)
		)
		if not no_habit_triggers:
			host._habits.on_hit_resolved(attacker, target, amount)
		host._habits.on_faint(target)
		host._skills.on_unit_dead(target)
		host._skills.validate_link()
		host._on_ally_hurt(target.side, target)
		host._skills.on_ally_faint_after(target)
		return
	target.hp = new_hp
	BattleStats.record_hp_damage(host._stats, attacker, target, amount)
	(
		host
		. _emit(
			{
				"type": "hit",
				"side": target.side,
				"slot": target.slot,
				"amount": amount,
				"hp_after": target.hp,
				"unit_id": target.unit_id,
			}
		)
	)
	if not no_habit_triggers:
		host._habits.on_hit_resolved(attacker, target, amount)
	if target._is_hanging():
		host._skills.maybe_hang_play_dead(target)
		host._skills.validate_link()
	host._on_ally_hurt(target.side, target)
	host._notify_wets()
