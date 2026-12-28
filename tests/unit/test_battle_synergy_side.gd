extends GutTest

## 战斗双方羁绊 1/2（数据层）：SynergyModel.analyze_side 按 side 分析（我方/敌方），
## analyze 委托 PLAYER 且输出逐字段一致；active_entries 只留已激活；side 文案双表。


func before_each() -> void:
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _place_player(run: RunLoop, unit_id: String, slot: int, star: int = 1) -> void:
	assert_true(
		bool(run.debug("add_bench", {"unit_id": unit_id, "star": star})), "加备战 %s" % unit_id
	)
	assert_true(run.place_from_bench(run.bench_count() - 1, slot), "上阵 %s" % unit_id)


func _advance_to_round(run: RunLoop, round_index: int) -> void:
	## 用 debug finish_battle + return_to_shop 推进到目标回合（上阵阶段即可读敌阵）。
	var guard := 0
	while int(run.snapshot().get("round_index", 0)) < round_index:
		guard += 1
		if guard > 32:
			assert_true(false, "round 推进超上限")
			return
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			_place_player(run, "hamster_cheek", Board.Slot.FRONT_LEFT, 3)
		if str(run.shop_event().get("state", "")) == "pending":
			run.skip_shop_event()
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
			assert_true(run.go_to_lineup())
		if int(run.snapshot()["phase"]) == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle())
		if int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		if int(run.snapshot()["phase"]) == RunLoop.Phase.RUN_CLEAR:
			break


func test_analyze_matches_analyze_side_player() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	_place_player(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	_place_player(run, "owl_tilt", Board.Slot.BACK_MIDDLE)
	var legacy := SynergyModel.analyze(catalog, run)
	var side := SynergyModel.analyze_side(catalog, run, Battle.Side.PLAYER)
	assert_eq(JSON.stringify(side), JSON.stringify(legacy), "analyze 委托 PLAYER 逐字段一致")
	assert_eq(side.keys().size(), 3, "三键结构")
	for key in ["entries", "by_habit", "all"]:
		assert_true(side.has(key), "有键 %s" % key)
	assert_eq(int((side["by_habit"]["nap"] as Dictionary)["count"]), 2)
	assert_eq(str((side["by_habit"]["nap"] as Dictionary)["state"]), SynergyModel.STATE_ACTIVE)


func test_analyze_side_enemy_counts_and_tier() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	_advance_to_round(run, 2)
	assert_eq(int(run.snapshot()["round_index"]), 2, "已在第 2 回合")
	# 第 2 回合敌阵：snore_cotton + capybara_drift 都有 nap → 2 档激活；
	# corgi_wiggle + snore_cotton 都有 fluffy → 2 档激活；tianmingren 2 只。
	var enemy := SynergyModel.analyze_side(catalog, run, Battle.Side.ENEMY)
	var nap: Dictionary = enemy["by_habit"]["nap"]
	assert_eq(int(nap["count"]), 2, "敌方 nap 计数")
	assert_eq(int(nap["active_tier"]), 2, "敌方 nap 已激活 2 档")
	assert_eq(str(nap["state"]), SynergyModel.STATE_ACTIVE)
	var fluffy: Dictionary = enemy["by_habit"]["fluffy"]
	assert_eq(int(fluffy["count"]), 2, "敌方 fluffy 计数")
	assert_eq(int(fluffy["active_tier"]), 2, "敌方 fluffy 已激活")
	var tmr: Dictionary = enemy["by_habit"]["tianmingren"]
	assert_eq(int(tmr["count"]), 2, "敌方 tianmingren 计数")
	assert_eq(int(tmr["active_tier"]), 2, "敌方 tianmingren 已激活")
	# 携带棋子名单取敌方
	var nap_units: Array = nap["units"]
	_nap_units_has(nap_units, "snore_cotton")
	_nap_units_has(nap_units, "capybara_drift")
	# 我方（只有 hamster_cheek 一只）不该被算进敌方分析
	var player := SynergyModel.analyze_side(catalog, run, Battle.Side.PLAYER)
	assert_eq(int(player["by_habit"]["nap"]["count"]), 0, "我方 nap 0")
	assert_true(SynergyModel.active_entries(player).is_empty(), "我方只有 glutton 1 只 → 无激活")


func _nap_units_has(units: Array, unit_id: String) -> void:
	var unit_label := RunNames.unit(_catalog(), unit_id)
	for raw in units:
		if str(raw).begins_with("%s★" % unit_label):
			return
	assert_true(false, "携带棋子名单应含 %s（实际 %s）" % [unit_id, str(units)])


func test_enemy_counts_ignore_player_field_and_dedup_unit_id() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	# 我方摆两只同名不同星（不合并）→ 只算 1 点 nap
	_place_player(run, "snore_cotton", Board.Slot.FRONT_LEFT, 1)
	_place_player(run, "snore_cotton", Board.Slot.FRONT_RIGHT, 2)
	var player := SynergyModel.analyze_side(catalog, run, Battle.Side.PLAYER)
	assert_eq(int(player["by_habit"]["nap"]["count"]), 1, "玩家同名两只只算 1 点")
	assert_eq(str(player["by_habit"]["nap"]["state"]), SynergyModel.STATE_NEAR)
	# 第 1 回合敌阵 possum_flop + hamster_cheek：与我方 nap 无关
	var enemy := SynergyModel.analyze_side(catalog, run, Battle.Side.ENEMY)
	assert_eq(int(enemy["by_habit"]["nap"]["count"]), 0, "敌方第 1 回合无 nap")
	assert_eq(int(enemy["by_habit"]["playdead"]["count"]), 1)
	assert_eq(int(enemy["by_habit"]["glutton"]["count"]), 1)
	assert_eq(int(enemy["by_habit"]["nap"]["units"].size()), 0)


func test_active_entries_only_active_and_stable_order() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	_place_player(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	_place_player(run, "owl_tilt", Board.Slot.BACK_MIDDLE)
	var analysis := SynergyModel.analyze(catalog, run)
	var active := SynergyModel.active_entries(analysis)
	var expected: Array = []
	for entry in analysis["entries"]:
		if str((entry as Dictionary)["state"]) == SynergyModel.STATE_ACTIVE:
			expected.append(entry)
	assert_eq(JSON.stringify(active), JSON.stringify(expected), "只留激活且沿用既有排序")
	assert_eq(active.size(), 1, "只有 nap 激活")
	assert_eq(str((active[0] as Dictionary)["id"]), "nap")
	for entry in active:
		assert_eq(str((entry as Dictionary)["state"]), SynergyModel.STATE_ACTIVE)


func test_enemy_round1_has_no_active_entries() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	var enemy := SynergyModel.analyze_side(catalog, run, Battle.Side.ENEMY)
	assert_true(SynergyModel.active_entries(enemy).is_empty(), "R1 敌阵各 1 只 → 无激活")
	assert_eq(enemy["entries"].size(), 2, "entries 仍含 2 条 1 只羁绊")


func test_null_run_and_out_of_range_slots_safe() -> void:
	var catalog := _catalog()
	var enemy := SynergyModel.analyze_side(catalog, null, Battle.Side.ENEMY)
	assert_true((enemy["entries"] as Array).is_empty(), "run=null 无 entries")
	assert_eq((enemy["all"] as Array).size(), 9, "all 仍列 9 条")
	for entry in enemy["all"]:
		assert_eq(int((entry as Dictionary)["count"]), 0)
	var run := RunLoop.new(catalog)
	run.start_run(1)
	assert_eq(run.enemy_field_piece(-1), {}, "负 slot 返回空")
	assert_eq(run.enemy_field_piece(Board.SLOT_COUNT), {}, "越界 slot 返回空")


func test_side_labels_i18n_zh_en() -> void:
	assert_eq(I18n.t("synergy.side_enemy"), "敌方")
	assert_eq(I18n.t("synergy.side_player"), "我方")
	assert_true(I18n.set_locale("en_US"))
	assert_eq(I18n.t("synergy.side_enemy"), "Enemy")
	assert_eq(I18n.t("synergy.side_player"), "Ally")
	var cjk := RegEx.new()
	assert_eq(cjk.compile("[\\x{4e00}-\\x{9fff}]"), OK)
	assert_null(cjk.search(I18n.t("synergy.side_enemy")))
	assert_null(cjk.search(I18n.t("synergy.side_player")))
	I18n.reset()
	assert_eq(I18n.t("synergy.side_enemy"), "敌方", "reset 回默认中文")
