class_name PhilosophyEffects
extends RefCounted

## 处世哲学主动效果 handler 块（原样从 sim/philosophy_runtime.gd 迁出，行为零变化）：
## blend_in / lay_flat / curse_envy / sacrifice_shield / head_in_sand / extra_step 与依赖的选择 helper。
## `host` 为 PhilosophyRuntime 实例：动态读 `host._battle` 并调 `host._emit_shield_gain`
## （不反向引用 PhilosophyRuntime 以避免 class_name 循环，同 sim/philosophy_link.gd / philosophy_ledger.gd）。
## philosophy_runtime.gd 保留同名薄委托方法，skill_runtime / battle / 测试调用路径不变。


static func effect_blend(host, actor: Combatant, effect: Dictionary) -> void:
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
			var unit: Combatant = host._battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			total_atk += unit.atk
			alive += 1
	var beats := int(effect.get("beats", 2))
	if alive <= 1:
		var solo_shield := int(effect.get("solo_shield", 1))
		actor._add_shield(solo_shield)
		host._emit_shield_gain(actor, solo_shield, "blend_in_solo")
		return
	var avg := maxi(1, int(floor(float(total_atk) / float(alive))))
	var before := actor.atk
	if not actor.has_status("blend"):
		actor._blend_orig_atk = before
	actor.atk = avg
	actor.apply_status("blend", beats)
	actor._blend_skip_tick = true
	(
		host
		. _battle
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
		host._emit_shield_gain(actor, bonus_shield, "blend_in")


static func effect_lay_flat(host, actor: Combatant, effect: Dictionary) -> void:
	## 无为而治：进入 wuwei_lay 2 拍；之后每次轮到自己由 Battle 跳过行动并调 on_wuwei_lay_turn。
	var beats := int(effect.get("beats", 2))
	actor._lay_damage_reduce = int(effect.get("damage_reduce", 1))
	actor.apply_status("wuwei_lay", beats)
	(
		host
		. _battle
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


static func effect_curse(host, actor: Combatant, effect: Dictionary) -> Combatant:
	## 德不配位：敌方可选中存活里带饰品者（并列 atk 最高→槽位靠前）优先，否则降级 atk 最高。
	var target := select_curse_target(host, actor)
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
		host
		. _battle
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


static func select_curse_target(host, actor: Combatant) -> Combatant:
	var enemy_side: int = host._battle._other_side(actor.side)
	var best_item: Combatant = null
	var best_item_atk := -1
	var best_any: Combatant = null
	var best_any_atk := -1
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._battle.get_combatant(enemy_side, slot)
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


static func effect_sacrifice(host, actor: Combatant, effect: Dictionary) -> Combatant:
	## 知行合一：抽最近友军 pct 当前生命（向下取整、至少 1、至少留 1 血），自身 +take+bonus 护盾。
	## 抽取直接写 hp，不走伤害管线（不触发受击/护盾/反伤/记账/平摊）；无友军或友军残血改自身 +1 护盾。
	var pct := float(effect.get("pct", 0.3))
	var bonus := int(effect.get("bonus_shield", 1))
	var fallback := int(effect.get("fallback_shield", 1))
	var ally := nearest_ally(host, actor)
	if ally == null or ally.hp <= 1:
		fallback_shield(host, actor, fallback)
		return actor
	var take := int(floor(float(ally.hp) * pct))
	take = clampi(take, 1, maxi(0, ally.hp - 1))
	if take <= 0:
		fallback_shield(host, actor, fallback)
		return actor
	ally.hp -= take
	(
		host
		. _battle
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
	host._emit_shield_gain(actor, take + bonus, "sacrifice_shield")
	return actor


static func fallback_shield(host, actor: Combatant, fallback: int) -> void:
	actor._add_shield(fallback)
	host._emit_shield_gain(actor, fallback, "sacrifice_shield_fallback")


static func nearest_ally(host, actor: Combatant) -> Combatant:
	## 最近友军：按 adjacent_slots 顺序，过滤装死 / 隐藏 / 自己（blend 仍可被抽，不是选目标）。
	for slot in host._battle._habits.adjacent_slots(actor.slot):
		var ally: Combatant = host._battle.get_combatant(actor.side, slot)
		if ally == null or not ally.is_alive() or ally.is_play_dead() or ally._is_hidden():
			continue
		if ally == actor:
			continue
		return ally
	return null


static func effect_head_in_sand(host, actor: Combatant, effect: Dictionary) -> Combatant:
	## 掩耳盗铃：主动技两拍一循环——第 1 拍埋头 1 拍（不可被单体选中），第 2 拍解除埋头并攻击对面前排 +bonus_damage。
	if actor.has_status("bury_head"):
		actor.clear_status("bury_head")
		(
			host
			. _battle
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
		var target := select_front_or_attack(host, actor)
		if target == null:
			return actor
		var bonus := int(effect.get("bonus_damage", 2))
		host._emit_bonus_habit(actor, "head_in_sand", bonus)
		host._battle._deal_skill_damage(actor, target, actor.atk + bonus)
		return target
	var beats := maxi(1, int(effect.get("beats", 1)))
	actor.apply_status("bury_head", beats)
	(
		host
		. _battle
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
		host._emit_shield_gain(actor, bury_shield, "head_in_sand")
	return actor


static func effect_extra_step(host, actor: Combatant, effect: Dictionary) -> Combatant:
	## 画蛇添足：对对面前排造成 atk + bonus_damage，自己下一拍犹豫 hesitate_beats（无目标时不空放）。
	var target := select_front_or_attack(host, actor)
	if target == null:
		return actor
	host._battle._deal_skill_damage(actor, target, actor.atk + int(effect.get("bonus_damage", 1)))
	var beats := maxi(1, int(effect.get("hesitate_beats", 1)))
	if actor.is_alive():
		actor.apply_status("hesitate", beats)
		(
			host
			. _battle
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


static func select_front_or_attack(host, actor: Combatant) -> Combatant:
	var target: Combatant = host._battle._select_enemy_front(actor.side, false)
	if target == null:
		target = host._battle._select_attack_target(actor.side)
	return target
