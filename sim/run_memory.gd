class_name RunMemory
extends RefCounted

## 一局记忆：创可贴、小情绪、并肩绒球、开场饰品与商店事件带到下场的效果。
## 由 RunLoop 持有；读写 RunLoop 字段（GDScript 下划线仅为约定）。

var r: RunLoop


func _init(run: RunLoop) -> void:
	r = run


func apply_accepted_event_to_battle() -> void:
	if r._battle == null:
		return
	if (
		r._accepted_effect == "open_wet_all"
		or bool(r._pending_battle_flags.get("open_wet_all", false))
	):
		for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
			for slot in Board.SLOT_COUNT:
				var unit: Combatant = r._battle.get_combatant(side, slot)
				if unit == null or not unit.is_alive():
					continue
				unit.apply_status("wet", 2)
				_emit_event_status(unit, "wet", 2, "open_wet_all")
				## 毛茸茸掉毛变沉：已有掉毛则加重（多掉一团）
				if unit.has_habit("fluffy"):
					r._battle._habits._drop_fur(unit)
		_set_event_battle_notice("shower")
		r._pending_battle_flags.erase("open_wet_all")


func compose_settle_note() -> String:
	var parts: Array = []
	if r._bandage_rules_applied:
		parts.append(RunLoop.BANDAGE_COPY)
	for note in r._mood_notes:
		var s := str(note)
		if s != "" and s not in parts:
			parts.append(s)
	if r._fluff_note != "" and r._fluff_note not in parts:
		parts.append(r._fluff_note)
	return "\n".join(parts)


func apply_bandage_and_memory_from_battle() -> void:
	## 结算时：阵亡回备战+创可贴；存活留原位；采集小情绪与并肩对。
	r._bandage_rules_applied = false
	r._mood_notes.clear()
	r._fluff_note = ""
	if r._battle == null:
		return
	var current_pairs: Array = []
	var yawned_uids: Dictionary = {}
	var fed_glutton := false
	## 从战斗事件里采集：被哈欠（drowsy from skill）、被分鱼干
	for ev in r._battle.events():
		var et := str(ev.get("type", ""))
		if et == "status_applied" and str(ev.get("status", "")) == "drowsy":
			if int(ev.get("side", -1)) == Battle.Side.PLAYER:
				var slot := int(ev.get("slot", -1))
				var living := r._battle.get_combatant(Battle.Side.PLAYER, slot)
				if living != null:
					yawned_uids[living.meta_uid()] = true
		if et == "heal" and str(ev.get("skill_id", "")) == "share_treat":
			if int(ev.get("side", -1)) == Battle.Side.PLAYER:
				var heal_slot := int(ev.get("slot", -1))
				var src_slot := int(ev.get("source_slot", -1))
				## 被分到的贪吃单位（不含自己喂自己）
				if heal_slot == src_slot:
					continue
				var healed := r._battle.get_combatant(Battle.Side.PLAYER, heal_slot)
				if healed != null and healed.has_habit("glutton"):
					fed_glutton = true
	## 并肩：采集本场相邻 uid 对
	var field_uids: Array = []
	for slot in Board.SLOT_COUNT:
		field_uids.append(0)
	for slot in Board.SLOT_COUNT:
		var piece: Variant = r._field[slot]
		if piece == null:
			continue
		field_uids[slot] = int((piece as Dictionary).get("uid", 0))
	var adj_map := {
		Board.Slot.FRONT_LEFT:
		[Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE],
		Board.Slot.FRONT_RIGHT:
		[Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE],
		Board.Slot.BACK_LEFT: [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE],
		Board.Slot.BACK_MIDDLE:
		[
			Board.Slot.BACK_LEFT,
			Board.Slot.BACK_RIGHT,
			Board.Slot.FRONT_LEFT,
			Board.Slot.FRONT_RIGHT
		],
		Board.Slot.BACK_RIGHT: [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE],
	}
	var seen_pair: Dictionary = {}
	for slot in Board.SLOT_COUNT:
		var a := int(field_uids[slot])
		if a <= 0:
			continue
		for other in adj_map.get(slot, []):
			var b := int(field_uids[int(other)])
			if b <= 0:
				continue
			var key := "%d-%d" % [mini(a, b), maxi(a, b)]
			if seen_pair.has(key):
				continue
			seen_pair[key] = true
			current_pairs.append({"a": mini(a, b), "b": maxi(a, b)})
	## 并肩结算文案：本场开场若已触发，则留下一句
	if bool(r._pending_battle_flags.get("fluff_triggered", false)):
		r._fluff_note = "并肩绒球：连打两场的邻居开场互相舔毛，回了一点血。"
		r._pending_battle_flags.erase("fluff_triggered")
	## 打散就重置：用本场结束时的相邻对作为下一场的「上场」
	r._prev_adjacent_pairs = current_pairs.duplicate(true)

	## 阵容回写：阵亡→备战+创可贴；存活留原位并写回 mood
	for slot in Board.SLOT_COUNT:
		var piece: Variant = r._field[slot]
		if piece == null:
			continue
		var d: Dictionary = (piece as Dictionary).duplicate(true)
		var living := r._battle.get_combatant(Battle.Side.PLAYER, slot)
		var uid := int(d.get("uid", 0))
		if living == null or living.is_fainted() or not living.is_alive():
			d["bandage"] = true
			r._bandage_rules_applied = true
			r._field[slot] = null
			## 备战席满也追加（短暂软溢出），绝不经 _receive_piece 回场占位。
			r._bench.append(d)
		else:
			## 存活：同步可能的 mood
			if yawned_uids.has(uid):
				d["mood_yawned"] = true
			if fed_glutton and living.has_habit("glutton"):
				d["mood_fed"] = true
			## 继承战斗中仍佩戴的饰品
			d["item_id"] = living.item_id()
			r._field[slot] = d
	if fed_glutton:
		r._force_snack_next_shop = true
		r._snack_price_bonus = -1
		r._mood_notes.append("小情绪：分过小鱼干的贪吃鬼，下回合商店零食更便宜或必刷一件。")
	## 被哈欠的小情绪文案（若有人被标）
	var any_yawned := false
	for slot in Board.SLOT_COUNT:
		var p: Variant = r._field[slot]
		if p != null and bool((p as Dictionary).get("mood_yawned", false)):
			any_yawned = true
			break
	if not any_yawned:
		for i in r._bench.size():
			if bool((r._bench[i] as Dictionary).get("mood_yawned", false)):
				any_yawned = true
				break
	## 也标记备战席里本场曾在场且被哈欠的——上面只写了存活场上；阵亡的不需要 yawn mood
	if any_yawned:
		r._mood_notes.append("小情绪：被哈欠睡过的棋子下场先伸懒腰，出手晚一拍，并带一层薄护盾。")


func apply_opening_fluff_and_items() -> void:
	## 开战前：并肩舔毛、小鱼干投喂、旧纸箱钻入。在 battle.start 之后调用。
	if r._battle == null:
		return
	var current_pairs := current_field_adjacent_pairs()
	var fluff: Array = []
	for pair in current_pairs:
		for prev in r._prev_adjacent_pairs:
			if int(pair["a"]) == int(prev["a"]) and int(pair["b"]) == int(prev["b"]):
				fluff.append(pair)
				break
	for pair2 in fluff:
		var a_uid := int(pair2.get("a", 0))
		var b_uid := int(pair2.get("b", 0))
		var units: Array = []
		for slot in Board.SLOT_COUNT:
			var u: Combatant = r._battle.get_combatant(Battle.Side.PLAYER, slot)
			if u != null and (u.meta_uid() == a_uid or u.meta_uid() == b_uid):
				units.append(u)
		if units.size() < 2:
			continue
		var left: Combatant = units[0]
		var right: Combatant = units[1]
		r._battle._heal_unit(left, 1, {"source": "fluff"})
		r._battle._heal_unit(right, 1, {"source": "fluff"})
		r._battle._skills.friendly_interact(left, right)
		r._battle._skills.friendly_interact(right, left)
		r._pending_battle_flags["fluff_triggered"] = true
	## 饰品开场（按 item id，不为单只角色分支）
	for slot in Board.SLOT_COUNT:
		var unit: Combatant = r._battle.get_combatant(Battle.Side.PLAYER, slot)
		if unit == null or not unit.is_alive():
			continue
		activate_opening_item(unit)
	apply_leader_battle_passives()


func activate_dried_fish(owner: Combatant) -> void:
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
		var ally: Combatant = r._battle.get_combatant(owner.side, int(adj))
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
		r._battle._skills.friendly_interact(owner, target)
	else:
		var meta := {
			"source_side": owner.side,
			"source_slot": owner.slot,
			"skill_id": "dried_fish",
		}
		r._battle._heal_unit(target, 1, meta)
	if target.has_habit("glutton"):
		## 记到 piece mood：开战时 piece 仍在 r._field
		var piece: Variant = r._field[target.slot]
		if piece != null:
			(piece as Dictionary)["mood_fed"] = true
			r._field[target.slot] = piece
		r._force_snack_next_shop = true
		r._snack_price_bonus = -1


func apply_pending_event_flags_to_battle() -> void:
	## 商店事件带到本场的效果（猫薄荷茶 / 集体午睡铃等）。
	if r._battle == null:
		return
	if bool(r._pending_battle_flags.get("nap_yawn_guaranteed_late", false)):
		for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
			for slot in Board.SLOT_COUNT:
				var unit: Combatant = r._battle.get_combatant(side, slot)
				if unit == null or not unit.is_alive():
					continue
				if unit.has_habit("nap"):
					unit.apply_status("drowsy", 1)
					_emit_event_status(unit, "drowsy", 1, "catnip_tea")
					## 哈欠必触发：habit_runtime.after_action 读此标记，单只午睡也触发行动后哈欠
					unit.skill["guaranteed"] = true
		_set_event_battle_notice("catnip_tea")
		r._pending_battle_flags.erase("nap_yawn_guaranteed_late")
	if bool(r._pending_battle_flags.get("both_stretch", false)):
		for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
			for slot in Board.SLOT_COUNT:
				var unit2: Combatant = r._battle.get_combatant(side, slot)
				if unit2 == null or not unit2.is_alive():
					continue
				unit2._mark_stretch_ready()
				_emit_event_status(unit2, "stretch", 1, "nap_bell")
				unit2.apply_status("drowsy", 1)
				_emit_event_status(unit2, "drowsy", 1, "nap_bell")
		_set_event_battle_notice("nap_bell")
		r._pending_battle_flags.erase("both_stretch")


func _emit_event_status(unit: Combatant, status: String, beats: int, source: String) -> void:
	## 事件施加的状态走 status_applied：表现层据此出战报与状态图标。
	(
		r
		. _battle
		. _emit(
			{
				"type": "status_applied",
				"status": status,
				"side": unit.side,
				"slot": unit.slot,
				"beats": beats,
				"unit_id": unit.unit_id,
				"source": source,
			}
		)
	)


func _set_event_battle_notice(event_id: String) -> void:
	## 开战横幅一句话：取事件数据里的 battle_notice，不写死文案。
	var ev: Dictionary = r._event_catalog.get_event(event_id)
	var notice := str(ev.get("battle_notice", ""))
	if notice == "":
		return
	r._battle_event_notice = "事件生效：%s · %s" % [str(ev.get("name", event_id)), notice]


func ensure_shop_frozen_flags() -> void:
	r._shop_frozen.clear()
	for offer in r._shop:
		r._shop_frozen.append(
			bool(offer.get("frozen", false)) if typeof(offer) == TYPE_DICTIONARY else false
		)


func make_item_offer(item_id: String) -> Dictionary:
	var item: Dictionary = r._item_catalog.get_item(item_id)
	return {
		"unit_id": "",
		"item_id": item_id,
		"name": str(item.get("name", item_id)),
		"star": 0,
		"price": int(item.get("price", 2)),
		"sold": false,
		"frozen": false,
	}


func receive_item(item_id: String) -> Dictionary:
	## 买到饰品：先作为散件进备战席（软溢出，不丢饰品），再尝试自动穿戴。
	## 返回 auto_equip_item 的结果，供表现层出提示条；装不上就留着等玩家手动点。
	if item_id == "":
		return _equip_result("no_item")
	r._bench.append(_make_loose_item(item_id))
	r._next_piece_uid += 1
	return auto_equip_item(r._bench.size() - 1)


func _make_loose_item(item_id: String) -> Dictionary:
	## 纯饰品散件：没有棋子，只有一个 item_id；备战席满也追加（界面画溢出格）。
	return {
		"unit_id": "",
		"star": 0,
		"uid": r._next_piece_uid,
		"item_id": item_id,
		"bandage": false,
		"mood_fed": false,
		"mood_yawned": false
	}


func _equip_result(reason: String) -> Dictionary:
	## 自动穿戴的统一返回形状：装没装上、装到哪儿、哪只棋、为什么（UI 文案用）。
	return {
		"equipped": false,
		"target_side": "",
		"target_index": -1,
		"unit_id": "",
		"item_id": "",
		"reason": reason,
	}


func item_slots_used(piece: Dictionary) -> int:
	## 已占用的饰品槽数。棋子数据目前只有单个 item_id 槽（上限见 RunLoop.MAX_ITEMS_PER_UNIT），
	## 用「数量」表达而不是散落的 != "" 判断：将来扩成多槽只改这里。
	return 1 if str(piece.get("item_id", "")) != "" else 0


func has_free_item_slot(piece: Dictionary) -> bool:
	## 能接新饰品的棋子：必须是真的棋子，且没到 RunLoop.MAX_ITEMS_PER_UNIT。
	if str(piece.get("unit_id", "")) == "":
		return false
	return item_slots_used(piece) < RunLoop.MAX_ITEMS_PER_UNIT


func auto_equip_item(item_index: int) -> Dictionary:
	## 买入饰品后的自动穿戴：① 场上棋子按战力降序 ② 备战席棋子按战力降序 ③ 都无空槽就留备战席。
	## 只挑目标，不改买价 / 饰品效果 / 战力公式；手动「先点散件再点棋子」路径独立保留。
	var out := _equip_result("")
	if item_index < 0 or item_index >= r._bench.size():
		out["reason"] = "no_item"
		return out
	var item: Dictionary = r._bench[item_index]
	if not _is_loose_item(item):
		out["reason"] = "not_loose"
		return out
	var item_id := str(item.get("item_id", ""))
	out["item_id"] = item_id
	var field_slot := _best_field_item_target()
	if field_slot >= 0:
		var field_piece: Dictionary = r._field[field_slot]
		field_piece["item_id"] = item_id
		r._field[field_slot] = field_piece
		r._bench.remove_at(item_index)
		out["equipped"] = true
		out["target_side"] = "field"
		out["target_index"] = field_slot
		out["unit_id"] = str(field_piece.get("unit_id", ""))
		return out
	var bench_index := _best_bench_item_target(item_index)
	if bench_index >= 0:
		var bench_piece: Dictionary = r._bench[bench_index]
		bench_piece["item_id"] = item_id
		r._bench[bench_index] = bench_piece
		r._bench.remove_at(item_index)
		out["equipped"] = true
		out["target_side"] = "bench"
		## 散件被移除后，目标格下标可能前移一格：报给界面的是「眼下」的位置。
		out["target_index"] = bench_index if bench_index < item_index else bench_index - 1
		out["unit_id"] = str(bench_piece.get("unit_id", ""))
		return out
	out["reason"] = "all_full" if _has_any_item_candidate() else "no_unit"
	return out


func _best_field_item_target() -> int:
	## 场上战力最高的空槽棋子；同战力取更靠前的格子（遍历用严格大于，顺序稳定）。
	var best := -1
	var best_power := -1.0
	for slot in Board.SLOT_COUNT:
		var piece: Variant = r._field[slot]
		if piece == null:
			continue
		if not has_free_item_slot(piece as Dictionary):
			continue
		var power := r.piece_power(piece as Dictionary)
		if power > best_power:
			best = slot
			best_power = power
	return best


func _best_bench_item_target(skip_index: int) -> int:
	## 备战席战力最高的空槽棋子（跳过刚买进来的那格散件）。
	var best := -1
	var best_power := -1.0
	for i in r._bench.size():
		if i == skip_index:
			continue
		var piece: Dictionary = r._bench[i]
		if not has_free_item_slot(piece):
			continue
		var power := r.piece_power(piece)
		if power > best_power:
			best = i
			best_power = power
	return best


func _has_any_item_candidate() -> bool:
	## 区分「一只棋子都没有」和「有棋子但槽全满」，两种情况 UI 文案可以一样，原因要能测。
	for slot in Board.SLOT_COUNT:
		var piece: Variant = r._field[slot]
		if piece != null and str((piece as Dictionary).get("unit_id", "")) != "":
			return true
	for i in r._bench.size():
		if str((r._bench[i] as Dictionary).get("unit_id", "")) != "":
			return true
	return false


func apply_accepted_event_to_shop() -> void:
	## 接受事件后立刻改本回合商店状态；跨场效果写入 r._pending_battle_flags。
	match r._accepted_effect:
		"nap_yawn_guaranteed_late":
			r._pending_battle_flags["nap_yawn_guaranteed_late"] = true
		"glutton_discount_1":
			r._glutton_shop_discount = -1
		"open_wet_all":
			r._pending_battle_flags["open_wet_all"] = true
		"deliver_old_box":
			if "old_box" not in r._shop_item_offers_forced:
				r._shop_item_offers_forced.append("old_box")
			place_forced_item_offer("old_box")
		"both_stretch":
			r._pending_battle_flags["both_stretch"] = true
		_:
			pass


func place_forced_item_offer(item_id: String) -> void:
	## 优先占空槽 / 已售槽；绝不覆盖在售棋子或饰品；没空槽就追加（允许临时 6 格，不丢商品）。
	for existing in r._shop:
		if (
			typeof(existing) == TYPE_DICTIONARY
			and str(existing.get("item_id", "")) == item_id
			and not bool(existing.get("sold", false))
		):
			return
	for i in r._shop.size():
		var o: Variant = r._shop[i]
		if typeof(o) != TYPE_DICTIONARY:
			r._shop[i] = make_item_offer(item_id)
			return
		var d: Dictionary = o
		var empty := str(d.get("unit_id", "")) == "" and str(d.get("item_id", "")) == ""
		if bool(d.get("sold", false)) or empty:
			r._shop[i] = make_item_offer(item_id)
			return
	r._shop.append(make_item_offer(item_id))


func activate_opening_item(unit: Combatant) -> void:
	var item := unit.item_id()
	match item:
		"dried_fish":
			activate_dried_fish(unit)
		"old_box":
			unit._enter_hide(1, false)
			r._battle._emit(
				{
					"type": "hide",
					"side": unit.side,
					"slot": unit.slot,
					"unit_id": unit.unit_id,
					"source": "old_box"
				}
			)
		"yarn_ball":
			activate_yarn_ball(unit)
		"warm_pad":
			activate_warm_pad(unit)
		"mini_boots":
			## raincoat 免疫滑倒，沿用 grant_raincoat / _apply_slip 消耗雨衣。
			unit.apply_status("raincoat", 2)
			(
				r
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
					r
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
			activate_park_bench(unit)
		"morning_fan":
			activate_morning_fan(unit)
		"bell_collar", "small_quilt", "lemon_slice", "bow":
			## 战斗中钩子生效，开场无瞬时效果。
			pass
		_:
			pass


func activate_park_bench(owner: Combatant) -> void:
	## 让座：相邻友军各回 1 血；自己少 1 血（保底 1，不致死）。
	for adj in _adjacent_slots_for(owner.slot):
		var ally: Combatant = r._battle.get_combatant(owner.side, int(adj))
		if ally == null or not ally.is_alive():
			continue
		(
			r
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
			r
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


func activate_morning_fan(owner: Combatant) -> void:
	## 晨练：先伸懒腰（下次攻击 +1 伤），代价是犯困 1 拍跳过首次行动。
	owner._mark_stretch_ready()
	owner.apply_status("drowsy", 1)
	(
		r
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
		r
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


func _adjacent_slots_for(slot: int) -> Array:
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


func activate_yarn_ball(owner: Combatant) -> void:
	## 开场登记 yarn token（size 1）；向前一格缠脚 drowsy 1（yarn_tangle.tangle_beats）。
	## 同侧有贪吃则 grow +1，接毛线意面接口（hedgehog 不在商店池时仍可测饰品路径）。
	r._battle._habits._register_token("yarn", owner.side, owner.slot, 1)
	var target := _yarn_forward_target(owner)
	if target != null:
		target.apply_status("drowsy", 1)
		target._mark_just_yawned()
		(
			r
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
		var ally: Combatant = r._battle.get_combatant(owner.side, slot)
		if ally != null and ally.is_alive() and ally.has_habit("glutton"):
			has_glutton = true
			break
	if has_glutton:
		r._battle._habits._grow_token("yarn", 1)


func _yarn_forward_target(owner: Combatant) -> Combatant:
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
		var ahead: Combatant = r._battle.get_combatant(owner.side, forward_ally)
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
	var enemy: Combatant = r._battle.get_combatant(enemy_side, enemy_slot)
	if enemy != null and enemy.is_alive() and not enemy.is_untargetable():
		return enemy
	return r._battle._select_enemy_front(owner.side, false)


func activate_warm_pad(owner: Combatant) -> void:
	## 午睡单位：午睡被 + 护盾 1（team_nap_blanket.shield）。
	if not owner.has_habit("nap"):
		return
	owner._add_shield(1)
	owner.apply_status("nap_blanket", 1)
	(
		r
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


func apply_leader_battle_passives() -> void:
	if r._battle == null or r._leader_id == "":
		return
	var def: Dictionary = r._leader_catalog.get_leader(r._leader_id)
	## 已激活阶段（按回合）决定战斗开场效果：水洼 / 首拍预充能 / 开场护盾。
	LeaderRuntime.apply_battle_effects(r._battle, def, r._round_index)


func debug_mark_mood_yawned(slot: int) -> bool:
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	if r._field[slot] == null:
		return false
	var d: Dictionary = (r._field[slot] as Dictionary).duplicate(true)
	d["mood_yawned"] = true
	r._field[slot] = d
	return true


func debug_equip_item(slot: int, item_id: String) -> bool:
	if slot < 0 or slot >= Board.SLOT_COUNT or item_id == "":
		return false
	if r._field[slot] == null:
		return false
	var piece: Dictionary = (r._field[slot] as Dictionary).duplicate(true)
	piece["item_id"] = item_id
	r._field[slot] = piece
	return true


func _is_loose_item(piece: Dictionary) -> bool:
	return str(piece.get("unit_id", "")) == "" and str(piece.get("item_id", "")) != ""


func equip_loose_item_on_field(item_index: int, slot: int) -> bool:
	## 纯饰品装到场上该格的棋：目标须是棋子且没带饰品；空格或已带饰品则拒绝，饰品留在备战席。
	if item_index < 0 or item_index >= r._bench.size():
		return false
	if slot < 0 or slot >= Board.SLOT_COUNT or r._field[slot] == null:
		return false
	var item: Dictionary = r._bench[item_index]
	var target: Dictionary = r._field[slot]
	if not _is_loose_item(item):
		return false
	if str(target.get("unit_id", "")) == "" or str(target.get("item_id", "")) != "":
		return false
	target["item_id"] = str(item.get("item_id", ""))
	r._field[slot] = target
	r._bench.remove_at(item_index)
	return true


func equip_loose_item_on_bench(item_index: int, target_index: int) -> bool:
	## 纯饰品装到备战席另一格的棋：目标须是棋子且没带饰品。
	if item_index < 0 or item_index >= r._bench.size():
		return false
	if target_index < 0 or target_index >= r._bench.size() or target_index == item_index:
		return false
	var item: Dictionary = r._bench[item_index]
	var target: Dictionary = r._bench[target_index]
	if not _is_loose_item(item) or _is_loose_item(target):
		return false
	if str(target.get("unit_id", "")) == "" or str(target.get("item_id", "")) != "":
		return false
	target["item_id"] = str(item.get("item_id", ""))
	r._bench[target_index] = target
	r._bench.remove_at(item_index)
	return true


func debug_equip_bench_item(index: int, item_id: String) -> bool:
	if index < 0 or index >= r._bench.size() or item_id == "":
		return false
	var piece: Dictionary = (r._bench[index] as Dictionary).duplicate(true)
	piece["item_id"] = item_id
	r._bench[index] = piece
	return true


func current_field_adjacent_pairs() -> Array:
	var field_uids: Array = []
	for slot in Board.SLOT_COUNT:
		field_uids.append(0)
	for slot2 in Board.SLOT_COUNT:
		var piece: Variant = r._field[slot2]
		if piece == null:
			continue
		field_uids[slot2] = int((piece as Dictionary).get("uid", 0))
	var adj_map := {
		Board.Slot.FRONT_LEFT:
		[Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE],
		Board.Slot.FRONT_RIGHT:
		[Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE],
		Board.Slot.BACK_LEFT: [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE],
		Board.Slot.BACK_MIDDLE:
		[
			Board.Slot.BACK_LEFT,
			Board.Slot.BACK_RIGHT,
			Board.Slot.FRONT_LEFT,
			Board.Slot.FRONT_RIGHT
		],
		Board.Slot.BACK_RIGHT: [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE],
	}
	var seen_pair: Dictionary = {}
	var current_pairs: Array = []
	for slot3 in Board.SLOT_COUNT:
		var a := int(field_uids[slot3])
		if a <= 0:
			continue
		for other in adj_map.get(slot3, []):
			var b := int(field_uids[int(other)])
			if b <= 0:
				continue
			var key := "%d-%d" % [mini(a, b), maxi(a, b)]
			if seen_pair.has(key):
				continue
			seen_pair[key] = true
			current_pairs.append({"a": mini(a, b), "b": maxi(a, b)})
	return current_pairs
