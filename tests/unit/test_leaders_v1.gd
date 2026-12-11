extends GutTest

## v1.0 第二刀：3 个带队人。规则在模拟层；界面只选与展示。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return RunLoop.new(catalog)


func test_leader_catalog_has_three_leaders() -> void:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	assert_eq(leaders.all_ids().size(), 3)
	assert_eq(str(leaders.get_leader("warm_pad_keeper").get("starter_unit_id", "")), "snore_cotton")
	assert_eq(str(leaders.get_leader("park_ranger").get("starter_unit_id", "")), "corgi_wiggle")
	assert_eq(str(leaders.get_leader("bath_lifeguard").get("starter_unit_id", "")), "otter_towel")


func test_apply_leader_adds_starter_to_bench_free() -> void:
	var run := _loop()
	run.start_run(3)
	var gold := int(run.snapshot()["gold"])
	assert_true(run.apply_leader("warm_pad_keeper"))
	assert_eq(str(run.snapshot().get("leader_id", "")), "warm_pad_keeper")
	assert_eq(run.bench_count(), 1)
	var piece := run.bench_piece(0)
	assert_eq(str(piece.get("unit_id", "")), "snore_cotton")
	assert_eq(int(piece.get("star", 0)), 1)
	assert_eq(int(run.snapshot()["gold"]), gold, "起始宠物不额外扣金")


func test_warm_pad_keeper_guarantees_shop_item_each_round() -> void:
	var run := _loop()
	run.start_run(11)
	run.apply_leader("warm_pad_keeper")
	## 刷新多回合商店，每回合都至少一件零食/饰品
	for _i in 5:
		if str(run.shop_event().get("state", "")) == "pending":
			run.skip_shop_event()
		var has_item := false
		for offer in run.shop_offers():
			if str(offer.get("item_id", "")) != "":
				has_item = true
				break
		assert_true(has_item, "暖垫店长每回合商店至少一件零食或小饰品")
		## 推进到下一回合商店
		run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT)
		assert_true(run.go_to_lineup())
		assert_true(run.begin_battle())
		run.debug("finish_battle", {"won": true})
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())


func test_bath_lifeguard_opens_puddle_on_player_back_middle() -> void:
	var run := _loop()
	run.start_run(5)
	run.apply_leader("bath_lifeguard")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	assert_true(
		run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE),
		"浴场救生员水洼在我方后中"
	)


func test_park_ranger_readies_back_support_skills() -> void:
	var run := _loop()
	run.start_run(7)
	run.apply_leader("park_ranger")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_RIGHT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var corgi := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var sparrow := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	assert_true(corgi.has_bandage_first_skill() or corgi._is_charged(), "摇尾巴第一拍准备好")
	assert_true(sparrow.has_bandage_first_skill() or sparrow._is_charged(), "合唱第一拍准备好")
