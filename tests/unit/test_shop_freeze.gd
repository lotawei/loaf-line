extends GutTest

## 一局记忆 · 货架冻结：0 金冻结/解冻；刷新与下回合仍保留；买走后该格变空。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(7)
	return run


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func test_toggle_freeze_costs_zero_and_survives_reroll() -> void:
	var run := _loop()
	_skip_event(run)
	var gold0 := int(run.snapshot()["gold"])
	var offer0: Dictionary = run.shop_offers()[0]
	var unit_id := str(offer0.get("unit_id", ""))
	assert_false(bool(offer0.get("frozen", false)))
	assert_true(run.toggle_freeze_shop_slot(0), "应能冻结货架 0")
	assert_eq(int(run.snapshot()["gold"]), gold0, "冻结花费 0 金")
	assert_true(bool(run.shop_offers()[0].get("frozen", false)))
	assert_true(run.reroll_shop())
	var kept := false
	for offer in run.shop_offers():
		if bool(offer.get("frozen", false)) and str(offer.get("unit_id", "")) == unit_id:
			kept = true
	assert_true(kept, "冻结货品刷新后仍在")


func test_frozen_offer_carries_to_next_shop_and_clears_when_bought() -> void:
	var run := _loop()
	_skip_event(run)
	var unit_id := str(run.shop_offers()[1].get("unit_id", ""))
	assert_true(run.toggle_freeze_shop_slot(1))
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())
	var found := false
	var idx := -1
	for i in run.shop_offers().size():
		var offer: Dictionary = run.shop_offers()[i]
		if bool(offer.get("frozen", false)) and str(offer.get("unit_id", "")) == unit_id:
			found = true
			idx = i
			break
	assert_true(found, "冻结货品应带到下一回合商店")
	var gold := int(run.snapshot()["gold"])
	assert_true(run.buy_shop_slot(idx))
	assert_lt(int(run.snapshot()["gold"]), gold)
	var after: Dictionary = run.shop_offers()[idx]
	assert_true(
		bool(after.get("sold", false)) or after.is_empty() or str(after.get("unit_id", "")) == "",
		"买走后该格恢复为空/已售"
	)
	assert_false(bool(after.get("frozen", false)), "买走后不再冻结")


func test_offer_card_has_no_freeze_chip_and_right_click_still_freezes() -> void:
	## 货架卡顶只留「?」一个入口：不再叠「冻」小按钮；冻结走长按（另测）/右键。
	var run := _loop()
	_skip_event(run)
	var btn := Button.new()
	add_child_autofree(btn)
	var changed := {"ok": false}
	ShopFreezeGestures.wire_offer(btn, run, 0, func() -> void: changed["ok"] = true)
	assert_null(btn.get_node_or_null("FreezeChip"), "货架卡不再叠「冻」小按钮")
	ShopFreezeGestures.annotate_frozen(btn, false)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	btn.gui_input.emit(ev)
	assert_true(bool(changed["ok"]), "右键应能切换冻结")
	assert_true(bool(run.shop_offers()[0].get("frozen", false)))
	btn.gui_input.emit(ev)
	assert_false(bool(run.shop_offers()[0].get("frozen", false)), "再右键一次解冻")
