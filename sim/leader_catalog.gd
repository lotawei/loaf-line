class_name LeaderCatalog
extends RefCounted

## 带队人表。只读 JSON；规则由 RunLoop / RunMemory 解释。

const DIR := "res://data/leaders"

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
				var leader_id := str(d.get("id", ""))
				if leader_id != "":
					_by_id[leader_id] = d
					_ids.append(leader_id)
		file_name = dir.get_next()
	_ids.sort()


func all_ids() -> Array[String]:
	return _ids.duplicate()


func get_leader(leader_id: String) -> Dictionary:
	return (_by_id.get(leader_id, {}) as Dictionary).duplicate(true)


func has_leader(leader_id: String) -> bool:
	return _by_id.has(leader_id)
