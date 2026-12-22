class_name RosterCatalog
extends RefCounted

## 池子表目录：data/roster/pool_*.json（商店池）与 reserve.json（备用/待做名单）。
## 只读 JSON，不写规则；读取走 GameAssets.json 缓存（改盘后显式 GameAssets.clear_cache()）。

const DIR := "res://data/roster"


static func pool_ids(pool_id: String) -> Array:
	return _ids_from(pool_id)


static func reserve_ids() -> Array:
	return _ids_from("reserve")


static func _ids_from(file_id: String) -> Array:
	## 走 GameAssets.json 缓存（改盘后显式 GameAssets.clear_cache() 重读）；缺失文件返回 [] 不报错。
	var path := DIR.path_join("%s.json" % file_id)
	if not GameAssets.exists(path):
		return []
	var parsed := GameAssets.json(path)
	var out: Array = []
	var raw: Variant = parsed.get("units", [])
	if typeof(raw) == TYPE_ARRAY:
		for entry in raw as Array:
			var unit_id := str(entry)
			if unit_id != "":
				out.append(unit_id)
	return out
