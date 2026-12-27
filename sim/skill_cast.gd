class_name SkillCast
extends RefCounted

## 主动施法 / 效果分派块（原样从 sim/skill_runtime.gd 迁出，行为零变化）：
## on_battle_start / perform_as_action / can_cast_priority_skill / perform_priority_skill /
## after_basic_attack / on_revive / try_pounce / _run_effect_list / _apply_effect。
## `host` 为 SkillRuntime 实例：动态读 `host._battle` / `host._philosophy` 并调 host 既有薄委托
## （_effect_* / _emit_skill / _select_by_key / _pounce_with_squeezers / _heal_unit / _invite_lively）；
## 不反向引用 SkillRuntime 以避免 class_name 循环（同 skill_effect_handlers.gd / skill_interaction_handlers.gd）。

## 能在自己出手时作为主动技能结算的 trigger（创可贴「首动优先放技能」只认这些）。
## 被动反应类 on_lethal / on_hit_taken / on_front_ally_hit 只由战斗流程触发；
## 把它们当行动结算时，技能效果在 _apply_effect 里没有主动分支（play_dead / redirect_hit /
## slipper_flop 都是空转），硬走只会白丢这一拍普攻。
const FIRST_ACTION_TRIGGERS := [
	"after_basic_attack", "on_battle_start", "on_battle_start_or_ally_hurt"
]


static func on_battle_start(host) -> void:
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = host._battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			SkillCast.run_effect_list(host, unit, unit.skill.get("start_effects", []), null, false)
			if str(unit.skill.get("trigger", "")) == "on_battle_start":
				host._emit_skill(unit)
				SkillCast.run_effect_list(host, unit, unit.skill.get("effects", []), null, false)


static func perform_as_action(host, actor: Combatant) -> void:
	if actor == null:
		return
	var interval := int(actor.skill.get("act_interval", 1))
	if interval > 1 and not actor._is_charged():
		actor._set_charged(true)
		host._emit_skill(actor)
		SkillCast.run_effect_list(host, actor, actor.skill.get("effects", []), null, true, "before")
		return
	if interval > 1:
		actor._set_charged(false)
	host._emit_skill(actor)
	SkillCast.run_effect_list(host, actor, actor.skill.get("effects", []), null, true)


static func can_cast_priority_skill(_host, actor: Combatant) -> bool:
	## 创可贴首动优先技能是否成立：技能本身得是主动型 trigger。
	if actor == null:
		return false
	return FIRST_ACTION_TRIGGERS.has(str(actor.skill.get("trigger", "")))


static func perform_priority_skill(host, actor: Combatant) -> void:
	## 创可贴首动：跳过普攻，直接按技能 effects 结算（不为单只角色分支）。
	if actor == null:
		return
	host._emit_skill(actor)
	var trigger := str(actor.skill.get("trigger", ""))
	if trigger == "after_basic_attack":
		var target: Combatant = host._battle._select_attack_target(actor.side, actor)
		SkillCast.run_effect_list(host, actor, actor.skill.get("effects", []), target, false)
	elif trigger == "on_battle_start" or trigger == "on_battle_start_or_ally_hurt":
		SkillCast.run_effect_list(host, actor, actor.skill.get("effects", []), null, false)
	else:
		SkillCast.run_effect_list(host, actor, actor.skill.get("effects", []), null, true)


static func after_basic_attack(host, actor: Combatant, target: Combatant) -> void:
	if str(actor.skill.get("trigger", "")) != "after_basic_attack":
		return
	host._emit_skill(actor)
	SkillCast.run_effect_list(host, actor, actor.skill.get("effects", []), target, false)


static func on_revive(host, unit: Combatant) -> void:
	if unit == null:
		return
	var effects: Array = unit.skill.get("revive_effects", [])
	if effects.is_empty():
		return
	host._emit_skill(unit)
	SkillCast.run_effect_list(host, unit, effects, null, false)


static func try_pounce(host, actor: Combatant) -> void:
	host._emit_skill(actor)
	var target_key := "pounce_target"
	if actor._is_squeezed():
		target_key = "squeeze_pounce_target"
	var dest := "enemy_back"
	for effect in actor.skill.get("effects", []):
		if str(effect.get("type", "")) == "hide_in_box":
			dest = str(effect.get(target_key, dest))
	var target: Combatant = host._select_by_key(actor, dest, false)
	(
		host
		. _battle
		. _emit(
			{
				"type": "pounce",
				"side": actor.side,
				"slot": actor.slot,
				"unit_id": actor.unit_id,
				"target_side": -1 if target == null else target.side,
				"target_slot": -1 if target == null else target.slot,
			}
		)
	)
	if target != null:
		host._battle._deal_skill_damage(actor, target, actor.atk)
		if actor._is_squeezed():
			host._pounce_with_squeezers(actor, target)


static func run_effect_list(
	host,
	actor: Combatant,
	effects: Array,
	context_target: Combatant,
	is_action: bool,
	only_when: String = ""
) -> void:
	var skill_target: Combatant = context_target
	var damaged_enemy := false
	for effect in effects:
		var when := str(effect.get("when", ""))
		if only_when != "" and when != only_when:
			# 蓄力拍只跑带 when 的效果，避免把伤害一并打出
			continue
		var tgt := SkillCast.apply_effect(host, actor, effect, skill_target)
		if tgt != null:
			skill_target = tgt
			if tgt.side != actor.side and str(effect.get("type", "")).begins_with("damage"):
				damaged_enemy = true
			if (
				str(effect.get("type", ""))
				in ["throw_yarn", "slide_strike", "roll_and_eat", "extra_step", "head_in_sand"]
			):
				damaged_enemy = true
		if str(effect.get("type", "")) == "invite_lively_neighbor":
			damaged_enemy = false
	if is_action and damaged_enemy and skill_target != null and skill_target.side != actor.side:
		host._battle._trigger_lively_join(actor, skill_target)


static func apply_effect(
	host, actor: Combatant, effect: Dictionary, context_target: Combatant
) -> Combatant:
	var etype := str(effect.get("type", ""))
	var result: Combatant = context_target
	match etype:
		"damage_enemy_front", "damage_attack_target", "damage_enemy_back":
			result = host._effect_damage(actor, effect, etype, context_target)
		"leave_puddle":
			result = host._effect_puddle(actor, effect)
		"delay_action", "yawn", "tangle":
			result = host._effect_yawn(actor, effect, context_target)
		"miss_prone":
			result = SkillStatusEffects.miss_prone(host._battle, effect, context_target)
		"heal_self":
			host._heal_unit(actor, actor, int(effect.get("amount", 1)))
			result = actor
		"heal_lowest_ally":
			result = host._effect_heal_lowest(actor, int(effect.get("amount", 1)))
		"heal_allies_with_habits":
			host._effect_heal_habits(actor, effect)
			result = actor
		"nap_blanket_if_drowsy_or_yawned":
			if actor.has_status("drowsy") or actor._has_just_yawned():
				actor._add_shield(int(effect.get("shield", 1)))
				actor.apply_status("nap_blanket", 1)
			result = actor
		"drop_fur":
			host._battle._habits._drop_fur(actor)
			result = actor
		"grant_raincoat":
			result = SkillStatusEffects.raincoat(host._battle, actor, effect)
		"spawn_yarn":
			host._battle._habits._register_token(
				"yarn", actor.side, actor.slot, int(effect.get("size", 1))
			)
			result = actor
		"spawn_crumbs":
			host._battle._habits._register_token("crumbs", actor.side, actor.slot, 1)
			result = actor
		"throw_yarn":
			result = host._effect_throw_yarn(actor, effect)
		"invite_lively_neighbor":
			var invite_at := context_target
			if invite_at == null:
				invite_at = host._battle._select_enemy_front(actor.side, false)
			host._invite_lively(actor, invite_at)
			result = invite_at
		"mark_focus":
			SkillStatusEffects.mark_focus(host._battle, actor, effect)
			result = actor
		"lure_enemies_with_habit":
			SkillStatusEffects.lure(host._battle, actor, effect)
			result = actor
		"sunbathe":
			host._effect_sunbathe(actor, effect)
			result = actor
		"hug_adjacent":
			SkillStatusEffects.hug(host._battle, actor, effect)
			result = actor
		"lend_shield":
			result = host._effect_lend(actor, effect)
		"bath":
			SkillStatusEffects.bath(host._battle, actor, effect)
			result = actor
		"slide_strike":
			result = host._effect_slide(actor, effect)
		"hide_in_box":
			SkillStatusEffects.hide(host._battle, actor, effect)
			result = actor
		"roll_and_eat":
			result = host._effect_roll(actor, effect)
		"deliver_mail":
			result = SkillStatusEffects.mail(host._battle, actor, effect)
		"apply_wet":
			result = host._effect_wet(actor, effect)
		"play_dead":
			result = actor
		"grant_self_shield":
			actor._add_shield(int(effect.get("amount", 1)))
			result = actor
		"grant_self_damage_reduce":
			actor.apply_status("towel_cover", int(effect.get("beats", 1)))
			actor.set_temp_damage_reduce(int(effect.get("amount", 1)))
			result = actor
		"heal_allies_count":
			host._effect_heal_count(actor, effect)
			result = actor
		"miss_prone_row":
			SkillStatusEffects.miss_prone_row(host._battle, actor, effect)
			result = actor
		"scare_on_miss_while_play_dead":
			## 被动标记，由 on_attacker_missed 解释
			result = actor
		"redirect_hit":
			## 被动：由 battle 吸伤逻辑读 skill effects
			result = actor
		"fool_immunity", "learned_helplessness":
			## 被动标记：由 Combatant._immune_statuses / PhilosophyRuntime 解释
			result = actor
		"over_work", "karma_debt", "fortune", "enlighten", "blur_counter":
			## 处世哲学第二批被动标记：由 Battle / PhilosophyRuntime 读取 effects 解释
			## 第三批被动标记同路子：hoard_charge / misstep_swing / last_man / still_counter
			result = actor
		"hoard_charge", "misstep_swing", "last_man", "still_counter":
			result = actor
		"blend_in", "lay_flat", "curse_envy", "sacrifice_shield", "link_water":
			## 处世哲学主动 / 开场效果：统一由 PhilosophyRuntime 解释（照 docs/design/philosophy-skills.md）
			result = host._philosophy.apply_effect(actor, effect, context_target)
		"head_in_sand", "extra_step":
			## 处世哲学第三批主动效果：两拍循环 / 增伤转犹豫，统一由 PhilosophyRuntime 解释
			result = host._philosophy.apply_effect(actor, effect, context_target)
		_:
			result = context_target
	return result
