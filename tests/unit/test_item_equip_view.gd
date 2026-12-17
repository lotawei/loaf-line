extends GutTest

## 买入饰品的表现层：穿上就弹「饰品 → 棋子」提示条（2.5s 淡出）；
## 装不上就把散件留在备战席，格子挂「待装」角标并给一句说明。手动路径照旧可点。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _buy_offer(demo: Node, item_id: String) -> void:
	## 把货架第 0 格换成指定饰品再点它：走 _on_buy → buy_shop_slot 的真实路径。
	var run: RunLoop = demo._run
	run.debug("set_gold", {"amount": 20})
	run._shop[0] = run._memory.make_item_offer(item_id)
	run._memory.ensure_shop_frozen_flags()
	demo._refresh_phase()
	var btn: Button = demo._shop_row.get_child(0) as Button
	btn.pressed.emit()


func _bench_button(demo: Node, index: int) -> Button:
	var row: Container = demo._shop_bench_row
	var live: Array = []
	for child in row.get_children():
		if child is Button and not child.is_queued_for_deletion():
			live.append(child)
	return live[index] if index < live.size() else null


func _field_button(demo: Node, slot: int) -> Button:
	for child in demo._player_slots[slot].get_children():
		if child is Button:
			return child
	return null


func _badge(btn: Button) -> Label:
	if btn == null:
		return null
	return btn.find_child("WaitingBadge", false, false) as Label


func _loose_index(run: RunLoop) -> int:
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "":
			return i
	return -1


func test_buying_item_auto_equips_and_shows_toast() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	demo._refresh_phase()
	await get_tree().process_frame
	_buy_offer(demo, "warm_pad")
	await get_tree().process_frame
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "warm_pad")
	var toast: ItemEquipToast = demo._toast
	assert_not_null(toast)
	assert_true(toast.is_active(), "穿上后应弹提示条")
	assert_true(toast.visible)
	assert_eq(toast.line_text(), "暖垫 → 水獭毛巾", "提示条应写清饰品名 → 棋子名")
	demo.queue_free()


func test_toast_fades_out_after_hold_seconds() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	demo._refresh_phase()
	await get_tree().process_frame
	_buy_offer(demo, "warm_pad")
	await get_tree().process_frame
	var toast: ItemEquipToast = demo._toast
	assert_true(toast.is_active())
	demo._toast.tick(ItemEquipToast.HOLD_SEC + 0.1)
	assert_false(toast.is_active(), "2.5 秒后自动淡出")
	assert_false(toast.visible)
	demo.queue_free()


func test_no_slot_keeps_loose_item_with_waiting_badge_and_hint() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	demo._refresh_phase()
	await get_tree().process_frame
	_buy_offer(demo, "bow")
	await get_tree().process_frame
	var loose := _loose_index(run)
	assert_gte(loose, 0, "装不上时散件留在备战席")
	var btn := _bench_button(demo, loose)
	assert_not_null(btn)
	var badge := _badge(btn)
	assert_not_null(badge, "散件格应挂「待装」角标")
	if badge != null:
		assert_eq(badge.text, "待装")
	var toast: ItemEquipToast = demo._toast
	assert_true(toast.is_active())
	assert_eq(toast.line_text(), "暂无空饰品槽，先放备战席")
	assert_true(btn.text.find("蝴蝶结") >= 0, "角标不该顶掉饰品名，实为 %s" % btn.text)
	demo.queue_free()


func test_existing_loose_item_also_gets_waiting_badge_in_lineup() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run.debug("equip_item", {"slot": Board.Slot.FRONT_RIGHT, "item_id": "old_box"})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.debug("equip_bench_item", {"index": 0, "item_id": "bow"})
	run.place_from_bench(0, Board.Slot.BACK_LEFT)  ## 三合一 → 多余饰品散落备战席
	assert_true(run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	var loose := _loose_index(run)
	assert_gte(loose, 0, "三合一会留下纯散件")
	var btn: Button = null
	var live: Array = []
	for child in demo._shop_bench_row.get_children():
		if child is Button and not child.is_queued_for_deletion():
			live.append(child)
	if loose < live.size():
		btn = live[loose]
	assert_not_null(btn)
	assert_not_null(_badge(btn), "已有的散件也要标「待装」")
	demo.queue_free()


func test_manual_equip_from_waiting_badge_still_works() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	demo._refresh_phase()
	await get_tree().process_frame
	_buy_offer(demo, "bow")
	await get_tree().process_frame
	var loose := _loose_index(run)
	var btn := _bench_button(demo, loose)
	assert_not_null(btn)
	btn.pressed.emit()
	await get_tree().process_frame
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1, "skip_merge": true})
	run.place_from_bench(run.bench_count() - 1, Board.Slot.BACK_LEFT)
	demo._refresh_phase()
	await get_tree().process_frame
	_field_button(demo, Board.Slot.BACK_LEFT).pressed.emit()
	await get_tree().process_frame
	assert_eq(
		str(run.field_piece(Board.Slot.BACK_LEFT).get("item_id", "")), "bow", "点散件再点场上棋子仍能手动穿上"
	)
	assert_eq(run.field_unit_id(Board.Slot.BACK_LEFT), "hamster_cheek", "目标棋子留在原位")
	demo.queue_free()


func test_toast_starts_hidden() -> void:
	var demo := _demo()
	await get_tree().process_frame
	assert_not_null(demo._toast)
	assert_false(demo._toast.visible, "默认不占屏幕")
	assert_false(demo._toast.is_active())
	demo.queue_free()


func test_manual_equip_on_full_piece_explains_why() -> void:
	## 散件点完再点一只已经戴着饰品的棋：不能静默失败，要给一句人话。
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	demo._refresh_phase()
	await get_tree().process_frame
	_buy_offer(demo, "bow")
	await get_tree().process_frame
	var loose := _loose_index(run)
	assert_gte(loose, 0, "全部戴满时买到散件")
	_bench_button(demo, loose).pressed.emit()
	await get_tree().process_frame
	_field_button(demo, Board.Slot.FRONT_LEFT).pressed.emit()
	await get_tree().process_frame
	assert_eq(
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "dried_fish", "满槽不被覆盖"
	)
	assert_eq(demo._toast.line_text(), RunDemoCopy.item_slot_full_line(), "应提示先换下旧的")
	assert_true(demo._toast.is_active())
	demo.queue_free()
