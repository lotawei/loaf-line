class_name ItemCatalog
extends RefCounted

## 零食 / 纸箱接口。只读 JSON，不做完整饰品系统。

const DIR := "res://data/items"

var _by_id: Dictionary = {}
var _ids: Array[String] = []


func load_all() -> void:
	_by_id.clear()
	_ids.clear()
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var path := DIR.path_join(file_name)
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if typeof(parsed) == TYPE_DICTIONARY:
				var d: Dictionary = parsed
				var item_id := str(d.get("id", ""))
				if item_id != "":
					_by_id[item_id] = d
					_ids.append(item_id)
		file_name = dir.get_next()
	_ids.sort()


func all_ids() -> Array[String]:
	return _ids.duplicate()


func get_item(item_id: String) -> Dictionary:
	return (_by_id.get(item_id, {}) as Dictionary).duplicate(true)


func is_snack(item_id: String) -> bool:
	return str(get_item(item_id).get("kind", "")) == "snack"
