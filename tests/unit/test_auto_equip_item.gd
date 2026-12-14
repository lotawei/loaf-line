extends GutTest

## 买入饰品自动穿戴：场上棋子按战力降序 → 备战席棋子按战力降序 → 都塞不下就留备战席等手点。
## 上限只认 RunLoop.MAX_ITEMS_PER_UNIT；满槽的棋子跳过，不覆盖、不丢饰品。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(19)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _place(run: RunLoop, unit_id: String, star: int, slot: int) -> void:
	run.debug("add_bench", {"unit_id": unit_id, "star": star, "skip_merge": true})
	run.place_from_bench(run.bench_count() - 1, slot)


func _add_bench(run: RunLoop, unit_id: String, star: int = 1) -> void:
	run.debug("add_bench", {"unit_id": unit_id, "star": star, "skip_merge": true})


func _loose_indices(run: RunLoop) -> Array:
	var out: Array = []
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "":
			out.append(i)
	return out


func _last_loose(run: RunLoop) -> int:
	var loose := _loose_indices(run)
	return int(loose[loose.size() - 1]) if not loose.is_empty() else -1


func _item_total(run: RunLoop) -> int:
	## 场上 + 备战席（含纯饰品格）所有 item_id 的数量，用来验「饰品守恒」。
	var total := 0
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = run.field_piece(slot)
		if str(piece.get("item_id", "")) != "":
			total += 1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("item_id", "")) != "":
			total += 1
	return total


func test_auto_equip_picks_strongest_field_piece() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	_place(run, "sparrow_chorus", 2, Board.Slot.FRONT_RIGHT)
	var result: Dictionary = run._memory.receive_item("warm_pad")
	assert_true(bool(result.get("equipped", false)), "买入饰品应自动穿上")
	assert_eq(str(result.get("target_side", "")), "field", "首先看场上")
	assert_eq(int(result.get("target_index", -1)), Board.Slot.FRONT_RIGHT)
	assert_eq(str(result.get("unit_id", "")), "sparrow_chorus", "应装到战力最高的场上棋子")
	assert_eq(str(result.get("item_id", "")), "warm_pad")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_RIGHT).get("item_id", "")), "warm_pad")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "")
	assert_eq(_loose_indices(run).size(), 0, "穿上了就不该再留散件")


func test_field_piece_wins_over_stronger_bench_piece() -> void:
	var run := _loop()
	_place(run, "hamster_cheek", 1, Board.Slot.FRONT_LEFT)
	_add_bench(run, "sparrow_chorus", 2)
	var result: Dictionary = run._memory.receive_item("mini_boots")
	assert_eq(str(result.get("target_side", "")), "field", "场上优先，哪怕备战席那只战力更高")
	assert_eq(str(result.get("unit_id", "")), "hamster_cheek")


func test_falls_back_to_bench_when_field_pieces_are_full() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	_add_bench(run, "hamster_cheek", 1)
	_add_bench(run, "corgi_wiggle", 1)
	var result: Dictionary = run._memory.receive_item("lemon_slice")
	assert_eq(str(result.get("target_side", "")), "bench", "场上满了退到备战席")
	assert_eq(str(result.get("unit_id", "")), "corgi_wiggle", "备战席也按战力降序：柯基 8 > 仓鼠 7")
	var target := int(result.get("target_index", -1))
	assert_gte(target, 0)
	assert_eq(str(run.bench_piece(target).get("item_id", "")), "lemon_slice")
	assert_eq(
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "dried_fish", "满槽棋子不被覆盖"
	)


func test_no_unit_keeps_loose_item_on_bench() -> void:
	var run := _loop()
	var result: Dictionary = run._memory.receive_item("bow")
	assert_false(bool(result.get("equipped", false)), "没有棋子时装不上")
	assert_eq(str(result.get("reason", "")), "no_unit")
	assert_eq(_loose_indices(run).size(), 1, "散件留在备战席")
	assert_eq(str(run.bench_piece(0).get("item_id", "")), "bow")
	assert_eq(str(run.bench_piece(0).get("unit_id", "")), "", "留在备战席的是纯散件")


func test_all_pieces_full_skips_without_overwrite_or_loss() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	_add_bench(run, "hamster_cheek", 1)
	assert_true(run.debug("equip_bench_item", {"index": 0, "item_id": "old_box"}))
	var before := _item_total(run)
	var result: Dictionary = run._memory.receive_item("bow")
	assert_false(bool(result.get("equipped", false)), "全满时不该硬塞")
	assert_eq(str(result.get("reason", "")), "all_full")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "dried_fish")
	assert_eq(str(run.bench_piece(0).get("item_id", "")), "old_box")
	assert_eq(_loose_indices(run).size(), 1, "新饰品不丢，留在备战席")
	assert_eq(_item_total(run), before + 1, "总数只是多出买来的这一件")


func test_item_count_is_conserved_when_auto_equipped() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "mini_boots"}))
	_add_bench(run, "corgi_wiggle", 1)
	var before := _item_total(run)
	var result: Dictionary = run._memory.receive_item("warm_pad")
	assert_true(bool(result.get("equipped", false)))
	assert_eq(_item_total(run), before + 1, "自动穿戴只搬饰品，不凭空多出第二件")
	assert_eq(
		str(run.bench_piece(int(result["target_index"])).get("item_id", "")),
		"warm_pad",
		"穿戴后只有一格带饰品"
	)


func test_item_slot_cap_is_declared_once() -> void:
	assert_eq(RunLoop.MAX_ITEMS_PER_UNIT, 1, "当前棋子数据只有单个 item_id 槽")
	var run := _loop()
	assert_true(run._memory.has_free_item_slot({"unit_id": "otter_towel", "item_id": ""}))
	assert_false(run._memory.has_free_item_slot({"unit_id": "otter_towel", "item_id": "bow"}))
	assert_false(run._memory.has_free_item_slot({"unit_id": "", "item_id": "bow"}), "纯饰品不是棋子")


func test_same_loose_item_cannot_be_equipped_twice() -> void:
	var run := _loop()
	assert_false(bool(run._memory.receive_item("bow").get("equipped", false)))
	var again: Dictionary = run._memory.auto_equip_item(0)
	assert_false(bool(again.get("equipped", false)), "没有目标时重复调用仍装不上")
	assert_eq(str(run.bench_piece(0).get("item_id", "")), "bow")
	_add_bench(run, "otter_towel", 1)
	var third: Dictionary = run._memory.auto_equip_item(0)
	assert_true(bool(third.get("equipped", false)), "有目标后同一散件能装上")
	assert_eq(str(run.bench_piece(int(third["target_index"])).get("item_id", "")), "bow")
	assert_eq(_loose_indices(run).size(), 0, "散件已被消耗")
	var fourth: Dictionary = run._memory.auto_equip_item(0)
	assert_false(bool(fourth.get("equipped", false)), "同一散件不能穿第二次")
	assert_eq(_item_total(run), 1, "饰品总数仍是 1")


func test_auto_equip_rejects_non_loose_and_out_of_range() -> void:
	var run := _loop()
	_add_bench(run, "otter_towel", 1)
	var not_loose: Dictionary = run._memory.auto_equip_item(0)
	assert_false(bool(not_loose.get("equipped", false)))
	assert_eq(str(not_loose.get("reason", "")), "not_loose", "备战席棋子本身不是散件")
	var out_of_range: Dictionary = run._memory.auto_equip_item(9)
	assert_false(bool(out_of_range.get("equipped", false)))
	assert_eq(str(out_of_range.get("reason", "")), "no_item")


func test_manual_equip_paths_still_work() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	assert_false(bool(run._memory.receive_item("bow").get("equipped", false)))
	var loose := _last_loose(run)
	assert_gte(loose, 0)
	_add_bench(run, "hamster_cheek", 1)
	assert_true(run._equip_bench_loose_item(loose, run.bench_count() - 1), "手动：点散件再点备战席棋子")
	assert_eq(str(run.bench_piece(run.bench_count() - 1).get("item_id", "")), "bow")
	## 场上手动路径：先清空场上那只的饰品，再点散件 → 点场上格
	assert_false(bool(run._memory.receive_item("lemon_slice").get("equipped", false)))
	loose = _last_loose(run)
	assert_gte(loose, 0)
	(run._field[Board.Slot.FRONT_LEFT] as Dictionary)["item_id"] = ""
	assert_true(run.place_from_bench(loose, Board.Slot.FRONT_LEFT), "手动：点散件再点场上棋子")
	assert_eq(
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")),
		"lemon_slice",
		"手动路径仍能把散件穿到场上棋子"
	)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "手动装备不把棋子换下来")


func test_buy_from_shop_auto_equips_and_reports() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	run.debug("set_gold", {"amount": 20})
	run._shop[0] = run._memory.make_item_offer("warm_pad")
	run._memory.ensure_shop_frozen_flags()
	assert_true(run.buy_shop_slot(0))
	var report: Dictionary = run.last_item_equip
	assert_true(bool(report.get("equipped", false)), "买入饰品应自动穿上")
	assert_eq(str(report.get("unit_id", "")), "otter_towel")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "warm_pad")
	assert_eq(_loose_indices(run).size(), 0)
