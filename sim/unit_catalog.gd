class_name UnitCatalog
extends RefCounted

## 从 data/units、data/skills、data/habits 加载定义。纯数据，无节点依赖。

const UNITS_DIR := "res://data/units"
const SKILLS_DIR := "res://data/skills"
const HABITS_DIR := "res://data/habits"

var _units: Dictionary = {}
var _skills: Dictionary = {}
var _habits: Dictionary = {}


func load_all() -> void:
	_units.clear()
	_skills.clear()
	_habits.clear()
	_load_json_dir(UNITS_DIR, _units)
	_load_json_dir(SKILLS_DIR, _skills)
	_load_json_dir(HABITS_DIR, _habits)


func unit_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in _units.keys():
		ids.append(str(key))
	ids.sort()
	return ids


func has_unit(unit_id: String) -> bool:
	return _units.has(unit_id)


func get_unit(unit_id: String) -> Dictionary:
	return _units.get(unit_id, {}).duplicate(true)


func has_skill(skill_id: String) -> bool:
	return _skills.has(skill_id)


func get_skill(skill_id: String) -> Dictionary:
	return _skills.get(skill_id, {}).duplicate(true)


func get_skill_for_star(skill_id: String, star: int) -> Dictionary:
	## 按星级合并 by_star 改模；不为单只角色写死分支。
	## 顶层 = 1★（也是未改动档）；by_star["2"] / by_star["3"] 逐字段覆盖，缺档原样返回。
	var base := get_skill(skill_id)
	if base.is_empty():
		return {}
	var by_star: Variant = base.get("by_star", {})
	var out := base.duplicate(true)
	if typeof(by_star) == TYPE_DICTIONARY:
		var key := str(clampi(star, 1, 3))
		var morph: Variant = (by_star as Dictionary).get(key, null)
		if typeof(morph) == TYPE_DICTIONARY:
			for field in (morph as Dictionary).keys():
				if str(field) == "by_star":
					continue
				out[field] = (morph as Dictionary)[field]
	out.erase("by_star")
	## 运行时星级随合并后的技能定义走：Combatant.setup 读它记录 star，不碰 RunLoop。
	out["star"] = clampi(star, 1, 3)
	return out


func habit_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in _habits.keys():
		ids.append(str(key))
	ids.sort()
	return ids


func has_habit(habit_id: String) -> bool:
	return _habits.has(habit_id)


func get_habit(habit_id: String) -> Dictionary:
	return _habits.get(habit_id, {}).duplicate(true)


func _load_json_dir(dir_path: String, into: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var path := "%s/%s" % [dir_path, file_name]
			var parsed := _read_json(path)
			if not parsed.is_empty() and parsed.has("id"):
				into[str(parsed["id"])] = _normalize_def(parsed)
		file_name = dir.get_next()
	dir.list_dir_end()


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		return {}
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data


func _normalize_def(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	if out.has("atk"):
		out["atk"] = int(out["atk"])
	if out.has("hp"):
		out["hp"] = int(out["hp"])
	return out
