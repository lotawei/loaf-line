extends GutTest

## stage-schema-parts-split 契约：StageSchema 的经济覆盖 / 事件条 / 关卡专属规则（modifier）校验块
## 原样迁到 StageSchemaEvents（sim/stage_schema_events.gd，全 static、入参只有 Variant/字符串/
## 字典/数组/错误数组、不碰节点树、不反向引用 StageSchema / StageSchemaParts）；StageSchemaParts
## 留 5 个同名 static 薄委托 + 常量别名，StageSchema/StageSchemaChecks 调用路径不变。

const SCHEMA_SRC := "res://sim/stage_schema.gd"
const PARTS_SRC := "res://sim/stage_schema_parts.gd"
const EVENTS_SRC := "res://sim/stage_schema_events.gd"
const _EVENTS_SAMPLE_SHA := "0a6cbc0c522c1bd9ee2a8404115f537a82bcae75a04561176c73a78c349f6ef1"

const MOVED_NAMES: Array[String] = [
	"_validate_economy",
	"_validate_events",
	"_validate_modifier",
	"_validate_modifier_rounds",
	"_validate_modifier_wet_beats",
]


func _has_error(errors: Array[String], needle: String) -> bool:
	for err in errors:
		if err.find(needle) >= 0:
			return true
	return false


func _sample_events_errors() -> Dictionary:
	var out := {}
	var eco: Array[String] = []
	StageSchemaEvents._validate_economy(5, "d.json", eco)
	out["eco_not_dict"] = eco
	eco = []
	StageSchemaEvents._validate_economy({"extra": 1}, "d.json", eco)
	out["eco_extra_field"] = eco
	eco = []
	StageSchemaEvents._validate_economy({"overrides": {"wins_to_clear": 6}}, "d.json", eco)
	out["eco_forbidden"] = eco
	eco = []
	StageSchemaEvents._validate_economy({"overrides": {"nope": 1}}, "d.json", eco)
	out["eco_not_whitelisted"] = eco
	eco = []
	StageSchemaEvents._validate_economy({"overrides": {"starting_gold": 1.5}}, "d.json", eco)
	out["eco_non_int"] = eco
	eco = []
	StageSchemaEvents._validate_economy({"overrides": {"starting_hearts": 0}}, "d.json", eco)
	out["eco_hearts_zero"] = eco
	eco = []
	StageSchemaEvents._validate_economy({"overrides": {"reroll_cost": -1}}, "d.json", eco)
	out["eco_negative"] = eco
	eco = []
	StageSchemaEvents._validate_economy({"overrides": {"starting_gold": 3}}, "d.json", eco)
	out["eco_ok"] = eco
	var ev: Array[String] = []
	StageSchemaEvents._validate_events(5, "d.json", {}, ev)
	out["events_not_dict"] = ev
	ev = []
	StageSchemaEvents._validate_events({"extra": 1}, "d.json", {}, ev)
	out["events_extra_field"] = ev
	ev = []
	StageSchemaEvents._validate_events({"enabled": "nope"}, "d.json", {}, ev)
	out["events_enabled_not_array"] = ev
	ev = []
	StageSchemaEvents._validate_events(
		{"enabled": ["box_delivery", "box_delivery", "", "ghost_ev"]},
		"d.json",
		{"box_delivery": true},
		ev
	)
	out["events_enabled_bad"] = ev
	ev = []
	StageSchemaEvents._validate_events({"enabled": ["nap_bell"]}, "d.json", {"nap_bell": false}, ev)
	out["events_disabled_in_data"] = ev
	ev = []
	StageSchemaEvents._validate_events({"per_round": 2}, "d.json", {}, ev)
	out["events_per_round_bad"] = ev
	var mod: Array[String] = []
	StageSchemaEvents._validate_modifier(5, "d.json", mod, 6)
	out["modifier_not_dict"] = mod
	mod = []
	StageSchemaEvents._validate_modifier({"type": "evening_shower", "extra": 1}, "d.json", mod, 6)
	out["modifier_extra_field"] = mod
	mod = []
	StageSchemaEvents._validate_modifier({"type": "nope", "params": {}}, "d.json", mod, 6)
	out["modifier_unknown_type"] = mod
	mod = []
	StageSchemaEvents._validate_modifier({"type": "evening_shower"}, "d.json", mod, 6)
	out["modifier_no_params"] = mod
	mod = []
	StageSchemaEvents._validate_modifier({"type": "evening_shower", "params": 5}, "d.json", mod, 6)
	out["modifier_params_not_dict"] = mod
	mod = []
	StageSchemaEvents._validate_modifier(
		{"type": "evening_shower", "params": {"bogus": 1}}, "d.json", mod, 6
	)
	out["modifier_params_extra"] = mod
	mod = []
	StageSchemaEvents._validate_modifier(
		{"type": "evening_shower", "params": {"rounds": [], "wet_beats": 1}}, "d.json", mod, 6
	)
	out["modifier_rounds_empty"] = mod
	mod = []
	StageSchemaEvents._validate_modifier(
		{"type": "evening_shower", "params": {"rounds": [0, 7, 2.5, 2, 2], "wet_beats": 1}},
		"d.json",
		mod,
		6
	)
	out["modifier_rounds_bad"] = mod
	mod = []
	StageSchemaEvents._validate_modifier(
		{"type": "evening_shower", "params": {"rounds": [2], "wet_beats": 4}}, "d.json", mod, 6
	)
	out["modifier_wet_beats_bad"] = mod
	mod = []
	StageSchemaEvents._validate_modifier(
		{"type": "evening_shower", "params": {"rounds": [2, 6], "wet_beats": 1}}, "d.json", mod, 6
	)
	out["modifier_ok"] = mod
	return out


func test_const_truth_and_aliases_same_source() -> void:
	assert_eq(
		StageSchemaEvents.ECONOMY_OVERRIDE_KEYS,
		[
			"starting_gold",
			"gold_per_round",
			"gold_per_win",
			"starting_hearts",
			"reroll_cost",
			"interest_per_stack",
			"interest_cap",
			"sell_refund_floor",
		]
	)
	assert_eq(
		StageSchemaEvents.FORBIDDEN_OVERRIDE_KEYS,
		["wins_to_clear", "shop_slot_count", "bench_slot_count", "rarity_price"]
	)
	assert_eq(StageSchemaEvents.MODIFIER_FIELDS, ["type", "params"])
	assert_eq(StageSchemaEvents.MODIFIER_PARAM_FIELDS, ["rounds", "wet_beats"])
	assert_eq(StageSchemaParts.ECONOMY_OVERRIDE_KEYS, StageSchemaEvents.ECONOMY_OVERRIDE_KEYS)
	assert_eq(StageSchemaParts.MODIFIER_FIELDS, StageSchemaEvents.MODIFIER_FIELDS)
	assert_eq(StageSchemaParts.MODIFIER_PARAM_FIELDS, StageSchemaEvents.MODIFIER_PARAM_FIELDS)
	assert_eq(StageSchema.ECONOMY_OVERRIDE_KEYS, StageSchemaEvents.ECONOMY_OVERRIDE_KEYS)
	assert_eq(StageSchema.FORBIDDEN_OVERRIDE_KEYS, StageSchemaEvents.FORBIDDEN_OVERRIDE_KEYS)


func test_economy_override_whitelist_and_errors() -> void:
	var errs: Array[String] = []
	StageSchemaEvents._validate_economy({"overrides": {"wins_to_clear": 6}}, "d.json", errs)
	assert_true(_has_error(errs, "禁止按关覆盖"))
	errs.clear()
	StageSchemaEvents._validate_economy({"overrides": {"nope": 1}}, "d.json", errs)
	assert_true(_has_error(errs, "不在白名单"))
	errs.clear()
	StageSchemaEvents._validate_economy({"overrides": {"starting_gold": 1.5}}, "d.json", errs)
	assert_true(_has_error(errs, "必须是整数"))
	errs.clear()
	StageSchemaEvents._validate_economy({"overrides": {"starting_hearts": 0}}, "d.json", errs)
	assert_true(_has_error(errs, "必须 >= 1"))
	errs.clear()
	StageSchemaEvents._validate_economy({"overrides": {"gold_per_win": -1}}, "d.json", errs)
	assert_true(_has_error(errs, "必须 >= 0"))
	errs.clear()
	StageSchemaEvents._validate_economy(
		{"overrides": {"starting_gold": 4, "starting_hearts": 5, "reroll_cost": 0}}, "d.json", errs
	)
	assert_eq(errs, [] as Array[String])


func test_events_entry_validation() -> void:
	var errs: Array[String] = []
	StageSchemaEvents._validate_events("bad", "d.json", {}, errs)
	assert_true(_has_error(errs, "events 必须是对象"))
	errs.clear()
	StageSchemaEvents._validate_events({"weird": 1}, "d.json", {}, errs)
	assert_true(_has_error(errs, "不是允许的字段"))
	errs.clear()
	StageSchemaEvents._validate_events(
		{"enabled": ["box_delivery", "box_delivery", "ghost_ev", 3]},
		"d.json",
		{"box_delivery": true},
		errs
	)
	assert_true(_has_error(errs, "重复"))
	assert_true(_has_error(errs, "不存在于 data/events"))
	assert_true(_has_error(errs, "必须是事件 id"))
	errs.clear()
	StageSchemaEvents._validate_events(
		{"enabled": ["nap_bell"]}, "d.json", {"nap_bell": false}, errs
	)
	assert_true(_has_error(errs, "enabled:true"))
	errs.clear()
	StageSchemaEvents._validate_events({"per_round": 2}, "d.json", {}, errs)
	assert_true(_has_error(errs, "只能是 0 或 1"))
	errs.clear()
	StageSchemaEvents._validate_events(
		{"enabled": ["box_delivery"], "per_round": 1}, "d.json", {"box_delivery": true}, errs
	)
	assert_eq(errs, [] as Array[String])


func test_modifier_type_rounds_and_wet_beats_boundaries() -> void:
	var errs: Array[String] = []
	StageSchemaEvents._validate_modifier({"type": "nope", "params": {}}, "d.json", errs, 6)
	assert_true(_has_error(errs, "不支持"))
	errs.clear()
	StageSchemaEvents._validate_modifier({"type": "evening_shower", "x": 1}, "d.json", errs, 6)
	assert_true(_has_error(errs, "不是允许的字段"))
	errs.clear()
	StageSchemaEvents._validate_modifier(
		{"type": "evening_shower", "params": {"bogus": 1}}, "d.json", errs, 6
	)
	assert_true(_has_error(errs, "不是允许的参数"))
	errs.clear()
	StageSchemaEvents._validate_modifier_rounds([], "d.json", errs, 6)
	assert_true(_has_error(errs, "不能为空"))
	errs.clear()
	StageSchemaEvents._validate_modifier_rounds([0, 7, 2.5, 2, 2], "d.json", errs, 6)
	assert_true(_has_error(errs, "超出本关回合范围 1~6"))
	assert_true(_has_error(errs, "必须是整数回合号"))
	assert_true(_has_error(errs, "重复"))
	errs.clear()
	StageSchemaEvents._validate_modifier_rounds([99], "d.json", errs, 0)
	assert_eq(errs, [] as Array[String], "round_count=0 时不校验上界")
	errs.clear()
	StageSchemaEvents._validate_modifier_wet_beats(0, "d.json", errs)
	assert_true(_has_error(errs, "必须在 1~3"))
	errs.clear()
	StageSchemaEvents._validate_modifier_wet_beats(4, "d.json", errs)
	assert_true(_has_error(errs, "必须在 1~3"))
	errs.clear()
	StageSchemaEvents._validate_modifier_wet_beats("1", "d.json", errs)
	assert_true(_has_error(errs, "必须是整数"))
	errs.clear()
	StageSchemaEvents._validate_modifier(
		{"type": "evening_shower", "params": {"rounds": [2, 6], "wet_beats": 1}}, "d.json", errs, 6
	)
	assert_eq(errs, [] as Array[String])


func test_delegates_match_helper_and_sample_sha_baseline() -> void:
	var samples := _sample_events_errors()
	assert_eq(samples["eco_ok"], [] as Array[String])
	assert_eq(samples["modifier_ok"], [] as Array[String])
	# 薄委托与 helper 直调逐条同源
	var a: Array[String] = []
	var b: Array[String] = []
	StageSchemaEvents._validate_economy({"overrides": {"nope": 1}}, "d.json", a)
	StageSchemaParts._validate_economy({"overrides": {"nope": 1}}, "d.json", b)
	assert_eq(a, b)
	a = []
	b = []
	StageSchemaEvents._validate_events({"per_round": 5}, "d.json", {}, a)
	StageSchemaParts._validate_events({"per_round": 5}, "d.json", {}, b)
	assert_eq(a, b)
	a = []
	b = []
	var mod := {"type": "evening_shower", "params": {"rounds": [9], "wet_beats": 9}}
	StageSchemaEvents._validate_modifier(mod, "d.json", a, 6)
	StageSchemaParts._validate_modifier(mod, "d.json", b, 6)
	assert_eq(a, b)
	a = []
	b = []
	StageSchemaEvents._validate_modifier_rounds([1, 1], "d.json", a, 6)
	StageSchemaParts._validate_modifier_rounds([1, 1], "d.json", b, 6)
	assert_eq(a, b)
	a = []
	b = []
	StageSchemaEvents._validate_modifier_wet_beats(5, "d.json", a)
	StageSchemaParts._validate_modifier_wet_beats(5, "d.json", b)
	assert_eq(a, b)
	var ca: Array[String] = []
	var cb: Array[String] = []
	StageSchema._validate_economy(5, "d.json", ca)
	StageSchemaParts._validate_economy(5, "d.json", cb)
	assert_eq(ca, cb, "StageSchema 宿主薄委托路径不变")
	var text := JSON.stringify(samples, "", true)
	assert_eq(text.sha256_text(), _EVENTS_SAMPLE_SHA, "经济/事件/modifier 校验输出基线")


func test_source_contract_static_no_reverse_ref_and_line_locks() -> void:
	var schema_text := FileAccess.get_file_as_string(SCHEMA_SRC)
	var parts_text := FileAccess.get_file_as_string(PARTS_SRC)
	var events_text := FileAccess.get_file_as_string(EVENTS_SRC)
	assert_lte(parts_text.split("\n").size(), 280, "stage_schema_parts.gd 必须 ≤279 行")
	assert_lte(events_text.split("\n").size(), 180, "stage_schema_events.gd 必须 ≤179 行")
	assert_true(events_text.find("\nfunc ") < 0, "StageSchemaEvents 只能有 static func")
	assert_true(events_text.find("StageSchema.") < 0, "helper 不得反向引用 StageSchema")
	assert_true(events_text.find("StageSchema(") < 0, "helper 不实例化 StageSchema")
	assert_true(events_text.find("StageSchemaParts.") < 0, "helper 不得反向引用 StageSchemaParts")
	assert_true(events_text.find("Node") < 0, "helper 不碰节点")
	assert_true(events_text.find("stage_schema_parts") >= 0, "注释说明来源")
	for name in MOVED_NAMES:
		assert_true(events_text.find("static func %s(" % name) >= 0, "helper 需有 %s" % name)
		assert_true(parts_text.find("static func %s(" % name) >= 0, "parts 留 %s 薄委托签名" % name)
		assert_true(
			parts_text.find("StageSchemaEvents.%s(" % name) >= 0,
			"parts 的 %s 薄委托到 StageSchemaEvents" % name
		)
	assert_true(parts_text.find("StageSchema.") < 0, "parts 不得反向引用 StageSchema")
	assert_true(events_text.find("禁止按关覆盖") >= 0)
	assert_true(parts_text.find("禁止按关覆盖") < 0, "经济校验实现已迁出 parts")
	assert_true(parts_text.find("static func _is_int(") >= 0, "parts 保留 _is_int")
	assert_true(parts_text.find("static func _validate_rounds(") >= 0)
	assert_true(parts_text.find("static func _validate_round_enemy(") >= 0)
	assert_true(parts_text.find("static func _validate_weights(") >= 0)
	assert_true(parts_text.find("static func _validate_rewards(") >= 0)
	assert_true(parts_text.find("static func _validate_leader_stages(") >= 0)
	assert_true(parts_text.find("static func _validate_roster_mix(") >= 0)
	assert_true(parts_text.find("static func _check_combo_refs(") >= 0)
