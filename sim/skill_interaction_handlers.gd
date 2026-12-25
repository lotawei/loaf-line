class_name SkillInteractionHandlers
extends RefCounted

## 命中·交互技能 handler 块（原样从 sim/skill_effect_handlers.gd 迁出，行为零变化）：
## on_attacker_missed / reduce_incoming / maybe_hang_play_dead / apply_lemon_on_lick /
## apply_drowsy_with_items / friendly_interact。
## `host` 为 SkillRuntime 实例：动态读 `host._battle` 并调既有 helper；不反向引用
## SkillRuntime / SkillEffectHandlers 以避免 class_name 循环（同 sim/skill_status_effects.gd）。
## SkillEffectHandlers 保留 6 个同名 static 薄委托，skill_runtime.gd / 测试调用路径不变。


static func on_attacker_missed(host, attacker: Combatant) -> void:
	## 通用：装死单位若带 scare_on_miss_while_play_dead，打空者下一拍犹豫。
	if attacker == null:
		return
	var enemy_side: int = host._battle._other_side(attacker.side)
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = host._battle.get_combatant(enemy_side, slot)
		if unit == null or not unit.is_play_dead():
			continue
		var scare := false
		var hesitate := 1
		for effect in unit.skill.get("effects", []):
			if str(effect.get("type", "")) == "scare_on_miss_while_play_dead":
				scare = true
				hesitate = int(effect.get("hesitate_beats", 1))
				break
		if not scare:
			continue
		unit._force_wake()
		(
			host
			. _battle
			. _emit(
				{
					"type": "revive",
					"side": unit.side,
					"slot": unit.slot,
					"hp": unit.hp,
					"unit_id": unit.unit_id,
					"source": "scare",
				}
			)
		)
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
				}
			)
		)
		break


static func reduce_incoming(host, target: Combatant, attacker: Combatant, amount: int) -> int:
	var remaining := amount
	if target.has_status("raincoat") and attacker != null and attacker.is_alive():
		attacker.apply_status("wet", 2)
		(
			host
			. _battle
			. _emit(
				{
					"type": "status_applied",
					"status": "wet",
					"side": attacker.side,
					"slot": attacker.slot,
					"beats": 2,
				}
			)
		)
	if str(target.skill.get("trigger", "")) != "on_hit_taken":
		return remaining
	host._emit_skill(target)
	for effect in target.skill.get("effects", []):
		var etype := str(effect.get("type", ""))
		if etype == "drop_fur":
			host._battle._habits._drop_fur(target)
		elif etype == "slipper_flop" and target._can_enter_slipper():
			var reduce := int(effect.get("damage_reduce", 1))
			remaining = maxi(0, remaining - reduce)
			target._enter_slipper(int(effect.get("beats", 1)))
			host._battle._emit(
				{
					"type": "slipper",
					"side": target.side,
					"slot": target.slot,
					"unit_id": target.unit_id
				}
			)
	return remaining


static func maybe_hang_play_dead(host, target: Combatant) -> bool:
	if target == null or not target._is_hanging():
		return false
	if not target.can_trigger_play_dead() and target._play_dead_used:
		# 送信挂着被打：即使没有 on_lethal，也装死一拍
		pass
	if target.is_play_dead() or target.is_fainted():
		return false
	var beats := 1
	for effect in target.skill.get("effects", []):
		if str(effect.get("type", "")) == "deliver_mail":
			beats = int(effect.get("on_hit_play_dead_beats", 1))
	target.enter_play_dead(beats, 1)
	host._battle._emit(
		{"type": "play_dead", "side": target.side, "slot": target.slot, "unit_id": target.unit_id}
	)
	return true


static func apply_lemon_on_lick(host, source: Combatant, target: Combatant) -> void:
	## 柠檬片：被舔到酸得弹起来——清 drowsy（提前醒）。装死反击仍走 friendly_interact。
	if source == null or target == null:
		return
	var sour := source.item_id() == "lemon_slice" or target.item_id() == "lemon_slice"
	if not sour:
		return
	if target.has_status("drowsy"):
		target.clear_status("drowsy")
		(
			host
			. _battle
			. _emit(
				{
					"type": "status_cleared",
					"status": "drowsy",
					"side": target.side,
					"slot": target.slot,
					"source": "lemon_slice",
				}
			)
		)
	if source.has_status("drowsy"):
		source.clear_status("drowsy")


static func apply_drowsy_with_items(host, unit: Combatant, beats: int) -> void:
	## 小被子：被哈欠时改为回 1 血（dried_fish/fluff 量）再睡 1 拍（无半拍系统）。
	if unit == null or beats <= 0:
		return
	if unit.item_id() == "small_quilt":
		host._battle._heal_unit(unit, 1, {"source": "small_quilt"})
		unit.apply_status("drowsy", maxi(1, beats))
		unit._mark_just_yawned()
		(
			host
			. _battle
			. _emit(
				{
					"type": "status_applied",
					"status": "drowsy",
					"side": unit.side,
					"slot": unit.slot,
					"beats": maxi(1, beats),
					"source": "small_quilt",
				}
			)
		)
		return
	unit.apply_status("drowsy", beats)
	unit._mark_just_yawned()
	(
		host
		. _battle
		. _emit(
			{
				"type": "status_applied",
				"status": "drowsy",
				"side": unit.side,
				"slot": unit.slot,
				"beats": beats,
			}
		)
	)


static func friendly_interact(host, source: Combatant, target: Combatant) -> bool:
	if source == null or target == null:
		return false
	SkillInteractionHandlers.apply_lemon_on_lick(host, source, target)
	if not target.is_play_dead():
		return false
	target._force_wake()
	(
		host
		. _battle
		. _emit(
			{
				"type": "revive",
				"side": target.side,
				"slot": target.slot,
				"hp": target.hp,
				"unit_id": target.unit_id,
				"source": "friendly",
			}
		)
	)
	var dmg := target.atk + 1
	var victim: Combatant = host._battle.get_combatant(
		target._last_attacker_side, target._last_attacker_slot
	)
	if victim == null or not victim.is_alive() or victim.is_untargetable():
		victim = host._battle._select_enemy_front(target.side, false)
	if victim != null:
		(
			host
			. _battle
			. _emit(
				{
					"type": "counter",
					"side": target.side,
					"slot": target.slot,
					"target_side": victim.side,
					"target_slot": victim.slot,
					"damage": dmg,
					"unit_id": target.unit_id,
				}
			)
		)
		host._battle._deal_skill_damage(target, victim, dmg)
	host._battle._combos.on_friendly_wake(source, target)
	return true
