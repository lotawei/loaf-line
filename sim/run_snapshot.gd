class_name RunSnapshot
extends RefCounted

## 一趟 RunLoop 的断点快照 / 恢复（只读写状态，不推进规则、不改平衡）。
## 独立成文件是为了守住 run_loop.gd 的体量与公开方法数上限；规则仍全在 sim/。
## 快照包含回合、金币、血量、胜场、货架、备战/阵容、棋子星级/饰品/创可贴/小情绪、
## 事件与带到下场的标记、上一场相邻对、强制饰品队列、rng 种子与状态（字符串保 64 位精度）。
## 战斗中被中断的恢复策略：回到本回合布阵相位（LINEUP），保留开战前阵容，由玩家重新开战。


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
	var phase := _safe_int(d.get("phase", -1), -1)
	if (
		phase != RunLoop.Phase.SHOP
		and phase != RunLoop.Phase.LINEUP
		and phase != RunLoop.Phase.BATTLE
	):
		return false
	if str(d.get("leader_id", "")) == "":
		return false
	return (
		typeof(d.get("shop")) == TYPE_ARRAY
		and typeof(d.get("bench")) == TYPE_ARRAY
		and typeof(d.get("field")) == TYPE_ARRAY
	)


static func resume_phase(phase: int) -> int:
	## 中途战斗被打断：回到本回合布阵相位（LINEUP）；商店/布阵原样；其余回落商店。
	if phase == RunLoop.Phase.BATTLE or phase == RunLoop.Phase.LINEUP:
		return RunLoop.Phase.LINEUP
	return RunLoop.Phase.SHOP


static func restore(run: RunLoop, state: Variant) -> bool:
	## 从断点快照恢复。字段缺省/类型不对退回安全默认；缺关键结构返回 false（调用方丢弃存档）。
	if not can_resume(state):
		return false
	var d: Dictionary = state
	_restore_stage(run, str(d.get("stage_id", "")))
	run._phase = resume_phase(_safe_int(d.get("phase", RunLoop.Phase.SHOP), RunLoop.Phase.SHOP))
	run._gold = maxi(_safe_int(d.get("gold", RunEconomy.starting_gold()), 0), 0)
	run._hearts = maxi(_safe_int(d.get("hearts", RunEconomy.starting_hearts()), 0), 0)
	run._wins = maxi(_safe_int(d.get("wins", 0), 0), 0)
	run._round_index = maxi(_safe_int(d.get("round_index", 1), 1), 1)
	run._shop = _sanitize_offers(d.get("shop", []))
	run._bench = _sanitize_pieces(d.get("bench", []))
	run._field = _sanitize_field(d.get("field", []))
	run._last_battle_won = _safe_bool(d.get("last_battle_won", false))
	run._had_fainted_allies = _safe_bool(d.get("had_fainted_allies", false))
	run._settle_note = str(d.get("settle_note", ""))
	var ev := _sanitize_dict(d.get("shop_event", {}))
	if ev.has("accept_cost"):
		ev["accept_cost"] = _safe_int(ev["accept_cost"], ShopEventCatalog.ACCEPT_COST)
	run._shop_event = ev
	run._accepted_effect = str(d.get("accepted_effect", ""))
	run._battle_event_notice = str(d.get("battle_event_notice", ""))
	run._bandage_rules_applied = _safe_bool(d.get("bandage_rules_applied", false))
	run._mood_notes = _sanitize_string_array(d.get("mood_notes", []))
	run._fluff_note = str(d.get("fluff_note", ""))
	run._prev_adjacent_pairs = _sanitize_pairs(d.get("prev_adjacent_pairs", []))
	run._shop_frozen = _sanitize_bool_array(d.get("shop_frozen", []))
	run._carried_frozen_offers = _sanitize_offers(d.get("carried_frozen_offers", []))
	run._shop_item_offers_forced = _sanitize_string_array(d.get("shop_item_offers_forced", []))
	run._pending_battle_flags = _sanitize_bool_dict(d.get("pending_battle_flags", {}))
	run._glutton_shop_discount = _safe_int(d.get("glutton_shop_discount", 0), 0)
	run._playdead_shop_discount = _safe_int(d.get("playdead_shop_discount", 0), 0)
	run._force_snack_next_shop = _safe_bool(d.get("force_snack_next_shop", false))
	run._snack_price_bonus = _safe_int(d.get("snack_price_bonus", 0), 0)
	run._event_resolved_this_visit = _safe_bool(d.get("event_resolved_this_visit", false))
	run._leader_id = str(d.get("leader_id", ""))
	run._leader_passive_id = str(d.get("leader_passive_id", ""))
	var leader_def: Dictionary = run._leader_catalog.get_leader(run._leader_id)
	if run._leader_passive_id == "" and run._leader_id != "":
		run._leader_passive_id = str(leader_def.get("passive_id", ""))
	## 断点续玩不回退阶段；旧存档无此字段 / 数值越界回退默认 0（战斗效果仍按回合取已激活阶段）。
	run._leader_stage_index = _safe_int(d.get("leader_stage_index", 0), 0)
	if (
		run._leader_stage_index < 0
		or run._leader_stage_index > LeaderRuntime.max_stage_index(leader_def)
	):
		run._leader_stage_index = 0
	run._leader_stage_notice = {}
	run._battle = null
	run._last_item_equip = {}
	run._rng.seed = _safe_int(d.get("rng_seed", "1"), 1)
	var rng_state := _safe_int(d.get("rng_state", "0"), 0)
	if rng_state != 0:
		run._rng.state = rng_state
	run._next_piece_uid = maxi(_safe_int(d.get("next_piece_uid", 1), 1), _max_piece_uid(run) + 1)
	if run._phase == RunLoop.Phase.SHOP and run._shop.is_empty():
		run._roll_shop()
	return true


static func _restore_stage(run: RunLoop, stage_id: String) -> void:
	## 旧快照没有 stage_id → 留默认关（stage_1）；关卡 id 非法（旧/坏档）也不换表，
	## 避免 load_stage_tables 断言把存档恢复打崩。阶段表先换再恢复状态，后续回合读表才对。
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
			top = maxi(top, _safe_int((piece as Dictionary).get("uid", 0), 0))
	for piece2 in run._field:
		if typeof(piece2) == TYPE_DICTIONARY:
			top = maxi(top, _safe_int((piece2 as Dictionary).get("uid", 0), 0))
	return top


static func _sanitize_piece(p: Dictionary) -> Dictionary:
	return {
		"unit_id": str(p.get("unit_id", "")),
		"star": clampi(_safe_int(p.get("star", 1), 1), 1, RunLoop.MAX_STAR),
		"uid": _safe_int(p.get("uid", 0), 0),
		"item_id": str(p.get("item_id", "")),
		"bandage": _safe_bool(p.get("bandage", false)),
		"mood_fed": _safe_bool(p.get("mood_fed", false)),
		"mood_yawned": _safe_bool(p.get("mood_yawned", false)),
	}


static func _sanitize_pieces(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = entry
		var unit_id := str(p.get("unit_id", ""))
		var item_id := str(p.get("item_id", ""))
		if unit_id == "" and item_id == "":
			continue
		if unit_id == "":
			## 纯饰品（备战席散件）：占一格，不带星级/心情。
			(
				out
				. append(
					{
						"unit_id": "",
						"star": 0,
						"uid": _safe_int(p.get("uid", 0), 0),
						"item_id": item_id,
						"bandage": false,
						"mood_fed": false,
						"mood_yawned": false,
					}
				)
			)
			continue
		out.append(_sanitize_piece(p))
	return out


static func _sanitize_field(raw: Variant) -> Array:
	var out: Array = []
	for _i in Board.SLOT_COUNT:
		out.append(null)
	if typeof(raw) != TYPE_ARRAY:
		return out
	var src: Array = raw
	for i in mini(src.size(), Board.SLOT_COUNT):
		var entry: Variant = src[i]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = entry
		if str(p.get("unit_id", "")) == "":
			continue
		out[i] = _sanitize_piece(p)
	return out


static func _sanitize_offers(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry
		var unit_id := str(d.get("unit_id", ""))
		var item_id := str(d.get("item_id", ""))
		var star := clampi(_safe_int(d.get("star", 1), 1), 1, RunLoop.MAX_STAR)
		if unit_id == "":
			star = 0
		(
			out
			. append(
				{
					"unit_id": unit_id,
					"item_id": item_id,
					"name": str(d.get("name", "")),
					"star": star,
					"price": maxi(_safe_int(d.get("price", 1), 1), 1),
					"sold": _safe_bool(d.get("sold", false)) or (unit_id == "" and item_id == ""),
					"frozen": _safe_bool(d.get("frozen", false)),
				}
			)
		)
	return out


static func _sanitize_pairs(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry
		out.append({"a": _safe_int(d.get("a", 0), 0), "b": _safe_int(d.get("b", 0), 0)})
	return out


static func _sanitize_string_array(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		out.append(str(entry))
	return out


static func _sanitize_bool_array(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		out.append(_safe_bool(entry))
	return out


static func _sanitize_dict(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	return (raw as Dictionary).duplicate(true)


static func _sanitize_bool_dict(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var src: Dictionary = raw
	for key in src.keys():
		out[str(key)] = _safe_bool(src[key])
	return out


static func _safe_bool(value: Variant) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return false


static func _safe_int(value: Variant, fallback: int) -> int:
	match typeof(value):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return int(value)
		TYPE_STRING:
			var s := str(value)
			if s.is_valid_int():
				return int(s)
		_:
			pass
	return fallback
