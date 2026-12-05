class_name ComboCatalog
extends RefCounted

## 从 data/combos 加载八个组合定义。纯数据，无节点依赖。

const COMBOS_DIR := "res://data/combos"

var _combos: Dictionary = {}


func load_all() -> void:
	_combos.clear()
	var dir := DirAccess.open(COMBOS_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var parsed := _read_json("%s/%s" % [COMBOS_DIR, file_name])
			if not parsed.is_empty() and parsed.has("id"):
				_combos[str(parsed["id"])] = parsed
		file_name = dir.get_next()
	dir.list_dir_end()


func combo_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in _combos.keys():
		ids.append(str(key))
	ids.sort()
	return ids


func has_combo(combo_id: String) -> bool:
	return _combos.has(combo_id)


func get_combo(combo_id: String) -> Dictionary:
	return _combos.get(combo_id, {}).duplicate(true)


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data
