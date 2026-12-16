class_name RosterCatalog
extends RefCounted

## 池子表目录：data/roster/pool_*.json（商店池）与 reserve.json（备用/待做名单）。
## 只读 JSON，不写规则；缓存按文件 id 复用。

const DIR := "res://data/roster"

static var _cache: Dictionary = {}


static func pool_ids(pool_id: String) -> Array:
	return _ids_from(pool_id)


static func reserve_ids() -> Array:
	return _ids_from("reserve")


static func _ids_from(file_id: String) -> Array:
	if _cache.has(file_id):
		return (_cache[file_id] as Array).duplicate()
	var path := DIR.path_join("%s.json" % file_id)
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	var out: Array = []
	if typeof(parsed) == TYPE_DICTIONARY:
		var raw: Variant = (parsed as Dictionary).get("units", [])
		if typeof(raw) == TYPE_ARRAY:
			for entry in raw as Array:
				var unit_id := str(entry)
				if unit_id != "":
					out.append(unit_id)
	_cache[file_id] = out.duplicate()
	return out
