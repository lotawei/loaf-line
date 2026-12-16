extends GutTest

## 敌阵与货架权重属于内容：应放在 data/stages 由系统读表，而不是写死在 sim/run_loop.gd。
## 这组测试证明「改表能改到结果」。

const ENEMY_PLANS_PATH := "res://data/stages/enemy_plans.json"
const SHOP_WEIGHTS_PATH := "res://data/stages/shop_weights.json"


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _loop() -> RunLoop:
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	return run


func _skip_shop_event_if_needed(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _table_rounds() -> Dictionary:
	var data := _read_json(ENEMY_PLANS_PATH)
	var raw_rounds: Variant = data.get("rounds", {})
	if typeof(raw_rounds) != TYPE_DICTIONARY:
		return {}
	var rounds: Dictionary = {}
	for key in (raw_rounds as Dictionary).keys():
		var entries: Array = []
		for raw_entry in (raw_rounds as Dictionary)[key] as Array:
			var entry: Dictionary = raw_entry
			(
				entries
				. append(
					{
						"slot": int(entry.get("slot", -1)),
						"unit_id": str(entry.get("unit_id", "")),
						"star": int(entry.get("star", 1)),
					}
				)
			)
		rounds[int(str(key))] = entries
	return rounds


func _table_weights() -> Array:
	var data := _read_json(SHOP_WEIGHTS_PATH)
	var raw_bands: Variant = data.get("weights", [])
	if typeof(raw_bands) != TYPE_ARRAY:
		return []
	var weights: Array = []
	for raw_band in raw_bands as Array:
		var band: Array = []
		for raw_weight in raw_band as Array:
			band.append(int(raw_weight))
		weights.append(band)
	return weights


func _apply_tables(run: RunLoop, plans: Dictionary, weights: Array) -> void:
	run.apply_stage_tables(plans, weights)


func _band(run: RunLoop) -> Array:
	return run._shop_weight_band()


func test_enemy_plans_come_from_data_table() -> void:
	var rounds := _table_rounds()
	assert_false(rounds.is_empty(), "data/stages/enemy_plans.json 应有 rounds 表")
	var run := _loop()
	for round_index in [1, 4, 8]:
		run._round_index = round_index
		assert_eq(
			run._enemy_plan_for_round(),
			rounds.get(round_index, []),
			"R%d 敌阵条目须逐字来自 JSON" % round_index
		)
	run._round_index = 8
	assert_eq(run._enemy_plan_for_round().size(), 5, "R8 应有 5 只敌人")


func test_shop_weights_come_from_data_table() -> void:
	var weights := _table_weights()
	assert_eq(weights.size(), 6, "货架权重六档来自 JSON")
	assert_eq(weights[0], [88, 10, 2], "R1 档权重与数据一致（常见为主，便宜好凑 2★）")
	var run := _loop()
	run._round_index = 1
	assert_eq(_band(run), [88, 10, 2], "R1 取到的档位来自 JSON")
	run._round_index = 6
	assert_eq(_band(run), [54, 31, 15], "R6 取到的档位来自 JSON")


func test_enemy_plan_edit_reaches_battle_lineup() -> void:
	var run := _loop()
	_apply_tables(run, {1: [{"slot": 0, "unit_id": "corgi_wiggle", "star": 2}]}, [[100, 0, 0]])
	run._round_index = 1
	assert_eq(run._enemy_plan_for_round().size(), 1, "改表后 R1 只有 1 只敌人")
	var piece := run.enemy_field_piece(0)
	assert_eq(str(piece.get("unit_id", "")), "corgi_wiggle", "敌阵内容跟着表走")
	assert_eq(int(piece.get("star", 0)), 2, "星级跟着表走")
	assert_true(run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1}))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var enemy: Combatant = run.battle().get_combatant(Battle.Side.ENEMY, 0)
	assert_not_null(enemy, "表里的 0 号位应站上敌人")
	if enemy != null:
		var def := _catalog().get_unit("corgi_wiggle")
		var want_atk := maxi(1, int(round(float(int(def.get("atk", 1))) * run._star_multiplier(2))))
		assert_eq(enemy.atk, want_atk, "敌阵按 2★ 倍率结算攻击")
	assert_null(run.battle().get_combatant(Battle.Side.ENEMY, 4), "改表后 4 号位没有敌人")


func test_shop_weight_edit_limits_rarity_roll() -> void:
	var run := _loop()
	_apply_tables(run, {}, [[100, 0, 0]])
	assert_eq(_band(run), [100, 0, 0], "权重表可被替换")
	for _i in 40:
		assert_eq(run._roll_rarity(_band(run)), "common", "100/0/0 只出 common")
	_apply_tables(run, {}, [[0, 100, 0]])
	for _i in 40:
		assert_eq(run._roll_rarity(_band(run)), "uncommon", "0/100/0 只出 uncommon")


func test_shop_weight_band_clamps_by_round() -> void:
	var run := _loop()
	_apply_tables(run, {}, [[1, 0, 0], [2, 0, 0], [3, 0, 0]])
	run._round_index = 1
	assert_eq(_band(run), [1, 0, 0], "第 1 回合用第 1 档：权重表从 round 1 起逐档爬升")
	run._round_index = 2
	assert_eq(_band(run), [2, 0, 0], "第 2 回合用第 2 档")
	run._round_index = 9
	assert_eq(_band(run), [3, 0, 0], "超出档位取最后一档")


func test_missing_enemy_table_still_playable() -> void:
	var run := _loop()
	_apply_tables(run, {}, [[100, 0, 0]])
	run._round_index = 5
	var plan := run._enemy_plan_for_round()
	assert_gt(plan.size(), 0, "读不到敌阵表也要有可打的兜底敌阵")
	for entry in plan:
		var slot := int(entry.get("slot", -1))
		assert_true(slot >= 0 and slot < Board.SLOT_COUNT, "兜底敌阵站位合法")
		assert_true(str(entry.get("unit_id", "")) in _catalog().unit_ids(), "兜底敌阵只用已有棋子")
