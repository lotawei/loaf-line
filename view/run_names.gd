class_name RunNames
extends RefCounted

## 战场文案用到的名字表：棋子名 / 技能名 / 组合名，一处组装，避免散在 run_demo 里。
## 组装一次后按 catalog 缓存（每场战斗/每个事件都重建会白吃 0.5~1ms）。
static var _battle_cache: Dictionary = {}
static var _battle_cache_catalog: UnitCatalog = null
static var _battle_cache_locale: String = ""


static func for_battle(catalog: UnitCatalog) -> Dictionary:
	if (
		catalog != null
		and _battle_cache_catalog == catalog
		and _battle_cache_locale == I18n.locale()
		and not _battle_cache.is_empty()
	):
		return _battle_cache
	var out := {}
	for unit_id in RunLoop.lean_unit_ids():
		var def := catalog.get_unit(unit_id)
		var sid := str(def.get("skill_id", ""))
		var skill := catalog.get_skill(sid)
		if not skill.is_empty():
			out[sid] = I18n.content_text("skills", sid, "name", str(skill.get("name", sid)))
		out[unit_id] = unit(catalog, unit_id)
	var combos := ComboCatalog.new()
	combos.load_all()
	for cid in combos.combo_ids():
		var raw_combo := str(combos.get_combo(cid).get("name", cid))
		out[cid] = I18n.content_text("combos", cid, "name", raw_combo)
	_battle_cache = out
	_battle_cache_catalog = catalog
	_battle_cache_locale = I18n.locale()
	return out


static func clear_cache() -> void:
	_battle_cache = {}
	_battle_cache_catalog = null
	_battle_cache_locale = ""


static func unit(catalog: UnitCatalog, unit_id: String) -> String:
	var raw := unit_id
	if UnitSprites.LEAN_NAMES.has(unit_id):
		raw = str(UnitSprites.LEAN_NAMES[unit_id])
	else:
		var def := catalog.get_unit(unit_id)
		if not def.is_empty():
			raw = str(def.get("name", unit_id))
	return I18n.content_text("units", unit_id, "name", raw)


static func skill(names: Dictionary, skill_id: String) -> String:
	return str(names.get(skill_id, skill_id))
