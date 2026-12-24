class_name BattleActions
extends RefCounted

## 出手与连携/治疗动作块（原样从 sim/battle.gd 迁出，行为零变化）。
## `host` 为 Battle 实例：动态读 `host._skills` / `host._habits` / `host._combos` / `host._stats` /
## `host._lines` / `host._beat` / `host._current_actor` 并调 `host._emit` / `host._apply_damage` /
## `host._select_attack_target` / `host._heal_unit` / `host._other_side` 等既有 helper
## （不写 `host: Battle` 也不反向引用 Battle 以避免 class_name 循环，同 sim/battle_damage.gd / battle_turn.gd）。
## battle.gd 保留 `_perform_action` / `_perform_basic_attack` / `_perform_as_action_skill` /
## `_trigger_lively_join` / `_trigger_after_basic_attack` / `_trigger_battle_start_heals` /
## `_do_heal_lowest_ally` / `_on_ally_hurt` / `_deal_skill_damage` / `_join_one` / `_spill_bath` /
## `_notify_wets` 同名薄委托，既有调用路径不变。

const SIDE_PLAYER := 0
const SIDE_ENEMY := 1


static func perform_action(host, actor: Combatant) -> void:
	BattleStats.bump(host._stats, actor.side, actor.slot, "actions")
	host._skills.on_own_action(actor)
	if actor.has_status("miss_prone"):
		actor.clear_status("miss_prone")
		## 打空也算一次「攻击未击杀」的行动（习得性无助按攻击行动计数）。
		host._turn_attack = true
		(
			host
			. _emit(
				{
					"type": "miss",
					"side": actor.side,
					"slot": actor.slot,
					"unit_id": actor.unit_id,
				}
			)
		)
		## 装死吓一跳：对面打空时由技能效果钩子处理
		host._skills.on_attacker_missed(actor)
		return
	var trigger := str(actor.skill.get("trigger", ""))
	## 创可贴：无失败判定时首动优先放技能（跳过本次普攻，直接结算技能效果）。
	## 只对主动型技能 trigger 成立：被动触发类技能（on_lethal / on_front_ally_hit 等）
	## 当行动结算不出任何效果，硬走会消费掉创可贴还白丢这一拍，所以照常普攻。
	if actor.has_bandage_first_skill() and host._skills.can_cast_priority_skill(actor):
		actor.consume_bandage_first_skill()
		host._skills.perform_priority_skill(actor)
		return
	if trigger == "as_action":
		if actor.has_bandage_first_skill():
			actor.consume_bandage_first_skill()
		perform_as_action_skill(host, actor)
		return
	perform_basic_attack(host, actor)


static func perform_basic_attack(host, actor: Combatant) -> void:
	var target: Combatant = host._select_attack_target(actor.side, actor)
	if target == null:
		(
			host
			. _emit(
				{
					"type": "cancel",
					"side": actor.side,
					"slot": actor.slot,
					"reason": &"no_target",
					"unit_id": actor.unit_id,
				}
			)
		)
		return
	host._turn_attack = true
	## 难得糊涂：每 5 次普攻中的第 2、第 4 次必打偏（本拍无伤害，消耗行动）。
	if host._skills.blur_whiff(actor):
		(
			host
			. _emit(
				{
					"type": "miss",
					"side": actor.side,
					"slot": actor.slot,
					"unit_id": actor.unit_id,
					"reason": "blur",
				}
			)
		)
		host._skills.on_attacker_missed(actor)
		return
	var bonus: int = host._skills.attack_bonus(actor)
	var damage := actor.atk + actor.consume_stretch_bonus() + bonus
	(
		host
		. _emit(
			{
				"type": "basic_attack",
				"side": actor.side,
				"slot": actor.slot,
				"target_side": target.side,
				"target_slot": target.slot,
				"damage": damage,
				"unit_id": actor.unit_id,
			}
		)
	)
	if not host._apply_damage(actor, target, damage):
		return
	host._habits.note_target_hit(actor, target, host._beat)
	trigger_lively_join(host, actor, target)
	trigger_after_basic_attack(host, actor, target)
	host._combos.after_attack_statuses(target)


static func perform_as_action_skill(host, actor: Combatant) -> void:
	host._skills.perform_as_action(actor)


static func trigger_lively_join(host, actor: Combatant, target: Combatant) -> void:
	if target == null or not target.is_alive():
		return
	var joiners: Array = host._habits.try_join_attack(actor, target)
	for joiner in joiners:
		var mate: Combatant = joiner
		if mate == null or not mate.is_alive():
			continue
		(
			host
			. _emit(
				{
					"type": "habit_join",
					"side": mate.side,
					"slot": mate.slot,
					"target_side": target.side,
					"target_slot": target.slot,
					"unit_id": mate.unit_id,
					"source_slot": actor.slot,
				}
			)
		)
		(
			host
			. _emit(
				{
					"type": "habit",
					"effect": "join_single_target_action",
					"side": mate.side,
					"slot": mate.slot,
				}
			)
		)
		if host._apply_damage(mate, target, mate.atk):
			host._habits.note_target_hit(mate, target, host._beat)


static func trigger_after_basic_attack(host, actor: Combatant, target: Combatant) -> void:
	host._skills.after_basic_attack(actor, target)


static func trigger_battle_start_heals(host) -> void:
	for side in [SIDE_PLAYER, SIDE_ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = host._lines[side][slot]
			if unit == null or not unit.is_alive():
				continue
			if str(unit.skill.get("trigger", "")) != "on_battle_start_or_ally_hurt":
				continue
			do_heal_lowest_ally(host, unit)


static func do_heal_lowest_ally(host, healer: Combatant) -> void:
	## 优先走通用效果列表（含 3 星 heal_allies_count），否则回退单奶最低。
	for effect in healer.skill.get("effects", []):
		var et := str(effect.get("type", ""))
		if et == "heal_allies_count":
			host._skills._effect_heal_count(healer, effect)
			return
	var amount := 1
	for effect2 in healer.skill.get("effects", []):
		if str(effect2.get("type", "")) == "heal_lowest_ally":
			amount = int(effect2.get("amount", 1))
			break
	var lowest: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = host._lines[healer.side][slot]
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if lowest == null or ally.hp < lowest.hp:
			lowest = ally
	if lowest == null:
		return
	(
		host
		. _heal_unit(
			lowest,
			amount,
			{
				"source_side": healer.side,
				"source_slot": healer.slot,
				"skill_id": healer.skill_id,
			}
		)
	)


static func on_ally_hurt(host, side: int, hurt: Combatant) -> void:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._lines[side][slot]
		if unit == null or not unit.is_alive() or unit == hurt:
			continue
		if str(unit.skill.get("trigger", "")) != "on_battle_start_or_ally_hurt":
			continue
		do_heal_lowest_ally(host, unit)


static func deal_skill_damage(host, actor: Combatant, target: Combatant, amount: int) -> bool:
	if actor != null and actor == host._current_actor:
		# 伤害型 as_action 技能也算一次攻击行动（习得性无助按攻击计数）。
		host._turn_attack = true
	var settled: bool = host._apply_damage(actor, target, amount)
	if target != null and settled:
		host._habits.note_target_hit(actor, target, host._beat)
	return settled


static func join_one(host, mate: Combatant, target: Combatant, source_slot: int) -> void:
	if mate == null or target == null or not target.is_alive():
		return
	(
		host
		. _emit(
			{
				"type": "habit_join",
				"side": mate.side,
				"slot": mate.slot,
				"target_side": target.side,
				"target_slot": target.slot,
				"unit_id": mate.unit_id,
				"source_slot": source_slot,
			}
		)
	)
	if host._apply_damage(mate, target, mate.atk):
		host._habits.note_target_hit(mate, target, host._beat)


static func spill_bath(host, bather: Combatant) -> void:
	var enemy_side: int = host._other_side(bather.side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		host._habits.register_puddle(enemy_side, slot, bather.side, bather.slot)
	bather._end_bath()


static func notify_wets(host) -> void:
	for side in [SIDE_PLAYER, SIDE_ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = host._lines[side][slot]
			if unit != null and unit.has_status("wet"):
				host._combos.on_unit_wet(unit)
