class_name RunNames
extends RefCounted

## 战场文案用到的名字表：棋子名 / 技能名 / 组合名，一处组装，避免散在 run_demo 里。


static func for_battle(catalog: UnitCatalog) -> Dictionary:
	var out := {}
	for unit_id in RunLoop.lean_unit_ids():
		var def := catalog.get_unit(unit_id)
		var sid := str(def.get("skill_id", ""))
		var skill := catalog.get_skill(sid)
		if not skill.is_empty():
			out[sid] = str(skill.get("name", sid))
		out[unit_id] = unit(catalog, unit_id)
	var combos := ComboCatalog.new()
	combos.load_all()
	for cid in combos.combo_ids():
		out[cid] = str(combos.get_combo(cid).get("name", cid))
	return out


static func unit(catalog: UnitCatalog, unit_id: String) -> String:
	if UnitSprites.LEAN_NAMES.has(unit_id):
		return str(UnitSprites.LEAN_NAMES[unit_id])
	var def := catalog.get_unit(unit_id)
	if def.is_empty():
		return unit_id
	return str(def.get("name", unit_id))


static func skill(names: Dictionary, skill_id: String) -> String:
	return str(names.get(skill_id, skill_id))
