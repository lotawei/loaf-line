class_name StageSchema
extends RefCounted

## 唯一关卡数据校验器：返回可读错误列表，不抛异常。
## 覆盖 data/stages/runs/*.json、runs/index.json、data/leaders/*.json、data/roster/*.json
## 与 data/stages/combo_*.json 的引用完整性。StageCatalog.load_run_stage() 与
## scripts/validate_stage_data.gd 都走这里；Python 侧不另写一套语义不同的规则。

const STAGES_DIR := "res://data/stages"
const RUNS_DIR := "res://data/stages/runs"
const RUNS_INDEX_FILE := "res://data/stages/runs/index.json"
const ROSTER_DIR := "res://data/roster"
const UNITS_DIR := "res://data/units"
const EVENTS_DIR := "res://data/events"
const LEADERS_DIR := "res://data/leaders"
const SCHEMA_VERSION := 1

const ECONOMY_OVERRIDE_KEYS := [
	"starting_gold",
	"gold_per_round",
	"gold_per_win",
	"starting_hearts",
	"reroll_cost",
	"interest_per_stack",
	"interest_cap",
	"sell_refund_floor",
]
const FORBIDDEN_OVERRIDE_KEYS := [
	"wins_to_clear",
	"shop_slot_count",
	"bench_slot_count",
	"rarity_price",
]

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


## 校验单个关卡对象（负例测试也直接调用这里）。
static func validate_stage(stage: Variant, source: String, ctx: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	if typeof(stage) != TYPE_DICTIONARY:
		errors.append("%s: 顶层必须是对象" % source)
		return errors
	var d: Dictionary = stage
	if ctx.is_empty():
		ctx = context()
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
	if ctx.is_empty():
		ctx = context()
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
	if ctx.is_empty():
		ctx = context()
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


static func _validate_economy(raw: Variant, source: String, errors: Array[String]) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: economy 必须是对象" % source)
		return
	var economy: Dictionary = raw
	for key in economy.keys():
		if str(key) != "overrides":
			errors.append("%s: economy.%s 不是允许的字段（只有 overrides）" % [source, str(key)])
	if not economy.has("overrides"):
		return
	var raw_overrides: Variant = economy["overrides"]
	if typeof(raw_overrides) != TYPE_DICTIONARY:
		errors.append("%s: economy.overrides 必须是对象" % source)
		return
	var overrides: Dictionary = raw_overrides
	for key in overrides.keys():
		var k := str(key)
		var path := "economy.overrides.%s" % k
		if k in FORBIDDEN_OVERRIDE_KEYS:
			errors.append("%s: %s 禁止按关覆盖（关长度由 rounds.length 决定；UI 布局与全局价格表不随关变）" % [source, path])
		elif not (k in ECONOMY_OVERRIDE_KEYS):
			errors.append("%s: %s 不在白名单" % [source, path])
		elif not _is_int(overrides[key]):
			errors.append("%s: %s 必须是整数" % [source, path])
		elif k == "starting_hearts" and int(overrides[key]) < 1:
			errors.append("%s: %s 必须 >= 1" % [source, path])
		elif int(overrides[key]) < 0:
			errors.append("%s: %s 必须 >= 0" % [source, path])


static func _validate_events(
	raw: Variant, source: String, events: Dictionary, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: events 必须是对象" % source)
		return
	var data: Dictionary = raw
	for key in data.keys():
		var k := str(key)
		if k != "enabled" and k != "per_round":
			errors.append("%s: events.%s 不是允许的字段" % [source, k])
	if data.has("enabled"):
		var raw_enabled: Variant = data["enabled"]
		if typeof(raw_enabled) != TYPE_ARRAY:
			errors.append("%s: events.enabled 必须是数组" % source)
		else:
			var seen := {}
			var enabled_list: Array = raw_enabled
			for i in enabled_list.size():
				var entry: Variant = enabled_list[i]
				if typeof(entry) != TYPE_STRING or str(entry) == "":
					errors.append("%s: events.enabled[%d] 必须是事件 id" % [source, i])
					continue
				var event_id := str(entry)
				if seen.has(event_id):
					errors.append("%s: events.enabled[%d]=%s 重复" % [source, i, event_id])
				seen[event_id] = true
				if not events.has(event_id):
					errors.append(
						"%s: events.enabled[%d]=%s 不存在于 data/events" % [source, i, event_id]
					)
				elif not bool(events[event_id]):
					errors.append(
						"%s: events.enabled[%d]=%s 在事件数据里不是 enabled:true" % [source, i, event_id]
					)
	if data.has("per_round"):
		var per_raw: Variant = data["per_round"]
		if not _is_int(per_raw) or not (int(per_raw) in [0, 1]):
			errors.append("%s: events.per_round 只能是 0 或 1" % source)


static func _validate_rounds(
	raw: Variant, source: String, units: Dictionary, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s: rounds 必须是数组" % source)
		return
	var rounds: Array = raw
	if rounds.is_empty() or rounds.size() > 12:
		errors.append("%s: rounds 必须有 1~12 条（当前 %d）" % [source, rounds.size()])
	for i in rounds.size():
		var round_path := "rounds[%d]" % i
		var raw_round: Variant = rounds[i]
		if typeof(raw_round) != TYPE_DICTIONARY:
			errors.append("%s: %s 必须是对象" % [source, round_path])
			continue
		var rd: Dictionary = raw_round
		if not _is_int(rd.get("round", null)) or int(rd.get("round", -1)) != i + 1:
			errors.append("%s: %s.round 必须是 %d（连续 1..N）" % [source, round_path, i + 1])
		if not rd.has("enemy"):
			errors.append("%s: %s 缺少 enemy" % [source, round_path])
		else:
			_validate_round_enemy(rd["enemy"], source, round_path, units, errors)
		if not rd.has("shop_weights"):
			errors.append("%s: %s 缺少 shop_weights" % [source, round_path])
		else:
			_validate_weights(rd["shop_weights"], source, round_path, errors)


static func _validate_round_enemy(
	raw: Variant, source: String, round_path: String, units: Dictionary, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s: %s.enemy 必须是数组" % [source, round_path])
		return
	var enemy_list: Array = raw
	if enemy_list.is_empty():
		errors.append("%s: %s.enemy 至少 1 条" % [source, round_path])
	var seen_slots := {}
	for j in enemy_list.size():
		var entry_path := "%s.enemy[%d]" % [round_path, j]
		var raw_entry: Variant = enemy_list[j]
		if typeof(raw_entry) != TYPE_DICTIONARY:
			errors.append("%s: %s 必须是对象" % [source, entry_path])
			continue
		var entry: Dictionary = raw_entry
		var slot_raw: Variant = entry.get("slot", null)
		if not _is_int(slot_raw):
			errors.append("%s: %s.slot 必须是整数" % [source, entry_path])
		else:
			var slot := int(slot_raw)
			if slot < 0 or slot >= 5:
				errors.append("%s: %s.slot=%d 必须在 0..4" % [source, entry_path, slot])
			elif seen_slots.has(slot):
				errors.append("%s: %s.slot=%d 同回合重复" % [source, entry_path, slot])
			seen_slots[slot] = true
		var unit_raw: Variant = entry.get("unit_id", null)
		if typeof(unit_raw) != TYPE_STRING or str(unit_raw) == "":
			errors.append("%s: %s.unit_id 必须是非空字符串" % [source, entry_path])
		elif not units.has(str(unit_raw)):
			errors.append("%s: %s.unit_id=%s 不存在" % [source, entry_path, str(unit_raw)])
		var star_raw: Variant = entry.get("star", null)
		if not _is_int(star_raw):
			errors.append("%s: %s.star 必须是整数" % [source, entry_path])
		elif int(star_raw) < 1 or int(star_raw) > 3:
			errors.append("%s: %s.star=%d 必须在 1..3" % [source, entry_path, int(star_raw)])


static func _validate_weights(
	raw: Variant, source: String, round_path: String, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s: %s.shop_weights 必须是数组" % [source, round_path])
		return
	var weights: Array = raw
	if weights.size() != 3:
		errors.append(
			"%s: %s.shop_weights 必须是长度 3 的数组（当前 %d）" % [source, round_path, weights.size()]
		)
	var total := 0
	var all_ints := true
	for k in weights.size():
		if not _is_int(weights[k]) or int(weights[k]) < 0:
			errors.append("%s: %s.shop_weights[%d] 必须是非负整数" % [source, round_path, k])
			all_ints = false
		else:
			total += int(weights[k])
	if all_ints and weights.size() == 3 and total <= 0:
		errors.append("%s: %s.shop_weights 合计必须 > 0" % [source, round_path])


static func _validate_rewards(raw: Variant, source: String, errors: Array[String]) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: rewards 必须是对象" % source)
		return
	var rewards: Dictionary = raw
	for key in rewards.keys():
		var k := str(key)
		if k == "gold_on_clear":
			if not _is_int(rewards[key]) or int(rewards[key]) < 0:
				errors.append("%s: rewards.gold_on_clear 必须是非负整数" % source)
		elif k == "gold_per_win":
			errors.append("%s: rewards.gold_per_win 不允许（仍在 economy.json，不按关复制）" % source)
		else:
			errors.append("%s: rewards.%s 不是允许的字段" % [source, k])


static func _validate_leader_stages(
	d: Dictionary, source: String, ctx: Dictionary, errors: Array[String]
) -> void:
	var raw_stages: Variant = d["stages"]
	if typeof(raw_stages) != TYPE_ARRAY:
		errors.append("%s: stages 必须是数组" % source)
		return
	var stages: Array = raw_stages
	if stages.is_empty() or stages.size() > 3:
		errors.append("%s: stages 必须有 1~3 条（当前 %d）" % [source, stages.size()])
	var max_rounds := int(ctx.get("max_rounds", 0))
	var prev_at := 0
	for i in stages.size():
		var stage_path := "stages[%d]" % i
		var raw_stage: Variant = stages[i]
		if typeof(raw_stage) != TYPE_DICTIONARY:
			errors.append("%s: %s 必须是对象" % [source, stage_path])
			continue
		var sd: Dictionary = raw_stage
		if not _is_int(sd.get("index", null)) or int(sd.get("index", -1)) != i + 1:
			errors.append("%s: %s.index 必须是 %d" % [source, stage_path, i + 1])
		for key in ["name", "text"]:
			var value: Variant = sd.get(key, "")
			if typeof(value) != TYPE_STRING or str(value).strip_edges() == "":
				errors.append("%s: %s.%s 必须是非空字符串" % [source, stage_path, key])
		var at_raw: Variant = sd.get("at_round", null)
		if not _is_int(at_raw):
			errors.append("%s: %s.at_round 必须是整数" % [source, stage_path])
		else:
			var at := int(at_raw)
			if at < 1:
				errors.append("%s: %s.at_round 必须 >= 1" % [source, stage_path])
			elif at <= prev_at:
				errors.append("%s: %s.at_round 必须严格递增" % [source, stage_path])
			elif max_rounds > 0 and at > max_rounds:
				errors.append(
					"%s: %s.at_round=%d 超过最长关卡回合数 %d（阶段永不触发）" % [source, stage_path, at, max_rounds]
				)
			prev_at = maxi(prev_at, at)
		var raw_effects: Variant = sd.get("effects", null)
		if typeof(raw_effects) != TYPE_ARRAY or (raw_effects as Array).is_empty():
			errors.append("%s: %s.effects 必须是非空数组" % [source, stage_path])
		else:
			for j in (raw_effects as Array).size():
				var eff_raw: Variant = (raw_effects as Array)[j]
				if (
					typeof(eff_raw) != TYPE_DICTIONARY
					or str((eff_raw as Dictionary).get("type", "")) == ""
				):
					errors.append("%s: %s.effects[%d].type 必须是非空字符串" % [source, stage_path, j])
	if stages.is_empty():
		return
	var first_raw: Variant = stages[0]
	if typeof(first_raw) != TYPE_DICTIONARY:
		return
	var first: Dictionary = first_raw
	var first_effects: Variant = first.get("effects", [])
	if typeof(first_effects) == TYPE_ARRAY and not (first_effects as Array).is_empty():
		var first_effect: Variant = (first_effects as Array)[0]
		if typeof(first_effect) == TYPE_DICTIONARY:
			var effect_type := str((first_effect as Dictionary).get("type", ""))
			if str(d.get("passive_id", "")) != effect_type:
				errors.append(
					(
						"%s: passive_id=%s 必须等于 stages[0].effects[0].type=%s"
						% [source, str(d.get("passive_id", "")), effect_type]
					)
				)
	if str(d.get("passive", "")) != str(first.get("text", "")):
		errors.append("%s: passive 必须等于 stages[0].text（避免两份文案漂移）" % source)


static func _validate_roster_mix(
	raw: Variant, source: String, ids: Array, units: Dictionary, errors: Array[String]
) -> void:
	if typeof(raw) != TYPE_ARRAY or (raw as Array).size() != 3:
		errors.append("%s: mix 必须是长度 3 的数组 [common, uncommon, rare]" % source)
		return
	var mix: Array = raw
	var mix_total := 0
	var mix_ok := true
	for i in 3:
		if not _is_int(mix[i]) or int(mix[i]) < 0:
			errors.append("%s: mix[%d] 必须是非负整数" % [source, i])
			mix_ok = false
		else:
			mix_total += int(mix[i])
	if not mix_ok:
		return
	if ids.size() != mix_total:
		errors.append("%s: units 数量 %d 与 mix 合计 %d 不一致" % [source, ids.size(), mix_total])
		return
	var rarity_counts := {"common": 0, "uncommon": 0, "rare": 0}
	for unit_id in ids:
		if not units.has(unit_id):
			continue
		var unit_def: Dictionary = units[unit_id]
		var rarity := str(unit_def.get("rarity", "common"))
		if rarity_counts.has(rarity):
			rarity_counts[rarity] = int(rarity_counts[rarity]) + 1
	var names := ["common", "uncommon", "rare"]
	for i in 3:
		var rarity_name: String = names[i]
		if int(rarity_counts[rarity_name]) != int(mix[i]):
			errors.append(
				(
					"%s: mix[%d]=%d 但 units 里 %s 实测 %d 只"
					% [source, i, int(mix[i]), rarity_name, int(rarity_counts[rarity_name])]
				)
			)


static func _check_combo_refs(
	stage: Dictionary, source: String, ctx: Dictionary, errors: Array[String]
) -> void:
	var units: Dictionary = ctx.get("units", {})
	for side_key in ["player", "enemy"]:
		var raw: Variant = stage.get(side_key, [])
		if typeof(raw) != TYPE_ARRAY:
			continue
		var entries: Array = raw
		for i in entries.size():
			var entry_raw: Variant = entries[i]
			if typeof(entry_raw) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = entry_raw
			var unit_id := str(entry.get("unit_id", ""))
			if unit_id != "" and not units.has(unit_id):
				errors.append(
					"%s: %s[%d].unit_id=%s 不存在于 data/units" % [source, side_key, i, unit_id]
				)


static func _run_stage_file_exists(stage_id: String) -> bool:
	if stage_id == "" or stage_id.find("/") >= 0 or stage_id.find("..") >= 0:
		return false
	return FileAccess.file_exists(RUNS_DIR.path_join("%s.json" % stage_id))


static func _is_int(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		var f := float(value)
		return absf(f - round(f)) < 0.000001 and absf(f) < 1000000000.0
	return false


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
