extends RefCounted

## 处世哲学技能线的通用效果解释器（拍子制）。Sim 层纯规则，无节点依赖。
## 由 SkillRuntime 在 `_apply_effect` 里转交：blend_in / lay_flat / curse_envy / sacrifice_shield
## 与被动光环 learned_helplessness；这里的每个数值都从 data/skills/*.json 的 effect 字段读，不为单只棋子分支。

var _battle: Battle
var _helpless_streak: Array = [0, 0]  ## 习得性无助：按「攻击方阵营」计连续未击杀次数
var _helpless_last_beat: Dictionary = {}  ## 习得性无助：每攻击者上次触发 beat（防连控）


func setup(battle: Battle) -> void:
	_battle = battle
	_helpless_streak = [0, 0]
	_helpless_last_beat.clear()
	_reset_battle_state()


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


func on_own_action(actor: Combatant) -> void:
	## 厚积薄发：被动单位每次实际出手（非跳过）记 1 次行动，攒满后下一次攻击加伤。
	if actor == null:
		return
	if _find_skill_effect(actor, "hoard_charge").is_empty():
		return
	actor.hoard_actions += 1


func on_skip_tick(actor: Combatant) -> void:
	## 以静制动：每跳过 1 拍攒 1 层（上限 effect.cap），下次攻击按层数加伤。
	if actor == null:
		return
	var eff := _find_skill_effect(actor, "still_counter")
	if eff.is_empty():
		return
	var cap := maxi(1, int(eff.get("cap", 2)))
	actor.still_skips = mini(actor.still_skips + 1, cap)


func attack_bonus(attacker: Combatant) -> int:
	## 普攻伤害的通用额外加伤：消耗池（塞翁失马 / 掩耳盗铃）+ 厚积薄发层数 + 破罐破摔残血 + 以静制动层数。
	if attacker == null:
		return 0
	var bonus := attacker.consume_attack_bonus()
	var hoard := _find_skill_effect(attacker, "hoard_charge")
	if not hoard.is_empty():
		var need := int(hoard.get("actions", 3)) + 1
		if attacker.hoard_actions >= need:
			attacker.hoard_actions = 0
			var extra := int(hoard.get("bonus", 2))
			bonus += extra
			_emit_bonus_habit(attacker, "hoard_charge", extra)
	var low := _find_skill_effect(attacker, "last_man")
	if not low.is_empty():
		var den := maxi(1, int(low.get("hp_den", 3)))
		var num := maxi(1, int(low.get("hp_num", 1)))
		if attacker.hp * den <= attacker.max_hp * num:
			bonus += int(low.get("bonus", 1))
	var still := _find_skill_effect(attacker, "still_counter")
	if not still.is_empty() and attacker.still_skips > 0:
		var extra2 := attacker.still_skips * int(still.get("bonus_per_skip", 1))
		attacker.still_skips = 0
		bonus += extra2
		_emit_bonus_habit(attacker, "still_counter", extra2)
	return bonus


func note_attack_resolved(attacker: Combatant, beat: int, killed: bool) -> void:
	## 习得性无助光环：按攻击方阵营记连续「攻击未击杀」；满 streak_needed 次让发起该次攻击的单位
	## 犹豫 hesitate_beats 拍（击杀重置该方计数；同一单位 cooldown_beats 拍内不重复触发）。
	if attacker == null:
		return
	var aura := _find_aura_unit(_battle._other_side(attacker.side), "learned_helplessness")
	if aura == null:
		return
	if killed:
		_helpless_streak[attacker.side] = 0
		return
	_helpless_streak[attacker.side] = int(_helpless_streak[attacker.side]) + 1
	var need: int = int(_skill_effect_param(aura, "learned_helplessness", "streak_needed", 3))
	if int(_helpless_streak[attacker.side]) < need:
		return
	_helpless_streak[attacker.side] = 0
	if not attacker.is_alive():
		return
	var cooldown: int = int(_skill_effect_param(aura, "learned_helplessness", "cooldown_beats", 2))
	var key := "%d:%d" % [attacker.side, attacker.slot]
	if beat - int(_helpless_last_beat.get(key, -999)) < cooldown:
		return
	_helpless_last_beat[key] = beat
	var hesitate: int = int(_skill_effect_param(aura, "learned_helplessness", "hesitate_beats", 1))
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
				"source": "learned_helplessness",
			}
		)
	)
	(
		_battle
		. _habits
		. _emit_habit(
			"learned_helplessness",
			{
				"side": attacker.side,
				"slot": attacker.slot,
				"unit_id": attacker.unit_id,
				"source_side": aura.side,
				"source_slot": aura.slot,
				"streak": need,
			}
		)
	)


func on_wuwei_lay_turn(actor: Combatant) -> void:
	## 无为而治：躺平期间每次轮到自己，给相邻存活友军各 +ally_shield 护盾，并消耗 1 拍状态。
	## 3★ 的 self_shield 让自己在躺平每拍也额外 +护盾（默认 0，1★ 行为不变）。
	## 由 Battle._resolve_actor_turn 在 _skip(actor, "lay_flat") 后调用。
	if actor == null or not actor.has_status("wuwei_lay"):
		return
	var shield: int = int(_skill_effect_param(actor, "lay_flat", "ally_shield", 1))
	for slot in _battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead() or ally == actor:
			continue
		ally._add_shield(shield)
		_emit_shield_gain(ally, shield, "lay_flat")
	var self_shield: int = int(_skill_effect_param(actor, "lay_flat", "self_shield", 0))
	if self_shield > 0:
		actor._add_shield(self_shield)
		_emit_shield_gain(actor, self_shield, "lay_flat")
	var left := actor._status_beats("wuwei_lay") - 1
	if left <= 0:
		actor.clear_status("wuwei_lay")
		actor._lay_damage_reduce = 0
		(
			_battle
			. _emit(
				{
					"type": "status_cleared",
					"status": "wuwei_lay",
					"side": actor.side,
					"slot": actor.slot,
				}
			)
		)
	else:
		actor._statuses["wuwei_lay"] = left


func _skill_effect_param(
	unit: Combatant, etype: String, key: String, default_value: Variant
) -> Variant:
	## 从棋子技能 effects 里读某个效果的参数（光环 / 状态类效果没有 _apply_effect 上下文时用）。
	if unit == null:
		return default_value
	for effect in unit.skill.get("effects", []):
		if not (effect is Dictionary):
			continue
		if str(effect.get("type", "")) == etype and effect.has(key):
			return effect[key]
	return default_value


func _find_skill_effect(unit: Combatant, etype: String) -> Dictionary:
	## 取棋子技能 effects 里第一个指定 type 的效果（被动标记类技能读参数用）。
	if unit == null:
		return {}
	for effect in unit.skill.get("effects", []):
		if not (effect is Dictionary):
			continue
		if str(effect.get("type", "")) == etype:
			return effect
	return {}


func _valid_slot(unit: Combatant) -> bool:
	return (
		unit != null
		and (unit.side == Battle.Side.PLAYER or unit.side == Battle.Side.ENEMY)
		and unit.slot >= 0
		and unit.slot < Board.SLOT_COUNT
	)


## ==== 处世哲学第二批（docs/design/philosophy-skills.md §3）：6 个通用效果的最小可行替代 ====


func modify_incoming(attacker: Combatant, target: Combatant, raw: int, is_dot: bool = false) -> int:
	## 伤害入口的通用修正（拍子制、确定性）：
	## 1) 福祸相依：按减伤前「原始 incoming」判定重击，奇数次福 = 先加 2×伤害护盾，偶数次祸 = +50%；
	## 2) 过犹不及：唯一最高输出方造成伤害 ×0.7；唯一最高承伤方 incoming ×1.3（reduce_incoming 之前）。
	if target == null or raw <= 0:
		return raw
	var amount := raw
	amount = _fortune_modify(target, amount, is_dot)
	if attacker != null and attacker != target and attacker.has_status("over_work"):
		var work_mult := float(_over_param("work_mult", 0.7))
		amount = maxi(1, int(floor(float(amount) * work_mult)))
	if target.has_status("over_hit"):
		var hit_mult := float(_over_param("hit_mult", 1.3))
		amount = int(ceil(float(amount) * hit_mult))
	return amount


func account_damage(
	attacker: Combatant, target: Combatant, raw_incoming: int, no_ledger: bool
) -> void:
	## 一次实际结算的伤害入账：天道好轮回记债（含被护盾/减伤挡掉的部分），过犹不及落账并重判。
	if target == null or raw_incoming <= 0:
		return
	note_karma_debt(target, raw_incoming)
	if not no_ledger:
		on_damage_settled(attacker, target, raw_incoming)


func on_damage_settled(attacker: Combatant, target: Combatant, raw_incoming: int) -> void:
	## 过犹不及：全场累计面板记账（Battle._ledger[side][slot] = {dealt, taken}），每次落账重判。
	if not _over_active():
		_clear_over_statuses()
		return
	_ensure_ledger()
	if attacker != null and attacker != target and _valid_slot(attacker):
		var acell: Dictionary = _battle._ledger[attacker.side][attacker.slot]
		acell["dealt"] = int(acell.get("dealt", 0)) + raw_incoming
	if target != null and _valid_slot(target):
		var tcell: Dictionary = _battle._ledger[target.side][target.slot]
		tcell["taken"] = int(tcell.get("taken", 0)) + raw_incoming
	_recompute_over_statuses()


func on_unit_dead(unit: Combatant) -> void:
	## 过犹不及：单位阵亡退出比较并清账。
	if unit == null:
		return
	if _valid_slot(unit) and _battle._ledger.size() > 0:
		_battle._ledger[unit.side][unit.slot] = {"dealt": 0, "taken": 0}
	_recompute_over_statuses()


func on_beat_tick(beat: int) -> void:
	## 天道好轮回：第 settle_beat 拍（默认第 4 拍）按 PLAYER→ENEMY、槽位 0→4 固定顺序结算一次。
	var pending: Array = []
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null or unit.karma_fired:
				continue
			var eff := _find_skill_effect(unit, "karma_debt")
			if eff.is_empty():
				continue
			if beat >= int(eff.get("settle_beat", 4)):
				pending.append(unit)
	for unit in pending:
		_settle_karma(unit)


func note_karma_debt(target: Combatant, raw_incoming: int) -> void:
	if target == null or raw_incoming <= 0:
		return
	var eff := _find_skill_effect(target, "karma_debt")
	if eff.is_empty() or target.karma_fired:
		return
	var beat := _battle.beat_count()
	var window := int(eff.get("window_beats", 3))
	if beat < 1 or beat > window:
		return
	target.karma_debt += raw_incoming


func on_ally_faint_after(fainted: Combatant) -> void:
	## 塞翁失马：己方任意单位阵亡时，同阵营存活且带 misstep_swing 的单位攒 1 次「下次攻击 +bonus」。
	if fainted == null:
		return
	_buff_misstep_swing(fainted)
	## 上善若水（悟道版）：己方存活 ≤ floor(上阵/2) 且上阵 ≥2 时，触发一次回满血 + enlighten 2 拍。
	var side := fainted.side
	var deployed := int(_battle._deployed_counts[side])
	if deployed < 2:
		return
	var alive := 0
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = _battle.get_combatant(side, slot)
		if ally != null and ally.is_alive() and not ally.is_play_dead() and not ally._is_hidden():
			alive += 1
	if alive > int(deployed / 2):
		return
	for slot2 in range(Board.SLOT_COUNT):
		var unit: Combatant = _battle.get_combatant(side, slot2)
		if unit == null or unit.enlighten_used:
			continue
		var eff := _find_skill_effect(unit, "enlighten")
		if eff.is_empty():
			continue
		if not unit.is_alive() or unit.is_play_dead() or unit._is_hidden():
			continue
		_trigger_enlighten(unit, eff)


func resolve_enlighten_end(unit: Combatant) -> void:
	## 上善若水：enlighten 2 拍结束，对敌方前排 2 格各 1 点真伤，并自回 1 血。
	if unit == null or _battle.is_finished():
		return
	var eff := _find_skill_effect(unit, "enlighten")
	var front_damage := int(eff.get("front_damage", 1)) if not eff.is_empty() else 1
	var self_heal := int(eff.get("self_heal", 1)) if not eff.is_empty() else 1
	var enemy_side := _battle._other_side(unit.side)
	var enemy_alive := false
	for slot in range(Board.SLOT_COUNT):
		var cand: Combatant = _battle.get_combatant(enemy_side, slot)
		if cand != null and cand.is_alive():
			enemy_alive = true
			break
	if enemy_alive:
		for slot2 in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
			var victim: Combatant = _battle.get_combatant(enemy_side, slot2)
			if victim == null or not victim.is_alive() or victim.is_play_dead():
				continue
			_battle._deal_direct(unit, victim, front_damage, true, true)
	if unit.is_alive() and not unit.is_play_dead():
		_battle._heal_unit(unit, self_heal, {"source": "enlighten"})


func roll_dodge(target: Combatant) -> bool:
	## 难得糊涂：每 5 次可被选中的单体受击中的第 2、第 4 次必闪避（40% 确定性轮转）。
	if target == null:
		return false
	var eff := _find_skill_effect(target, "blur_counter")
	if eff.is_empty():
		return false
	target.dodge_counter += 1
	var cycle := maxi(1, int(eff.get("cycle", 5)))
	var pos := ((target.dodge_counter - 1) % cycle) + 1
	return _cycle_has(eff.get("dodge_hits", [2, 4]), pos)


func roll_whiff(actor: Combatant) -> bool:
	## 难得糊涂：每 5 次普攻中的第 2、第 4 次必打偏（40% 确定性轮转）。
	if actor == null:
		return false
	var eff := _find_skill_effect(actor, "blur_counter")
	if eff.is_empty():
		return false
	actor.whiff_counter += 1
	var cycle := maxi(1, int(eff.get("cycle", 5)))
	var pos := ((actor.whiff_counter - 1) % cycle) + 1
	return _cycle_has(eff.get("whiff_hits", [2, 4]), pos)


func _cycle_has(hits: Variant, pos: int) -> bool:
	if typeof(hits) != TYPE_ARRAY:
		return false
	for hit in hits:
		if int(hit) == pos:
			return true
	return false


func _fortune_modify(target: Combatant, raw: int, is_dot: bool) -> int:
	if is_dot:
		return raw
	var eff := _find_skill_effect(target, "fortune")
	if eff.is_empty():
		return raw
	var heavy_pct := float(eff.get("heavy_pct", 0.4))
	var heavy_min := int(eff.get("heavy_min", 2))
	var threshold := int(ceil(float(target.max_hp) * heavy_pct))
	if raw < heavy_min or raw < threshold:
		return raw
	if target.fortune_parity % 2 == 0:
		var bless_mult := float(eff.get("bless_mult", 2))
		var shield := int(round(float(raw) * bless_mult))
		target.fortune_parity += 1
		target._add_shield(shield)
		_emit_shield_gain(target, shield, "fortune")
		(
			_battle
			. _emit(
				{
					"type": "fortune",
					"kind": "bless",
					"side": target.side,
					"slot": target.slot,
					"unit_id": target.unit_id,
					"raw": raw,
					"shield": shield,
				}
			)
		)
		return raw
	var curse_mult := float(eff.get("curse_mult", 1.5))
	var boosted := int(ceil(float(raw) * curse_mult))
	target.fortune_parity += 1
	(
		_battle
		. _emit(
			{
				"type": "fortune",
				"kind": "curse",
				"side": target.side,
				"slot": target.slot,
				"unit_id": target.unit_id,
				"raw": raw,
				"amount": boosted,
			}
		)
	)
	return boosted


func _settle_karma(unit: Combatant) -> void:
	var eff := _find_skill_effect(unit, "karma_debt")
	unit.karma_fired = true
	var debt := unit.karma_debt
	unit.karma_debt = 0
	if eff.is_empty() or not unit.is_alive() or debt <= 0:
		return
	var enemy_side := _battle._other_side(unit.side)
	var target: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var cand: Combatant = _battle.get_combatant(enemy_side, slot)
		if cand == null or not cand.is_alive() or cand.is_play_dead():
			continue
		if target == null or cand.atk > target.atk:
			target = cand
	if target == null:
		return
	var mult := float(eff.get("multiplier", 1.2))
	var damage := maxi(1, int(floor(float(debt) * mult)))
	var cap_pct := float(eff.get("cap_pct", 0.5))
	var cap := maxi(1, int(ceil(float(target.max_hp) * cap_pct)))
	damage = mini(damage, cap)
	(
		_battle
		. _habits
		. _emit_habit(
			"karma_debt",
			{
				"side": unit.side,
				"slot": unit.slot,
				"unit_id": unit.unit_id,
				"target_side": target.side,
				"target_slot": target.slot,
				"target_unit_id": target.unit_id,
				"debt": debt,
				"amount": damage,
			}
		)
	)
	## 真伤：无视护盾/减伤、不触发受击类羁绊、不记过犹账本、不参与端水大师平摊。
	_battle._deal_direct(unit, target, damage, true, false, true, false)


func _over_active() -> bool:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			if not _find_skill_effect(unit, "over_work").is_empty():
				return true
	return false


func _over_param(key: String, default_value: Variant) -> Variant:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			var eff := _find_skill_effect(unit, "over_work")
			if not eff.is_empty() and eff.has(key):
				return eff[key]
	return default_value


func _ensure_ledger() -> void:
	for side in range(2):
		for slot in range(Board.SLOT_COUNT):
			var cell: Dictionary = _battle._ledger[side][slot]
			if not cell.has("dealt"):
				cell["dealt"] = 0
			if not cell.has("taken"):
				cell["taken"] = 0


func _recompute_over_statuses() -> void:
	if not _over_active():
		_clear_over_statuses()
		_clear_dead_ledger()
		return
	_clear_dead_ledger()
	var alive: Array = []
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit != null and unit.is_alive():
				alive.append(unit)
	var start_beat := int(_over_param("start_beat", 2))
	var min_alive := int(_over_param("min_alive", 2))
	if _battle.beat_count() < start_beat or alive.size() < min_alive:
		_clear_over_statuses()
		return
	var work_top := _unique_top(alive, "dealt")
	var hit_top := _unique_top(alive, "taken")
	for unit in alive:
		_toggle_over_status(unit, "over_work", unit == work_top)
		_toggle_over_status(unit, "over_hit", unit == hit_top)


func _unique_top(alive: Array, field: String) -> Combatant:
	var best := -1
	var best_unit: Combatant = null
	var tied := false
	for unit in alive:
		var cell: Dictionary = _battle._ledger[unit.side][unit.slot]
		var value := int(cell.get(field, 0))
		if value > best:
			best = value
			best_unit = unit
			tied = false
		elif value == best:
			tied = true
	if best <= 0 or tied:
		return null
	return best_unit


func _toggle_over_status(unit: Combatant, status_name: String, on: bool) -> void:
	if unit == null:
		return
	if on:
		if unit.has_status(status_name):
			return
		unit.apply_status(status_name, 1)
		(
			_battle
			. _emit(
				{
					"type": "status_applied",
					"status": status_name,
					"side": unit.side,
					"slot": unit.slot,
					"beats": 1,
					"source": "over_work",
				}
			)
		)
	elif unit.has_status(status_name):
		unit.clear_status(status_name)
		(
			_battle
			. _emit(
				{
					"type": "status_cleared",
					"status": status_name,
					"side": unit.side,
					"slot": unit.slot,
					"source": "over_work",
				}
			)
		)


func _clear_over_statuses() -> void:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null:
				continue
			_toggle_over_status(unit, "over_work", false)
			_toggle_over_status(unit, "over_hit", false)


func _clear_dead_ledger() -> void:
	if _battle._ledger.size() == 0:
		return
	for side in range(2):
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				_battle._ledger[side][slot] = {"dealt": 0, "taken": 0}


func _trigger_enlighten(unit: Combatant, eff: Dictionary) -> void:
	unit.enlighten_used = true
	var beats := int(eff.get("beats", 2))
	var healed := 0
	if unit.hp < unit.max_hp:
		healed = unit.max_hp - unit.hp
		unit.hp = unit.max_hp
	(
		_battle
		. _emit(
			{
				"type": "heal",
				"side": unit.side,
				"slot": unit.slot,
				"amount": healed,
				"source": "enlighten",
				"unit_id": unit.unit_id,
			}
		)
	)
	unit.apply_status("enlighten", beats)
	(
		_battle
		. _emit(
			{
				"type": "status_applied",
				"status": "enlighten",
				"side": unit.side,
				"slot": unit.slot,
				"beats": beats,
				"source": "enlighten",
			}
		)
	)
	(
		_battle
		. _emit(
			{
				"type": "enlighten",
				"side": unit.side,
				"slot": unit.slot,
				"unit_id": unit.unit_id,
				"beats": beats,
			}
		)
	)


func _effect_link_water(actor: Combatant, effect: Dictionary) -> void:
	## 端水大师：取己方存活中 hp 最高与最低的两只不同单位（并列按出手顺序靠前），每场仅 1 对。
	## 3★ 可选 open_shield（链接双方开场各 +N 护盾）与 split_round_up（平摊两半都向上取整）。
	if actor == null or not _battle._links.is_empty():
		return
	var high: Combatant = null
	var low: Combatant = null
	for slot in _battle._board.turn_order():
		var unit: Combatant = _battle.get_combatant(actor.side, slot)
		if unit == null or not unit.is_alive() or unit.is_play_dead() or unit._is_hidden():
			continue
		if high == null or unit.hp > high.hp:
			high = unit
		if low == null or unit.hp < low.hp:
			low = unit
	if high == null or low == null or high == low:
		return
	_create_link(actor.side, high.slot, low.slot, effect)


func _create_link(side: int, slot_a: int, slot_b: int, effect: Dictionary = {}) -> void:
	## 端水大师：每场仅 1 对链接，双向记录 slot 伙伴；3★ 参数同步落 Battle。
	if not _battle._links.is_empty():
		return
	_battle._links["%d:%d" % [side, slot_a]] = slot_b
	_battle._links["%d:%d" % [side, slot_b]] = slot_a
	_battle._link_side = side
	_battle._link_a = slot_a
	_battle._link_b = slot_b
	_battle._link_round_up = bool(effect.get("split_round_up", false))
	_battle._emit({"type": "link", "side": side, "slot_a": slot_a, "slot_b": slot_b})
	var open_shield := int(effect.get("open_shield", 0))
	if open_shield > 0:
		for slot in [slot_a, slot_b]:
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null:
				continue
			unit._add_shield(open_shield)
			_emit_shield_gain(unit, open_shield, "link_water")


func _reset_battle_state() -> void:
	## 处世哲学第二批：每场重置账本 / 链接 / 上阵数。
	for side in range(2):
		for slot in range(Board.SLOT_COUNT):
			_battle._ledger[side][slot] = {"dealt": 0, "taken": 0}
	_battle._links.clear()
	_battle._link_side = -1
	_battle._link_a = -1
	_battle._link_b = -1
	_battle._link_round_up = false
	_battle._deployed_counts = [0, 0]
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		var count := 0
		for slot in range(Board.SLOT_COUNT):
			if _battle._lines[side][slot] != null:
				count += 1
		_battle._deployed_counts[side] = count


func link_partner(unit: Combatant) -> Combatant:
	## 端水大师：取链接伙伴；任一方阵亡 / 装死 / 隐藏则链接立即永久解除。
	if unit == null or _battle._links.is_empty():
		return null
	validate_link()
	if _battle._links.is_empty():
		return null
	var key := "%d:%d" % [unit.side, unit.slot]
	if not _battle._links.has(key):
		return null
	var partner_slot := int(_battle._links[key])
	var partner: Combatant = _battle.get_combatant(unit.side, partner_slot)
	if partner == null or not partner.is_alive() or partner.is_play_dead() or partner._is_hidden():
		break_link("unavailable")
		return null
	return partner


func validate_link() -> void:
	if _battle._links.is_empty():
		return
	var a: Combatant = _battle.get_combatant(_battle._link_side, _battle._link_a)
	var b: Combatant = _battle.get_combatant(_battle._link_side, _battle._link_b)
	var reason := ""
	if a == null or b == null or not a.is_alive() or not b.is_alive():
		reason = "faint"
	elif a.is_play_dead() or b.is_play_dead():
		reason = "play_dead"
	elif a._is_hidden() or b._is_hidden():
		reason = "hidden"
	if reason != "":
		break_link(reason)


func break_link(reason: String) -> void:
	if _battle._links.is_empty():
		return
	var side := _battle._link_side
	var slot_a := _battle._link_a
	var slot_b := _battle._link_b
	_battle._links.clear()
	_battle._link_side = -1
	_battle._link_a = -1
	_battle._link_b = -1
	_battle._link_round_up = false
	(
		_battle
		. _emit(
			{
				"type": "link_broken",
				"side": side,
				"slot_a": slot_a,
				"slot_b": slot_b,
				"reason": reason,
			}
		)
	)


func heal_unit(
	target: Combatant, amount: int, meta: Dictionary = {}, no_relink: bool = false
) -> int:
	## 治疗统一入口：端水大师链接双方 50/50 平摊（主目标 ceil、伙伴 floor），no_relink 防递归。
	if target == null:
		return 0
	if not no_relink and amount > 0:
		var partner := link_partner(target)
		if partner != null:
			var main_amount := (amount + 1) / 2
			var other_amount := (amount + 1) / 2 if _battle._link_round_up else amount / 2
			var healed_main := _heal_single(target, main_amount, meta)
			if other_amount > 0:
				_heal_single(partner, other_amount, meta)
			return healed_main
	return _heal_single(target, amount, meta)


func _heal_single(target: Combatant, amount: int, meta: Dictionary) -> int:
	var healed := target.heal(amount)
	if bool(meta.get("silent", false)):
		return healed
	var event := {
		"type": "heal",
		"side": target.side,
		"slot": target.slot,
		"amount": healed,
	}
	for key in meta.keys():
		if str(key) == "silent":
			continue
		event[key] = meta[key]
	_battle._emit(event)
	return healed


func _find_aura_unit(side: int, etype: String) -> Combatant:
	## 找某阵营里仍存活、带指定被动光环效果的棋子（按槽位靠前优先）。
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _battle.get_combatant(side, slot)
		if unit == null or not unit.is_alive():
			continue
		for effect in unit.skill.get("effects", []):
			if str(effect.get("type", "")) == etype:
				return unit
	return null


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


func _effect_blend(actor: Combatant, effect: Dictionary) -> void:
	## 和光同尘：atk 取全场存活（含自己）平均值 floor（下限 1），进入 blend beats 拍；
	## 仅 1 只存活时不改 atk，改为自己 +solo_shield 护盾。blend 期间不可被单体选中（is_untargetable），
	## 但横排/全体效果仍可命中（不可被选 ≠ 无敌）。
	## as_action 每回合都可重施：已处于 blend 时不刷新（否则 2 拍到期永远观察不到）。
	## 3★ 的 bonus_shield：平均值落地后自己再 +N 护盾（默认 0，1★ 行为不变）。
	if actor.has_status("blend"):
		return
	var total_atk := 0
	var alive := 0
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			total_atk += unit.atk
			alive += 1
	var beats := int(effect.get("beats", 2))
	if alive <= 1:
		var solo_shield := int(effect.get("solo_shield", 1))
		actor._add_shield(solo_shield)
		_emit_shield_gain(actor, solo_shield, "blend_in_solo")
		return
	var avg := maxi(1, int(floor(float(total_atk) / float(alive))))
	var before := actor.atk
	if not actor.has_status("blend"):
		actor._blend_orig_atk = before
	actor.atk = avg
	actor.apply_status("blend", beats)
	actor._blend_skip_tick = true
	(
		_battle
		. _emit(
			{
				"type": "blend",
				"side": actor.side,
				"slot": actor.slot,
				"unit_id": actor.unit_id,
				"atk_before": before,
				"atk_after": avg,
				"beats": beats,
			}
		)
	)
	var bonus_shield := int(effect.get("bonus_shield", 0))
	if bonus_shield > 0:
		actor._add_shield(bonus_shield)
		_emit_shield_gain(actor, bonus_shield, "blend_in")


func _effect_lay_flat(actor: Combatant, effect: Dictionary) -> void:
	## 无为而治：进入 wuwei_lay 2 拍；之后每次轮到自己由 Battle 跳过行动并调 on_wuwei_lay_turn。
	var beats := int(effect.get("beats", 2))
	actor._lay_damage_reduce = int(effect.get("damage_reduce", 1))
	actor.apply_status("wuwei_lay", beats)
	(
		_battle
		. _emit(
			{
				"type": "status_applied",
				"status": "wuwei_lay",
				"side": actor.side,
				"slot": actor.slot,
				"beats": beats,
			}
		)
	)


func _effect_curse(actor: Combatant, effect: Dictionary) -> Combatant:
	## 德不配位：敌方可选中存活里带饰品者（并列 atk 最高→槽位靠前）优先，否则降级 atk 最高。
	var target := _select_curse_target(actor)
	if target == null:
		return actor
	var has_item := target.item_id() != ""
	var pct_key := "dot_pct_item" if has_item else "dot_pct_plain"
	var pct_default := 0.06 if has_item else 0.04
	var pct := float(effect.get(pct_key, pct_default))
	var beats := int(effect.get("beats", 3))
	# 同目标只一层，且「已存在不刷新」：诅咒在 3 拍里自然到期，犹豫/掉血节奏才可观察。
	if target.has_status("envy_curse"):
		return actor
	target._envy_beats = beats
	target._envy_beats_total = beats
	target._envy_pct = pct
	target._envy_hesitate_on_tick = int(effect.get("hesitate_on_tick", 2))
	target._envy_hesitate_ticks = []
	var raw_ticks: Variant = effect.get("hesitate_ticks", [])
	if typeof(raw_ticks) == TYPE_ARRAY:
		for tick in raw_ticks:
			target._envy_hesitate_ticks.append(int(tick))
	target._envy_hesitate_beats = int(effect.get("hesitate_beats", 1))
	target.apply_status("envy_curse", beats)
	(
		_battle
		. _emit(
			{
				"type": "status_applied",
				"status": "envy_curse",
				"side": target.side,
				"slot": target.slot,
				"beats": beats,
				"pct": pct,
				"source_side": actor.side,
				"source_slot": actor.slot,
			}
		)
	)
	return target


func _select_curse_target(actor: Combatant) -> Combatant:
	var enemy_side := _battle._other_side(actor.side)
	var best_item: Combatant = null
	var best_item_atk := -1
	var best_any: Combatant = null
	var best_any_atk := -1
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _battle.get_combatant(enemy_side, slot)
		if unit == null or not unit.is_alive() or unit.is_untargetable():
			continue
		if unit.item_id() != "" and unit.atk > best_item_atk:
			best_item = unit
			best_item_atk = unit.atk
		if unit.atk > best_any_atk:
			best_any = unit
			best_any_atk = unit.atk
	if best_item != null:
		return best_item
	return best_any


func _effect_sacrifice(actor: Combatant, effect: Dictionary) -> Combatant:
	## 知行合一：抽最近友军 pct 当前生命（向下取整、至少 1、至少留 1 血），自身 +take+bonus 护盾。
	## 抽取直接写 hp，不走伤害管线（不触发受击/护盾/反伤/记账/平摊）；无友军或友军残血改自身 +1 护盾。
	var pct := float(effect.get("pct", 0.3))
	var bonus := int(effect.get("bonus_shield", 1))
	var fallback := int(effect.get("fallback_shield", 1))
	var ally := _nearest_ally(actor)
	if ally == null or ally.hp <= 1:
		_fallback_shield(actor, fallback)
		return actor
	var take := int(floor(float(ally.hp) * pct))
	take = clampi(take, 1, maxi(0, ally.hp - 1))
	if take <= 0:
		_fallback_shield(actor, fallback)
		return actor
	ally.hp -= take
	(
		_battle
		. _emit(
			{
				"type": "hp_shift",
				"side": ally.side,
				"slot": ally.slot,
				"unit_id": ally.unit_id,
				"amount": -take,
				"hp_after": ally.hp,
				"source": "sacrifice_shield",
			}
		)
	)
	actor._add_shield(take + bonus)
	_emit_shield_gain(actor, take + bonus, "sacrifice_shield")
	return actor


func _fallback_shield(actor: Combatant, fallback: int) -> void:
	actor._add_shield(fallback)
	_emit_shield_gain(actor, fallback, "sacrifice_shield_fallback")


func _nearest_ally(actor: Combatant) -> Combatant:
	## 最近友军：按 adjacent_slots 顺序，过滤装死 / 隐藏 / 自己（blend 仍可被抽，不是选目标）。
	for slot in _battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = _battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead() or ally._is_hidden():
			continue
		if ally == actor:
			continue
		return ally
	return null


func _effect_head_in_sand(actor: Combatant, effect: Dictionary) -> Combatant:
	## 掩耳盗铃：主动技两拍一循环——第 1 拍埋头 1 拍（不可被单体选中），第 2 拍解除埋头并攻击对面前排 +bonus_damage。
	if actor.has_status("bury_head"):
		actor.clear_status("bury_head")
		(
			_battle
			. _emit(
				{
					"type": "status_cleared",
					"status": "bury_head",
					"side": actor.side,
					"slot": actor.slot,
					"source": "head_in_sand",
				}
			)
		)
		var target := _select_front_or_attack(actor)
		if target == null:
			return actor
		var bonus := int(effect.get("bonus_damage", 2))
		_emit_bonus_habit(actor, "head_in_sand", bonus)
		_battle._deal_skill_damage(actor, target, actor.atk + bonus)
		return target
	var beats := maxi(1, int(effect.get("beats", 1)))
	actor.apply_status("bury_head", beats)
	(
		_battle
		. _emit(
			{
				"type": "status_applied",
				"status": "bury_head",
				"side": actor.side,
				"slot": actor.slot,
				"beats": beats,
				"source": "head_in_sand",
			}
		)
	)
	var bury_shield := int(effect.get("bury_shield", 0))
	if bury_shield > 0:
		actor._add_shield(bury_shield)
		_emit_shield_gain(actor, bury_shield, "head_in_sand")
	return actor


func _effect_extra_step(actor: Combatant, effect: Dictionary) -> Combatant:
	## 画蛇添足：对对面前排造成 atk + bonus_damage，自己下一拍犹豫 hesitate_beats（无目标时不空放）。
	var target := _select_front_or_attack(actor)
	if target == null:
		return actor
	_battle._deal_skill_damage(actor, target, actor.atk + int(effect.get("bonus_damage", 1)))
	var beats := maxi(1, int(effect.get("hesitate_beats", 1)))
	if actor.is_alive():
		actor.apply_status("hesitate", beats)
		(
			_battle
			. _emit(
				{
					"type": "status_applied",
					"status": "hesitate",
					"side": actor.side,
					"slot": actor.slot,
					"beats": beats,
					"source": "extra_step",
				}
			)
		)
	return target


func _select_front_or_attack(actor: Combatant) -> Combatant:
	var target: Combatant = _battle._select_enemy_front(actor.side, false)
	if target == null:
		target = _battle._select_attack_target(actor.side)
	return target


func _buff_misstep_swing(fainted: Combatant) -> void:
	## 塞翁失马：己方（阵亡者所属阵营）存活单位里带 misstep_swing 效果的各 +bonus 下次攻击伤害。
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = _battle.get_combatant(fainted.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		var eff := _find_skill_effect(ally, "misstep_swing")
		if eff.is_empty():
			continue
		var bonus := int(eff.get("bonus", 1))
		ally._add_attack_bonus(bonus)
		_emit_bonus_habit(ally, "misstep_swing", bonus)


func _emit_bonus_habit(unit: Combatant, effect_type: String, amount: int) -> void:
	if unit == null:
		return
	(
		_battle
		. _habits
		. _emit_habit(
			effect_type,
			{
				"side": unit.side,
				"slot": unit.slot,
				"unit_id": unit.unit_id,
				"amount": amount,
			}
		)
	)
