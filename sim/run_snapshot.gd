class_name RunSnapshot
extends RefCounted

## 一趟 RunLoop 的断点快照 / 恢复（只读写状态，不推进规则、不改平衡；清洗纯函数在 RunSnapshotSanitize）。

const San := preload("res://sim/run_snapshot_sanitize.gd")


static func capture(run: RunLoop) -> Dictionary:
	return {
		"schema": 1,
		"stage_id": run._stage_id,
		"phase": run._phase,
		"gold": run._gold,
		"hearts": run._hearts,
		"wins": run._wins,
		"round_index": run._round_index,
		"shop": run._shop.duplicate(true),
		"bench": run._bench.duplicate(true),
		"field": run._field.duplicate(true),
		"last_battle_won": run._last_battle_won,
		"had_fainted_allies": run._had_fainted_allies,
		"settle_note": run._settle_note,
		"shop_event": run._shop_event.duplicate(true),
		"accepted_effect": run._accepted_effect,
		"battle_event_notice": run._battle_event_notice,
		"bandage_rules_applied": run._bandage_rules_applied,
		"next_piece_uid": run._next_piece_uid,
		"mood_notes": run._mood_notes.duplicate(true),
		"fluff_note": run._fluff_note,
		"prev_adjacent_pairs": run._prev_adjacent_pairs.duplicate(true),
		"shop_frozen": run._shop_frozen.duplicate(),
		"carried_frozen_offers": run._carried_frozen_offers.duplicate(true),
		"shop_item_offers_forced": run._shop_item_offers_forced.duplicate(true),
		"pending_battle_flags": run._pending_battle_flags.duplicate(true),
		"glutton_shop_discount": run._glutton_shop_discount,
		"playdead_shop_discount": run._playdead_shop_discount,
		"force_snack_next_shop": run._force_snack_next_shop,
		"snack_price_bonus": run._snack_price_bonus,
		"event_resolved_this_visit": run._event_resolved_this_visit,
		"leader_id": run._leader_id,
		"leader_passive_id": run._leader_passive_id,
		"leader_stage_index": run._leader_stage_index,
		"rng_seed": str(run._rng.seed),
		"rng_state": str(run._rng.state),
	}


static func can_resume(state: Variant) -> bool:
	## 可续玩判定：关键字段齐全、相位落在可恢复范围（商店 / 布阵 / 战斗中）。
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = state
	for key in [
		"phase", "gold", "hearts", "wins", "round_index", "shop", "bench", "field", "leader_id"
	]:
		if not d.has(key):
			return false
	var phase := San._safe_int(d.get("phase", -1), -1)
	if phase not in [RunLoop.Phase.SHOP, RunLoop.Phase.LINEUP, RunLoop.Phase.BATTLE]:
		return false
	if str(d.get("leader_id", "")) == "":
		return false
	return (
		typeof(d.get("shop")) == TYPE_ARRAY
		and typeof(d.get("bench")) == TYPE_ARRAY
		and typeof(d.get("field")) == TYPE_ARRAY
	)


static func resume_phase(phase: int) -> int:
	if phase == RunLoop.Phase.BATTLE or phase == RunLoop.Phase.LINEUP:
		return RunLoop.Phase.LINEUP
	return RunLoop.Phase.SHOP


static func restore(run: RunLoop, state: Variant) -> bool:
	## 从断点快照恢复。字段缺省/类型不对退回安全默认；缺关键结构返回 false（调用方丢弃存档）。
	if not can_resume(state):
		return false
	var d: Dictionary = state
	_restore_stage(run, str(d.get("stage_id", "")))
	run._phase = resume_phase(San._safe_int(d.get("phase", RunLoop.Phase.SHOP), RunLoop.Phase.SHOP))
	run._gold = maxi(San._safe_int(d.get("gold", RunEconomy.starting_gold()), 0), 0)
	run._hearts = maxi(San._safe_int(d.get("hearts", RunEconomy.starting_hearts()), 0), 0)
	run._wins = maxi(San._safe_int(d.get("wins", 0), 0), 0)
	run._round_index = maxi(San._safe_int(d.get("round_index", 1), 1), 1)
	run._shop = San._sanitize_offers(d.get("shop", []))
	run._bench = San._sanitize_pieces(d.get("bench", []))
	run._field = San._sanitize_field(d.get("field", []))
	run._last_battle_won = San._safe_bool(d.get("last_battle_won", false))
	run._had_fainted_allies = San._safe_bool(d.get("had_fainted_allies", false))
	run._settle_note = str(d.get("settle_note", ""))
	var ev := San._sanitize_dict(d.get("shop_event", {}))
	if ev.has("accept_cost"):
		ev["accept_cost"] = San._safe_int(ev["accept_cost"], ShopEventCatalog.ACCEPT_COST)
	run._shop_event = ev
	run._accepted_effect = str(d.get("accepted_effect", ""))
	run._battle_event_notice = str(d.get("battle_event_notice", ""))
	run._bandage_rules_applied = San._safe_bool(d.get("bandage_rules_applied", false))
	run._mood_notes = San._sanitize_string_array(d.get("mood_notes", []))
	run._fluff_note = str(d.get("fluff_note", ""))
	run._prev_adjacent_pairs = San._sanitize_pairs(d.get("prev_adjacent_pairs", []))
	run._shop_frozen = San._sanitize_bool_array(d.get("shop_frozen", []))
	run._carried_frozen_offers = San._sanitize_offers(d.get("carried_frozen_offers", []))
	run._shop_item_offers_forced = San._sanitize_string_array(d.get("shop_item_offers_forced", []))
	run._pending_battle_flags = San._sanitize_bool_dict(d.get("pending_battle_flags", {}))
	run._glutton_shop_discount = San._safe_int(d.get("glutton_shop_discount", 0), 0)
	run._playdead_shop_discount = San._safe_int(d.get("playdead_shop_discount", 0), 0)
	run._force_snack_next_shop = San._safe_bool(d.get("force_snack_next_shop", false))
	run._snack_price_bonus = San._safe_int(d.get("snack_price_bonus", 0), 0)
	run._event_resolved_this_visit = San._safe_bool(d.get("event_resolved_this_visit", false))
	run._leader_id = str(d.get("leader_id", ""))
	run._leader_passive_id = str(d.get("leader_passive_id", ""))
	var leader_def: Dictionary = run._leader_catalog.get_leader(run._leader_id)
	if run._leader_passive_id == "" and run._leader_id != "":
		run._leader_passive_id = str(leader_def.get("passive_id", ""))
	## 断点续玩不回退阶段；旧存档无此字段 / 数值越界回退默认 0（战斗效果仍按回合取已激活阶段）。
	run._leader_stage_index = San._safe_int(d.get("leader_stage_index", 0), 0)
	var max_stage := LeaderRuntime.max_stage_index(leader_def)
	if run._leader_stage_index < 0 or run._leader_stage_index > max_stage:
		run._leader_stage_index = 0
	run._leader_stage_notice = {}
	run._battle = null
	run._last_item_equip = {}
	run._rng.seed = San._safe_int(d.get("rng_seed", "1"), 1)
	var rng_state := San._safe_int(d.get("rng_state", "0"), 0)
	if rng_state != 0:
		run._rng.state = rng_state
	var floor_uid := _max_piece_uid(run) + 1
	run._next_piece_uid = maxi(San._safe_int(d.get("next_piece_uid", 1), 1), floor_uid)
	if run._phase == RunLoop.Phase.SHOP and run._shop.is_empty():
		run._roll_shop()
	return true


static func _restore_stage(run: RunLoop, stage_id: String) -> void:
	## 旧快照无 stage_id → 留默认关；非法 id 不换表（避免断言打崩），先换表再恢复状态。
	var target := stage_id.strip_edges()
	if target == "" or target == run._stage_id:
		return
	if not StageService.has_stage(target):
		return
	run.load_stage_tables(target)


static func _max_piece_uid(run: RunLoop) -> int:
	var top := 0
	for piece in run._bench:
		if typeof(piece) == TYPE_DICTIONARY:
			top = maxi(top, San._safe_int((piece as Dictionary).get("uid", 0), 0))
	for piece2 in run._field:
		if typeof(piece2) == TYPE_DICTIONARY:
			top = maxi(top, San._safe_int((piece2 as Dictionary).get("uid", 0), 0))
	return top


static func _sanitize_piece(p: Dictionary) -> Dictionary:
	return San._sanitize_piece(p)


static func _sanitize_pieces(raw: Variant) -> Array:
	return San._sanitize_pieces(raw)


static func _sanitize_field(raw: Variant) -> Array:
	return San._sanitize_field(raw)


static func _sanitize_offers(raw: Variant) -> Array:
	return San._sanitize_offers(raw)


static func _sanitize_pairs(raw: Variant) -> Array:
	return San._sanitize_pairs(raw)


static func _sanitize_string_array(raw: Variant) -> Array:
	return San._sanitize_string_array(raw)


static func _sanitize_bool_array(raw: Variant) -> Array:
	return San._sanitize_bool_array(raw)


static func _sanitize_dict(raw: Variant) -> Dictionary:
	return San._sanitize_dict(raw)


static func _sanitize_bool_dict(raw: Variant) -> Dictionary:
	return San._sanitize_bool_dict(raw)


static func _safe_bool(value: Variant) -> bool:
	return San._safe_bool(value)


static func _safe_int(value: Variant, fallback: int) -> int:
	return San._safe_int(value, fallback)
