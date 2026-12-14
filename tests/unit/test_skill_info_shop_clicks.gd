extends GutTest

## 商店里技能说明的真实点击：用 SubViewport 投递鼠标按下/抬起，走完整 GUI 命中，
## 不直接调用处理函数。商店我方棋盘在屏幕上半部，面板不能盖住它、也不能拦住点击。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _mouse(pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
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
	await _settle()
	return [sv, demo]


func _settle() -> void:
	for _i in 3:
		await get_tree().process_frame


func _click(sv: SubViewport, pos: Vector2) -> void:
	sv.push_input(_mouse(true, pos), true)
	await get_tree().process_frame
	sv.push_input(_mouse(false, pos), true)
	await _settle()


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _live_children(row: Node) -> Array:
	var out: Array = []
	for c in row.get_children():
		if not c.is_queued_for_deletion():
			out.append(c)
	return out


func _bench_button(demo: Node, index: int) -> Button:
	return _live_children(demo._shop_bench_row)[index] as Button


func _slot_button(demo: Node, slot: int) -> Button:
	for c in (demo._player_slots[slot] as Node).get_children():
		if c is Button:
			return c
	return null


func _panel(demo: Node) -> SkillInfoPanel:
	return demo._skill_info.panel


func _player_board_rect(demo: Node) -> Rect2:
	var r: Rect2 = (demo._player_slots[0] as Control).get_global_rect()
	for slot in Board.SLOT_COUNT:
		r = r.merge((demo._player_slots[slot] as Control).get_global_rect())
	return r


func _ensure_offer(demo: Node, unit_id: String) -> int:
	var run: RunLoop = demo._run
	var offers: Array = run.shop_offers()
	for i in offers.size():
		var o: Dictionary = offers[i]
		if str(o.get("unit_id", "")) == unit_id and not bool(o.get("sold", false)):
			return i
	run._shop[0] = {
		"unit_id": unit_id,
		"item_id": "",
		"name": str(demo._catalog.get_unit(unit_id).get("name", unit_id)),
		"price": 1,
		"sold": false,
		"frozen": false,
	}
	demo._refresh_phase()
	return 0


func _long_press(sv: SubViewport, pos: Vector2, hold_sec := 0.55) -> void:
	sv.push_input(_mouse(true, pos), true)
	await get_tree().create_timer(hold_sec).timeout
	sv.push_input(_mouse(false, pos), true)
	await _settle()


func test_shop_bench_select_then_real_click_board_places() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	demo._refresh_phase()
	await _settle()
	await _click(sv, _center(_bench_button(demo, 0)))
	assert_eq(demo._selected_bench, 0, "真实点击备战席应选中麻雀")
	assert_false(_panel(demo).is_open(), "短按选中只改选中，不弹技能面板")
	assert_false(demo._btn_sell.disabled, "选中后出售按钮可用")
	await _click(sv, _center(_slot_button(demo, Board.Slot.BACK_LEFT)))
	assert_eq(run.field_unit_id(Board.Slot.BACK_LEFT), "sparrow_chorus", "选中后真实点击后排左格应上阵")


func test_shop_panel_buy_then_real_click_front_places() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	var idx := _ensure_offer(demo, "hamster_cheek")
	await _settle()
	var offer_btn: Button = _live_children(demo._shop_row)[idx]
	var chip: Button = offer_btn.get_node("InfoChip")
	await _click(sv, _center(chip))
	var panel := _panel(demo)
	assert_true(panel.is_open(), "真实点击「?」应打开说明")
	assert_true(panel.has_buy_button())
	var buy: Button = panel.get_card().find_child("BuyBtn", true, false)
	await _click(sv, _center(buy))
	assert_eq(run.bench_count(), 1, "面板「买入」应买到一只")
	assert_eq(demo._selected_bench, 0, "买到的棋子自动选中")
	assert_false(panel.is_open(), "面板内买入后关掉详情，只保留选中")
	assert_false(demo._btn_sell.disabled, "买到的棋子已选中，出售可用")
	await _click(sv, _center(_slot_button(demo, Board.Slot.FRONT_LEFT)))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "hamster_cheek", "买入后真实点击前排左格应上阵")


func test_shop_info_panel_does_not_cover_player_board_bench_or_go() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	demo._refresh_phase()
	await _settle()
	var chip: Button = _bench_button(demo, 0).get_node("InfoChip")
	await _click(sv, _center(chip))
	var panel := _panel(demo)
	assert_true(panel.is_open(), "点「?」应打开说明")
	var card: Rect2 = panel.get_card().get_global_rect()
	assert_false(card.intersects(_player_board_rect(demo)), "商店说明面板不要挡住我方棋盘")
	var bench: Rect2 = (demo._shop_bench_row as Control).get_global_rect()
	assert_false(card.intersects(bench), "商店说明面板不要挡住备战席")
	var sell: Rect2 = (demo._btn_sell as Control).get_global_rect()
	assert_false(card.intersects(sell), "商店说明面板不要挡住底部出售按钮")
	var go: Rect2 = (demo._btn_go_lineup as Control).get_global_rect()
	assert_false(card.intersects(go), "商店说明面板不要挡住底部「去上阵」")


func test_lineup_info_panel_keeps_upper_placement_and_is_modal() -> void:
	## 上阵面板仍在上半部、不挡我方棋盘；打开时底层点击被遮罩拦住，关掉后先点再点照常。
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})))
	assert_true(run.go_to_lineup())
	demo._refresh_phase()
	await _settle()
	var bench_btn: Button = _live_children(demo._bench_row)[0]
	var chip: Button = bench_btn.get_node("InfoChip")
	await _click(sv, _center(chip))
	var panel := _panel(demo)
	assert_true(panel.is_open(), "上阵点「?」应弹出只读说明")
	assert_eq(demo._selected_bench, -1, "点「?」不改选中")
	var card: Rect2 = panel.get_card().get_global_rect()
	assert_almost_eq(card.position.y, 168.0, 1.0, "上阵面板仍从 y=168 开始")
	assert_false(card.intersects(_player_board_rect(demo)), "上阵面板不挡我方棋盘")
	## 说明开着时真实点击棋盘：被遮罩拦住，只关面板
	await _click(sv, _center(_slot_button(demo, Board.Slot.FRONT_LEFT)))
	assert_false(panel.is_open(), "点遮罩关闭说明")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "说明开着时点棋盘不得上阵")
	## 关掉说明后：短按选中备战席（不弹说明），再点棋盘上阵
	await _click(sv, bench_btn.get_global_rect().get_center() + Vector2(0, 20))
	assert_eq(demo._selected_bench, 0, "关掉说明后点备战席棋子应选中")
	assert_false(panel.is_open(), "短按选中不弹说明")
	await _click(sv, _center(_slot_button(demo, Board.Slot.FRONT_LEFT)))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "选中后点棋盘应上阵")


func test_long_press_piece_opens_readonly_info_above_board() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	demo._refresh_phase()
	await _settle()
	await _long_press(sv, _bench_button(demo, 0).get_global_rect().get_center() + Vector2(0, 20))
	var panel := _panel(demo)
	assert_true(panel.is_open(), "长按备战席棋子应打开详情")
	assert_false(panel.has_buy_button(), "棋子详情只读，无买入按钮")
	assert_eq(demo._selected_bench, -1, "长按不改选中")


func test_click_blank_outside_panel_closes_shop_info() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var idx := _ensure_offer(demo, "hamster_cheek")
	await _settle()
	var chip: Button = (_live_children(demo._shop_row)[idx] as Button).get_node("InfoChip")
	await _click(sv, _center(chip))
	var panel := _panel(demo)
	assert_true(panel.is_open())
	## 棋盘底板左侧空白（不是格子、不是按钮）
	var blank := Vector2(60, 250)
	assert_false(panel.get_card().get_global_rect().has_point(blank))
	await _click(sv, blank)
	assert_false(panel.is_open(), "点面板外空白应关闭说明")


func test_click_inside_panel_keeps_it_open() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var idx := _ensure_offer(demo, "hamster_cheek")
	await _settle()
	var chip: Button = (_live_children(demo._shop_row)[idx] as Button).get_node("InfoChip")
	await _click(sv, _center(chip))
	var panel := _panel(demo)
	assert_true(panel.is_open())
	var card: Rect2 = panel.get_card().get_global_rect()
	await _click(sv, card.position + Vector2(40, card.size.y - 20))
	assert_true(panel.is_open(), "点面板内部不应关闭")


func test_shop_card_real_click_buys_without_opening_info() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	var idx := _ensure_offer(demo, "hamster_cheek")
	await _settle()
	var offer_btn: Button = _live_children(demo._shop_row)[idx]
	var chip: Button = offer_btn.get_node("InfoChip")
	var center := _center(offer_btn)
	assert_false(chip.get_global_rect().has_point(center), "卡面中心不应落在「?」上")
	var gold_before := int(run.snapshot()["gold"])
	var bench_before: int = run.bench_count()
	await _click(sv, center)
	assert_lt(int(run.snapshot()["gold"]), gold_before, "点货架卡仍应买入")
	assert_eq(run.bench_count(), bench_before + 1, "点货架卡应买到一只")
	assert_false(_panel(demo).is_open(), "点整张货架卡买入后不应弹出角色说明")
	## 只有「?」打开说明
	var idx2 := _ensure_offer(demo, "hamster_cheek")
	await _settle()
	var chip2: Button = (_live_children(demo._shop_row)[idx2] as Button).get_node("InfoChip")
	await _click(sv, _center(chip2))
	assert_true(_panel(demo).is_open(), "点「?」仍应打开说明")
	assert_true(_panel(demo).has_buy_button())
