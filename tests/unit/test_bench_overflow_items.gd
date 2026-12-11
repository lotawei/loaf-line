extends GutTest

## 备战席里的纯饰品（三合一多余饰品 / 无处可装的饰品）：不能当棋子上场，能装到没饰品的棋上。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(19)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	return run


func _merge_three_corgis_with_items(run: RunLoop) -> void:
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run.debug("equip_item", {"slot": Board.Slot.FRONT_RIGHT, "item_id": "old_box"})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.debug("equip_bench_item", {"index": 0, "item_id": "dried_fish"})
	run.place_from_bench(0, Board.Slot.BACK_LEFT)


func _loose(run: RunLoop) -> Array:
	var out: Array = []
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "":
			out.append(i)
	return out


func test_loose_item_cannot_be_placed_on_empty_field_slot() -> void:
	var run := _loop()
	_merge_three_corgis_with_items(run)
	var loose := _loose(run)
	assert_eq(loose.size(), 2)
	assert_false(run.place_from_bench(int(loose[0]), Board.Slot.BACK_RIGHT), "纯饰品不能占场上站位")
	assert_true(run.field_piece(Board.Slot.BACK_RIGHT).is_empty(), "空格仍为空")
	assert_eq(_loose(run).size(), 2, "纯饰品仍在备战席")


func test_auto_place_never_puts_loose_item_on_field() -> void:
	var run := _loop()
	_merge_three_corgis_with_items(run)
	run.auto_place_best()
	for slot in Board.SLOT_COUNT:
		var p := run.field_piece(slot)
		if not p.is_empty():
			assert_ne(str(p.get("unit_id", "")), "", "场上不应出现纯饰品")
	assert_eq(_loose(run).size(), 2, "纯饰品留在备战席")
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle(), "开战后不应因纯饰品报未知棋子")


func test_loose_item_dropped_on_unit_without_item_equips_it() -> void:
	var run := _loop()
	_merge_three_corgis_with_items(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(run.bench_count() - 1, Board.Slot.BACK_RIGHT)
	var loose := _loose(run)
	var item_id := str(run.bench_piece(int(loose[0])).get("item_id", ""))
	assert_true(run.place_from_bench(int(loose[0]), Board.Slot.BACK_RIGHT), "放到没饰品的棋上应装备")
	assert_eq(run.field_unit_id(Board.Slot.BACK_RIGHT), "otter_towel", "目标棋留在原位，不被换下")
	assert_eq(str(run.field_piece(Board.Slot.BACK_RIGHT).get("item_id", "")), item_id)
	assert_eq(_loose(run).size(), 1)


func test_loose_item_dropped_on_unit_with_item_is_refused() -> void:
	var run := _loop()
	_merge_three_corgis_with_items(run)
	var loose := _loose(run)
	## 合成的 2★ 柯基已带 1 件
	assert_ne(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "")
	assert_false(run.place_from_bench(int(loose[0]), Board.Slot.FRONT_LEFT), "每只最多 1 件")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "corgi_wiggle")
	assert_eq(_loose(run).size(), 2)


func test_loose_item_equips_onto_bench_unit_without_item() -> void:
	var run := _loop()
	_merge_three_corgis_with_items(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	var otter := run.bench_count() - 1
	var loose := _loose(run)
	var item_id := str(run.bench_piece(int(loose[0])).get("item_id", ""))
	assert_true(run._equip_bench_loose_item(int(loose[0]), otter), "纯饰品可装到备战席上没饰品的棋")
	var found := false
	for i in run.bench_count():
		var b := run.bench_piece(i)
		if str(b.get("unit_id", "")) == "otter_towel":
			found = str(b.get("item_id", "")) == item_id
	assert_true(found)
	assert_eq(_loose(run).size(), 1)


func test_bought_item_is_kept_when_bench_full_and_all_units_hold_items() -> void:
	var run := _loop()
	for slot in Board.SLOT_COUNT:
		run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})
		run.place_from_bench(0, slot)
		run.debug("equip_item", {"slot": slot, "item_id": "dried_fish"})
	for _i in RunLoop.BENCH_SLOT_COUNT:
		run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
		run.debug("equip_bench_item", {"index": run.bench_count() - 1, "item_id": "old_box"})
	run.debug("force_shop_event", {"id": "box_delivery"})
	assert_true(run.accept_shop_event())
	run.debug("set_gold", {"amount": 20})
	for i in run.shop_offers().size():
		if str(run.shop_offers()[i].get("item_id", "")) == "old_box":
			assert_true(run.buy_shop_slot(i))
	assert_eq(_loose(run).size(), 1, "备战满且无处可装时，买到的饰品应软溢出留在备战席，不能丢")
