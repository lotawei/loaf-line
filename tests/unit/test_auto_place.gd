extends GutTest

## 一键上阵：备战席按战力从高到低填空位，只填空位、不拆已有阵型。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _loop() -> RunLoop:
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	return run


func _fill_bench(run: RunLoop) -> void:
	## 直接把棋子塞进备战席，绕开商店随机：只测排兵逻辑
	run._bench.clear()
	run._bench.append({"unit_id": "snore_cotton", "star": 1})  # 2*2+5 = 9
	run._bench.append({"unit_id": "possum_flop", "star": 1})  # 2*1+4 = 6
	run._bench.append({"unit_id": "corgi_wiggle", "star": 2})  # 2*2+3 = 7 * 1.8


func test_piece_power_prefers_stronger_piece() -> void:
	var run := _loop()
	assert_gt(
		run.piece_power({"unit_id": "corgi_wiggle", "star": 2}),
		run.piece_power({"unit_id": "corgi_wiggle", "star": 1}),
		"2★ 战力必须高于 1★"
	)


func test_auto_place_fills_empty_slots_only() -> void:
	var run := _loop()
	_fill_bench(run)
	run._field[Board.Slot.FRONT_LEFT] = {"unit_id": "hamster_cheek", "star": 1}
	var placed := run.auto_place_best()
	assert_eq(placed, 3, "3 只备战棋全部上阵")
	assert_eq(
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("unit_id", "")), "hamster_cheek", "已有棋子不被替换"
	)
	assert_eq(run.bench_count(), 0, "上阵后备战席清空")


func test_auto_place_order_by_power() -> void:
	var run := _loop()
	_fill_bench(run)
	run.auto_place_best()
	var order := []
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = run.field_piece(slot)
		if not piece.is_empty():
			order.append(str(piece.get("unit_id", "")))
	assert_eq(order.size(), 3, "上了 3 只")
	assert_eq(order[0], "corgi_wiggle", "2★ 柯基战力最高，占第一格")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_RIGHT).get("unit_id", "")), "snore_cotton")


func test_auto_place_noop_when_board_full() -> void:
	var run := _loop()
	_fill_bench(run)
	for slot in Board.SLOT_COUNT:
		run._field[slot] = {"unit_id": "sparrow_chorus", "star": 1}
	assert_eq(run.auto_place_best(), 0, "棋盘已满不再上阵")
	assert_eq(run.bench_count(), 3, "备战席不受影响")


func test_auto_place_noop_when_bench_empty() -> void:
	var run := _loop()
	run._bench.clear()
	assert_eq(run.auto_place_best(), 0, "备战席空时不做事")
