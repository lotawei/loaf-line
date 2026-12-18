class_name HabitRuntime
extends RefCounted

## 习性系伤运行时：开战计数、水位/毛团场上物、钩子效果。纯数据。

## 每个毛团最多吸收这么多伤害（原版是全免，配合「受击掉毛」= 永久无敌）
const FUR_BLOCK_CAP := 2
## 每侧同时最多存在几个毛团
const MAX_FUR_BALLS := 4
## 躺平学「跳过行动」计入的 skip 原因（hide / bath 明确不计，避免白嫖护盾）
const LAY_FLAT_SKIP_REASONS := ["drowsy", "hesitate", "play_dead", "slipper", "lay_flat"]

var _catalog: UnitCatalog
var _lines: Array = []
var _counts: Array = [{}, {}]
var _active_tiers: Array = [{}, {}]
var _fur_balls: Array = []
var _deal_damage: Callable
var _puddles: Array = []
var _target_hits: Dictionary = {}
var _tokens: Array = []
var _shake_dry_done: Array = [false, false]
var _blessing_used: Array = [false, false]
var _beat: int = 0
var _emit: Callable
var _heal_cb: Callable


func setup(
	catalog: UnitCatalog,
	lines: Array,
	emit_cb: Callable,
	deal_damage_cb: Callable = Callable(),
	heal_cb: Callable = Callable()
) -> void:
	_catalog = catalog
	_lines = lines
	_emit = emit_cb
	_deal_damage = deal_damage_cb
	_heal_cb = heal_cb
	_counts = [{}, {}]
	_active_tiers = [{}, {}]
	_fur_balls.clear()
	_puddles.clear()
	_tokens.clear()
	_target_hits.clear()
	_shake_dry_done = [false, false]
	_blessing_used = [false, false]
	_beat = 0


func set_beat(beat: int) -> void:
	## 全局 beat 由 Battle.step 在每次 ++ 后同步过来，供「每 N 拍冷却」类羁绊使用。
	_beat = beat


func recompute() -> void:
	_counts = [{}, {}]
	_active_tiers = [{}, {}]
	for side in [0, 1]:
		## 按「不重复单位」计数：同一 unit_id 在场上只贡献一次羁绊点数。
		## 若按只累加，堆 5 只同名单位就能同时拉满两条羁绊，羁绊系统会退化成升星附属品。
		var seen: Array = []
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _lines[side][slot]
			if unit == null:
				continue
			if seen.has(unit.unit_id):
				continue
			seen.append(unit.unit_id)
			for habit_id in unit.habits:
				var key := str(habit_id)
				_counts[side][key] = int(_counts[side].get(key, 0)) + 1
		for habit_id in _catalog.habit_ids():
			var count := int(_counts[side].get(habit_id, 0))
			var best := 0
			var habit_def: Dictionary = _catalog.get_habit(habit_id)
			for tier in habit_def.get("tiers", []):
				var need := int(tier.get("count", 0))
				if count >= need and need > best:
					best = need
			_active_tiers[side][habit_id] = best


func habit_count(side: int, habit_id: String) -> int:
	return int(_counts[side].get(habit_id, 0))


func active_tier(side: int, habit_id: String) -> int:
	return int(_active_tiers[side].get(habit_id, 0))


func has_effect(side: int, effect_type: String) -> bool:
	for habit_id in _catalog.habit_ids():
		var tier_count := active_tier(side, habit_id)
		if tier_count <= 0:
			continue
		var habit_def: Dictionary = _catalog.get_habit(habit_id)
		for tier in habit_def.get("tiers", []):
			if int(tier.get("count", 0)) > tier_count:
				continue
			if int(tier.get("count", 0)) <= 0:
				continue
			for effect in tier.get("effects", []):
				if str(effect.get("type", "")) == effect_type:
					return true
	return false


func effect_param(
	side: int, effect_type: String, key: String, default_value: Variant = 0
) -> Variant:
	for habit_id in _catalog.habit_ids():
		var tier_count := active_tier(side, habit_id)
		if tier_count <= 0:
			continue
		var habit_def: Dictionary = _catalog.get_habit(habit_id)
		for tier in habit_def.get("tiers", []):
			if int(tier.get("count", 0)) > tier_count or int(tier.get("count", 0)) <= 0:
				continue
			for effect in tier.get("effects", []):
				if str(effect.get("type", "")) == effect_type and effect.has(key):
					return effect[key]
	return default_value


func on_battle_start() -> void:
	recompute()
	for side in [0, 1]:
		if has_effect(side, "grant_play_dead"):
			_grant_play_dead(side)
		if has_effect(side, "team_nap_blanket"):
			_team_nap_blanket(side)
		if has_effect(side, "steal_snack_at_start"):
			_steal_snack(side)
		if has_effect(side, "stretch_smash"):
			_mark_stretch(side)
		if has_effect(side, "shake_dry_spray"):
			_shake_dry_spray(side)


func after_action(actor: Combatant) -> void:
	if actor == null or not actor.is_alive():
		return
	actor._mark_acted()
	## 猫薄荷茶：guaranteed 让午睡单位单只也必打哈欠（不用凑到 2 只「哈欠传染」档）。
	if (
		actor.has_habit("nap")
		and (active_tier(actor.side, "nap") >= 2 or bool(actor.skill.get("guaranteed", false)))
	):
		_nap_yawn(actor)
	if actor.has_habit("soggy") and active_tier(actor.side, "soggy") >= 2:
		_leave_puddle(actor.side, actor.slot, actor)
	## 迷你雨靴：湿漉漉走路必留水洼（有 wet 或 soggy 习性时）。
	if actor.item_id() == "mini_boots" and (actor.has_status("wet") or actor.has_habit("soggy")):
		_leave_puddle(actor.side, actor.slot, actor)
	_try_puddle_slip_on_actor(actor)


func on_hit_resolved(
	attacker: Combatant, target: Combatant, _amount: int, allow_fur_drop: bool = true
) -> void:
	if target == null:
		return
	if allow_fur_drop and target.has_habit("fluffy") and active_tier(target.side, "fluffy") >= 2:
		_drop_fur(target)
	if target.has_habit("soggy") and active_tier(target.side, "soggy") >= 2:
		_leave_puddle(target.side, target.slot, target)
	if attacker != null and _cell_has_puddle(target.side, target.slot) and _any_soggy_synergy():
		_apply_slip(attacker, target)
	if (
		attacker != null
		and target.has_habit("fluffy")
		and active_tier(target.side, "fluffy") >= 4
		and has_effect(target.side, "attacker_sneeze")
	):
		attacker.apply_status("miss_prone", 1)
		_emit_habit(
			"attacker_sneeze",
			{
				"side": attacker.side,
				"slot": attacker.slot,
				"status": "miss_prone",
			}
		)
	# 老油条 4 档「甩锅」：老油条单位受击后（实际造成伤害），攻击者下一次行动犹豫 N 拍。
	# allow_fur_drop=false 是「被减伤/护盾完全挡掉」的分支，不算受击，不触发。
	if (
		allow_fur_drop
		and attacker != null
		and attacker != target
		and attacker.is_alive()
		and target.has_habit("laoyoutiao")
		and active_tier(target.side, "laoyoutiao") >= 4
		and has_effect(target.side, "pass_buck_on_hit")
	):
		_try_pass_buck(attacker, target)


func before_damage(target: Combatant, amount: int, attacker: Combatant) -> int:
	var remaining := amount
	if target == null:
		return remaining
	# 老油条 2 档「脸皮厚」：每只老油条单位每场前 N 次受伤各 −damage_reduce（在护盾吸收之前）
	if (
		remaining > 0
		and target.has_habit("laoyoutiao")
		and active_tier(target.side, "laoyoutiao") >= 2
		and has_effect(target.side, "thick_skin_first_hits")
		and (
			target._thick_skin_used
			< int(effect_param(target.side, "thick_skin_first_hits", "charges", 2))
		)
	):
		var skin_reduce := int(
			effect_param(target.side, "thick_skin_first_hits", "damage_reduce", 1)
		)
		target._thick_skin_used += 1
		remaining = maxi(0, remaining - skin_reduce)
		_emit_habit(
			"thick_skin_first_hits",
			{
				"side": target.side,
				"slot": target.slot,
				"reduce": skin_reduce,
				"remaining": remaining,
			}
		)
	# 湿毛垫减伤
	if (
		target.has_status("wet")
		and target.has_habit("fluffy")
		and has_effect(target.side, "wet_fur_cushion")
	):
		var reduce := int(effect_param(target.side, "wet_fur_cushion", "damage_reduce", 1))
		remaining = maxi(0, remaining - reduce)
	var bath_reduce := target._damage_reduce()
	if bath_reduce > 0:
		remaining = maxi(0, remaining - bath_reduce)
	# 午睡被护盾
	remaining = target._absorb_with_shield(remaining)
	# 毛团替相邻挡一次
	if remaining > 0:
		remaining = _try_fur_block(target, remaining)
	# 毛墙分摊
	if remaining > 0 and has_effect(target.side, "wool_wall_share") and target.has_habit("fluffy"):
		remaining = _wool_wall_share(target, remaining, attacker)
	return remaining


func on_faint(_fainted: Combatant) -> void:
	for side in [0, 1]:
		if has_effect(side, "share_treat_on_faint"):
			_share_treat_on_faint(side)


func try_cheat_death(target: Combatant) -> bool:
	## 天命人 2 档「命硬」：每只天命人单位每场第一次受到致命伤害时保留 survive_hp 点生命。
	## 在 Battle._deal_direct 的 new_hp <= 0 分支之前调用（优先于装死技能/习性消耗）。
	## 返回 true 表示这次不死，调用方用 target.hp 作为新的血量。
	if target == null or not target.is_alive():
		return false
	if not target.has_habit("tianmingren"):
		return false
	if active_tier(target.side, "tianmingren") < 2:
		return false
	if not has_effect(target.side, "death_cheat_once"):
		return false
	if target._cheat_death_used:
		return false
	target._cheat_death_used = true
	var survive_hp := int(effect_param(target.side, "death_cheat_once", "survive_hp", 1))
	target.hp = maxi(1, survive_hp)
	(
		_emit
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
		_emit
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
	if has_effect(target.side, "blessing_after_cheat") and not bool(_blessing_used[target.side]):
		_blessing_used[target.side] = true
		var shield := int(effect_param(target.side, "blessing_after_cheat", "shield", 1))
		var stretch := bool(effect_param(target.side, "blessing_after_cheat", "stretch", false))
		if stretch:
			target._mark_stretch_ready()
		var blessed: Array = []
		for slot in adjacent_slots(target.slot):
			var ally: Combatant = _lines[target.side][slot]
			if ally != null and ally.is_alive() and ally.has_habit("tianmingren"):
				ally._add_shield(shield)
				blessed.append(slot)
		_emit_habit(
			"blessing_after_cheat",
			{
				"side": target.side,
				"slot": target.slot,
				"shield": shield,
				"stretch": stretch,
				"blessed_slots": blessed,
			}
		)
	return true


func on_unit_skipped(actor: Combatant, reason: String) -> void:
	## 躺平学：每只带 tangpingxue 的单位每次跳过行动（drowsy/hesitate/play_dead/slipper/wuwei_lay）
	## 触发 2 档护盾与 3 档前排真伤；hide / bath 不计。次数每单位每场封顶。
	if actor == null or not actor.has_habit("tangpingxue"):
		return
	if not LAY_FLAT_SKIP_REASONS.has(reason):
		return
	var side := actor.side
	if active_tier(side, "tangpingxue") < 2:
		return
	if has_effect(side, "lay_flat_shield"):
		var max_shield := int(effect_param(side, "lay_flat_shield", "max_triggers", 3))
		if actor._lay_flat_shield_used < max_shield:
			actor._lay_flat_shield_used += 1
			var shield := int(effect_param(side, "lay_flat_shield", "shield", 1))
			actor._add_shield(shield)
			_emit_habit(
				"lay_flat_shield",
				{
					"side": side,
					"slot": actor.slot,
					"unit_id": actor.unit_id,
					"shield": shield,
					"reason": reason,
				}
			)
	if has_effect(side, "lay_flat_front_damage"):
		var max_front := int(effect_param(side, "lay_flat_front_damage", "max_triggers", 2))
		if actor._lay_flat_front_used < max_front:
			actor._lay_flat_front_used += 1
			var damage := int(effect_param(side, "lay_flat_front_damage", "damage", 1))
			var enemy_side := 1 if side == 0 else 0
			for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
				var victim: Combatant = _lines[enemy_side][slot]
				if victim == null or not victim.is_alive() or victim.is_play_dead():
					continue
				if _deal_damage.is_valid():
					# 真伤：不吃护盾/减伤、不触发受击类羁绊；横排可命中 blend（不可选 ≠ 无敌）
					_deal_damage.call(actor, victim, damage, true, true)
			_emit_habit(
				"lay_flat_front_damage",
				{
					"side": side,
					"slot": actor.slot,
					"unit_id": actor.unit_id,
					"damage": damage,
					"reason": reason,
				}
			)


func _try_pass_buck(attacker: Combatant, target: Combatant) -> void:
	var cooldown := int(effect_param(target.side, "pass_buck_on_hit", "cooldown_beats", 2))
	if _beat - attacker._pass_buck_last_beat < cooldown:
		return
	attacker._pass_buck_last_beat = _beat
	var hesitate := int(effect_param(target.side, "pass_buck_on_hit", "hesitate_beats", 1))
	attacker.apply_status("hesitate", hesitate)
	(
		_emit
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
	_emit_habit(
		"pass_buck_on_hit",
		{
			"side": attacker.side,
			"slot": attacker.slot,
			"from_side": target.side,
			"from_slot": target.slot,
		}
	)


func try_join_attack(actor: Combatant, target: Combatant) -> Array:
	## 返回加入的凑热闹队友列表。铃铛项圈：多拉一个（默认 1，有铃铛则 2）。
	var joiners: Array = []
	if actor == null or target == null:
		return joiners
	if active_tier(actor.side, "lively") < 2:
		return joiners
	if not actor.has_habit("lively"):
		return joiners
	var want := 1
	if _side_has_item(actor.side, "bell_collar"):
		want = 2
	for slot in adjacent_slots(actor.slot):
		if joiners.size() >= want:
			break
		var ally: Combatant = _lines[actor.side][slot]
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
			var ally2: Combatant = _lines[actor.side][slot2]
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


func _side_has_item(side: int, item_id: String) -> bool:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive() and unit.item_id() == item_id:
			return true
	return false


func note_target_hit(actor: Combatant, target: Combatant, beat: int) -> void:
	if actor == null or target == null:
		return
	if active_tier(actor.side, "lively") < 4:
		return
	var key := "%d:%d" % [target.side, target.slot]
	if not _target_hits.has(key):
		_target_hits[key] = []
	var entries: Array = _target_hits[key]
	entries.append({"side": actor.side, "slot": actor.slot, "beat": beat})
	# 清理窗口外
	var window := int(effect_param(actor.side, "improv_party", "window_beats", 3))
	var kept: Array = []
	for e in entries:
		if beat - int(e["beat"]) <= window and int(e["side"]) == actor.side:
			kept.append(e)
	_target_hits[key] = kept
	var need := int(effect_param(actor.side, "improv_party", "threshold_hits", 3))
	var unique_slots := {}
	for e in kept:
		unique_slots[int(e["slot"])] = true
	if unique_slots.size() >= need:
		target.apply_status(
			"drowsy", int(effect_param(actor.side, "improv_party", "stun_beats", 1))
		)
		_emit_habit(
			"improv_party",
			{
				"side": target.side,
				"slot": target.slot,
				"source_side": actor.side,
			}
		)
		_target_hits[key] = []


func adjacent_slots(slot: int) -> Array[int]:
	var result: Array[int] = []
	match slot:
		Board.Slot.FRONT_LEFT:
			result = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.FRONT_RIGHT:
			result = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_LEFT:
			result = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_MIDDLE:
			result = [
				Board.Slot.BACK_LEFT,
				Board.Slot.BACK_RIGHT,
				Board.Slot.FRONT_LEFT,
				Board.Slot.FRONT_RIGHT,
			]
		Board.Slot.BACK_RIGHT:
			result = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]
		_:
			result = []
	return result


func _grant_play_dead(side: int) -> void:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.has_habit("playdead"):
			unit._enable_habit_play_dead()
			_emit_habit("grant_play_dead", {"side": side, "slot": slot, "unit_id": unit.unit_id})


func _team_nap_blanket(side: int) -> void:
	var shield := int(effect_param(side, "team_nap_blanket", "shield", 1))
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive():
			unit._add_shield(shield)
			unit.apply_status("nap_blanket", 1)
	_emit_habit("team_nap_blanket", {"side": side, "shield": shield})


func _mark_stretch(side: int) -> void:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive():
			unit._mark_stretch_ready()


func _steal_snack(side: int) -> void:
	var best: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit == null or not unit.is_alive() or not unit.has_habit("glutton"):
			continue
		if best == null or unit.slot > best.slot:
			best = unit
	if best == null:
		return
	var amount := int(effect_param(side, "steal_snack_at_start", "amount", 1))
	var healed := 0
	if _heal_cb.is_valid():
		healed = int(_heal_cb.call(best, amount, {"source": "habit", "silent": true}))
	else:
		healed = best.heal(amount)
	_emit_habit(
		"steal_snack_at_start",
		{
			"side": best.side,
			"slot": best.slot,
			"amount": healed,
			"unit_id": best.unit_id,
		}
	)


func _shake_dry_spray(side: int) -> void:
	_shake_dry_done[side] = true
	var enemy_side := 1 if side == 0 else 0
	var wet_beats := int(effect_param(side, "shake_dry_spray", "wet_beats", 2))
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			unit.apply_status("wet", wet_beats)
			unit.apply_status("drowsy", 1)
			_emit_habit(
				"shake_dry_spray", {"side": unit.side, "slot": unit.slot, "source_side": side}
			)


func _nap_yawn(actor: Combatant) -> void:
	var beats := 1
	if has_effect(actor.side, "yawn_deep_sleep"):
		beats += int(effect_param(actor.side, "yawn_deep_sleep", "extra_beats", 1))
	var target := _select_enemy_adjacent(actor)
	if target == null:
		return
	target.apply_status("drowsy", beats)
	target._mark_just_yawned()
	actor._mark_just_yawned()
	_emit_habit(
		"yawn_after_action",
		{
			"side": target.side,
			"slot": target.slot,
			"source_side": actor.side,
			"source_slot": actor.slot,
			"beats": beats,
			"status": "drowsy",
		}
	)


func _select_enemy_adjacent(actor: Combatant) -> Combatant:
	var enemy_side := 1 if actor.side == 0 else 0
	var preferred: Array[int] = []
	match actor.slot:
		Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT:
			preferred = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT]
		Board.Slot.FRONT_RIGHT, Board.Slot.BACK_RIGHT:
			preferred = [Board.Slot.FRONT_RIGHT, Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT]
		_:
			preferred = [
				Board.Slot.FRONT_LEFT,
				Board.Slot.FRONT_RIGHT,
				Board.Slot.BACK_MIDDLE,
			]
	for slot in preferred:
		var unit: Combatant = _lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			return unit
	for slot in range(Board.SLOT_COUNT):
		var unit2: Combatant = _lines[enemy_side][slot]
		if unit2 != null and unit2.is_alive() and not unit2.is_untargetable():
			return unit2
	return null


func register_puddle(side: int, slot: int, source_side: int = -1, source_slot: int = -1) -> void:
	var key := "%d:%d" % [side, slot]
	if not _puddles.has(key):
		_puddles.append(key)
	(
		_emit
		. call(
			{
				"type": "puddle",
				"side": side,
				"slot": slot,
				"source_side": source_side,
				"source_slot": source_slot,
			}
		)
	)
	if _any_soggy_synergy():
		var occupant: Combatant = _lines[side][slot]
		if occupant != null and occupant.is_alive() and not occupant.is_play_dead():
			occupant.apply_status("wet", 2)


func _leave_puddle(side: int, slot: int, source: Combatant) -> void:
	register_puddle(side, slot, source.side, source.slot)


func _cell_has_puddle(side: int, slot: int) -> bool:
	return _puddles.has("%d:%d" % [side, slot])


func _any_soggy_synergy() -> bool:
	return active_tier(0, "soggy") >= 2 or active_tier(1, "soggy") >= 2


func _try_puddle_slip_on_actor(actor: Combatant) -> void:
	if not _cell_has_puddle(actor.side, actor.slot):
		return
	if not _any_soggy_synergy():
		return
	_apply_slip(actor, actor)


func _apply_slip(who: Combatant, at_cell_of: Combatant) -> void:
	if who == null:
		return
	if who.has_status("raincoat"):
		who.clear_status("raincoat")
		_emit.call(
			{"type": "status_cleared", "status": "raincoat", "side": who.side, "slot": who.slot}
		)
		return
	who.apply_status("drowsy", 1)
	who.apply_status("wet", 2)
	(
		_emit
		. call(
			{
				"type": "slip",
				"side": who.side,
				"slot": who.slot,
				"cell_side": at_cell_of.side,
				"cell_slot": at_cell_of.slot,
			}
		)
	)
	_emit_habit("puddle_slip", {"side": who.side, "slot": who.slot})


func _drop_fur(unit: Combatant) -> void:
	var entry := {"side": unit.side, "slot": unit.slot, "blocks": 1}
	var mine := 0
	for ball in _fur_balls:
		if int(ball["side"]) == unit.side:
			mine += 1
	if mine >= MAX_FUR_BALLS:
		return
	_fur_balls.append(entry)
	(
		_emit
		. call(
			{
				"type": "fur_drop",
				"side": unit.side,
				"slot": unit.slot,
				"unit_id": unit.unit_id,
			}
		)
	)
	_emit_habit("drop_fur_on_hit", {"side": unit.side, "slot": unit.slot})


func _try_fur_block(target: Combatant, amount: int) -> int:
	## 相邻毛茸茸掉的毛团可替自己挡一次。
	for i in range(_fur_balls.size() - 1, -1, -1):
		var ball: Dictionary = _fur_balls[i]
		if int(ball["side"]) != target.side:
			continue
		var ball_slot := int(ball["slot"])
		if ball_slot == target.slot:
			continue
		if not adjacent_slots(ball_slot).has(target.slot):
			continue
		_fur_balls.remove_at(i)
		var cap := int(effect_param(target.side, "drop_fur_on_hit", "blocks", FUR_BLOCK_CAP))
		var blocked := mini(amount, maxi(cap, 0))
		(
			_emit
			. call(
				{
					"type": "fur_block",
					"side": target.side,
					"slot": target.slot,
					"from_slot": ball_slot,
					"amount": blocked,
				}
			)
		)
		_emit_habit("drop_fur_on_hit", {"blocked": true, "side": target.side, "slot": target.slot})
		return maxi(amount - blocked, 0)
	return amount


func _wool_wall_share(target: Combatant, amount: int, attacker: Combatant) -> int:
	var neighbors: Array = []
	for slot in adjacent_slots(target.slot):
		var ally: Combatant = _lines[target.side][slot]
		if (
			ally != null
			and ally.is_alive()
			and not ally.is_play_dead()
			and ally.has_habit("fluffy")
		):
			neighbors.append(ally)
	if neighbors.is_empty():
		return amount
	var share: int = amount / 2
	var remain: int = amount - share
	var each: int = share / neighbors.size()
	var leftover: int = share - each * neighbors.size()
	for i in neighbors.size():
		var dmg: int = each + (leftover if i == 0 else 0)
		if dmg <= 0:
			continue
		var ally: Combatant = neighbors[i]
		if _deal_damage.is_valid():
			_deal_damage.call(attacker, ally, dmg)
		_emit_habit(
			"wool_wall_share_apply",
			{"side": target.side, "slot": target.slot, "to_slot": ally.slot, "amount": dmg}
		)
	_emit_habit(
		"wool_wall_share",
		{"side": target.side, "slot": target.slot, "shared": share, "remain": remain}
	)
	return remain


func _share_treat_on_faint(side: int) -> void:
	var glutton: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if (
			unit != null
			and unit.is_alive()
			and not unit.is_play_dead()
			and unit.has_habit("glutton")
		):
			glutton = unit
			break
	if glutton == null:
		return
	var amount := int(effect_param(side, "share_treat_on_faint", "amount", 1))
	var lowest: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = _lines[side][slot]
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if lowest == null or ally.hp < lowest.hp:
			lowest = ally
	if lowest == null:
		return
	var healed := 0
	if _heal_cb.is_valid():
		healed = int(
			(
				_heal_cb
				. call(
					lowest,
					amount,
					{
						"source_side": glutton.side,
						"source_slot": glutton.slot,
						"source": "habit",
						"skill_id": "",
					}
				)
			)
		)
	else:
		healed = lowest.heal(amount)
		(
			_emit
			. call(
				{
					"type": "heal",
					"side": lowest.side,
					"slot": lowest.slot,
					"amount": healed,
					"source_side": glutton.side,
					"source_slot": glutton.slot,
					"source": "habit",
					"skill_id": "",
				}
			)
		)
	_emit_habit(
		"share_treat_on_faint",
		{
			"side": lowest.side,
			"slot": lowest.slot,
			"amount": healed,
			"source_slot": glutton.slot,
		}
	)


func _emit_habit(effect_type: String, extra: Dictionary = {}) -> void:
	var ev := {"type": "habit", "effect": effect_type}
	for k in extra.keys():
		ev[k] = extra[k]
	_emit.call(ev)


func _is_shake_dry_done(side: int) -> bool:
	return bool(_shake_dry_done[side])


func _register_token(kind: String, side: int, slot: int, size: int = 1) -> void:
	_tokens.append({"kind": kind, "side": side, "slot": slot, "size": size})
	_emit.call({"type": kind, "side": side, "slot": slot, "size": size})


func _has_token(kind: String, side: int = -1, slot: int = -1) -> bool:
	for token in _tokens:
		if str(token.get("kind", "")) != kind:
			continue
		if side >= 0 and int(token.get("side", -1)) != side:
			continue
		if slot >= 0 and int(token.get("slot", -1)) != slot:
			continue
		return true
	return false


func _token_max_size(kind: String) -> int:
	var best := 0
	for token in _tokens:
		if str(token.get("kind", "")) == kind:
			best = maxi(best, int(token.get("size", 1)))
	return best


func _grow_token(kind: String, inc: int = 1) -> int:
	var grown := 0
	for token in _tokens:
		if str(token.get("kind", "")) != kind:
			continue
		token["size"] = int(token.get("size", 1)) + inc
		grown = int(token["size"])
		(
			_emit
			. call(
				{
					"type": kind,
					"side": int(token.get("side", 0)),
					"slot": int(token.get("slot", 0)),
					"size": grown,
					"grown": true,
				}
			)
		)
		break
	return grown


func _consume_tokens(kinds: Array, side: int) -> int:
	var eaten := 0
	var kept: Array = []
	for token in _tokens:
		var kind := str(token.get("kind", ""))
		if kind in kinds and int(token.get("side", -1)) == side:
			eaten += 1
		else:
			kept.append(token)
	_tokens = kept
	return eaten


func _slip_attacker(attacker: Combatant, at_cell: Combatant) -> void:
	if attacker != null:
		_apply_slip(attacker, at_cell)
