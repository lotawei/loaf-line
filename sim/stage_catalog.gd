class_name StageCatalog
extends RefCounted

## 从 data/stages 加载组合测试关。纯数据，无节点依赖。

const STAGES_DIR := "res://data/stages"

var _stages: Dictionary = {}


func load_all() -> void:
	_stages.clear()
	var dir := DirAccess.open(STAGES_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var parsed := _read_json("%s/%s" % [STAGES_DIR, file_name])
			if not parsed.is_empty() and parsed.has("id"):
				_stages[str(parsed["id"])] = parsed
		file_name = dir.get_next()
	dir.list_dir_end()


func stage_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in _stages.keys():
		ids.append(str(key))
	ids.sort()
	return ids


func has_stage(stage_id: String) -> bool:
	return _stages.has(stage_id)


func get_stage(stage_id: String) -> Dictionary:
	return _stages.get(stage_id, {}).duplicate(true)


func apply_to_battle(battle: Battle, stage_id: String) -> void:
	var stage := get_stage(stage_id)
	assert(not stage.is_empty(), "unknown stage %s" % stage_id)
	_place_side(battle, Battle.Side.PLAYER, stage.get("player", []))
	_place_side(battle, Battle.Side.ENEMY, stage.get("enemy", []))


func slot_from_name(slot_name: String) -> int:
	match slot_name:
		"front_left":
			return Board.Slot.FRONT_LEFT
		"front_right":
			return Board.Slot.FRONT_RIGHT
		"back_left":
			return Board.Slot.BACK_LEFT
		"back_middle":
			return Board.Slot.BACK_MIDDLE
		"back_right":
			return Board.Slot.BACK_RIGHT
		_:
			return -1


func _place_side(battle: Battle, side: int, entries: Array) -> void:
	for entry in entries:
		var slot := slot_from_name(str(entry.get("slot", "")))
		var unit_id := str(entry.get("unit_id", ""))
		assert(slot >= 0, "invalid slot in stage")
		var hp_override := -1
		if entry.has("hp"):
			hp_override = int(entry["hp"])
		battle.place(side, slot, unit_id, hp_override)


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
