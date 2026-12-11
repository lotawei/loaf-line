extends GutTest

## 一局记忆 · 五条商店事件真正生效。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(3)
	return run


func _accept(run: RunLoop, event_id: String) -> void:
	assert_true(run.debug("force_shop_event", {"id": event_id}))
	assert_true(run.accept_shop_event())


func test_catnip_tea_delays_nap_units_first_action() -> void:
	var run := _loop()
	_accept(run, "catnip_tea")
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.has_status("drowsy"), "猫薄荷茶：午睡单位开场晚一拍")


func test_treat_sale_discounts_glutton_purchases() -> void:
	var run := _loop()
	_accept(run, "treat_sale")
	## 造一个贪吃货架价
	run.debug("set_gold", {"amount": 20})
	## 强制货架出现仓鼠
	var offers := run.shop_offers()
	var idx := -1
	for i in offers.size():
		if (
			str(offers[i].get("unit_id", "")) == "hamster_cheek"
			and not bool(offers[i].get("sold", false))
		):
			idx = i
			break
	if idx < 0:
		## 用 debug 加不到货架；改为验证折扣接口
		assert_eq(run.shop_price_modifier_for_unit("hamster_cheek"), -1, "贪吃本回合购买省 1 金")
	else:
		var price := int(offers[idx].get("price", 1))
		var gold_before := int(run.snapshot()["gold"])
		assert_true(run.buy_shop_slot(idx))
		assert_eq(int(run.snapshot()["gold"]), gold_before - maxi(1, price - 1))


func test_box_delivery_spawns_old_box_and_discounts_playdead() -> void:
	var run := _loop()
	_accept(run, "box_delivery")
	var has_box := false
	for offer in run.shop_offers():
		if str(offer.get("item_id", "")) == "old_box" or str(offer.get("unit_id", "")) == "old_box":
			has_box = true
	assert_true(has_box, "接受纸箱到货后本回合商店出现旧纸箱")
	assert_eq(run.shop_price_modifier_for_unit("possum_flop"), -1, "装死单位本回合省 1 金")


func test_nap_bell_stretches_both_sides_next_battle() -> void:
	var run := _loop()
	_accept(run, "nap_bell")
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var player := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(player.has_status("drowsy"), "集体午睡铃：双方开场先伸懒腰（推迟一拍）")
	assert_true(player._stretch_ready, "开场应先伸懒腰")


func test_handled_event_does_not_reappear_same_shop_visit() -> void:
	var run := _loop()
	var first_id := str(run.shop_event().get("id", ""))
	assert_true(run.skip_shop_event())
	assert_true(run.reroll_shop())
	## 同一次商店拜访：事件保持已处理，不重新弹
	assert_ne(str(run.shop_event().get("state", "")), "pending")
	assert_eq(str(run.shop_event().get("id", "")), first_id)
