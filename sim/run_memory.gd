class_name RunMemory
extends RefCounted

## 一局记忆：创可贴、小情绪、并肩绒球、开场饰品与商店事件带到下场的效果。
## 由 RunLoop 持有；读写 RunLoop 字段（GDScript 下划线仅为约定）。

var r: RunLoop
var _run_items_seen: Array = []  ## 本局获得过的饰品 id（结算「本局代价」回顾只读，不改规则）


func _init(run: RunLoop) -> void:
	r = run


func apply_accepted_event_to_battle() -> void:
	RunBattleMemory.apply_accepted_event_to_battle(self)


func compose_settle_note() -> String:
	var parts: Array = []
	if r._bandage_rules_applied:
		parts.append(I18n.t(RunLoop.BANDAGE_COPY_KEY))
	for note in r._mood_notes:
		var s := str(note)
		if s != "" and s not in parts:
			parts.append(s)
	if r._fluff_note != "" and r._fluff_note not in parts:
		parts.append(r._fluff_note)
	return "\n".join(parts)


func apply_bandage_and_memory_from_battle() -> void:
	RunBattleMemory.apply_bandage_and_memory_from_battle(self)


func apply_opening_fluff_and_items() -> void:
	RunBattleMemory.apply_opening_fluff_and_items(self)


func activate_dried_fish(owner: Combatant) -> void:
	ItemActivations.activate_dried_fish(self, owner)


func apply_pending_event_flags_to_battle() -> void:
	RunBattleMemory.apply_pending_event_flags_to_battle(self)


func _emit_event_status(unit: Combatant, status: String, beats: int, source: String) -> void:
	RunBattleMemory._emit_event_status(self, unit, status, beats, source)


func _set_event_battle_notice(event_id: String) -> void:
	RunBattleMemory._set_event_battle_notice(self, event_id)


func ensure_shop_frozen_flags() -> void:
	r._shop_frozen.clear()
	for offer in r._shop:
		r._shop_frozen.append(
			bool(offer.get("frozen", false)) if typeof(offer) == TYPE_DICTIONARY else false
		)


func make_item_offer(item_id: String) -> Dictionary:
	return RunItems.make_item_offer(self, item_id)


func receive_item(item_id: String) -> Dictionary:
	return RunItems.receive_item(self, item_id)


func _make_loose_item(item_id: String) -> Dictionary:
	return RunItems._make_loose_item(self, item_id)


func item_slots_used(piece: Dictionary) -> int:
	return RunItems.item_slots_used(piece)


func has_free_item_slot(piece: Dictionary) -> bool:
	return RunItems.has_free_item_slot(piece)


func auto_equip_item(item_index: int) -> Dictionary:
	return RunItems.auto_equip_item(self, item_index)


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
	RunItems.place_forced_item_offer(self, item_id)


func activate_opening_item(unit: Combatant) -> void:
	ItemActivations.activate_opening_item(self, unit)


func activate_park_bench(owner: Combatant) -> void:
	ItemActivations.activate_park_bench(self, owner)


func activate_morning_fan(owner: Combatant) -> void:
	ItemActivations.activate_morning_fan(self, owner)


func _adjacent_slots_for(slot: int) -> Array:
	return ItemActivations._adjacent_slots_for(slot)


func activate_yarn_ball(owner: Combatant) -> void:
	ItemActivations.activate_yarn_ball(self, owner)


func _yarn_forward_target(owner: Combatant) -> Combatant:
	return ItemActivations._yarn_forward_target(self, owner)


func activate_warm_pad(owner: Combatant) -> void:
	ItemActivations.activate_warm_pad(self, owner)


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


func equip_loose_item_on_field(item_index: int, slot: int) -> bool:
	return RunItems.equip_loose_item_on_field(self, item_index, slot)


func equip_loose_item_on_bench(item_index: int, target_index: int) -> bool:
	return RunItems.equip_loose_item_on_bench(self, item_index, target_index)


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
