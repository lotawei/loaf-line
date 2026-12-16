extends GutTest

## 备战席软溢出：超出 8 格的棋子 / 纯饰品也要画出来，且玩家能选中、上阵、装备、出售。
## 备战席上限仍是 8（购买、撤回照旧受限），只是创可贴回席与三合一多余饰品可暂时超出。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _bandage_overflow_to_shop(demo: Node) -> void:
	var run: RunLoop = demo._run
	for _i in RunLoop.BENCH_SLOT_COUNT:
		run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
	run.go_to_lineup()
	run.begin_battle()
	run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).mark_fainted()
	run.debug("finish_battle", {"won": false})
	run.return_to_shop()
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()


func _live_buttons(row: Container) -> Array:
	var out: Array = []
	for c in row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _field_button(demo: Node, slot: int) -> Button:
	for child in demo._player_slots[slot].get_children():
		if child is Button:
			return child
	return null


func test_shop_bench_draws_bandage_overflow_slot() -> void:
	var demo := _demo()
	_bandage_overflow_to_shop(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT + 1, "前提：备战席软溢出到 9")
	var buttons := _live_buttons(demo._shop_bench_row)
	assert_eq(buttons.size(), run.bench_count(), "商店备战席应把溢出的第 9 格也画出来")
	if buttons.size() > RunLoop.BENCH_SLOT_COUNT:
		var last: Button = buttons[RunLoop.BENCH_SLOT_COUNT]
		assert_true(last.text.find("水獭毛巾") >= 0, "溢出格应显示带创可贴回来的水獭，实为 %s" % last.text)
	demo.queue_free()


func test_overflow_bandage_piece_can_be_selected_and_placed() -> void:
	var demo := _demo()
	_bandage_overflow_to_shop(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	var buttons := _live_buttons(demo._shop_bench_row)
	assert_gt(buttons.size(), RunLoop.BENCH_SLOT_COUNT, "溢出格须存在才能操作")
	if buttons.size() <= RunLoop.BENCH_SLOT_COUNT:
		demo.queue_free()
		return
	(buttons[RunLoop.BENCH_SLOT_COUNT] as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(demo._selected_bench, RunLoop.BENCH_SLOT_COUNT, "点溢出格应选中它")
	_field_button(demo, Board.Slot.FRONT_LEFT).pressed.emit()
	await get_tree().process_frame
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "溢出的创可贴棋子应能上阵")
	assert_true(bool(run.field_piece(Board.Slot.FRONT_LEFT).get("bandage", false)), "上阵的仍是带创可贴那只")
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT, "上阵后回到 8 格")
	demo.queue_free()


func test_overflow_bandage_piece_can_be_sold() -> void:
	var demo := _demo()
	_bandage_overflow_to_shop(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	var buttons := _live_buttons(demo._shop_bench_row)
	if buttons.size() <= RunLoop.BENCH_SLOT_COUNT:
		assert_gt(buttons.size(), RunLoop.BENCH_SLOT_COUNT, "溢出格须存在才能出售")
		demo.queue_free()
		return
	(buttons[RunLoop.BENCH_SLOT_COUNT] as Button).pressed.emit()
	await get_tree().process_frame
	var gold0 := int(run.snapshot()["gold"])
	demo._btn_sell.pressed.emit()
	await get_tree().process_frame
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT, "溢出棋子应能出售")
	assert_gt(int(run.snapshot()["gold"]), gold0, "出售应退金")
	demo.queue_free()


func test_lineup_bench_draws_overflow_slots() -> void:
	## LINEUP 中间页取消后仍只有一条备战席：旧 go_to_lineup 入口收回商店，溢出第 9 格照画。
	var demo := _demo()
	_bandage_overflow_to_shop(demo)
	var run: RunLoop = demo._run
	assert_true(run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "LINEUP 被收回商店")
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT + 1)
	assert_eq(_live_buttons(demo._shop_bench_row).size(), run.bench_count(), "备战席应画出溢出格")
	demo.queue_free()


func _merge_overflow_items(demo: Node) -> void:
	## 两只 1★ 柯基上场各挂饰品；3★ 仓鼠把备战填到 7；第三只柯基挂饰品进备战（跳过合成）→ 8。
	## 第三只柯基上场触发三合一，两件多余饰品回备战 → 备战 7 + 2 = 9。
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run.debug("equip_item", {"slot": Board.Slot.FRONT_RIGHT, "item_id": "old_box"})
	for _i in RunLoop.BENCH_SLOT_COUNT - 1:
		run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.debug("equip_bench_item", {"index": run.bench_count() - 1, "item_id": "dried_fish"})
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT)
	run.place_from_bench(run.bench_count() - 1, Board.Slot.BACK_LEFT)
	demo._refresh_phase()


func _loose_item_indices(run: RunLoop) -> Array:
	var out: Array = []
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "":
			out.append(i)
	return out


func test_shop_bench_draws_overflow_loose_items_with_item_name() -> void:
	var demo := _demo()
	_merge_overflow_items(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT + 1, "前提：多余饰品软溢出到 9")
	var loose := _loose_item_indices(run)
	assert_eq(loose.size(), 2)
	var buttons := _live_buttons(demo._shop_bench_row)
	assert_eq(buttons.size(), run.bench_count(), "溢出的纯饰品格也要画出来")
	for i in loose:
		if int(i) < buttons.size():
			var text := str((buttons[int(i)] as Button).text)
			assert_true(text.find("小鱼干") >= 0 or text.find("纸箱") >= 0, "纯饰品格应显示饰品名，实为 %s" % text)
	demo.queue_free()


func test_loose_item_equips_onto_field_unit_without_item() -> void:
	var demo := _demo()
	_merge_overflow_items(demo)
	var run: RunLoop = demo._run
	## 合成后的 2★ 柯基已继承 1 件；放一只没饰品的仓鼠上场当目标
	run.sell_bench(0)
	run.place_from_bench(0, Board.Slot.BACK_RIGHT)
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(str(run.field_piece(Board.Slot.BACK_RIGHT).get("item_id", "")), "")
	var loose := _loose_item_indices(run)
	assert_gt(loose.size(), 0)
	var idx := int(loose[loose.size() - 1])
	var item_id := str(run.bench_piece(idx).get("item_id", ""))
	var buttons := _live_buttons(demo._shop_bench_row)
	assert_gt(buttons.size(), idx, "纯饰品格须画出来才能点")
	if buttons.size() <= idx:
		demo.queue_free()
		return
	(buttons[idx] as Button).pressed.emit()
	await get_tree().process_frame
	_field_button(demo, Board.Slot.BACK_RIGHT).pressed.emit()
	await get_tree().process_frame
	assert_eq(
		str(run.field_piece(Board.Slot.BACK_RIGHT).get("item_id", "")), item_id, "点纯饰品再点没饰品的场上棋应装备"
	)
	assert_eq(run.field_unit_id(Board.Slot.BACK_RIGHT), "hamster_cheek", "目标棋子仍在原位")
	assert_eq(_loose_item_indices(run).size(), loose.size() - 1, "装备后该纯饰品离开备战席")
	demo.queue_free()
