class_name RollModifierFactory
extends RefCounted

## data/roll_modifiers/*.json -> RollModifier 实例的通用数据驱动工厂。
## 校验失败一律不崩溃：from_dict 返回 {"modifier": null, "error": ...}，load_dir 收集 errors。

const DEFAULT_DIR := "res://data/roll_modifiers"


static func from_dict(raw: Dictionary, pool_ids: Array, catalog: UnitCatalog) -> Dictionary:
	var modifier_id := str(raw.get("id", ""))
	var kind := str(raw.get("type", ""))
	if modifier_id == "":
		return {"modifier": null, "error": "缺少 id"}
	if kind == "":
		return {"modifier": null, "error": "缺少 type"}
	var raw_params: Variant = raw.get("params", {})
	if typeof(raw_params) != TYPE_DICTIONARY:
		return {"modifier": null, "error": "params 必须是对象"}
	var params: Dictionary = raw_params
	var effective_pool: Array = pool_ids.duplicate()
	if params.has("pool"):
		var pool_name := str(params.get("pool", ""))
		var loaded := RosterCatalog.pool_ids(pool_name)
		if loaded.is_empty():
			return {"modifier": null, "error": "未知 pool: %s" % pool_name}
		if effective_pool.is_empty():
			effective_pool = loaded
	var modifier: RollModifier = null
	match kind:
		"force_unit":
			modifier = ForceUnitModifier.new(
				str(params.get("unit_id", "")),
				int(params.get("slot", -1)),
				int(params.get("count", 1))
			)
		"unit_rate_up":
			var entries: Dictionary = {}
			var raw_units: Variant = params.get("units", {})
			if typeof(raw_units) == TYPE_DICTIONARY:
				for key in (raw_units as Dictionary).keys():
					entries[str(key)] = float((raw_units as Dictionary)[key])
			var single_unit := str(params.get("unit_id", ""))
			if single_unit != "":
				entries[single_unit] = float(params.get("multiplier", 1.0))
			modifier = UnitRateUpModifier.new("", 1.0, entries)
		"rarity_bias":
			var table: Dictionary = {}
			var raw_rarities: Variant = params.get("rarities", {})
			if typeof(raw_rarities) == TYPE_DICTIONARY:
				for key in (raw_rarities as Dictionary).keys():
					table[str(key)] = float((raw_rarities as Dictionary)[key])
			var single_rarity := str(params.get("rarity", ""))
			if single_rarity != "":
				table[single_rarity] = float(params.get("multiplier", 1.0))
			modifier = RarityBiasModifier.new("", 1.0, table)
		_:
			return {"modifier": null, "error": "未知 type: %s" % kind}
	var error := modifier.validate(effective_pool, catalog)
	if error != "":
		return {"modifier": null, "error": error}
	modifier.set_config_id(modifier_id)
	modifier.set_note(str(raw.get("note", "")))
	return {"modifier": modifier, "error": ""}


static func load_dir(dir_path: String, pool_ids: Array, catalog: UnitCatalog) -> Dictionary:
	var modifiers: Array = []
	var errors: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		errors.append("目录不存在: %s" % dir_path)
		return {"modifiers": modifiers, "errors": errors}
	var names: Array = []
	for file_name in dir.get_files():
		if str(file_name).ends_with(".json"):
			names.append(str(file_name))
	names.sort()
	for name in names:
		var path := dir_path.path_join(str(name))
		if not GameAssets.exists(path):
			errors.append("%s: 不是 JSON 对象" % str(name))
			continue
		var parsed := GameAssets.json(path)
		if parsed.is_empty():
			errors.append("%s: 不是 JSON 对象" % str(name))
			continue
		var built := from_dict(parsed, pool_ids, catalog)
		if built["modifier"] == null:
			errors.append("%s: %s" % [str(name), str(built["error"])])
		else:
			modifiers.append(built["modifier"])
	return {"modifiers": modifiers, "errors": errors}
