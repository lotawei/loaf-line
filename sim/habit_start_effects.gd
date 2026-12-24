class_name HabitStartEffects
extends RefCounted

## 习性系开战 / 回合开始效果块：开战结算（命硬、午睡毯、伸懒腰、开战偷吃、甩干喷雾）、
## 行动后打哈欠与邻格目标选择、有人阵亡时贪吃回最残血友军。原样从 sim/habit_runtime.gd 迁出
## （行为零变化，事件字段 / RNG 顺序逐字不变）。全 static，`host` 为习性运行时实例：动态读
## `_lines` / `_shake_dry_done` / `_heal_cb` / `_emit` 并调 `recompute` / `has_effect` /
## `effect_param` / `_emit_habit`（不写具体类型以避免 class_name 循环引用，
## 同 sim/habit_effects.gd / sim/habit_field_objects.gd）。habit_runtime.gd 保留同名薄委托，
## 调用路径不变。


static func on_battle_start(host) -> void:
	host.recompute()
	for side in [0, 1]:
		if host.has_effect(side, "grant_play_dead"):
			grant_play_dead(host, side)
		if host.has_effect(side, "team_nap_blanket"):
			team_nap_blanket(host, side)
		if host.has_effect(side, "steal_snack_at_start"):
			steal_snack(host, side)
		if host.has_effect(side, "stretch_smash"):
			mark_stretch(host, side)
		if host.has_effect(side, "shake_dry_spray"):
			shake_dry_spray(host, side)


static func grant_play_dead(host, side: int) -> void:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._lines[side][slot]
		if unit != null and unit.has_habit("playdead"):
			unit._enable_habit_play_dead()
			host._emit_habit(
				"grant_play_dead", {"side": side, "slot": slot, "unit_id": unit.unit_id}
			)


static func team_nap_blanket(host, side: int) -> void:
	var shield := int(host.effect_param(side, "team_nap_blanket", "shield", 1))
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._lines[side][slot]
		if unit != null and unit.is_alive():
			unit._add_shield(shield)
			unit.apply_status("nap_blanket", 1)
	host._emit_habit("team_nap_blanket", {"side": side, "shield": shield})


static func mark_stretch(host, side: int) -> void:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._lines[side][slot]
		if unit != null and unit.is_alive():
			unit._mark_stretch_ready()


static func steal_snack(host, side: int) -> void:
	var best: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._lines[side][slot]
		if unit == null or not unit.is_alive() or not unit.has_habit("glutton"):
			continue
		if best == null or unit.slot > best.slot:
			best = unit
	if best == null:
		return
	var amount := int(host.effect_param(side, "steal_snack_at_start", "amount", 1))
	var healed := 0
	if host._heal_cb.is_valid():
		healed = int(host._heal_cb.call(best, amount, {"source": "habit", "silent": true}))
	else:
		healed = best.heal(amount)
	(
		host
		. _emit_habit(
			"steal_snack_at_start",
			{
				"side": best.side,
				"slot": best.slot,
				"amount": healed,
				"unit_id": best.unit_id,
			}
		)
	)


static func shake_dry_spray(host, side: int) -> void:
	host._shake_dry_done[side] = true
	var enemy_side := 1 if side == 0 else 0
	var wet_beats := int(host.effect_param(side, "shake_dry_spray", "wet_beats", 2))
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = host._lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			unit.apply_status("wet", wet_beats)
			unit.apply_status("drowsy", 1)
			host._emit_habit(
				"shake_dry_spray", {"side": unit.side, "slot": unit.slot, "source_side": side}
			)


static func nap_yawn(host, actor: Combatant) -> void:
	var beats := 1
	if host.has_effect(actor.side, "yawn_deep_sleep"):
		beats += int(host.effect_param(actor.side, "yawn_deep_sleep", "extra_beats", 1))
	var target := select_enemy_adjacent(host, actor)
	if target == null:
		return
	target.apply_status("drowsy", beats)
	target._mark_just_yawned()
	actor._mark_just_yawned()
	(
		host
		. _emit_habit(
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
	)


static func select_enemy_adjacent(host, actor: Combatant) -> Combatant:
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
		var unit: Combatant = host._lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			return unit
	for slot in range(Board.SLOT_COUNT):
		var unit2: Combatant = host._lines[enemy_side][slot]
		if unit2 != null and unit2.is_alive() and not unit2.is_untargetable():
			return unit2
	return null


static func share_treat_on_faint(host, side: int) -> void:
	var glutton: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._lines[side][slot]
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
	var amount := int(host.effect_param(side, "share_treat_on_faint", "amount", 1))
	var lowest: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = host._lines[side][slot]
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if lowest == null or ally.hp < lowest.hp:
			lowest = ally
	if lowest == null:
		return
	var healed := 0
	if host._heal_cb.is_valid():
		healed = int(
			(
				host
				. _heal_cb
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
			host
			. _emit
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
	(
		host
		. _emit_habit(
			"share_treat_on_faint",
			{
				"side": lowest.side,
				"slot": lowest.slot,
				"amount": healed,
				"source_slot": glutton.slot,
			}
		)
	)
