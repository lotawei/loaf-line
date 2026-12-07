extends GutTest

## 布阵手势「先点再点」与开战门槛；不测卖掉。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(4)
	return run


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func test_go_to_lineup_blocked_while_shop_event_pending() -> void:
	var run := _loop()
	assert_eq(str(run.shop_event().get("state", "")), "pending")
	assert_false(run.go_to_lineup(), "未处理商店事件不能进上阵")
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP)
	assert_true(run.skip_shop_event())
	assert_true(run.go_to_lineup())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.LINEUP)


func test_return_to_shop_keeps_resolved_event_and_field() -> void:
	var run := _loop()
	assert_true(run.skip_shop_event())
	var event_id := str(run.shop_event().get("id", ""))
	assert_true(bool(run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	assert_true(run.return_to_shop_from_lineup())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP)
	assert_eq(str(run.shop_event().get("state", "")), "skipped", "回商店不再弹出待决策")
	assert_eq(str(run.shop_event().get("id", "")), event_id)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "snore_cotton", "阵型保留")


func test_begin_battle_requires_one_field_unit_not_full_board() -> void:
	var run := _loop()
	_skip_event(run)
	assert_false(run.can_begin_battle())
	assert_false(run.begin_battle(), "空场不准开战")
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	assert_true(run.can_begin_battle(), "场上至少 1 只即可，不必上满 5")
	assert_true(run.begin_battle())


func test_move_field_to_empty_slot() -> void:
	var run := _loop()
	_skip_event(run)
	assert_true(bool(run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.move_field(Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "")
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), "possum_flop")


func test_swap_two_field_slots() -> void:
	var run := _loop()
	_skip_event(run)
	assert_true(bool(run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_RIGHT))
	assert_true(run.swap_field(Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "sparrow_chorus")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_RIGHT), "possum_flop")


func test_recall_to_bench_keeps_piece_without_selling() -> void:
	var run := _loop()
	_skip_event(run)
	var gold_before := int(run.snapshot()["gold"])
	assert_true(bool(run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.recall_field_to_bench(Board.Slot.FRONT_LEFT))
	assert_eq(run.bench_count(), 1)
	assert_eq(str(run.bench_piece(0).get("unit_id", "")), "snore_cotton")
	assert_eq(int(run.snapshot()["gold"]), gold_before, "撤回不是卖掉")
	assert_true(run.place_from_bench(0, Board.Slot.BACK_LEFT), "撤回后可再上阵")


func test_recall_fails_when_bench_full_without_losing_piece() -> void:
	var run := _loop()
	_skip_event(run)
	## 商店事件可能已经塞了棋子进备战席，所以按「填到满」而不是写死数量
	var ids := [
		"snore_cotton",
		"possum_flop",
		"hamster_cheek",
		"corgi_wiggle",
		"otter_towel",
		"sparrow_chorus",
	]
	var k := 0
	while run.bench_count() < RunLoop.BENCH_SLOT_COUNT and k < 24:
		assert_true(bool(run.debug("add_bench", {"unit_id": ids[k % ids.size()], "star": 1})))
		k += 1
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT, "备战席应已填满")
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	var placed_id := run.field_unit_id(Board.Slot.FRONT_LEFT)
	while run.bench_count() < RunLoop.BENCH_SLOT_COUNT and k < 40:
		assert_true(bool(run.debug("add_bench", {"unit_id": ids[k % ids.size()], "star": 1})))
		k += 1
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT, "重新填满")
	assert_false(run.recall_field_to_bench(Board.Slot.FRONT_LEFT))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), placed_id, "撤回失败不能丢棋子")


func test_bench_onto_occupied_displaces_to_bench() -> void:
	var run := _loop()
	_skip_event(run)
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT), "新的上去、原来回备战")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "corgi_wiggle")
	assert_eq(run.bench_count(), 1)
	assert_eq(str(run.bench_piece(0).get("unit_id", "")), "otter_towel")


func test_mid_preferred_defaults_to_back_middle_then_sides() -> void:
	assert_eq(
		Board.preferred_slots_for_row("mid"),
		[Board.Slot.BACK_MIDDLE, Board.Slot.BACK_LEFT, Board.Slot.BACK_RIGHT]
	)
	assert_eq(Board.preferred_slots_for_row("front")[0], Board.Slot.FRONT_LEFT)
	## 不锁格：后排偏好棋也可放到前排
	var run := _loop()
	_skip_event(run)
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT), "不按前/中/后锁格")
