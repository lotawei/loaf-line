class_name ShopEventCatalog
extends RefCounted

## 商店事件数据目录。只读 JSON，不写规则副作用。

const DIR := "res://data/events"
const ACCEPT_COST := 1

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
				var event_id := str(d.get("id", ""))
				if event_id != "":
					_by_id[event_id] = d
					_ids.append(event_id)
		file_name = dir.get_next()
	_ids.sort()


func all_ids() -> Array[String]:
	return _ids.duplicate()


func get_event(event_id: String) -> Dictionary:
	return (_by_id.get(event_id, {}) as Dictionary).duplicate(true)


func pick_random(rng: RandomNumberGenerator) -> Dictionary:
	if _ids.is_empty():
		return {}
	var event_id: String = _ids[rng.randi_range(0, _ids.size() - 1)]
	return get_event(event_id)
