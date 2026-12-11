extends GutTest

## 长按冻结：450ms 触发冻结后，松手不得再触发左键购买；之后的普通点击仍能购买。
## 用 SubViewport 承接输入，避免 GUT 输出层挡住指针。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _mouse(pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	return e


func _touch(pressed: bool, pos: Vector2) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = pressed
	e.position = pos
	return e


func _setup() -> Array:
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1560)
	sv.handle_input_locally = true
	add_child_autofree(sv)
	var demo: Node = RUN_DEMO.instantiate()
	sv.add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	await get_tree().process_frame
	await get_tree().process_frame
	return [sv, demo]


func _offer_pos(demo: Node, index: int) -> Vector2:
	var btn: Button = demo._shop_row.get_child(index)
	return btn.get_global_rect().get_center() + Vector2(0, 20)


func _owned(run: RunLoop) -> int:
	var n := run.bench_count()
	for slot in Board.SLOT_COUNT:
		if not run.field_piece(slot).is_empty():
			n += 1
	return n


func test_mouse_long_press_freezes_and_release_does_not_buy() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	var owned0 := _owned(run)
	var gold0 := int(run.snapshot()["gold"])
	var pos := _offer_pos(demo, 0)
	sv.push_input(_mouse(true, pos), true)
	await get_tree().create_timer(0.7).timeout
	assert_true(bool(run.shop_offers()[0].get("frozen", false)), "长按 450ms 应冻结")
	sv.push_input(_mouse(false, pos), true)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(bool(run.shop_offers()[0].get("frozen", false)), "松手不应取消冻结")
	assert_eq(_owned(run), owned0, "长按后松手不应购买")
	assert_eq(int(run.snapshot()["gold"]), gold0, "长按后松手不应扣金")
	assert_false(bool(run.shop_offers()[0].get("sold", false)))


func test_touch_long_press_freezes_and_release_does_not_buy() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	var owned0 := _owned(run)
	var pos := _offer_pos(demo, 0)
	sv.push_input(_touch(true, pos), true)
	await get_tree().create_timer(0.7).timeout
	assert_true(bool(run.shop_offers()[0].get("frozen", false)), "触屏长按应冻结")
	sv.push_input(_touch(false, pos), true)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(bool(run.shop_offers()[0].get("frozen", false)), "触屏松手不应取消冻结")
	assert_eq(_owned(run), owned0, "触屏长按后松手不应购买")


func test_short_tap_after_long_press_still_buys() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	var pos := _offer_pos(demo, 1)
	sv.push_input(_mouse(true, pos), true)
	await get_tree().create_timer(0.7).timeout
	sv.push_input(_mouse(false, pos), true)
	await get_tree().process_frame
	await get_tree().process_frame
	var owned0 := _owned(run)
	pos = _offer_pos(demo, 1)
	sv.push_input(_mouse(true, pos), true)
	await get_tree().create_timer(0.1).timeout
	sv.push_input(_mouse(false, pos), true)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_owned(run), owned0 + 1, "长按之后再普通点一下仍应能购买")
