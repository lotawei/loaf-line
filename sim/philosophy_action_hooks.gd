class_name PhilosophyActionHooks
extends RefCounted

## 处世哲学被动触发「行动钩子」块（原样从 sim/philosophy_passives.gd 迁出，行为零变化）：
## on_own_action / on_skip_tick / attack_bonus / note_attack_resolved / on_wuwei_lay_turn /
## skill_effect_param / find_skill_effect / find_aura_unit / buff_misstep_swing / emit_bonus_habit。
## `host` 为 PhilosophyRuntime 实例：动态读 `host._battle` / `host._helpless_streak` /
## `host._helpless_last_beat` 并调 `host._emit_shield_gain`；不反向引用 PhilosophyRuntime 也不引用
## PhilosophyKarma（单向：karma → action hooks，避免 class_name 循环，同 sim/philosophy_effects.gd）。
## philosophy_passives.gd 保留同名 static 薄委托，philosophy_runtime.gd / 测试调用路径不变。


static func on_own_action(_host, actor: Combatant) -> void:
	## 厚积薄发：被动单位每次实际出手（非跳过）记 1 次行动，攒满后下一次攻击加伤。
	if actor == null:
		return
	if find_skill_effect(actor, "hoard_charge").is_empty():
		return
	actor.hoard_actions += 1


static func on_skip_tick(_host, actor: Combatant) -> void:
	## 以静制动：每跳过 1 拍攒 1 层（上限 effect.cap），下次攻击按层数加伤。
	if actor == null:
		return
	var eff := find_skill_effect(actor, "still_counter")
	if eff.is_empty():
		return
	var cap := maxi(1, int(eff.get("cap", 2)))
	actor.still_skips = mini(actor.still_skips + 1, cap)


static func attack_bonus(host, attacker: Combatant) -> int:
	## 普攻伤害的通用额外加伤：消耗池（塞翁失马 / 掩耳盗铃）+ 厚积薄发层数 + 破罐破摔残血 + 以静制动层数。
	if attacker == null:
		return 0
	var bonus := attacker.consume_attack_bonus()
	var hoard := find_skill_effect(attacker, "hoard_charge")
	if not hoard.is_empty():
		var need := int(hoard.get("actions", 3)) + 1
		if attacker.hoard_actions >= need:
			attacker.hoard_actions = 0
			var extra := int(hoard.get("bonus", 2))
			bonus += extra
			emit_bonus_habit(host, attacker, "hoard_charge", extra)
	var low := find_skill_effect(attacker, "last_man")
	if not low.is_empty():
		var den := maxi(1, int(low.get("hp_den", 3)))
		var num := maxi(1, int(low.get("hp_num", 1)))
		if attacker.hp * den <= attacker.max_hp * num:
			bonus += int(low.get("bonus", 1))
	var still := find_skill_effect(attacker, "still_counter")
	if not still.is_empty() and attacker.still_skips > 0:
		var extra2 := attacker.still_skips * int(still.get("bonus_per_skip", 1))
		attacker.still_skips = 0
		bonus += extra2
		emit_bonus_habit(host, attacker, "still_counter", extra2)
	return bonus


static func note_attack_resolved(host, attacker: Combatant, beat: int, killed: bool) -> void:
	## 习得性无助光环：按攻击方阵营记连续「攻击未击杀」；满 streak_needed 次让发起该次攻击的单位
	## 犹豫 hesitate_beats 拍（击杀重置该方计数；同一单位 cooldown_beats 拍内不重复触发）。
	if attacker == null:
		return
	var aura := find_aura_unit(
		host, host._battle._other_side(attacker.side), "learned_helplessness"
	)
	if aura == null:
		return
	if killed:
		host._helpless_streak[attacker.side] = 0
		return
	host._helpless_streak[attacker.side] = int(host._helpless_streak[attacker.side]) + 1
	var need: int = int(skill_effect_param(aura, "learned_helplessness", "streak_needed", 3))
	if int(host._helpless_streak[attacker.side]) < need:
		return
	host._helpless_streak[attacker.side] = 0
	if not attacker.is_alive():
		return
	var cooldown: int = int(skill_effect_param(aura, "learned_helplessness", "cooldown_beats", 2))
	var key := "%d:%d" % [attacker.side, attacker.slot]
	if beat - int(host._helpless_last_beat.get(key, -999)) < cooldown:
		return
	host._helpless_last_beat[key] = beat
	var hesitate: int = int(skill_effect_param(aura, "learned_helplessness", "hesitate_beats", 1))
	attacker.apply_status("hesitate", hesitate)
	(
		host
		. _battle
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
		host
		. _battle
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


static func on_wuwei_lay_turn(host, actor: Combatant) -> void:
	## 无为而治：躺平期间每次轮到自己，给相邻存活友军各 +ally_shield 护盾，并消耗 1 拍状态。
	## 3★ 的 self_shield 让自己在躺平每拍也额外 +护盾（默认 0，1★ 行为不变）。
	## 由 Battle._resolve_actor_turn 在 _skip(actor, "lay_flat") 后调用。
	if actor == null or not actor.has_status("wuwei_lay"):
		return
	var shield: int = int(skill_effect_param(actor, "lay_flat", "ally_shield", 1))
	for slot in host._battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = host._battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead() or ally == actor:
			continue
		ally._add_shield(shield)
		host._emit_shield_gain(ally, shield, "lay_flat")
	var self_shield: int = int(skill_effect_param(actor, "lay_flat", "self_shield", 0))
	if self_shield > 0:
		actor._add_shield(self_shield)
		host._emit_shield_gain(actor, self_shield, "lay_flat")
	var left := actor._status_beats("wuwei_lay") - 1
	if left <= 0:
		actor.clear_status("wuwei_lay")
		actor._lay_damage_reduce = 0
		(
			host
			. _battle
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


static func skill_effect_param(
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


static func find_skill_effect(unit: Combatant, etype: String) -> Dictionary:
	## 取棋子技能 effects 里第一个指定 type 的效果（被动标记类技能读参数用）。
	if unit == null:
		return {}
	for effect in unit.skill.get("effects", []):
		if not (effect is Dictionary):
			continue
		if str(effect.get("type", "")) == etype:
			return effect
	return {}


static func find_aura_unit(host, side: int, etype: String) -> Combatant:
	## 找某阵营里仍存活、带指定被动光环效果的棋子（按槽位靠前优先）。
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._battle.get_combatant(side, slot)
		if unit == null or not unit.is_alive():
			continue
		for effect in unit.skill.get("effects", []):
			if str(effect.get("type", "")) == etype:
				return unit
	return null


static func buff_misstep_swing(host, fainted: Combatant) -> void:
	## 塞翁失马：己方（阵亡者所属阵营）存活单位里带 misstep_swing 效果的各 +bonus 下次攻击伤害。
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = host._battle.get_combatant(fainted.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		var eff := find_skill_effect(ally, "misstep_swing")
		if eff.is_empty():
			continue
		var bonus := int(eff.get("bonus", 1))
		ally._add_attack_bonus(bonus)
		emit_bonus_habit(host, ally, "misstep_swing", bonus)


static func emit_bonus_habit(host, unit: Combatant, effect_type: String, amount: int) -> void:
	if unit == null:
		return
	(
		host
		. _battle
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
