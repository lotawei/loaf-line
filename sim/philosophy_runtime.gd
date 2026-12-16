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


func apply_effect(actor: Combatant, effect: Dictionary, context_target: Combatant) -> Combatant:
	var etype := str(effect.get("type", ""))
	match etype:
		"blend_in":
			_effect_blend(actor, effect)
			return actor
		"lay_flat":
			_effect_lay_flat(actor, effect)
			return actor
		"curse_envy":
			return _effect_curse(actor, effect)
		"sacrifice_shield":
			return _effect_sacrifice(actor, effect)
	return context_target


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
		if str(effect.get("type", "")) == etype and effect.has(key):
			return effect[key]
	return default_value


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
	## 和光同尘：atk 取全场存活（含自己）平均值 floor（下限 1），进入 blend 2 拍；
	## 仅 1 只存活时不改 atk，改为自己 +1 护盾。blend 期间不可被单体选中（is_untargetable），
	## 但横排/全体效果仍可命中（不可被选 ≠ 无敌）。
	## as_action 每回合都可重施：已处于 blend 时不刷新（否则 2 拍到期永远观察不到）。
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
	target._envy_pct = pct
	target._envy_hesitate_on_tick = int(effect.get("hesitate_on_tick", 2))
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
