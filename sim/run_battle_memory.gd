class_name RunBattleMemory
extends RefCounted

## 一局记忆的战斗侧：事件状态 / 创可贴与小情绪 / 并肩绒球 / 开场饰品与并肩上场。
## 原样从 sim/run_memory.gd 迁出（行为零变化）。全 static，`host` 为 run_memory 实例：
## 动态读 `host.r._battle` / `_field` / `_bench` / `_pending_battle_flags` 等并调 host 既有方法
## （host 不标宿主类型，避免 class_name 循环引用，同 sim/run_items.gd / sim/item_activations.gd）。
## run_memory.gd 保留同名薄委托，sim/run_loop.gd 与既有测试调用路径不变。


static func apply_accepted_event_to_battle(host) -> void:
	var r: RunLoop = host.r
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
				_emit_event_status(host, unit, "wet", 2, "open_wet_all")
				## 毛茸茸掉毛变沉：已有掉毛则加重（多掉一团）
				if unit.has_habit("fluffy"):
					r._battle._habits._drop_fur(unit)
		_set_event_battle_notice(host, "shower")
		r._pending_battle_flags.erase("open_wet_all")


static func apply_bandage_and_memory_from_battle(host) -> void:
	## 结算时：阵亡回备战+创可贴；存活留原位；采集小情绪与并肩对。
	var r: RunLoop = host.r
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


static func apply_opening_fluff_and_items(host) -> void:
	## 开战前：并肩舔毛、小鱼干投喂、旧纸箱钻入。在 battle.start 之后调用。
	var r: RunLoop = host.r
	if r._battle == null:
		return
	var current_pairs: Array = host.current_field_adjacent_pairs()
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
		host.activate_opening_item(unit)
	host.apply_leader_battle_passives()


static func apply_pending_event_flags_to_battle(host) -> void:
	## 商店事件带到本场的效果（猫薄荷茶 / 集体午睡铃等）。
	var r: RunLoop = host.r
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
					_emit_event_status(host, unit, "drowsy", 1, "catnip_tea")
					## 哈欠必触发：habit_runtime.after_action 读此标记，单只午睡也触发行动后哈欠
					unit.skill["guaranteed"] = true
		_set_event_battle_notice(host, "catnip_tea")
		r._pending_battle_flags.erase("nap_yawn_guaranteed_late")
	if bool(r._pending_battle_flags.get("both_stretch", false)):
		for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
			for slot in Board.SLOT_COUNT:
				var unit2: Combatant = r._battle.get_combatant(side, slot)
				if unit2 == null or not unit2.is_alive():
					continue
				unit2._mark_stretch_ready()
				_emit_event_status(host, unit2, "stretch", 1, "nap_bell")
				unit2.apply_status("drowsy", 1)
				_emit_event_status(host, unit2, "drowsy", 1, "nap_bell")
		_set_event_battle_notice(host, "nap_bell")
		r._pending_battle_flags.erase("both_stretch")


static func _emit_event_status(
	host, unit: Combatant, status: String, beats: int, source: String
) -> void:
	## 事件施加的状态走 status_applied：表现层据此出战报与状态图标。
	var r: RunLoop = host.r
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


static func _set_event_battle_notice(host, event_id: String) -> void:
	## 开战横幅一句话：取事件数据里的 battle_notice，不写死文案。
	var r: RunLoop = host.r
	var ev: Dictionary = r._event_catalog.get_event(event_id)
	var notice := str(ev.get("battle_notice", ""))
	if notice == "":
		return
	var event_name := str(ev.get("name", event_id))
	var notice_text := I18n.content_text("events", event_id, "battle_notice", notice)
	r._battle_event_notice = (
		I18n
		. t(
			"battle.event_notice",
			{
				"name": I18n.content_text("events", event_id, "name", event_name),
				"notice": notice_text,
			}
		)
	)
