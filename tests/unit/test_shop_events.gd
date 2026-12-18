extends GutTest

## 商店事件：每回合最多一个；花 1 金接受或 0 金跳过；出现时未默认生效。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	return run


func test_event_catalog_loads_five_design_events() -> void:
	var catalog := ShopEventCatalog.new()
	catalog.load_all()
	var ids := catalog.all_ids()
	ids.sort()
	assert_eq(ids, ["box_delivery", "catnip_tea", "nap_bell", "shower", "treat_sale"], "五条事件对齐策划")
	assert_eq(
		catalog.enabled_ids(),
		["box_delivery", "catnip_tea", "nap_bell", "shower", "treat_sale"],
		"五条事件全部启用"
	)
	var shower := catalog.get_event("shower")
	assert_eq(str(shower.get("name", "")), "阵雨")
	assert_eq(int(shower.get("accept_cost", -1)), 1)
	assert_true(bool(shower.get("enabled", false)), "阵雨已重开")
	assert_true(bool(catalog.get_event("catnip_tea").get("enabled", false)), "猫薄荷茶已重开")
	assert_true(bool(catalog.get_event("treat_sale").get("enabled", false)), "小鱼干打折已重开")


func test_stage_1_enables_all_five_events() -> void:
	var run := _loop()
	assert_eq(
		run._event_catalog.drawable_ids(),
		["box_delivery", "catnip_tea", "nap_bell", "shower", "treat_sale"],
		"stage_1 events.enabled 与 data 都全开 5 条"
	)


func test_stage_events_enabled_narrows_draw_pool() -> void:
	var catalog := ShopEventCatalog.new()
	catalog.load_all()
	catalog.apply_stage_events({"enabled": ["shower"]})
	assert_eq(catalog.drawable_ids(), ["shower"], "关卡只列一条时只抽那一条")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for _i in 20:
		assert_eq(str(catalog.pick_random(rng).get("id", "")), "shower")
	catalog.apply_stage_events({})
	assert_eq(catalog.drawable_ids().size(), 5, "缺省 events.enabled = 全部 data enabled 事件")


func test_shop_opens_with_at_most_one_pending_event_not_applied() -> void:
	var run := _loop()
	var ev: Dictionary = run.shop_event()
	assert_false(ev.is_empty(), "精益环每回合提供一条待决策事件，便于 UI 契约")
	assert_eq(str(ev.get("state", "")), "pending", "出现时未默认生效")
	assert_eq(int(ev.get("accept_cost", -1)), 1)
	assert_false(bool(run.snapshot().get("event_applied", false)))


func test_accept_shop_event_costs_one_gold() -> void:
	var run := _loop()
	var gold_before := int(run.snapshot()["gold"])
	assert_true(run.accept_shop_event())
	assert_eq(int(run.snapshot()["gold"]), gold_before - 1)
	assert_eq(str(run.shop_event().get("state", "")), "accepted")
	assert_false(run.accept_shop_event(), "已决策不可再接受")


func test_skip_shop_event_costs_zero() -> void:
	var run := _loop()
	var gold_before := int(run.snapshot()["gold"])
	assert_true(run.skip_shop_event())
	assert_eq(int(run.snapshot()["gold"]), gold_before)
	assert_eq(str(run.shop_event().get("state", "")), "skipped")
	assert_false(run.skip_shop_event())


func test_reroll_does_not_spawn_second_event() -> void:
	var run := _loop()
	var first_id := str(run.shop_event().get("id", ""))
	assert_true(run.reroll_shop())
	assert_eq(str(run.shop_event().get("id", "")), first_id, "刷新货架不另开第二条事件")
	assert_eq(str(run.shop_event().get("state", "")), "pending")


func test_accepted_shower_applies_wet_at_battle_start() -> void:
	var run := _loop()
	run.debug("force_shop_event", {"id": "shower"})
	assert_true(run.accept_shop_event())
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var battle := run.battle()
	var player := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(player.has_status("wet"), "接受阵雨后开局带湿")


func test_cannot_leave_shop_with_pending_event() -> void:
	var run := _loop()
	assert_eq(str(run.shop_event().get("state", "")), "pending")
	assert_false(run.go_to_lineup())
	assert_true(run.accept_shop_event())
	assert_true(run.go_to_lineup())
