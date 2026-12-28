class_name I18nCoverageExtras
extends RefCounted
const DATA_DIR := "res://data/"


static func _add(out: Array, kind: String, id: String, field: String) -> void:
	if id == "" or field == "":
		return
	out.append({"kind": kind, "id": id, "field": field})


static func _json(path: String) -> Dictionary:
	if not GameAssets.exists(path):
		return {}
	return GameAssets.json(path)


static func _collect_leaders(out: Array) -> void:
	for leader_id in _json_ids(DATA_DIR + "leaders"):
		var doc := _json(DATA_DIR + "leaders/" + leader_id + ".json")
		for field in ["name", "passive"]:
			if doc.has(field):
				_add(out, "leaders", leader_id, field)
		var stages: Variant = doc.get("stages", [])
		if typeof(stages) != TYPE_ARRAY:
			continue
		for pos in (stages as Array).size():
			var raw: Variant = (stages as Array)[pos]
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var st: Dictionary = raw
			var index := int(st.get("index", pos + 1))
			for field in ["name", "text"]:
				if st.has(field):
					_add(out, "leaders", leader_id, "stage%d_%s" % [index, field])


static func _collect_tutorial(out: Array) -> void:
	var doc := _json(DATA_DIR + "ui/tutorial.json")
	var steps: Variant = doc.get("steps", [])
	if typeof(steps) != TYPE_ARRAY:
		return
	for raw in steps:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var step: Dictionary = raw
		var step_id := str(step.get("id", ""))
		if step_id == "":
			continue
		for field in ["kicker", "text", "hint"]:
			if step.has(field):
				_add(out, "tutorial", step_id, field)
		var stages: Variant = step.get("stages", null)
		if typeof(stages) != TYPE_DICTIONARY:
			continue
		var keys: Array = (stages as Dictionary).keys()
		keys.sort()
		for key in keys:
			var sub: Variant = (stages as Dictionary)[key]
			if typeof(sub) != TYPE_DICTIONARY:
				continue
			var sub_id := "%s.%s" % [step_id, str(key)]
			for field in ["kicker", "text", "hint"]:
				if (sub as Dictionary).has(field):
					_add(out, "tutorial", sub_id, field)


static func _collect_meta_and_daily(out: Array) -> void:
	var unlocks := _json(DATA_DIR + "meta/unlocks.json")
	var entries: Variant = unlocks.get("entries", [])
	if typeof(entries) == TYPE_ARRAY:
		for raw in entries:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var entry_id := str((raw as Dictionary).get("id", ""))
			for field in ["title", "body"]:
				if (raw as Dictionary).has(field):
					_add(out, "meta", entry_id, field)
	var daily := _json(DATA_DIR + "daily/daily.json")
	var daily_id := str(daily.get("id", ""))
	if daily.has("title"):
		_add(out, "daily", daily_id, "title")


static func _json_ids(dir_path: String) -> Array:
	## 目录下所有 *.json 的 doc.id（缺 id 时用文件名），按字典序。
	var out: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var doc := _json(dir_path.path_join(file_name))
			var id := str(doc.get("id", ""))
			if id == "":
				id = file_name.get_basename()
			if id != "" and not out.has(id):
				out.append(id)
		file_name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out
