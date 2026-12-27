class_name StageSchema
extends RefCounted

## 唯一关卡数据校验器：返回可读错误列表，不抛异常（校验主体在 StageSchemaChecks）。
## StageCatalog.load_run_stage() 与 scripts/validate_stage_data.gd 都走这里。

const STAGES_DIR := "res://data/stages"
const RUNS_DIR := "res://data/stages/runs"
const RUNS_INDEX_FILE := "res://data/stages/runs/index.json"
const ROSTER_DIR := "res://data/roster"
const UNITS_DIR := "res://data/units"
const EVENTS_DIR := "res://data/events"
const LEADERS_DIR := "res://data/leaders"

const ECONOMY_OVERRIDE_KEYS := StageSchemaParts.ECONOMY_OVERRIDE_KEYS
const FORBIDDEN_OVERRIDE_KEYS := StageSchemaParts.FORBIDDEN_OVERRIDE_KEYS

static var _cached_context: Dictionary = {}


## 全量数据校验：index / 每关 / 每带队人 / 每个池文件 / 组合关 unit 引用。
static func validate_all() -> Array[String]:
	var errors: Array[String] = []
	var ctx := context(true)
	var index_raw: Variant = _read_json_maybe(RUNS_INDEX_FILE, "runs/index.json", errors)
	var listed: Array = []
	if typeof(index_raw) == TYPE_DICTIONARY:
		var raw_stages: Variant = (index_raw as Dictionary).get("stages", null)
		if typeof(raw_stages) != TYPE_ARRAY:
			errors.append("runs/index.json: stages 必须是数组")
		else:
			for entry in raw_stages as Array:
				var stage_id := str(entry)
				if stage_id == "":
					errors.append("runs/index.json: stage id 不能为空")
				elif stage_id in listed:
					errors.append("runs/index.json: stage %s 重复" % stage_id)
				else:
					listed.append(stage_id)
	var seen_orders := {}
	var last_order := 0
	for stage_id in listed:
		var file_name := "%s.json" % str(stage_id)
		var stage_raw: Variant = _read_json_maybe(
			RUNS_DIR.path_join(file_name), "runs/" + file_name, errors
		)
		if typeof(stage_raw) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = stage_raw
		errors.append_array(validate_stage(stage, file_name, ctx))
		var order_raw: Variant = stage.get("order", null)
		if _is_int(order_raw):
			var order := int(order_raw)
			if order <= last_order:
				errors.append("runs/index.json: %s order=%d 必须按 index 顺序递增" % [file_name, order])
			if seen_orders.has(order):
				errors.append("runs/index.json: order=%d 重复（%s）" % [order, file_name])
			seen_orders[order] = true
			last_order = maxi(last_order, order)
	for file_name in _json_files(RUNS_DIR):
		if file_name == "index.json":
			continue
		if file_name.get_basename() not in listed:
			errors.append("runs/%s: 不在 runs/index.json 里" % file_name)
	for file_name in _json_files(LEADERS_DIR):
		var leader_raw: Variant = _read_json_maybe(
			LEADERS_DIR.path_join(file_name), file_name, errors
		)
		if typeof(leader_raw) == TYPE_DICTIONARY:
			errors.append_array(validate_leader(leader_raw, file_name, ctx))
	for file_name in _json_files(ROSTER_DIR):
		var roster_raw: Variant = _read_json_maybe(
			ROSTER_DIR.path_join(file_name), file_name, errors
		)
		if typeof(roster_raw) == TYPE_DICTIONARY:
			errors.append_array(validate_roster(roster_raw, file_name, ctx))
	for file_name in _json_files(STAGES_DIR):
		var combo_raw: Variant = _read_json_maybe(
			STAGES_DIR.path_join(file_name), file_name, errors
		)
		if typeof(combo_raw) != TYPE_DICTIONARY:
			continue
		var combo: Dictionary = combo_raw
		if combo.has("id"):
			_check_combo_refs(combo, file_name, ctx, errors)
	return errors


## 校验上下文：units / events / roster 文件名 / 最长关卡回合数。
static func context(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _cached_context.is_empty():
		return _cached_context
	var units: Dictionary = {}
	for file_name in _json_files(UNITS_DIR):
		var unit_raw: Variant = _parse_json_file(UNITS_DIR.path_join(file_name))
		if typeof(unit_raw) == TYPE_DICTIONARY:
			var unit: Dictionary = unit_raw
			var unit_id := str(unit.get("id", ""))
			if unit_id != "":
				units[unit_id] = unit
	var events: Dictionary = {}
	for file_name in _json_files(EVENTS_DIR):
		var event_raw: Variant = _parse_json_file(EVENTS_DIR.path_join(file_name))
		if typeof(event_raw) == TYPE_DICTIONARY:
			var event_data: Dictionary = event_raw
			var event_id := str(event_data.get("id", ""))
			if event_id != "":
				events[event_id] = bool(event_data.get("enabled", false))
	var roster_ids: Array[String] = []
	for file_name in _json_files(ROSTER_DIR):
		roster_ids.append(file_name.get_basename())
	roster_ids.sort()
	var max_rounds := 0
	for file_name in _json_files(RUNS_DIR):
		if file_name == "index.json":
			continue
		var stage_raw: Variant = _parse_json_file(RUNS_DIR.path_join(file_name))
		if typeof(stage_raw) == TYPE_DICTIONARY:
			var raw_rounds: Variant = (stage_raw as Dictionary).get("rounds", [])
			if typeof(raw_rounds) == TYPE_ARRAY:
				max_rounds = maxi(max_rounds, (raw_rounds as Array).size())
	_cached_context = {
		"units": units,
		"events": events,
		"roster_ids": roster_ids,
		"max_rounds": max_rounds,
	}
	return _cached_context


## 校验单个关卡对象（负例测试也直接调用这里）；空 ctx 由这里补 context() 再交 StageSchemaChecks。
static func validate_stage(stage: Variant, source: String, ctx: Dictionary = {}) -> Array[String]:
	return StageSchemaChecks.validate_stage(stage, source, context() if ctx.is_empty() else ctx)


## 校验单个带队人对象（stages[] 存在时做 at_round ≤ 最长关长度 跨文件校验）。
static func validate_leader(leader: Variant, source: String, ctx: Dictionary = {}) -> Array[String]:
	return StageSchemaChecks.validate_leader(leader, source, context() if ctx.is_empty() else ctx)


## 校验单个池文件（pool_*.json / reserve.json）。
static func validate_roster(roster: Variant, source: String, ctx: Dictionary = {}) -> Array[String]:
	return StageSchemaChecks.validate_roster(roster, source, context() if ctx.is_empty() else ctx)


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


static func _json_files(dir_path: String) -> Array[String]:
	return StageSchemaChecks._json_files(dir_path)


static func _parse_json_file(path: String) -> Variant:
	return StageSchemaChecks._parse_json_file(path)


static func _read_json_maybe(path: String, label: String, errors: Array[String]) -> Variant:
	return StageSchemaChecks._read_json_maybe(path, label, errors)
