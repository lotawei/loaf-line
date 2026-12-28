class_name SynergyModel
extends RefCounted

## 场上阵容的羁绊只读汇总（我方 / 敌方）：计数与档位全部复用 Battle.habit_count /
## Battle.active_habit_tier（HabitRuntime.recompute 的「不重复 unit_id」规则），
## view 不再另写一套计数。纯数据，不碰节点。

const STATE_ACTIVE := "active"
const STATE_NEAR := "near"
const STATE_IDLE := "idle"


static func analyze(catalog: UnitCatalog, run: RunLoop) -> Dictionary:
	return analyze_side(catalog, run, Battle.Side.PLAYER)


static func analyze_side(catalog: UnitCatalog, run: RunLoop, side: int) -> Dictionary:
	## 返回：
	## entries   —— 该 side 场上至少 1 只的羁绊（已激活 > 差 1 > 其他，同级数量多优先）
	## by_habit  —— 全部 9 条（含 0 只）按 id 索引，供技能说明面板查进度
	## all       —— 全部 9 条原始顺序
	## side = Battle.Side.PLAYER 读 run.field_piece(slot)；ENEMY 读
	## run.enemy_field_piece(slot)（本回合预定敌阵，上阵阶段即可读，只读）。
	var battle := Battle.new(catalog)
	if run != null:
		for slot in Board.SLOT_COUNT:
			var piece: Dictionary = _piece_for(run, slot, side)
			var unit_id := str(piece.get("unit_id", ""))
			if unit_id == "" or not catalog.has_unit(unit_id):
				continue
			battle.place(side, slot, unit_id)
	var units_by_habit := _units_by_habit(catalog, run, side)
	var all: Array = []
	var by_habit: Dictionary = {}
	for habit_id in catalog.habit_ids():
		var count := battle.habit_count(side, habit_id)
		var active_tier := battle.active_habit_tier(side, habit_id)
		var entry := _build_entry(
			catalog, habit_id, count, active_tier, units_by_habit.get(habit_id, [])
		)
		all.append(entry)
		by_habit[entry["id"]] = entry
	var entries: Array = []
	for entry in all:
		if int(entry["count"]) > 0:
			entries.append(entry)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _compare_entries(a, b))
	return {"entries": entries, "by_habit": by_habit, "all": all}


static func active_entries(result: Dictionary) -> Array:
	## 战斗条只列已激活（有「效果」的）羁绊；沿用 entries 既有排序。
	var out: Array = []
	for entry in result.get("entries", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if str((entry as Dictionary).get("state", "")) == STATE_ACTIVE:
			out.append(entry)
	return out


static func _piece_for(run: RunLoop, slot: int, side: int) -> Dictionary:
	if side == Battle.Side.ENEMY:
		return run.enemy_field_piece(slot)
	return run.field_piece(slot)


static func _units_by_habit(
	catalog: UnitCatalog, run: RunLoop, side: int = Battle.Side.PLAYER
) -> Dictionary:
	## 携带棋子名单（只做展示；计数仍以 HabitRuntime 的不重复 unit_id 为准）。
	var out: Dictionary = {}
	if run == null:
		return out
	var seen: Array = []
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = _piece_for(run, slot, side)
		var unit_id := str(piece.get("unit_id", ""))
		if unit_id == "" or not catalog.has_unit(unit_id) or seen.has(unit_id):
			continue
		seen.append(unit_id)
		var def: Dictionary = catalog.get_unit(unit_id)
		var star := clampi(int(piece.get("star", 1)), 1, 3)
		var label := "%s★%d" % [RunNames.unit(catalog, unit_id), star]
		for hid in def.get("habits", []):
			var key := str(hid)
			if not out.has(key):
				out[key] = []
			(out[key] as Array).append(label)
	return out


static func _build_entry(
	catalog: UnitCatalog, habit_id: String, count: int, active_tier: int, units: Array
) -> Dictionary:
	var hdef: Dictionary = catalog.get_habit(habit_id)
	## 展示文案走内容覆写（data/i18n/<locale>/content.json）：缺译/默认 zh 回落数据原文，逐字不变。
	var display_name := I18n.content_text(
		"habits", habit_id, "name", str(hdef.get("name", habit_id))
	)
	var display_blurb := I18n.content_text("habits", habit_id, "blurb", str(hdef.get("blurb", "")))
	var tiers: Array = []
	for t in hdef.get("tiers", []):
		if typeof(t) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = t
		var need := int(d.get("count", 0))
		(
			tiers
			. append(
				{
					"count": need,
					"name":
					I18n.content_text(
						"habits", habit_id, "tier%d_name" % need, str(d.get("name", ""))
					),
					"desc":
					I18n.content_text(
						"habits", habit_id, "tier%d_desc" % need, str(d.get("desc", ""))
					),
					"active": active_tier > 0 and need <= active_tier,
				}
			)
		)
	tiers.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return int(a["count"]) < int(b["count"])
	)
	var first_need := 2
	if not tiers.is_empty():
		first_need = int((tiers[0] as Dictionary).get("count", 2))
	var next_tier := 0
	for row in tiers:
		var need := int((row as Dictionary).get("count", 0))
		if need > active_tier:
			next_tier = need
			break
	var state := STATE_IDLE
	if active_tier >= first_need and active_tier > 0:
		state = STATE_ACTIVE
	elif count > 0 and first_need - count == 1:
		state = STATE_NEAR
	return {
		"id": habit_id,
		"name": display_name,
		"blurb": display_blurb,
		"count": count,
		"first_need": first_need,
		"active_tier": active_tier,
		"next_tier": next_tier,
		"state": state,
		"tiers": tiers,
		"units": units,
	}


static func _state_rank(state: String) -> int:
	match state:
		STATE_ACTIVE:
			return 0
		STATE_NEAR:
			return 1
		_:
			return 2


static func _compare_entries(a: Dictionary, b: Dictionary) -> bool:
	var ra := _state_rank(str(a.get("state", STATE_IDLE)))
	var rb := _state_rank(str(b.get("state", STATE_IDLE)))
	if ra != rb:
		return ra < rb
	var ca := int(a.get("count", 0))
	var cb := int(b.get("count", 0))
	if ca != cb:
		return ca > cb
	return str(a.get("id", "")) < str(b.get("id", ""))
