class_name StageSchemaEvents
extends RefCounted

## StageSchema 经济覆盖 / 事件条 / 关卡专属规则（modifier）校验块（原样自
## sim/stage_schema_parts.gd 迁出）。全 static、入参只有 Variant/字符串/字典/数组/
## 错误数组，不碰节点树、不反向引用 StageSchema / StageSchemaParts；同名私有 _is_int
## 副本只为让搬迁后的函数体逐字节不变。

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
const MODIFIER_FIELDS := ["type", "params"]
const MODIFIER_PARAM_FIELDS := ["rounds", "wet_beats"]


static func _is_int(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		var f := float(value)
		return absf(f - round(f)) < 0.000001 and absf(f) < 1000000000.0
	return false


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


static func _validate_modifier(
	raw: Variant, source: String, errors: Array[String], round_count: int
) -> void:
	## 关卡专属规则段（可选）：type 走 StageModifiers.TYPES 白名单；未知类型/字段/越界回合直接报错。
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: modifier 必须是对象" % source)
		return
	var data: Dictionary = raw
	for key in data.keys():
		if not (str(key) in MODIFIER_FIELDS):
			errors.append("%s: modifier.%s 不是允许的字段（只有 type/params）" % [source, str(key)])
	var type_raw: Variant = data.get("type", "")
	var allowed := " / ".join(PackedStringArray(StageModifiers.TYPES))
	if typeof(type_raw) != TYPE_STRING or not StageModifiers.has_type(str(type_raw)):
		errors.append("%s: modifier.type=%s 不支持（只支持 %s）" % [source, str(type_raw), allowed])
		return
	if not data.has("params"):
		errors.append("%s: modifier.params 必填" % source)
		return
	var raw_params: Variant = data["params"]
	if typeof(raw_params) != TYPE_DICTIONARY:
		errors.append("%s: modifier.params 必须是对象" % source)
		return
	var params: Dictionary = raw_params
	for key in params.keys():
		if not (str(key) in MODIFIER_PARAM_FIELDS):
			errors.append("%s: modifier.params.%s 不是允许的参数" % [source, str(key)])
	_validate_modifier_rounds(params.get("rounds", null), source, errors, round_count)
	_validate_modifier_wet_beats(params.get("wet_beats", null), source, errors)


static func _validate_modifier_rounds(
	raw: Variant, source: String, errors: Array[String], round_count: int
) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("%s: modifier.params.rounds 必须是回合号数组" % source)
		return
	var rounds: Array = raw
	if rounds.is_empty():
		errors.append("%s: modifier.params.rounds 不能为空" % source)
		return
	var seen := {}
	for i in rounds.size():
		var entry: Variant = rounds[i]
		if not _is_int(entry):
			errors.append("%s: modifier.params.rounds[%d] 必须是整数回合号" % [source, i])
			continue
		var round_no := int(entry)
		if round_no < 1 or (round_count > 0 and round_no > round_count):
			errors.append(
				(
					"%s: modifier.params.rounds[%d]=%d 超出本关回合范围 1~%d"
					% [source, i, round_no, round_count]
				)
			)
		if seen.has(round_no):
			errors.append("%s: modifier.params.rounds[%d]=%d 重复" % [source, i, round_no])
		seen[round_no] = true


static func _validate_modifier_wet_beats(
	raw: Variant, source: String, errors: Array[String]
) -> void:
	if not _is_int(raw):
		errors.append("%s: modifier.params.wet_beats 必须是整数（1~3）" % source)
		return
	var beats := int(raw)
	if beats < 1 or beats > 3:
		errors.append("%s: modifier.params.wet_beats=%d 必须在 1~3" % [source, beats])
