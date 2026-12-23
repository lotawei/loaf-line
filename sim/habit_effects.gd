class_name HabitEffects
extends RefCounted

## 习性系触发的受击 / 跳过 / 连携效果块：受击结算、承伤修正、阵亡、命硬、跳过行动、铃铛凑热闹、
## 老油条甩锅、凑热闹记点。原样从 sim/habit_runtime.gd 迁出（行为零变化）。
## 全 static，`host` 为习性运行时实例：动态读 `_lines` / `_target_hits` / `_blessing_used` /
## `_deal_damage` / `_emit` 并调 `active_tier` / `effect_param` / `has_effect` / `adjacent_slots` /
## `_emit_habit` 与既有薄委托（不写具体类型以避免 class_name 循环引用，
## 同 sim/habit_field_objects.gd）。habit_runtime.gd 保留同名薄委托，调用路径不变。

## 躺平学「跳过行动」计入的 skip 原因（hide / bath 明确不计，避免白嫖护盾）
const LAY_FLAT_SKIP_REASONS := ["drowsy", "hesitate", "play_dead", "slipper", "lay_flat"]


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
		try_pass_buck(host, attacker, target)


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


static func on_faint(host, _fainted: Combatant) -> void:
	for side in [0, 1]:
		if host.has_effect(side, "share_treat_on_faint"):
			host._share_treat_on_faint(side)


static func try_cheat_death(host, target: Combatant) -> bool:
	## 天命人 2 档「命硬」：每只天命人单位每场第一次受到致命伤害时保留 survive_hp 点生命。
	## 在 Battle._deal_direct 的 new_hp <= 0 分支之前调用（优先于装死技能/习性消耗）。
	## 返回 true 表示这次不死，调用方用 target.hp 作为新的血量。
	if target == null or not target.is_alive():
		return false
	if not target.has_habit("tianmingren"):
		return false
	if host.active_tier(target.side, "tianmingren") < 2:
		return false
	if not host.has_effect(target.side, "death_cheat_once"):
		return false
	if target._cheat_death_used:
		return false
	target._cheat_death_used = true
	var survive_hp := int(host.effect_param(target.side, "death_cheat_once", "survive_hp", 1))
	target.hp = maxi(1, survive_hp)
	(
		host
		. _emit
		. call(
			{
				"type": "habit",
				"effect": "death_cheat_once",
				"side": target.side,
				"slot": target.slot,
				"unit_id": target.unit_id,
				"hp": target.hp,
			}
		)
	)
	(
		host
		. _emit
		. call(
			{
				"type": "hp_shift",
				"side": target.side,
				"slot": target.slot,
				"amount": target.hp,
				"hp_after": target.hp,
				"source": "death_cheat_once",
				"unit_id": target.unit_id,
			}
		)
	)
	# 天命人 4 档「大难不死必有后福」：全队每场仅 1 次。
	if (
		host.has_effect(target.side, "blessing_after_cheat")
		and not bool(host._blessing_used[target.side])
	):
		host._blessing_used[target.side] = true
		var shield := int(host.effect_param(target.side, "blessing_after_cheat", "shield", 1))
		var stretch := bool(
			host.effect_param(target.side, "blessing_after_cheat", "stretch", false)
		)
		if stretch:
			target._mark_stretch_ready()
		var blessed: Array = []
		for slot in host.adjacent_slots(target.slot):
			var ally: Combatant = host._lines[target.side][slot]
			if ally != null and ally.is_alive() and ally.has_habit("tianmingren"):
				ally._add_shield(shield)
				blessed.append(slot)
		(
			host
			. _emit_habit(
				"blessing_after_cheat",
				{
					"side": target.side,
					"slot": target.slot,
					"shield": shield,
					"stretch": stretch,
					"blessed_slots": blessed,
				}
			)
		)
	return true


static func on_unit_skipped(host, actor: Combatant, reason: String) -> void:
	## 躺平学：每只带 tangpingxue 的单位每次跳过行动（drowsy/hesitate/play_dead/slipper/wuwei_lay）
	## 触发 2 档护盾与 3 档前排真伤；hide / bath 不计。次数每单位每场封顶。
	if actor == null or not actor.has_habit("tangpingxue"):
		return
	if not LAY_FLAT_SKIP_REASONS.has(reason):
		return
	var side := actor.side
	if host.active_tier(side, "tangpingxue") < 2:
		return
	if host.has_effect(side, "lay_flat_shield"):
		var max_shield := int(host.effect_param(side, "lay_flat_shield", "max_triggers", 3))
		if actor._lay_flat_shield_used < max_shield:
			actor._lay_flat_shield_used += 1
			var shield := int(host.effect_param(side, "lay_flat_shield", "shield", 1))
			actor._add_shield(shield)
			(
				host
				. _emit_habit(
					"lay_flat_shield",
					{
						"side": side,
						"slot": actor.slot,
						"unit_id": actor.unit_id,
						"shield": shield,
						"reason": reason,
					}
				)
			)
	if host.has_effect(side, "lay_flat_front_damage"):
		var max_front := int(host.effect_param(side, "lay_flat_front_damage", "max_triggers", 2))
		if actor._lay_flat_front_used < max_front:
			actor._lay_flat_front_used += 1
			var damage := int(host.effect_param(side, "lay_flat_front_damage", "damage", 1))
			var enemy_side := 1 if side == 0 else 0
			for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
				var victim: Combatant = host._lines[enemy_side][slot]
				if victim == null or not victim.is_alive() or victim.is_play_dead():
					continue
				if host._deal_damage.is_valid():
					# 真伤：不吃护盾/减伤、不触发受击类羁绊；横排可命中 blend（不可选 ≠ 无敌）
					host._deal_damage.call(actor, victim, damage, true, true)
			(
				host
				. _emit_habit(
					"lay_flat_front_damage",
					{
						"side": side,
						"slot": actor.slot,
						"unit_id": actor.unit_id,
						"damage": damage,
						"reason": reason,
					}
				)
			)


static func try_pass_buck(host, attacker: Combatant, target: Combatant) -> void:
	var cooldown := int(host.effect_param(target.side, "pass_buck_on_hit", "cooldown_beats", 2))
	if host._beat - attacker._pass_buck_last_beat < cooldown:
		return
	attacker._pass_buck_last_beat = host._beat
	var hesitate := int(host.effect_param(target.side, "pass_buck_on_hit", "hesitate_beats", 1))
	attacker.apply_status("hesitate", hesitate)
	(
		host
		. _emit
		. call(
			{
				"type": "status_applied",
				"status": "hesitate",
				"side": attacker.side,
				"slot": attacker.slot,
				"beats": hesitate,
				"source": "pass_buck_on_hit",
			}
		)
	)
	(
		host
		. _emit_habit(
			"pass_buck_on_hit",
			{
				"side": attacker.side,
				"slot": attacker.slot,
				"from_side": target.side,
				"from_slot": target.slot,
			}
		)
	)


static func try_join_attack(host, actor: Combatant, target: Combatant) -> Array:
	## 返回加入的凑热闹队友列表。铃铛项圈：多拉一个（默认 1，有铃铛则 2）。
	var joiners: Array = []
	if actor == null or target == null:
		return joiners
	if host.active_tier(actor.side, "lively") < 2:
		return joiners
	if not actor.has_habit("lively"):
		return joiners
	var want := 1
	if side_has_item(host, actor.side, "bell_collar"):
		want = 2
	for slot in host.adjacent_slots(actor.slot):
		if joiners.size() >= want:
			break
		var ally: Combatant = host._lines[actor.side][slot]
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if not ally.has_habit("lively"):
			continue
		if ally == actor:
			continue
		joiners.append(ally)
	## 铃铛：邻格不够时再扫全场凑热闹（让纸箱更容易被挤的接口也走多拉人）。
	if joiners.size() < want:
		for slot2 in range(Board.SLOT_COUNT):
			if joiners.size() >= want:
				break
			var ally2: Combatant = host._lines[actor.side][slot2]
			if ally2 == null or not ally2.is_alive() or ally2.is_play_dead():
				continue
			if not ally2.has_habit("lively") or ally2 == actor:
				continue
			var already := false
			for j in joiners:
				if j == ally2:
					already = true
					break
			if already:
				continue
			joiners.append(ally2)
	return joiners


static func side_has_item(host, side: int, item_id: String) -> bool:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._lines[side][slot]
		if unit != null and unit.is_alive() and unit.item_id() == item_id:
			return true
	return false


static func note_target_hit(host, actor: Combatant, target: Combatant, beat: int) -> void:
	if actor == null or target == null:
		return
	if host.active_tier(actor.side, "lively") < 4:
		return
	var key := "%d:%d" % [target.side, target.slot]
	if not host._target_hits.has(key):
		host._target_hits[key] = []
	var entries: Array = host._target_hits[key]
	entries.append({"side": actor.side, "slot": actor.slot, "beat": beat})
	# 清理窗口外
	var window := int(host.effect_param(actor.side, "improv_party", "window_beats", 3))
	var kept: Array = []
	for e in entries:
		if beat - int(e["beat"]) <= window and int(e["side"]) == actor.side:
			kept.append(e)
	host._target_hits[key] = kept
	var need := int(host.effect_param(actor.side, "improv_party", "threshold_hits", 3))
	var unique_slots := {}
	for e in kept:
		unique_slots[int(e["slot"])] = true
	if unique_slots.size() >= need:
		target.apply_status(
			"drowsy", int(host.effect_param(actor.side, "improv_party", "stun_beats", 1))
		)
		(
			host
			. _emit_habit(
				"improv_party",
				{
					"side": target.side,
					"slot": target.slot,
					"source_side": actor.side,
				}
			)
		)
		host._target_hits[key] = []
