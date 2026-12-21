extends GutTest

## 关卡数据（data/stages/runs/stage_1.json）：敌阵逐回合、货架权重逐回合、关长度 = rounds.length。
## 这组测试证明「改表能改到结果」，且旧 apply_stage_tables 注入入口仍可用。

const STAGE_ID := "stage_1"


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


func _stage() -> Dictionary:
	return StageCatalog.new().load_run_stage(STAGE_ID)


func _table_rounds() -> Dictionary:
	var rounds: Dictionary = {}
	var raw_rounds: Variant = _stage().get("rounds", [])
	if typeof(raw_rounds) != TYPE_ARRAY:
		return {}
	for raw_round in raw_rounds as Array:
		var d: Dictionary = raw_round
		var entries: Array = []
		for raw_entry in d.get("enemy", []) as Array:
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
		rounds[int(d.get("round", -1))] = entries
	return rounds


func _table_band(round_no: int) -> Array:
	var raw_rounds: Variant = _stage().get("rounds", [])
	if typeof(raw_rounds) == TYPE_ARRAY:
		for raw_round in raw_rounds as Array:
			var d: Dictionary = raw_round
			if int(d.get("round", -1)) == round_no:
				var band: Array = []
				for weight in d.get("shop_weights", []) as Array:
					band.append(int(weight))
				return band
	return []


func _apply_tables(run: RunLoop, plans: Dictionary, weights: Array) -> void:
	run.apply_stage_tables(plans, weights)


func _band(run: RunLoop) -> Array:
	return run._shop_weight_band()


func test_stage_enemy_plans_come_from_data_table() -> void:
	var rounds := _table_rounds()
	assert_eq(rounds.size(), 6, "stage_1 应有 6 回合敌阵（6 回合 / 6 胜）")
	var run := _loop()
	for round_index in [1, 4, 6]:
		run._round_index = round_index
		assert_eq(
			run._enemy_plan_for_round(),
			rounds.get(round_index, []),
			"R%d 敌阵条目须逐字来自 stage_1.json" % round_index
		)
	run._round_index = 6
	assert_eq(run._enemy_plan_for_round().size(), 5, "R6 应有 5 只敌人")


func test_stage_shop_weights_are_explicit_per_round() -> void:
	assert_eq(_table_band(1), [88, 10, 2], "R1 档权重与数据一致（常见为主，便宜好凑 2★）")
	assert_eq(_table_band(2), [80, 16, 4], "R2 权重")
	assert_eq(_table_band(3), [72, 21, 7], "R3 权重")
	assert_eq(_table_band(4), [66, 25, 9], "R4 权重")
	assert_eq(_table_band(5), [60, 28, 12], "R5 权重")
	assert_eq(_table_band(6), [54, 31, 15], "R6 权重（终点 54/31/15）")
	var prev := [100, 0, 0]
	var run := _loop()
	for round_index in range(1, 7):
		run._round_index = round_index
		var band := _table_band(round_index)
		assert_eq(_band(run), band, "R%d 权重来自 stage_1.json" % round_index)
		assert_eq(int(band[0]) + int(band[1]) + int(band[2]), 100, "R%d 权重和为 100" % round_index)
		assert_lt(int(band[0]), int(prev[0]), "R%d 常见权重逐档递减" % round_index)
		assert_gte(int(band[1]), int(prev[1]), "R%d 少见权重逐档不降" % round_index)
		assert_gte(int(band[2]), int(prev[2]), "R%d 稀有降权逐档不降" % round_index)
		prev = band


func test_round_cap_comes_from_stage_rounds_length() -> void:
	var run := _loop()
	assert_eq(run._round_cap(), 6, "关长度 = stage_1 rounds.length = 6 胜通关")
	assert_eq(int(run.snapshot()["wins_to_clear"]), 6, "snapshot 带 wins_to_clear")
	assert_eq(int(run.snapshot()["max_hearts"]), 5, "snapshot 带本关开局心数（stage_1 覆盖 5）")
	assert_eq(
		StageCatalog.new().load_stage_index(),
		["stage_1", "stage_2", "stage_1_hard"],
		"runs/index.json 顺序索引（困难关分支在末尾）"
	)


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


func test_injected_weight_bands_index_from_one() -> void:
	var run := _loop()
	_apply_tables(run, {}, [[1, 0, 0], [2, 0, 0], [3, 0, 0]])
	run._round_index = 1
	assert_eq(_band(run), [1, 0, 0], "第 1 回合用第 1 档")
	run._round_index = 2
	assert_eq(_band(run), [2, 0, 0], "第 2 回合用第 2 档")
	run._round_index = 3
	assert_eq(_band(run), [3, 0, 0], "第 3 回合用第 3 档")


func test_overshoot_round_clamps_to_final_enemy_and_weights() -> void:
	## 败场让 round_index 超过 rounds.length 时，复用最终档，而不是空表。
	var run := _loop()
	var cap := run._round_cap()
	run._round_index = cap
	var final_plan: Array = run._enemy_plan_for_round()
	var final_band: Array = _band(run)
	run._round_index = cap + 2
	assert_eq(run._enemy_plan_for_round(), final_plan, "越界敌阵 = 最终回合")
	assert_eq(_band(run), final_band, "越界权重 = 最终回合")


func test_hud_wins_and_hearts_copy_follow_stage_data() -> void:
	## HUD 显示「胜 0/6」「❤ 5/5」：wins_to_clear 与 max_hearts 都来自关卡数据，不写死 8 回合 / 6 心。
	var run := _loop()
	var host := Control.new()
	add_child_autofree(host)
	var hud := HudBar.new()
	hud.build(host)
	hud.refresh(run.snapshot())
	var wins_label := hud.find_child("HudWins", true, false) as Label
	var hearts_label := hud.find_child("HudHearts", true, false) as Label
	assert_not_null(wins_label, "HUD 有胜场标签")
	assert_not_null(hearts_label, "HUD 有心数标签")
	if wins_label != null:
		assert_eq(wins_label.text, "胜 0/6", "胜场分母 = stage_1 rounds.length（6 胜通关）")
	if hearts_label != null:
		assert_eq(hearts_label.text, "❤ 5/5", "心数 = 关卡覆盖的 starting_hearts（5）")
