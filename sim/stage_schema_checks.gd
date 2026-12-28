class_name StageSchemaChecks
extends RefCounted

## StageSchema 的校验主体与文件读取原语（原样自 sim/stage_schema.gd 迁出）：validate_stage /
## validate_leader / validate_roster、_run_stage_file_exists 与 _json_files / _parse_json_file /
## _read_json_maybe。全 static、入参只有 Variant/字符串/字典/错误数组、不碰节点树、不反向引用
## StageSchema；空 ctx 的 context() 兜底由宿主的 validate_* 薄委托补好再传入，子校验
## 与 _is_int 走 StageSchemaParts（本文件同名私有薄包装只为让搬迁后的函数体逐字节不变）。

const RUNS_DIR := "res://data/stages/runs"
const SCHEMA_VERSION := 1


## 校验单个关卡对象（负例测试也直接调用这里）。
static func validate_stage(stage: Variant, source: String, ctx: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	if typeof(stage) != TYPE_DICTIONARY:
		errors.append("%s: 顶层必须是对象" % source)
		return errors
	var d: Dictionary = stage
	var units: Dictionary = ctx.get("units", {})
	var events: Dictionary = ctx.get("events", {})
	var roster_ids: Array = ctx.get("roster_ids", [])
	var stem := source.get_file().get_basename()
	if not d.has("schema_version"):
		errors.append("%s: 缺少 schema_version" % source)
	elif not _is_int(d["schema_version"]) or int(d["schema_version"]) != SCHEMA_VERSION:
		errors.append(
			"%s: schema_version=%s 不支持（当前 %d）" % [source, str(d["schema_version"]), SCHEMA_VERSION]
		)
	for key in ["id", "name", "order", "unit_pool", "rounds", "clear"]:
		if not d.has(key):
			errors.append("%s: 缺少必填字段 %s" % [source, key])
	var stage_id := str(d.get("id", ""))
	if stage_id == "":
		errors.append("%s: id 不能为空" % source)
	elif stem != "" and stage_id != stem:
		errors.append("%s: id=%s 必须与文件名一致" % [source, stage_id])
	var name_raw: Variant = d.get("name", "")
	if typeof(name_raw) != TYPE_STRING or str(name_raw).strip_edges() == "":
		errors.append("%s: name 必须是非空字符串" % source)
	if d.has("order"):
		if not _is_int(d["order"]) or int(d["order"]) <= 0:
			errors.append("%s: order 必须是正整数" % source)
	if d.has("unit_pool"):
		var pool_raw: Variant = d["unit_pool"]
		if typeof(pool_raw) != TYPE_STRING or str(pool_raw) == "":
			errors.append("%s: unit_pool 必须是非空字符串" % source)
		elif not roster_ids.has(str(pool_raw)):
			errors.append(
				"%s: unit_pool=%s 不存在 data/roster/%s.json" % [source, str(pool_raw), str(pool_raw)]
			)
	if d.has("hard"):
		if typeof(d["hard"]) != TYPE_BOOL:
			errors.append("%s: hard 必须是布尔值（困难关标 true）" % source)
	if d.has("unlock_after"):
		var after_raw: Variant = d["unlock_after"]
		if typeof(after_raw) != TYPE_STRING or str(after_raw).strip_edges() == "":
			errors.append("%s: unlock_after 必须是非空关卡 id" % source)
		else:
			var after_id := str(after_raw)
			if after_id == stage_id:
				errors.append("%s: unlock_after 不能指向自己" % source)
			elif not _run_stage_file_exists(after_id):
				errors.append("%s: unlock_after=%s 不存在于 runs/" % [source, after_id])
	if d.has("economy"):
		_validate_economy(d["economy"], source, errors)
	if d.has("events"):
		_validate_events(d["events"], source, events, errors)
	if d.has("rounds"):
		_validate_rounds(d["rounds"], source, units, errors)
	if d.has("modifier"):
		var modifier_round_count := 0
		var raw_stage_rounds: Variant = d.get("rounds", [])
		if typeof(raw_stage_rounds) == TYPE_ARRAY:
			modifier_round_count = (raw_stage_rounds as Array).size()
		StageSchemaParts._validate_modifier(d["modifier"], source, errors, modifier_round_count)
	if d.has("clear"):
		var clear_raw: Variant = d["clear"]
		if typeof(clear_raw) != TYPE_DICTIONARY:
			errors.append("%s: clear 必须是对象" % source)
		else:
			var clear: Dictionary = clear_raw
			if str(clear.get("type", "")) != "win_all_rounds":
				errors.append(
					(
						"%s: clear.type=%s 不支持（v1 只允许 win_all_rounds）"
						% [source, str(clear.get("type", ""))]
					)
				)
			for key in clear.keys():
				if str(key) != "type":
					errors.append("%s: clear.%s 不支持（v1 只允许 type）" % [source, str(key)])
	if d.has("rewards"):
		_validate_rewards(d["rewards"], source, errors)
	return errors


## 校验单个带队人对象（stages[] 存在时做 at_round ≤ 最长关长度 跨文件校验）。
static func validate_leader(leader: Variant, source: String, ctx: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	if typeof(leader) != TYPE_DICTIONARY:
		errors.append("%s: 顶层必须是对象" % source)
		return errors
	var d: Dictionary = leader
	var units: Dictionary = ctx.get("units", {})
	var stem := source.get_file().get_basename()
	if (
		d.has("schema_version")
		and (not _is_int(d["schema_version"]) or int(d["schema_version"]) != 1)
	):
		errors.append("%s: schema_version 不支持（当前 1）" % source)
	var leader_id := str(d.get("id", ""))
	if leader_id == "":
		errors.append("%s: 缺少 id" % source)
	elif stem != "" and leader_id != stem:
		errors.append("%s: id=%s 必须与文件名一致" % [source, leader_id])
	for key in ["name", "starter_unit_id", "starter_name", "passive", "passive_id"]:
		var value: Variant = d.get(key, "")
		if typeof(value) != TYPE_STRING or str(value).strip_edges() == "":
			errors.append("%s: 缺少必填字段 %s" % [source, key])
	var starter_id := str(d.get("starter_unit_id", ""))
	if starter_id != "":
		if not units.has(starter_id):
			errors.append("%s: starter_unit_id=%s 不存在于 data/units" % [source, starter_id])
		else:
			var unit_def: Dictionary = units[starter_id]
			var want_name := str(unit_def.get("name", ""))
			if str(d.get("starter_name", "")) != want_name:
				errors.append(
					(
						"%s: starter_name=%s 必须等于 %s 的 name=%s"
						% [source, str(d.get("starter_name", "")), starter_id, want_name]
					)
				)
	if d.has("stages"):
		_validate_leader_stages(d, source, ctx, errors)
	return errors


## 校验单个池文件（pool_*.json / reserve.json）。
static func validate_roster(roster: Variant, source: String, ctx: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	if typeof(roster) != TYPE_DICTIONARY:
		errors.append("%s: 顶层必须是对象" % source)
		return errors
	var d: Dictionary = roster
	var units: Dictionary = ctx.get("units", {})
	var stem := source.get_file().get_basename()
	var roster_id := str(d.get("id", ""))
	if roster_id == "":
		errors.append("%s: 缺少 id" % source)
	elif stem != "" and roster_id != stem:
		errors.append("%s: id=%s 必须与文件名一致" % [source, roster_id])
	var ids: Array = []
	var raw_units: Variant = d.get("units", null)
	if typeof(raw_units) != TYPE_ARRAY or (raw_units as Array).is_empty():
		errors.append("%s: units 必须是非空数组" % source)
	else:
		var seen := {}
		var unit_list: Array = raw_units
		for i in unit_list.size():
			var entry: Variant = unit_list[i]
			if typeof(entry) != TYPE_STRING or str(entry) == "":
				errors.append("%s: units[%d] 必须是棋子 id 字符串" % [source, i])
				continue
			var unit_id := str(entry)
			if seen.has(unit_id):
				errors.append("%s: units[%d]=%s 重复" % [source, i, unit_id])
			seen[unit_id] = true
			ids.append(unit_id)
			if roster_id != "reserve" and not units.has(unit_id):
				errors.append("%s: units[%d]=%s 不存在于 data/units" % [source, i, unit_id])
	if d.has("mix"):
		_validate_roster_mix(d["mix"], source, ids, units, errors)
	return errors


static func _run_stage_file_exists(stage_id: String) -> bool:
	if stage_id == "" or stage_id.find("/") >= 0 or stage_id.find("..") >= 0:
		return false
	return FileAccess.file_exists(RUNS_DIR.path_join("%s.json" % stage_id))


static func _json_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			out.append(file_name)
		file_name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


static func _parse_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


static func _read_json_maybe(path: String, label: String, errors: Array[String]) -> Variant:
	if not FileAccess.file_exists(path):
		errors.append("%s: 文件不存在" % label)
		return null
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("%s: JSON 解析失败（第 %d 行）" % [label, json.get_error_line()])
		return null
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: 顶层必须是对象" % label)
		return null
	return json.data


static func _validate_economy(raw: Variant, source: String, errors: Array[String]) -> void:
	StageSchemaParts._validate_economy(raw, source, errors)


static func _validate_events(
	raw: Variant, source: String, events: Dictionary, errors: Array[String]
) -> void:
	StageSchemaParts._validate_events(raw, source, events, errors)


static func _validate_rounds(
	raw: Variant, source: String, units: Dictionary, errors: Array[String]
) -> void:
	StageSchemaParts._validate_rounds(raw, source, units, errors)


static func _validate_round_enemy(
	raw: Variant, source: String, round_path: String, units: Dictionary, errors: Array[String]
) -> void:
	StageSchemaParts._validate_round_enemy(raw, source, round_path, units, errors)


static func _validate_weights(
	raw: Variant, source: String, round_path: String, errors: Array[String]
) -> void:
	StageSchemaParts._validate_weights(raw, source, round_path, errors)


static func _validate_rewards(raw: Variant, source: String, errors: Array[String]) -> void:
	StageSchemaParts._validate_rewards(raw, source, errors)


static func _validate_leader_stages(
	d: Dictionary, source: String, ctx: Dictionary, errors: Array[String]
) -> void:
	StageSchemaParts._validate_leader_stages(d, source, ctx, errors)


static func _validate_roster_mix(
	raw: Variant, source: String, ids: Array, units: Dictionary, errors: Array[String]
) -> void:
	StageSchemaParts._validate_roster_mix(raw, source, ids, units, errors)


static func _check_combo_refs(
	stage: Dictionary, source: String, ctx: Dictionary, errors: Array[String]
) -> void:
	StageSchemaParts._check_combo_refs(stage, source, ctx, errors)


static func _is_int(value: Variant) -> bool:
	return StageSchemaParts._is_int(value)
