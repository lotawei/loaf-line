extends GutTest

## 一局记忆 · 小鱼干 / 旧纸箱开场效果，以及每只最多 1 件、三合一继承。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(19)
	return run


func _skip(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func test_dried_fish_feeds_adjacent_ally_at_battle_start() -> void:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var fed := false
	for ev in run.battle().events():
		if str(ev.get("type", "")) == "heal" and str(ev.get("skill_id", "")) == "dried_fish":
			fed = true
	assert_true(fed, "小鱼干开场应投喂相邻一只并治疗")


func test_old_box_hides_owner_for_one_beat() -> void:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "old_box"}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.is_untargetable(), "旧纸箱开场钻入：不可被选为目标")
	var hide_ev := false
	for ev in run.battle().events():
		if str(ev.get("type", "")) == "hide" and str(ev.get("source", "")) == "old_box":
			hide_ev = true
	assert_true(hide_ev, "应发出旧纸箱躲藏事件")


func test_receive_item_skips_occupied_piece_max_one_each() -> void:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	assert_true(run.debug("force_shop_event", {"id": "box_delivery"}))
	assert_true(run.accept_shop_event())
	var box_idx := -1
	for i in run.shop_offers().size():
		if str(run.shop_offers()[i].get("item_id", "")) == "old_box":
			box_idx = i
			break
	assert_gte(box_idx, 0, "纸箱到货后应有旧纸箱")
	run.debug("set_gold", {"amount": 20})
	assert_true(run.buy_shop_slot(box_idx))
	var left := run.field_piece(Board.Slot.FRONT_LEFT)
	var right := run.field_piece(Board.Slot.FRONT_RIGHT)
	assert_eq(str(left.get("item_id", "")), "dried_fish", "已有饰品的棋不会被第二件覆盖")
	assert_eq(str(right.get("item_id", "")), "old_box", "第二件装到没有饰品的棋")


func test_merge_inherits_one_item_and_extras_return_to_bench() -> void:
	var run := _loop()
	_skip(run)
	## 先只加两只并上场挂饰品，避免 add_bench 第三次时就地三合一
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1}))
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1}))
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_RIGHT, "item_id": "old_box"}))
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true}))
	assert_eq(run.bench_count(), 1)
	assert_true(run.debug("equip_bench_item", {"index": 0, "item_id": "dried_fish"}))
	## 第三只上场触发三合一（三件饰品都已挂好）
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	var merged_star := 0
	var merged_items := 0
	var loose_items := 0
	for slot in Board.SLOT_COUNT:
		var p: Dictionary = run.field_piece(slot)
		if p.is_empty():
			continue
		if str(p.get("unit_id", "")) == "corgi_wiggle":
			merged_star = int(p.get("star", 1))
			if str(p.get("item_id", "")) != "":
				merged_items += 1
		elif str(p.get("item_id", "")) != "":
			loose_items += 1
	for i in run.bench_count():
		var b := run.bench_piece(i)
		if str(b.get("unit_id", "")) == "corgi_wiggle":
			merged_star = maxi(merged_star, int(b.get("star", 1)))
			if str(b.get("item_id", "")) != "":
				merged_items += 1
		elif str(b.get("item_id", "")) != "":
			loose_items += 1
	assert_eq(merged_star, 2, "三合一应升到 2 星")
	assert_eq(merged_items, 1, "合成体只继承 1 件饰品")
	assert_eq(loose_items, 2, "多余饰品回备战席（纯饰品位或其他棋）")
