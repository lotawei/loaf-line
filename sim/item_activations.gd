class_name ItemActivations
extends RefCounted

## 开场饰品 / 事件道具激活（鱼干 / 旧纸箱 / 毛线球 / 暖垫 / 公园长椅 / 晨练扇 等）。
## 原样从 sim/run_memory.gd 迁出（行为零变化）。全 static，`host` 为 RunMemory 实例：
## 动态读 `r._battle` / `r._field` / `r._force_snack_next_shop` / `r._snack_price_bonus` 等
## （不写 `host: RunMemory` 以避免 class_name 循环引用，同 sim/battle_targets.gd / sim/habit_field_objects.gd）。
## run_memory.gd 保留同名薄委托，sim/run_loop.gd 与既有测试调用路径不变。


static func activate_opening_item(host, unit: Combatant) -> void:
	var item := unit.item_id()
	match item:
		"dried_fish":
			activate_dried_fish(host, unit)
		"old_box":
			unit._enter_hide(1, false)
			(
				host
				. r
				. _battle
				. _emit(
					{
						"type": "hide",
						"side": unit.side,
						"slot": unit.slot,
						"unit_id": unit.unit_id,
						"source": "old_box",
					}
				)
			)
		"yarn_ball":
			activate_yarn_ball(host, unit)
		"warm_pad":
			activate_warm_pad(host, unit)
		"mini_boots":
			## raincoat 免疫滑倒，沿用 grant_raincoat / _apply_slip 消耗雨衣。
			unit.apply_status("raincoat", 2)
			(
				host
				. r
				. _battle
				. _emit(
					{
						"type": "status_applied",
						"status": "raincoat",
						"side": unit.side,
						"slot": unit.slot,
						"beats": 2,
						"source": "mini_boots",
					}
				)
			)
		"bandage":
			## 创可贴饰品装备时不挂落败后果；戴着它的棋子阵亡后，
			## 由 apply_bandage_and_memory_from_battle 按现有创可贴规则处理。
			## 带标记再上场时（_place_starred 已扣 1 血），补发血条变动事件供代价提示。
			if unit.has_bandage_first_skill():
				(
					host
					. r
					. _battle
					. _emit(
						{
							"type": "hp_shift",
							"side": unit.side,
							"slot": unit.slot,
							"amount": -1,
							"hp_after": unit.hp,
							"source": "bandage",
							"unit_id": unit.unit_id,
						}
					)
				)
		"park_bench":
			activate_park_bench(host, unit)
		"morning_fan":
			activate_morning_fan(host, unit)
		"bell_collar", "small_quilt", "lemon_slice", "bow":
			## 战斗中钩子生效，开场无瞬时效果。
			pass
		_:
			pass


static func activate_dried_fish(host, owner: Combatant) -> void:
	## 开场投喂相邻一只：治疗 + 可喂醒装死；贪吃被喂记 mood。
	var target: Combatant = null
	for adj in [
		Board.Slot.FRONT_LEFT,
		Board.Slot.FRONT_RIGHT,
		Board.Slot.BACK_LEFT,
		Board.Slot.BACK_MIDDLE,
		Board.Slot.BACK_RIGHT
	]:
		pass
	var adj_slots: Array = []
	match owner.slot:
		Board.Slot.FRONT_LEFT:
			adj_slots = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.FRONT_RIGHT:
			adj_slots = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_LEFT:
			adj_slots = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_MIDDLE:
			adj_slots = [
				Board.Slot.BACK_LEFT,
				Board.Slot.BACK_RIGHT,
				Board.Slot.FRONT_LEFT,
				Board.Slot.FRONT_RIGHT
			]
		Board.Slot.BACK_RIGHT:
			adj_slots = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]
	for adj in adj_slots:
		var ally: Combatant = host.r._battle.get_combatant(owner.side, int(adj))
		if ally == null:
			continue
		if ally.is_play_dead():
			target = ally
			break
		if ally.is_alive() and (target == null or ally.hp < target.hp):
			target = ally
	if target == null:
		return
	if target.is_play_dead():
		host.r._battle._skills.friendly_interact(owner, target)
	else:
		var meta := {
			"source_side": owner.side,
			"source_slot": owner.slot,
			"skill_id": "dried_fish",
		}
		host.r._battle._heal_unit(target, 1, meta)
	if target.has_habit("glutton"):
		## 记到 piece mood：开战时 piece 仍在 r._field
		var piece: Variant = host.r._field[target.slot]
		if piece != null:
			(piece as Dictionary)["mood_fed"] = true
			host.r._field[target.slot] = piece
		host.r._force_snack_next_shop = true
		host.r._snack_price_bonus = -1


static func activate_park_bench(host, owner: Combatant) -> void:
	## 让座：相邻友军各回 1 血；自己少 1 血（保底 1，不致死）。
	for adj in _adjacent_slots_for(owner.slot):
		var ally: Combatant = host.r._battle.get_combatant(owner.side, int(adj))
		if ally == null or not ally.is_alive():
			continue
		(
			host
			. r
			. _battle
			. _heal_unit(
				ally,
				1,
				{
					"source_side": owner.side,
					"source_slot": owner.slot,
					"skill_id": "park_bench",
					"source": "park_bench",
				}
			)
		)
	var before := owner.hp
	owner.hp = maxi(1, owner.hp - 1)
	if before > owner.hp:
		(
			host
			. r
			. _battle
			. _emit(
				{
					"type": "hp_shift",
					"side": owner.side,
					"slot": owner.slot,
					"amount": owner.hp - before,
					"hp_after": owner.hp,
					"source": "park_bench",
					"unit_id": owner.unit_id,
				}
			)
		)


static func activate_morning_fan(host, owner: Combatant) -> void:
	## 晨练：先伸懒腰（下次攻击 +1 伤），代价是犯困 1 拍跳过首次行动。
	owner._mark_stretch_ready()
	owner.apply_status("drowsy", 1)
	(
		host
		. r
		. _battle
		. _emit(
			{
				"type": "status_applied",
				"status": "stretch",
				"side": owner.side,
				"slot": owner.slot,
				"beats": 1,
				"source": "morning_fan",
			}
		)
	)
	(
		host
		. r
		. _battle
		. _emit(
			{
				"type": "status_applied",
				"status": "drowsy",
				"side": owner.side,
				"slot": owner.slot,
				"beats": 1,
				"source": "morning_fan",
			}
		)
	)


static func _adjacent_slots_for(slot: int) -> Array:
	match slot:
		Board.Slot.FRONT_LEFT:
			return [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.FRONT_RIGHT:
			return [Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_LEFT:
			return [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_MIDDLE:
			return [
				Board.Slot.BACK_LEFT,
				Board.Slot.BACK_RIGHT,
				Board.Slot.FRONT_LEFT,
				Board.Slot.FRONT_RIGHT,
			]
		Board.Slot.BACK_RIGHT:
			return [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]
		_:
			return []


static func activate_yarn_ball(host, owner: Combatant) -> void:
	## 开场登记 yarn token（size 1）；向前一格缠脚 drowsy 1（yarn_tangle.tangle_beats）。
	## 同侧有贪吃则 grow +1，接毛线意面接口（hedgehog 不在商店池时仍可测饰品路径）。
	host.r._battle._habits._register_token("yarn", owner.side, owner.slot, 1)
	var target := _yarn_forward_target(host, owner)
	if target != null:
		target.apply_status("drowsy", 1)
		target._mark_just_yawned()
		(
			host
			. r
			. _battle
			. _emit(
				{
					"type": "status_applied",
					"status": "drowsy",
					"side": target.side,
					"slot": target.slot,
					"beats": 1,
					"source": "yarn_ball",
				}
			)
		)
	var has_glutton := false
	for slot in Board.SLOT_COUNT:
		var ally: Combatant = host.r._battle.get_combatant(owner.side, slot)
		if ally != null and ally.is_alive() and ally.has_habit("glutton"):
			has_glutton = true
			break
	if has_glutton:
		host.r._battle._habits._grow_token("yarn", 1)


static func _yarn_forward_target(host, owner: Combatant) -> Combatant:
	## 向前一格：后排→同列前排敌？己方后→己方前，再对敌前；己方前→敌前同列。
	var enemy_side := Battle.Side.ENEMY if owner.side == Battle.Side.PLAYER else Battle.Side.PLAYER
	var forward_ally := -1
	match owner.slot:
		Board.Slot.BACK_LEFT:
			forward_ally = Board.Slot.FRONT_LEFT
		Board.Slot.BACK_RIGHT:
			forward_ally = Board.Slot.FRONT_RIGHT
		Board.Slot.BACK_MIDDLE:
			forward_ally = Board.Slot.FRONT_LEFT
		_:
			forward_ally = -1
	if forward_ally >= 0:
		var ahead: Combatant = host.r._battle.get_combatant(owner.side, forward_ally)
		if ahead != null and ahead.is_alive() and not ahead.is_untargetable():
			## 球先滚到己方前格：不缠友军，改砸对面同列。
			pass
	var enemy_slot := owner.slot
	match owner.slot:
		Board.Slot.BACK_LEFT, Board.Slot.FRONT_LEFT:
			enemy_slot = Board.Slot.FRONT_LEFT
		Board.Slot.BACK_RIGHT, Board.Slot.FRONT_RIGHT:
			enemy_slot = Board.Slot.FRONT_RIGHT
		Board.Slot.BACK_MIDDLE:
			enemy_slot = Board.Slot.FRONT_LEFT
	var enemy: Combatant = host.r._battle.get_combatant(enemy_side, enemy_slot)
	if enemy != null and enemy.is_alive() and not enemy.is_untargetable():
		return enemy
	return host.r._battle._select_enemy_front(owner.side, false)


static func activate_warm_pad(host, owner: Combatant) -> void:
	## 午睡单位：午睡被 + 护盾 1（team_nap_blanket.shield）。
	if not owner.has_habit("nap"):
		return
	owner._add_shield(1)
	owner.apply_status("nap_blanket", 1)
	(
		host
		. r
		. _battle
		. _emit(
			{
				"type": "status_applied",
				"status": "nap_blanket",
				"side": owner.side,
				"slot": owner.slot,
				"source": "warm_pad",
			}
		)
	)
