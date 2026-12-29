extends GutTest

## stage-schema-checks-extract 契约：StageSchema 的三个校验主体（validate_stage /
## validate_leader / validate_roster）、_run_stage_file_exists 与文件读取原语
## （_json_files / _parse_json_file / _read_json_maybe）原样迁到 StageSchemaChecks
## （sim/stage_schema_checks.gd，全 static、入参只有 Variant/字符串/字典/错误数组、
## 不碰节点树、不反向引用 StageSchema）；空 ctx 的 context() 兜底由宿主
## StageSchema.validate_* 薄委托先补好再传入。102 组坏数据样本 errors JSON sha256
## 与拆分前逐字节一致（基线锁在 _SAMPLE_SHA）。

const SCHEMA_SRC := "res://sim/stage_schema.gd"
const CHECKS_SRC := "res://sim/stage_schema_checks.gd"
const PARTS_SRC := "res://sim/stage_schema_parts.gd"
const EVENTS_SRC := "res://sim/stage_schema_events.gd"
const _SAMPLE_SHA := "3d5d03b132d7264a703453a077c7f2457849d17ca35ec580b63baf103848292e"
const _SAMPLE_COUNT := 102
const STAGE_FILES: Array[String] = ["stage_1", "stage_2", "stage_1_hard"]
const STAGE_MUTATIONS: Array[String] = [
	"schema_version_missing",
	"schema_version_2",
	"schema_version_str",
	"id_empty",
	"id_mismatch",
	"name_empty",
	"name_int",
	"order_zero",
	"order_float",
	"unit_pool_empty",
	"unit_pool_ghost",
	"hard_str",
	"unlock_after_self",
	"unlock_after_ghost",
	"economy_not_dict",
	"economy_forbidden",
	"economy_nonint",
	"economy_hearts_zero",
	"events_dup",
	"events_unknown",
	"events_per_round_bad",
	"rounds_bad_number",
	"rounds_no_enemy",
	"enemy_star_4",
	"enemy_slot_dup",
	"weights_len",
	"weights_negative",
	"rewards_per_win",
	"clear_extra_key",
]


func _j(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return (parsed as Dictionary).duplicate(true)


func _has_error(errors: Array[String], needle: String) -> bool:
	for err in errors:
		if err.find(needle) >= 0:
			return true
	return false


func _mutate_stage(base: Dictionary, name: String) -> Dictionary:
	var s: Dictionary = base.duplicate(true)
	match name:
		"schema_version_missing":
			s.erase("schema_version")
		"schema_version_2":
			s["schema_version"] = 2
		"schema_version_str":
			s["schema_version"] = "1"
		"id_empty":
			s["id"] = ""
		"id_mismatch":
			s["id"] = "other_stage"
		"name_empty":
			s["name"] = ""
		"name_int":
			s["name"] = 5
		"order_zero":
			s["order"] = 0
		"order_float":
			s["order"] = 1.5
		"unit_pool_empty":
			s["unit_pool"] = ""
		"unit_pool_ghost":
			s["unit_pool"] = "ghost_pool"
		"hard_str":
			s["hard"] = "yes"
		"unlock_after_self":
			s["unlock_after"] = str(s.get("id", ""))
		"unlock_after_ghost":
			s["unlock_after"] = "ghost_stage"
		"economy_not_dict":
			s["economy"] = 5
		"economy_forbidden":
			(s["economy"]["overrides"] as Dictionary)["wins_to_clear"] = 6
		"economy_nonint":
			(s["economy"]["overrides"] as Dictionary)["starting_gold"] = 1.5
		"economy_hearts_zero":
			(s["economy"]["overrides"] as Dictionary)["starting_hearts"] = 0
		"events_dup":
			s["events"] = {"enabled": ["box_delivery", "box_delivery"]}
		"events_unknown":
			s["events"] = {"enabled": ["ghost_ev"]}
		"events_per_round_bad":
			s["events"] = {"per_round": 2}
		"rounds_bad_number":
			((s["rounds"] as Array)[0] as Dictionary)["round"] = 2
		"rounds_no_enemy":
			((s["rounds"] as Array)[0] as Dictionary).erase("enemy")
		"enemy_star_4":
			var r0: Array = ((s["rounds"] as Array)[0] as Dictionary)["enemy"]
			(r0[0] as Dictionary)["star"] = 4
		"enemy_slot_dup":
			var rr: Array = (s["rounds"] as Array)[1]["enemy"]
			(rr[1] as Dictionary)["slot"] = (rr[0] as Dictionary)["slot"]
		"weights_len":
			((s["rounds"] as Array)[0] as Dictionary)["shop_weights"] = [50, 30]
		"weights_negative":
			((s["rounds"] as Array)[0] as Dictionary)["shop_weights"] = [-1, 2, 3]
		"rewards_per_win":
			s["rewards"] = {"gold_per_win": 1}
		"clear_extra_key":
			(s["clear"] as Dictionary)["extra"] = true
	return s


func _leader_samples(ctx: Dictionary, out: Dictionary) -> void:
	var l := _j("res://data/leaders/bath_lifeguard.json")
	((l["stages"] as Array)[0] as Dictionary)["at_round"] = 99
	out["leader_bath_at99"] = StageSchema.validate_leader(l, "bath_lifeguard.json", ctx)
	l = _j("res://data/leaders/bath_lifeguard.json")
	((l["stages"] as Array)[0] as Dictionary)["at_round"] = 0
	out["leader_bath_at0"] = StageSchema.validate_leader(l, "bath_lifeguard.json", ctx)
	l = _j("res://data/leaders/bath_lifeguard.json")
	l["passive"] = "nope"
	out["leader_bath_passive"] = StageSchema.validate_leader(l, "bath_lifeguard.json", ctx)
	l = _j("res://data/leaders/bath_lifeguard.json")
	l["schema_version"] = 2
	out["leader_bath_schema2"] = StageSchema.validate_leader(l, "bath_lifeguard.json", ctx)
	l = _j("res://data/leaders/park_ranger.json")
	l["starter_unit_id"] = "ghost_unit"
	out["leader_park_starter_ghost"] = StageSchema.validate_leader(l, "park_ranger.json", ctx)
	l = _j("res://data/leaders/park_ranger.json")
	l.erase("starter_name")
	out["leader_park_no_starter_name"] = StageSchema.validate_leader(l, "park_ranger.json", ctx)
	l = _j("res://data/leaders/warm_pad_keeper.json")
	l["id"] = "other_leader"
	out["leader_warm_id_mismatch"] = StageSchema.validate_leader(l, "warm_pad_keeper.json", ctx)
	l = _j("res://data/leaders/warm_pad_keeper.json")
	l["name"] = ""
	out["leader_warm_name_empty"] = StageSchema.validate_leader(l, "warm_pad_keeper.json", ctx)


func _roster_samples(ctx: Dictionary, out: Dictionary) -> void:
	var r := _j("res://data/roster/pool_24.json")
	r["mix"] = [11, 9, 4]
	out["roster_mix_bad"] = StageSchema.validate_roster(r, "pool_24.json", ctx)
	r = _j("res://data/roster/pool_24.json")
	(r["units"] as Array).append("ghost_unit")
	out["roster_pool_ghost_unit"] = StageSchema.validate_roster(r, "pool_24.json", ctx)
	r = _j("res://data/roster/reserve.json")
	r["units"] = ["snore_cotton", "snore_cotton"]
	out["roster_reserve_dup"] = StageSchema.validate_roster(r, "reserve.json", ctx)


func _combo_samples(ctx: Dictionary, out: Dictionary) -> void:
	var c := {"id": "combo_a", "player": [5], "enemy": [{"unit_id": ""}, {"unit_id": "ghost"}]}
	var e1: Array[String] = []
	StageSchema._check_combo_refs(c, "combo_a.json", ctx, e1)
	out["combo_a"] = e1
	var c2 := _j("res://data/stages/combo_box_squeeze.json")
	((c2["player"] as Array)[0] as Dictionary)["unit_id"] = "ghost_unit"
	var e2: Array[String] = []
	StageSchema._check_combo_refs(c2, "combo_box_squeeze.json", ctx, e2)
	out["combo_b"] = e2
	var c3 := _j("res://data/stages/combo_group_nap.json")
	((c3["enemy"] as Array)[0] as Dictionary)["unit_id"] = "ghost_enemy"
	var e3: Array[String] = []
	StageSchema._check_combo_refs(c3, "combo_group_nap.json", ctx, e3)
	out["combo_c"] = e3


func _samples() -> Dictionary:
	var out := {}
	var ctx := StageSchema.context()
	out["validate_all"] = StageSchema.validate_all()
	for stage_name in STAGE_FILES:
		var base := _j("res://data/stages/runs/%s.json" % stage_name)
		for mutation in STAGE_MUTATIONS:
			var s := _mutate_stage(base, mutation)
			out["stage_%s_%s" % [stage_name, mutation]] = StageSchema.validate_stage(
				s, "%s.json" % stage_name, ctx
			)
	_leader_samples(ctx, out)
	_roster_samples(ctx, out)
	_combo_samples(ctx, out)
	return out


func test_source_contract_static_and_no_reverse_ref() -> void:
	var schema_text := FileAccess.get_file_as_string(SCHEMA_SRC)
	var checks_text := FileAccess.get_file_as_string(CHECKS_SRC)
	var parts_text := FileAccess.get_file_as_string(PARTS_SRC)
	# 宿主行数锁与迁出后的薄委托
	assert_lte(schema_text.split("\n").size(), 221, "stage_schema.gd 必须 ≤220 行（不含末尾空行）")
	for name in ["validate_stage", "validate_leader", "validate_roster"]:
		assert_true(
			schema_text.find("StageSchemaChecks.%s(" % name) >= 0,
			"%s 需薄委托到 StageSchemaChecks" % name
		)
		assert_true(checks_text.find("static func %s(" % name) >= 0, "checks 需有 %s" % name)
	assert_true(schema_text.find("if ctx.is_empty() else ctx") >= 0, "宿主薄委托先补 context() 兜底")
	assert_true(schema_text.find("StageSchemaChecks._run_stage_file_exists") < 0)
	assert_true(
		schema_text.find("static func _run_stage_file_exists") < 0, "_run_stage_file_exists 已迁出"
	)
	for name in ["_json_files", "_parse_json_file", "_read_json_maybe"]:
		assert_true(
			schema_text.find("StageSchemaChecks.%s(" % name) >= 0,
			"%s 需薄委托到 StageSchemaChecks" % name
		)
		assert_true(checks_text.find("static func %s(" % name) >= 0, "checks 需有 %s" % name)
	# 校验实现只在 helper，不在宿主
	var events_text := FileAccess.get_file_as_string(EVENTS_SRC)
	assert_true(checks_text.find("禁止按关覆盖") >= 0 or events_text.find("禁止按关覆盖") >= 0)
	assert_true(schema_text.find("禁止按关覆盖") < 0)
	assert_true(schema_text.find("必须与文件名一致") < 0, "validate_* 实现已迁出宿主")
	assert_true(checks_text.find("必须与文件名一致") >= 0)
	# helper 全 static、不反向引用宿主、不碰节点；子校验走 StageSchemaParts
	assert_true(checks_text.find("\nfunc ") < 0, "StageSchemaChecks 只能有 static func")
	assert_true(checks_text.find("static func validate_stage(") >= 0)
	assert_true(checks_text.find("StageSchema.") < 0, "helper 不得反向引用 StageSchema")
	assert_true(checks_text.find("StageSchema(") < 0, "helper 不实例化 StageSchema")
	assert_true(checks_text.find("Node") < 0, "helper 不碰节点")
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
		"_is_int",
	]:
		assert_true(
			checks_text.find("StageSchemaParts.%s(" % name) >= 0,
			"checks 的 %s 走 StageSchemaParts" % name
		)
	assert_true(schema_text.find("StageSchemaParts.ECONOMY_OVERRIDE_KEYS") >= 0)


func test_sample_errors_sha_baseline() -> void:
	var samples := _samples()
	assert_eq(samples.size(), _SAMPLE_COUNT, "坏数据样本组数")
	assert_eq(samples["validate_all"], [] as Array[String])
	for key in samples.keys():
		if key == "validate_all":
			continue
		var errors: Array = samples[key]
		assert_gt(errors.size(), 0, "%s 必须产出校验错误" % str(key))
	var text := JSON.stringify(samples, "", true)
	assert_eq(text.sha256_text(), _SAMPLE_SHA, "102 组坏数据样本 errors 必须与拆分前逐字节一致")


func test_empty_ctx_fallback_host_delegates() -> void:
	var ctx := StageSchema.context()
	var good := _j("res://data/stages/runs/stage_1.json")
	assert_eq(StageSchema.validate_stage(good, "stage_1.json"), [] as Array[String])
	assert_eq(
		StageSchema.validate_stage(good, "stage_1.json"),
		StageSchema.validate_stage(good, "stage_1.json", ctx)
	)
	assert_eq(
		StageSchema.validate_stage(good, "stage_1.json", ctx),
		StageSchemaChecks.validate_stage(good, "stage_1.json", ctx)
	)
	var bad := _j("res://data/stages/runs/stage_1.json")
	(bad["economy"]["overrides"] as Dictionary)["wins_to_clear"] = 6
	assert_eq(
		StageSchema.validate_stage(bad, "stage_1.json"),
		StageSchema.validate_stage(bad, "stage_1.json", ctx)
	)
	# 空 ctx 交给 helper 直调会缺 units/events/roster_ids（兜底责任在宿主）
	assert_ne(
		StageSchema.validate_stage(good, "stage_1.json"),
		StageSchemaChecks.validate_stage(good, "stage_1.json", {})
	)
	var leader := _j("res://data/leaders/bath_lifeguard.json")
	leader["passive"] = "nope"
	assert_eq(
		StageSchema.validate_leader(leader, "bath_lifeguard.json"),
		StageSchema.validate_leader(leader, "bath_lifeguard.json", ctx)
	)
	var roster := _j("res://data/roster/pool_24.json")
	roster["mix"] = [11, 9, 4]
	assert_eq(
		StageSchema.validate_roster(roster, "pool_24.json"),
		StageSchema.validate_roster(roster, "pool_24.json", ctx)
	)
	assert_eq(
		StageSchema.validate_roster(roster, "pool_24.json", ctx),
		StageSchemaChecks.validate_roster(roster, "pool_24.json", ctx)
	)


func test_checks_direct_errors_match_host() -> void:
	var ctx := StageSchema.context()
	var e_stage: Array[String] = StageSchemaChecks.validate_stage(5, "x.json", ctx)
	assert_eq(e_stage, ["x.json: 顶层必须是对象"] as Array[String])
	assert_eq(StageSchema.validate_stage(5, "x.json", ctx), e_stage)
	var e_leader: Array[String] = StageSchemaChecks.validate_leader([], "x.json", ctx)
	assert_eq(e_leader, ["x.json: 顶层必须是对象"] as Array[String])
	assert_eq(StageSchema.validate_leader([], "x.json", ctx), e_leader)
	var e_roster: Array[String] = StageSchemaChecks.validate_roster(null, "x.json", ctx)
	assert_eq(e_roster, ["x.json: 顶层必须是对象"] as Array[String])
	assert_eq(StageSchema.validate_roster(null, "x.json", ctx), e_roster)
	var stage := _j("res://data/stages/runs/stage_1_hard.json")
	stage["unlock_after"] = "ghost_stage"
	var via_host := StageSchema.validate_stage(stage, "stage_1_hard.json", ctx)
	var via_checks := StageSchemaChecks.validate_stage(stage, "stage_1_hard.json", ctx)
	assert_eq(via_host, via_checks)
	assert_true(
		_has_error(via_checks, "unlock_after=ghost_stage 不存在于 runs/"), "走 _run_stage_file_exists"
	)


func test_run_stage_file_exists_moved() -> void:
	assert_true(StageSchemaChecks._run_stage_file_exists("stage_1"))
	assert_true(StageSchemaChecks._run_stage_file_exists("stage_1_hard"))
	assert_false(StageSchemaChecks._run_stage_file_exists("ghost_stage"))
	assert_false(StageSchemaChecks._run_stage_file_exists(""))
	assert_false(StageSchemaChecks._run_stage_file_exists("../runs/stage_1"))
	assert_false(StageSchemaChecks._run_stage_file_exists("sub/stage_1"))
	assert_eq(StageSchemaChecks.RUNS_DIR, "res://data/stages/runs")
	assert_eq(StageSchemaChecks.SCHEMA_VERSION, 1)


func test_io_helpers_delegates_match() -> void:
	var via_host := StageSchema._json_files("res://data/leaders")
	var via_checks := StageSchemaChecks._json_files("res://data/leaders")
	assert_eq(via_host, via_checks)
	assert_eq(via_host.size(), 3)
	assert_true(via_host.has("bath_lifeguard.json"))
	assert_eq(StageSchema._json_files("res://nope_dir"), [] as Array[String])
	assert_eq(
		StageSchema._parse_json_file("res://data/leaders/bath_lifeguard.json"),
		StageSchemaChecks._parse_json_file("res://data/leaders/bath_lifeguard.json")
	)
	assert_eq(StageSchema._parse_json_file("res://data/leaders/nope.json"), null)
	var e1: Array[String] = []
	var e2: Array[String] = []
	var r1: Variant = StageSchema._read_json_maybe("res://nope/x.json", "x.json", e1)
	var r2: Variant = StageSchemaChecks._read_json_maybe("res://nope/x.json", "x.json", e2)
	assert_eq(r1, r2)
	assert_eq(e1, e2)
	assert_eq(e1, ["x.json: 文件不存在"] as Array[String])
