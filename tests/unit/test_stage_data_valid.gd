extends GutTest

## 唯一关卡校验器：仓里所有 stage / leader / pool / combo 引用 0 错 + 逐条负例必须报可读错误。

const STAGE_PATH := "res://data/stages/runs/stage_1.json"
const LEADER_PATH := "res://data/leaders/bath_lifeguard.json"


func _stage_copy() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAGE_PATH))
	assert_true(typeof(parsed) == TYPE_DICTIONARY)
	return (parsed as Dictionary).duplicate(true)


func _leader_copy() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEADER_PATH))
	assert_true(typeof(parsed) == TYPE_DICTIONARY)
	return (parsed as Dictionary).duplicate(true)


func _stage_errors(stage: Dictionary) -> Array[String]:
	return StageSchema.validate_stage(stage, "stage_1.json", StageSchema.context())


func _has_error(errors: Array[String], needle: String) -> bool:
	for err in errors:
		if err.find(needle) >= 0:
			return true
	return false


func test_repo_stage_data_has_zero_errors() -> void:
	var errors: Array[String] = StageSchema.validate_all()
	assert_eq(errors.size(), 0, "\n".join(errors))
	var stage := StageCatalog.new().load_run_stage("stage_1")
	assert_false(stage.is_empty(), "合法 stage_1 应能通过校验并加载")
	assert_eq(StageCatalog.new().load_stage_index(), ["stage_1", "stage_2", "stage_1_hard"])
	var stage2 := StageCatalog.new().load_run_stage("stage_2")
	assert_false(stage2.is_empty(), "合法 stage_2 应能通过校验并加载")
	assert_eq(str(stage2.get("id", "")), "stage_2")
	assert_eq(int(stage2.get("order", 0)), 2)
	assert_eq((stage2.get("rounds", []) as Array).size(), 6, "stage_2 也是 6 回合")
	var stage2_events: Dictionary = stage2.get("events", {})
	assert_eq((stage2_events.get("enabled", []) as Array).size(), 4, "stage_2 裁掉 1 条事件保留 4 条")


func test_negative_missing_rounds() -> void:
	var stage := _stage_copy()
	stage.erase("rounds")
	var errors := _stage_errors(stage)
	assert_gt(errors.size(), 0, "缺 rounds 必须报错")
	assert_true(_has_error(errors, "rounds"), "报错应指出 rounds")


func test_negative_unknown_unit_id() -> void:
	var stage := _stage_copy()
	var rounds: Array = stage["rounds"]
	var first: Dictionary = rounds[0]
	var enemy: Array = first["enemy"]
	var entry: Dictionary = enemy[0]
	entry["unit_id"] = "ghost_no_such"
	var errors := _stage_errors(stage)
	assert_true(_has_error(errors, "ghost_no_such"), "报错应带不存在的 unit_id")
	assert_true(_has_error(errors, "不存在"), "报错应说明 unit_id 不存在")


func test_negative_duplicate_slot_in_round() -> void:
	var stage := _stage_copy()
	var rounds: Array = stage["rounds"]
	var second: Dictionary = rounds[1]
	var enemy: Array = second["enemy"]
	var first_slot := int((enemy[0] as Dictionary)["slot"])
	var second_entry: Dictionary = enemy[1]
	second_entry["slot"] = first_slot
	var errors := _stage_errors(stage)
	assert_true(_has_error(errors, "slot"), "报错应指出 slot 重复")


func test_negative_star_out_of_range() -> void:
	var stage := _stage_copy()
	var rounds: Array = stage["rounds"]
	var first: Dictionary = rounds[0]
	var enemy: Array = first["enemy"]
	var entry: Dictionary = enemy[0]
	entry["star"] = 4
	var errors := _stage_errors(stage)
	assert_true(_has_error(errors, "star=4"), "报错应指出 star=4 越界")


func test_negative_shop_weights_wrong_length() -> void:
	var stage := _stage_copy()
	var rounds: Array = stage["rounds"]
	var first: Dictionary = rounds[0]
	first["shop_weights"] = [54, 31]
	var errors := _stage_errors(stage)
	assert_true(_has_error(errors, "shop_weights"), "报错应指出 shop_weights")
	assert_true(_has_error(errors, "长度 3"), "报错应说明长度必须为 3")


func test_negative_leader_at_round_beyond_longest_stage() -> void:
	var leader := _leader_copy()
	var stage_text := str(leader.get("passive", ""))
	var passive_id := str(leader.get("passive_id", ""))
	leader["stages"] = [
		{
			"index": 1,
			"at_round": 99,
			"name": "坏阶段",
			"text": stage_text,
			"effects": [{"type": passive_id, "params": {}}],
		}
	]
	var errors: Array[String] = StageSchema.validate_leader(
		leader, "bath_lifeguard.json", StageSchema.context()
	)
	assert_true(_has_error(errors, "at_round=99"), "报错应指出 at_round=99")
	assert_true(_has_error(errors, "超过"), "报错应说明超过最长关卡回合数")


func test_negative_forbidden_economy_override() -> void:
	var stage := _stage_copy()
	var economy: Dictionary = stage["economy"]
	var overrides: Dictionary = economy["overrides"]
	overrides["wins_to_clear"] = 6
	var errors := _stage_errors(stage)
	assert_true(_has_error(errors, "wins_to_clear"), "wins_to_clear 禁止按关覆盖")
	assert_true(_has_error(errors, "禁止"), "报错应说明禁止覆盖")
