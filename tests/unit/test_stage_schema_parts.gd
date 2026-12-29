extends GutTest

## stage-schema-validators-extract 契约：StageSchema 的 9 个子校验块（_validate_economy /
## _validate_events / _validate_rounds / _validate_round_enemy / _validate_weights /
## _validate_rewards / _validate_leader_stages / _validate_roster_mix / _check_combo_refs）
## 原样迁到 StageSchemaParts（sim/stage_schema_parts.gd，全 static、入参只有数值/字符串/字典/
## 数组/错误数组、不反向引用 StageSchema）；stage_schema.gd 保留 validate_all/context/
## validate_stage/validate_leader/validate_roster + 文件读取辅助与 9 个同名 static 薄委托 +
## 常量别名。坏数据样本的 errors 列表与拆分前逐字节一致（sha 基线锁在 _SAMPLE_SHA）。

const SCHEMA_SRC := "res://sim/stage_schema.gd"
const PARTS_SRC := "res://sim/stage_schema_parts.gd"
const EVENTS_SRC := "res://sim/stage_schema_events.gd"
const STAGE_PATH := "res://data/stages/runs/stage_1.json"
const LEADER_PATH := "res://data/leaders/bath_lifeguard.json"
const ROSTER_PATH := "res://data/roster/pool_24.json"
const _SAMPLE_SHA := "a73745518daf1b6d69442c9d0b4a1ded90c11b456fb653e61375dd7ad727a34b"


func _base_stage() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAGE_PATH))
	return (parsed as Dictionary).duplicate(true)


func _base_leader() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEADER_PATH))
	return (parsed as Dictionary).duplicate(true)


func _base_roster() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	return (parsed as Dictionary).duplicate(true)


func _stage_err(stage: Dictionary) -> Array[String]:
	return StageSchema.validate_stage(stage, "stage_1.json", StageSchema.context())


func _has_error(errors: Array[String], needle: String) -> bool:
	for err in errors:
		if err.find(needle) >= 0:
			return true
	return false


func _sample_errors() -> Dictionary:
	var out := {}
	out["validate_all"] = StageSchema.validate_all()
	var s := _base_stage()
	(s["economy"]["overrides"] as Dictionary)["wins_to_clear"] = 6
	out["eco_forbidden"] = _stage_err(s)
	s = _base_stage()
	(s["economy"]["overrides"] as Dictionary)["starting_gold"] = 1.5
	out["eco_nonint"] = _stage_err(s)
	s = _base_stage()
	(s["economy"]["overrides"] as Dictionary)["starting_hearts"] = 0
	out["eco_hearts0"] = _stage_err(s)
	s = _base_stage()
	s["events"] = {"enabled": ["box_delivery", "box_delivery"]}
	out["events_dup"] = _stage_err(s)
	s = _base_stage()
	s["events"] = {"enabled": ["ghost_ev"]}
	out["events_unknown"] = _stage_err(s)
	s = _base_stage()
	s["events"] = {"per_round": 2}
	out["events_perround_bad"] = _stage_err(s)
	s = _base_stage()
	((s["rounds"] as Array)[0] as Dictionary)["round"] = 2
	out["rounds_bad_number"] = _stage_err(s)
	s = _base_stage()
	((s["rounds"] as Array)[0] as Dictionary).erase("enemy")
	out["rounds_no_enemy"] = _stage_err(s)
	s = _base_stage()
	((((s["rounds"] as Array)[0] as Dictionary)["enemy"] as Array)[0] as Dictionary)["star"] = 4
	out["enemy_star_4"] = _stage_err(s)
	s = _base_stage()
	var rr: Array = (s["rounds"] as Array)[1]["enemy"]
	(rr[1] as Dictionary)["slot"] = (rr[0] as Dictionary)["slot"]
	out["enemy_slot_dup"] = _stage_err(s)
	s = _base_stage()
	((s["rounds"] as Array)[0] as Dictionary)["shop_weights"] = [50, 30]
	out["weights_len"] = _stage_err(s)
	s = _base_stage()
	((s["rounds"] as Array)[0] as Dictionary)["shop_weights"] = [0, 0, 0]
	out["weights_zero_total"] = _stage_err(s)
	s = _base_stage()
	s["rewards"] = {"gold_per_win": 1}
	out["rewards_per_win"] = _stage_err(s)
	s = _base_stage()
	for k in ["id", "name", "order", "unit_pool", "rounds", "clear"]:
		s.erase(k)
	out["stage_missing_required"] = _stage_err(s)
	s = _base_stage()
	s["unlock_after"] = "stage_1"
	out["stage_unlock_self"] = _stage_err(s)
	var ctx := StageSchema.context()
	var l := _base_leader()
	((l["stages"] as Array)[0] as Dictionary)["at_round"] = 99
	out["leader_at_too_big"] = StageSchema.validate_leader(l, "bath_lifeguard.json", ctx)
	l = _base_leader()
	l["passive"] = "nope"
	out["leader_passive_drift"] = StageSchema.validate_leader(l, "bath_lifeguard.json", ctx)
	var r := _base_roster()
	r["mix"] = [11, 9, 4]
	out["roster_mix_rarity"] = StageSchema.validate_roster(r, "pool_24.json", ctx)
	var combo2 := {"id": "combo_y", "player": [5], "enemy": [{"unit_id": ""}, {"unit_id": "ghost"}]}
	var cerr2: Array[String] = []
	StageSchema._check_combo_refs(combo2, "combo_y.json", ctx, cerr2)
	out["combo_refs2"] = cerr2
	return out


func test_const_aliases_same_source() -> void:
	assert_eq(StageSchema.ECONOMY_OVERRIDE_KEYS, StageSchemaParts.ECONOMY_OVERRIDE_KEYS)
	assert_eq(StageSchema.FORBIDDEN_OVERRIDE_KEYS, StageSchemaParts.FORBIDDEN_OVERRIDE_KEYS)
	assert_eq(
		StageSchemaParts.ECONOMY_OVERRIDE_KEYS,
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
		StageSchemaParts.FORBIDDEN_OVERRIDE_KEYS,
		["wins_to_clear", "shop_slot_count", "bench_slot_count", "rarity_price"]
	)


func test_is_int_boundaries() -> void:
	assert_true(StageSchemaParts._is_int(3))
	assert_true(StageSchemaParts._is_int(3.0))
	assert_false(StageSchemaParts._is_int(3.5))
	assert_false(StageSchemaParts._is_int("3"))
	assert_false(StageSchemaParts._is_int(null))
	assert_false(StageSchemaParts._is_int(1000000000.0))
	assert_eq(StageSchema._is_int(3.0), StageSchemaParts._is_int(3.0))
	assert_eq(StageSchema._is_int(2.5), StageSchemaParts._is_int(2.5))


func test_parts_validators_direct_errors() -> void:
	var errs: Array[String] = []
	StageSchemaParts._validate_economy({"overrides": {"wins_to_clear": 6}}, "d.json", errs)
	assert_true(_has_error(errs, "wins_to_clear"))
	assert_true(_has_error(errs, "禁止按关覆盖"))
	errs.clear()
	StageSchemaParts._validate_round_enemy(
		[{"slot": 9, "unit_id": "ghost", "star": 0}], "d.json", "rounds[0]", {}, errs
	)
	assert_true(_has_error(errs, "slot=9"))
	assert_true(_has_error(errs, "unit_id=ghost"))
	assert_true(_has_error(errs, "star=0"))
	errs.clear()
	StageSchemaParts._validate_roster_mix([1, 2], "d.json", [], {}, errs)
	assert_true(_has_error(errs, "mix 必须是长度 3"))
	errs.clear()
	StageSchemaParts._validate_rewards({"gold_on_clear": -1}, "d.json", errs)
	assert_true(_has_error(errs, "gold_on_clear"))


func test_schema_delegates_match_parts() -> void:
	var via_schema: Array[String] = []
	StageSchema._validate_events(
		{"enabled": ["ghost_ev"], "per_round": 5}, "d.json", {}, via_schema
	)
	var via_parts: Array[String] = []
	StageSchemaParts._validate_events(
		{"enabled": ["ghost_ev"], "per_round": 5}, "d.json", {}, via_parts
	)
	assert_eq(via_schema, via_parts)
	assert_gt(via_schema.size(), 1)
	var ctx := StageSchema.context()
	var l := _base_leader()
	((l["stages"] as Array)[0] as Dictionary)["at_round"] = 0
	var a: Array[String] = []
	var b: Array[String] = []
	StageSchema._validate_leader_stages(l, "bath_lifeguard.json", ctx, a)
	StageSchemaParts._validate_leader_stages(l, "bath_lifeguard.json", ctx, b)
	assert_eq(a, b)
	assert_true(_has_error(a, "at_round 必须 >= 1"))
	var da: Array[String] = []
	var db: Array[String] = []
	StageSchema._validate_economy(5, "d.json", da)
	StageSchemaParts._validate_economy(5, "d.json", db)
	assert_eq(da, db)
	var wa: Array[String] = []
	var wb: Array[String] = []
	StageSchema._validate_weights([-1, 2, 3], "d.json", "rounds[0]", wa)
	StageSchemaParts._validate_weights([-1, 2, 3], "d.json", "rounds[0]", wb)
	assert_eq(wa, wb)


func test_sample_errors_sha_baseline() -> void:
	var samples := _sample_errors()
	assert_eq(samples["validate_all"], [] as Array[String])
	assert_true(_has_error(samples["eco_forbidden"], "禁止按关覆盖"))
	assert_true(_has_error(samples["enemy_star_4"], "star=4"))
	assert_true(_has_error(samples["leader_at_too_big"], "at_round=99"))
	assert_true(_has_error(samples["roster_mix_rarity"], "实测"))
	var text := JSON.stringify(samples, "", true)
	assert_eq(text.sha256_text(), _SAMPLE_SHA, "坏数据样本 errors 必须与拆分前逐字节一致")


func test_real_data_clean_and_source_contract() -> void:
	assert_eq(StageSchema.validate_all().size(), 0)
	assert_eq(StageSchema.validate_stage(_base_stage(), "stage_1.json").size(), 0)
	var schema_text := FileAccess.get_file_as_string(SCHEMA_SRC)
	var parts_text := FileAccess.get_file_as_string(PARTS_SRC)
	assert_lte(schema_text.split("\n").size(), 221, "stage_schema.gd 必须 ≤220 行（不含末尾空行）")
	# 经济·事件·关卡规则块在 StageSchemaEvents（parts 只留薄委托与常量别名）
	var events_text := FileAccess.get_file_as_string(EVENTS_SRC)
	assert_lte(parts_text.split("\n").size(), 280, "stage_schema_parts.gd 必须 ≤279 行")
	assert_lte(events_text.split("\n").size(), 180, "stage_schema_events.gd 必须 ≤179 行")
	assert_eq(StageSchemaEvents.ECONOMY_OVERRIDE_KEYS, StageSchemaParts.ECONOMY_OVERRIDE_KEYS)
	assert_eq(StageSchemaEvents.FORBIDDEN_OVERRIDE_KEYS, StageSchemaParts.FORBIDDEN_OVERRIDE_KEYS)
	assert_eq(StageSchemaEvents.MODIFIER_FIELDS, StageSchemaParts.MODIFIER_FIELDS)
	assert_eq(StageSchemaEvents.MODIFIER_PARAM_FIELDS, StageSchemaParts.MODIFIER_PARAM_FIELDS)
	assert_true(events_text.find("禁止按关覆盖") >= 0)
	assert_true(parts_text.find("禁止按关覆盖") < 0, "经济校验实现已迁 StageSchemaEvents")
	assert_true(schema_text.find("禁止按关覆盖") < 0)
	assert_true(schema_text.find("_validate_economy(raw, source, errors)") >= 0)
	for name in [
		"_validate_economy",
		"_validate_events",
		"_validate_rounds",
		"_validate_round_enemy",
		"_validate_weights",
		"_validate_rewards",
		"_validate_leader_stages",
		"_validate_roster_mix",
		"_check_combo_refs",
	]:
		assert_true(
			schema_text.find("StageSchemaParts.%s(" % name) >= 0, "%s 需薄委托到 StageSchemaParts" % name
		)
		assert_true(parts_text.find("static func %s(" % name) >= 0, "parts 需有 %s" % name)
	# helper 不反向引用宿主、不碰节点
	assert_true(parts_text.find("StageSchema.") < 0, "helper 不得反向引用 StageSchema")
	assert_true(parts_text.find("Node") < 0, "helper 不碰节点")
	assert_true(parts_text.find("StageSchema(") < 0, "helper 不实例化 StageSchema")
