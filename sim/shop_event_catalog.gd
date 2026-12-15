class_name ShopEventCatalog
extends RefCounted

## 商店事件数据目录。只读 JSON，不写规则副作用。

const DIR := "res://data/events"
const ACCEPT_COST := 1

var _by_id: Dictionary = {}
var _ids: Array[String] = []
var _enabled_ids: Array[String] = []


func load_all() -> void:
	_by_id.clear()
	_ids.clear()
	_enabled_ids.clear()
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
					if bool(d.get("enabled", false)):
						_enabled_ids.append(event_id)
		file_name = dir.get_next()
	_ids.sort()
	_enabled_ids.sort()


func all_ids() -> Array[String]:
	return _ids.duplicate()


func enabled_ids() -> Array[String]:
	## 可被回合抽取的事件；数据里 enabled:false 的仅保留定义，不进池。
	return _enabled_ids.duplicate()


func get_event(event_id: String) -> Dictionary:
	return (_by_id.get(event_id, {}) as Dictionary).duplicate(true)


func pick_random(rng: RandomNumberGenerator) -> Dictionary:
	if _enabled_ids.is_empty():
		return {}
	var event_id: String = _enabled_ids[rng.randi_range(0, _enabled_ids.size() - 1)]
	return get_event(event_id)
