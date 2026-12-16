extends GutTest

## 一个手势只做一件事：
## 短按棋子 = 只选中/取消选中（不弹面板）；长按棋子或点「?」= 只读详情面板；
## 面板是模态遮罩（底层点击被拦住，点遮罩/关闭返回，且不遮底部出售/去上阵）；
## 点「?」不冒泡选中；冻结只在货架卡长按；出售仅选中可用且无残留。
## 全部用 SubViewport 投递真实鼠标按下/抬起（长按 = 按住 >400ms 再松手），走完整 GUI 命中。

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


func _long_press(sv: SubViewport, pos: Vector2, hold_sec := 0.55) -> void:
	sv.push_input(_mouse(true, pos), true)
	await get_tree().create_timer(hold_sec).timeout
	sv.push_input(_mouse(false, pos), true)
	await _settle()


func _live_children(row: Node) -> Array:
	var out: Array = []
	for c in row.get_children():
		if not c.is_queued_for_deletion():
			out.append(c)
	return out


func _bench_button(demo: Node, index: int, _lineup: bool = false) -> Button:
	## LINEUP 中间页已取消：商店与旧「上阵」共用商店底部这一条备战席。
	return _live_children(demo._shop_bench_row)[index] as Button


func _body_point(btn: Button) -> Vector2:
	## 格子主体点击点：偏右下，避开左上角「?」与右上角「冻」。
	var r := btn.get_global_rect()
	return r.position + Vector2(r.size.x * 0.62, r.size.y * 0.55)


func _slot_panel(demo: Node, slot: int, enemy: bool = false) -> Control:
	if enemy:
		return demo._enemy_slots[slot] as Control
	return demo._player_slots[slot] as Control


func _slot_center(demo: Node, slot: int, enemy: bool = false) -> Vector2:
	return _slot_panel(demo, slot, enemy).get_global_rect().get_center()


func _panel(demo: Node) -> SkillInfoPanel:
	return demo._skill_info.panel


func _outside_point(panel: SkillInfoPanel) -> Vector2:
	var card: Rect2 = panel.get_card().get_global_rect()
	return Vector2(card.position.x - 20.0, card.position.y + 20.0)


func _close_button(panel: SkillInfoPanel) -> Button:
	for n in panel.get_card().find_children("*", "Button", true, false):
		var b := n as Button
		if b.text == "关闭":
			return b
	return null


func _player_board_rect(demo: Node) -> Rect2:
	var r: Rect2 = _slot_panel(demo, 0).get_global_rect()
	for slot in Board.SLOT_COUNT:
		r = r.merge(_slot_panel(demo, slot).get_global_rect())
	return r


func _bench_ids(run: RunLoop) -> Array:
	var out: Array = []
	for i in run.bench_count():
		var p: Dictionary = run.bench_piece(i)
		out.append("%s/%s" % [str(p.get("unit_id", "")), str(p.get("item_id", ""))])
	return out


func _field_ids(run: RunLoop) -> Array:
	var out: Array = []
	for slot in Board.SLOT_COUNT:
		out.append(run.field_unit_id(slot))
	return out


func _to_lineup(demo: Node) -> void:
	## 旧「上阵」入口：go_to_lineup 后 view 统一收回商店（不再显示 LINEUP 中间页）。
	var run: RunLoop = demo._run
	assert_true(run.go_to_lineup())
	demo._clear_selection()
	demo._refresh_phase()
	await _settle()


func test_short_tap_bench_selects_only_and_never_opens_panel() -> void:
	for lineup in [false, true]:
		var a := await _setup()
		var sv: SubViewport = a[0]
		var demo: Node = a[1]
		var run: RunLoop = demo._run
		assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
		if lineup:
			await _to_lineup(demo)
		else:
			demo._refresh_phase()
			await _settle()
		var label := "上阵" if lineup else "商店"
		assert_false(_panel(demo).is_open())
		await _click(sv, _body_point(_bench_button(demo, 0, lineup)))
		assert_eq(demo._selected_bench, 0, "%s：短按备战席棋子应选中" % label)
		assert_false(_panel(demo).is_open(), "%s：短按只选中，不弹技能面板" % label)
		if not lineup:
			assert_false(demo._btn_sell.disabled, "%s：选中后出售按钮可用" % label)
		await _click(sv, _body_point(_bench_button(demo, 0, lineup)))
		assert_eq(demo._selected_bench, -1, "%s：再点同一只取消选中" % label)
		assert_false(_panel(demo).is_open(), "%s：取消选中也不弹面板" % label)
		if not lineup:
			assert_true(demo._btn_sell.disabled, "%s：无选中出售不可用" % label)


func test_short_tap_field_selects_only_without_panel() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	await _to_lineup(demo)
	await _click(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT, "短按棋盘棋子应选中")
	assert_false(_panel(demo).is_open(), "短按棋盘棋子不弹技能面板")
	## 选中后再点同一格：取消选中
	await _click(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_eq(demo._selected_field, -1)
	assert_false(_panel(demo).is_open())


func test_short_tap_field_and_bench_keep_select_then_target_move_and_swap() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	await _to_lineup(demo)
	## 选中 → 点空格移动
	await _click(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT)
	await _click(sv, _slot_center(demo, Board.Slot.BACK_MIDDLE))
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), "otter_towel", "选中后点空格应移动")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "")
	assert_eq(demo._selected_field, -1)
	assert_false(_panel(demo).is_open())
	## 备战席短按选中 → 点棋盘空格上阵
	await _click(sv, _body_point(_bench_button(demo, 0, true)))
	assert_eq(demo._selected_bench, 0)
	assert_false(_panel(demo).is_open(), "上阵屏短按备战席也不弹面板")
	await _click(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "sparrow_chorus")
	assert_eq(demo._selected_bench, -1)
	assert_false(_panel(demo).is_open())
	## 选中我方棋子 → 点另一只占位棋子：换位（保留原「先点再点」）
	await _click(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT)
	await _click(sv, _slot_center(demo, Board.Slot.BACK_MIDDLE))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "选中的棋与另一只换位")
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), "sparrow_chorus")
	assert_eq(demo._selected_field, -1)
	assert_false(_panel(demo).is_open())


func test_tap_other_bench_piece_reselects_without_panel() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	await _settle()
	await _click(sv, _body_point(_bench_button(demo, 0)))
	assert_eq(demo._selected_bench, 0)
	await _click(sv, _body_point(_bench_button(demo, 1)))
	assert_eq(demo._selected_bench, 1, "选中时点另一只棋子应改选它")
	assert_false(_panel(demo).is_open(), "改选不弹面板")
	assert_false(demo._btn_sell.disabled)
	await _click(sv, _body_point(_bench_button(demo, 1)))
	assert_eq(demo._selected_bench, -1)
	assert_true(demo._btn_sell.disabled)
	assert_false(_panel(demo).is_open())


func test_long_press_bench_opens_readonly_panel_without_changing_selection() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	await _settle()
	var panel := _panel(demo)
	## 短于阈值：不触发长按，松手仍按短按选中
	sv.push_input(_mouse(true, _body_point(_bench_button(demo, 0))), true)
	await get_tree().create_timer(0.15).timeout
	assert_false(panel.is_open(), "未到 ~400ms 不应触发长按详情")
	sv.push_input(_mouse(false, _body_point(_bench_button(demo, 0))), true)
	await _settle()
	assert_eq(demo._selected_bench, 0, "短按选中")
	assert_false(panel.is_open())
	## 长按另一只：只开详情，不改选中，松手不算 tap
	await _long_press(sv, _body_point(_bench_button(demo, 1)))
	assert_true(panel.is_open(), "长按棋子应打开详情面板")
	assert_true(panel.get_title_text().find("水獭") >= 0, "详情应是长按的那只")
	assert_false(panel.has_buy_button(), "棋子详情只读，无买入按钮")
	assert_eq(demo._selected_bench, 0, "长按不得改变选中")
	assert_eq(_bench_ids(run), ["sparrow_chorus/", "otter_towel/"], "长按不改备战席")
	## 关掉面板后短按仍可用（长按标记已清）
	await _click(sv, _outside_point(panel))
	assert_false(panel.is_open(), "点遮罩关闭面板")
	await _click(sv, _body_point(_bench_button(demo, 0)))
	assert_eq(demo._selected_bench, -1, "长按之后再短按同一只应能取消选中")
	assert_false(panel.is_open())
	## 无选中时长按：仍保持未选中
	await _long_press(sv, _body_point(_bench_button(demo, 0)))
	assert_true(panel.is_open())
	assert_eq(demo._selected_bench, -1, "长按不选中")


func test_long_press_field_opens_readonly_without_selecting_or_moving() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	await _to_lineup(demo)
	await _long_press(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	var panel := _panel(demo)
	assert_true(panel.is_open(), "长按棋盘棋子应打开详情")
	assert_true(panel.get_title_text().find("水獭") >= 0)
	assert_false(panel.has_buy_button())
	assert_eq(demo._selected_field, -1, "长按不选中棋盘棋子")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "长按不移动棋子")
	## 关掉后再长按空格：无棋可看，不弹面板
	await _click(sv, _outside_point(panel))
	assert_false(panel.is_open())
	await _long_press(sv, _slot_center(demo, Board.Slot.BACK_MIDDLE))
	assert_false(panel.is_open(), "长按空格不弹面板")
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), "")
	assert_eq(demo._selected_field, -1)


func test_tap_question_chip_opens_panel_without_selecting_or_bubbling() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	await _settle()
	var before_ids := _bench_ids(run)
	var btn := _bench_button(demo, 1)
	var chip: Button = btn.get_node_or_null("InfoChip") as Button
	assert_not_null(chip, "备战席有内容的格子应有「?」")
	if chip == null:
		return
	await _click(sv, chip.get_global_rect().get_center())
	var panel := _panel(demo)
	assert_true(panel.is_open(), "点「?」打开详情")
	assert_true(panel.get_title_text().find("水獭") >= 0)
	assert_eq(demo._selected_bench, -1, "点「?」不冒泡选中")
	assert_eq(_bench_ids(run), before_ids)
	assert_eq(_field_ids(run), ["", "", "", "", ""], "点「?」不上阵")
	assert_false(panel.has_buy_button(), "备战席详情只读")


func test_panel_mask_blocks_underlying_piece_and_board_taps() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	await _settle()
	await _click(sv, _body_point(_bench_button(demo, 0)))
	assert_eq(demo._selected_bench, 0)
	await _long_press(sv, _body_point(_bench_button(demo, 1)))
	var panel := _panel(demo)
	assert_true(panel.is_open())
	assert_eq(demo._selected_bench, 0, "前提：长按不改选中")
	var bench0 := _bench_ids(run)
	var field0 := _field_ids(run)
	## 面板开着时点底层备战席格子：被遮罩拦住，只关面板
	await _click(sv, _body_point(_bench_button(demo, 0)))
	assert_false(panel.is_open(), "点遮罩应关面板")
	assert_eq(demo._selected_bench, 0, "遮罩拦住底层点击：选中不被取消/改选")
	assert_eq(_bench_ids(run), bench0)
	assert_eq(_field_ids(run), field0)
	## 面板开着时点我方棋盘空格：被遮罩拦住，不上阵
	await _long_press(sv, _body_point(_bench_button(demo, 1)))
	assert_true(panel.is_open())
	await _click(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_false(panel.is_open(), "点遮罩应关面板")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "遮罩拦住棋盘点击：没有落子")
	assert_eq(demo._selected_bench, 0)
	## 点面板内部不关闭
	await _long_press(sv, _body_point(_bench_button(demo, 1)))
	var card: Rect2 = panel.get_card().get_global_rect()
	await _click(sv, card.position + Vector2(40, card.size.y - 20))
	assert_true(panel.is_open(), "点面板内部不关闭")


func test_panel_geometry_never_covers_sell_go_or_lineup_actions() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})))
	demo._refresh_phase()
	await _settle()
	await _long_press(sv, _body_point(_bench_button(demo, 0)))
	var panel := _panel(demo)
	assert_true(panel.is_open())
	var card: Rect2 = panel.get_card().get_global_rect()
	assert_false(card.intersects((demo._btn_sell as Control).get_global_rect()), "面板不得遮住出售按钮")
	assert_false(card.intersects((demo._shop_sheet.go as Control).get_global_rect()), "面板不得遮住主按钮")
	assert_false(card.intersects((demo._shop_bench_row as Control).get_global_rect()), "面板不得遮住备战席")
	assert_false(card.intersects(_player_board_rect(demo)), "面板不得遮住我方棋盘")
	## 商店里展开场上棋子说明：同样不得遮住底部动作条（一键上阵 / 出售 / 主 CTA）与备战席
	await _click(sv, _outside_point(panel))
	assert_false(panel.is_open())
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	demo._refresh_phase()
	await _settle()
	await _long_press(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_true(panel.is_open())
	card = panel.get_card().get_global_rect()
	var actions: Array = _live_children(demo._shop_sheet.action_row)
	assert_gt(actions.size(), 0)
	for b in actions:
		assert_false(
			card.intersects((b as Control).get_global_rect()),
			"棋盘说明面板不得遮住底部按钮 %s" % str((b as Node).name)
		)
	assert_false(
		card.intersects((demo._shop_bench_row as Control).get_global_rect()), "棋盘说明面板不得遮住备战席"
	)


func test_sell_enabled_only_with_selection_and_cleared_after_sell() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	await _settle()
	var panel := _panel(demo)
	assert_true(demo._btn_sell.disabled, "无选中时出售不可用")
	await _click(sv, _body_point(_bench_button(demo, 0)))
	assert_eq(demo._selected_bench, 0)
	assert_false(demo._btn_sell.disabled, "选中后出售可用")
	assert_false(panel.is_open())
	## 面板打开：出售不可点
	await _long_press(sv, _body_point(_bench_button(demo, 0)))
	assert_true(panel.is_open())
	assert_true(demo._btn_sell.disabled, "详情面板打开时出售按钮不可点")
	var gold := int(run.snapshot()["gold"])
	await _click(sv, (demo._btn_sell as Control).get_global_rect().get_center())
	assert_false(panel.is_open(), "点遮罩关面板")
	assert_eq(int(run.snapshot()["gold"]), gold, "面板打开时点出售位置不得卖出")
	assert_eq(run.bench_count(), 1)
	assert_eq(demo._selected_bench, 0, "遮罩不改选中")
	assert_false(demo._btn_sell.disabled, "面板关闭后仍有选中：出售恢复可用")
	## 关闭按钮也能关，关后出售状态正确
	await _long_press(sv, _body_point(_bench_button(demo, 0)))
	assert_true(panel.is_open())
	assert_true(demo._btn_sell.disabled)
	var close_btn := _close_button(panel)
	assert_not_null(close_btn, "面板应有关闭按钮")
	if close_btn != null:
		await _click(sv, close_btn.get_global_rect().get_center())
	assert_false(panel.is_open(), "点关闭按钮应关面板")
	assert_false(demo._btn_sell.disabled, "关闭后恢复出售可用")
	## 真正点出售：卖掉、回未选中、无残留
	gold = int(run.snapshot()["gold"])
	await _click(sv, (demo._btn_sell as Control).get_global_rect().get_center())
	assert_eq(run.bench_count(), 0, "点出售应卖掉选中棋子")
	assert_gt(int(run.snapshot()["gold"]), gold, "出售应退金")
	assert_eq(demo._selected_bench, -1, "出售后回到未选中")
	assert_eq(demo._selected_field, -1)
	assert_true(demo._btn_sell.disabled, "出售后无选中，按钮不可用")
	assert_false(panel.is_open(), "出售后无残留面板")


func test_sell_field_piece_clears_selection_and_highlights() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	## 出售按钮在商店相位可见：点我方草垫选中 → 点出售 → 卖掉、选中清空、选中圈熄灭
	demo._refresh_phase()
	await _settle()
	await _click(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT)
	var ring := (
		_slot_panel(demo, Board.Slot.FRONT_LEFT).get_node_or_null("VBoxContainer/Ring") as Control
	)
	assert_true(ring != null and ring.visible, "选中时草垫上亮选中圈")
	await _click(sv, (demo._btn_sell as Control).get_global_rect().get_center())
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "出售应清空选中棋子")
	assert_eq(demo._selected_field, -1)
	assert_false(_panel(demo).is_open(), "出售后无残留面板")
	for slot in Board.SLOT_COUNT:
		var p: PanelContainer = _slot_panel(demo, slot) as PanelContainer
		var r := p.get_node_or_null("VBoxContainer/Ring") as Control
		assert_true(r == null or not r.visible, "出售后棋盘不得残留选中高亮")
		assert_true(p.get_theme_stylebox("panel") is StyleBoxEmpty, "格位保持透明（不套卡片壳）")


func test_long_press_freezes_only_on_shop_offer_not_on_piece_card() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	demo._refresh_phase()
	await _settle()
	var panel := _panel(demo)
	var frozen0: Array = []
	for o in run.shop_offers():
		frozen0.append(bool((o as Dictionary).get("frozen", false)))
	## 长按备战席棋子：只开详情，不冻结任何货架
	await _long_press(sv, _body_point(_bench_button(demo, 0)))
	assert_true(panel.is_open(), "长按棋子卡开详情")
	assert_eq(demo._selected_bench, -1)
	for i in frozen0.size():
		assert_eq(bool(run.shop_offers()[i].get("frozen", false)), frozen0[i], "长按棋子卡不得触发货架冻结")
	await _click(sv, _outside_point(panel))
	assert_false(panel.is_open())
	## 长按货架卡：只冻结，不弹详情、不改选中
	var offer_btn := _live_children(demo._shop_row)[0] as Button
	await _long_press(sv, offer_btn.get_global_rect().get_center())
	assert_eq(bool(run.shop_offers()[0].get("frozen", false)), not bool(frozen0[0]), "长按货架卡应切换冻结")
	assert_false(panel.is_open(), "长按货架卡只冻结，不弹详情")
	assert_eq(demo._selected_bench, -1)
	## 冻结后长按棋子卡：仍只开详情，不碰冻结
	var frozen1: Array = []
	for o in run.shop_offers():
		frozen1.append(bool((o as Dictionary).get("frozen", false)))
	await _long_press(sv, _body_point(_bench_button(demo, 0)))
	assert_true(panel.is_open())
	for i in frozen1.size():
		assert_eq(bool(run.shop_offers()[i].get("frozen", false)), frozen1[i])


func test_tap_enemy_slot_does_nothing_long_press_opens_readonly() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	## 敌阵只在战斗相位亮出（商店隐藏）；长按敌棋看只读详情、短按无反应。
	demo._on_fight()
	demo._playing = false
	demo._refresh_phase()
	await _settle()
	var enemy_slot := -1
	var enemy_unit := ""
	for slot in Board.SLOT_COUNT:
		var p: Dictionary = run.enemy_field_piece(slot)
		if str(p.get("unit_id", "")) != "":
			enemy_slot = slot
			enemy_unit = str(p.get("unit_id", ""))
			break
	assert_gte(enemy_slot, 0, "前提：战斗相位有敌方棋子")
	var panel := _panel(demo)
	await _click(sv, _slot_center(demo, enemy_slot, true))
	assert_false(panel.is_open(), "短按敌方棋子不弹面板（也不改布阵）")
	assert_eq(demo._selected_field, -1)
	assert_eq(demo._selected_bench, -1)
	await _long_press(sv, _slot_center(demo, enemy_slot, true))
	assert_true(panel.is_open(), "长按敌方棋子看只读详情")
	assert_true(
		panel.get_title_text().find(RunNames.unit(demo._catalog, enemy_unit)) >= 0, "详情应是长按的敌方棋子"
	)
	assert_false(panel.has_buy_button())
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "看敌方详情不改布阵")
	assert_eq(demo._selected_field, -1)
	assert_eq(demo._selected_bench, -1)


func test_battle_tap_does_nothing_long_press_opens_readonly_without_pausing() -> void:
	var a := await _setup()
	var sv: SubViewport = a[0]
	var demo: Node = a[1]
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	demo._on_fight()
	demo._playing = false
	demo._refresh_phase()
	await _settle()
	var panel := _panel(demo)
	await _click(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_false(panel.is_open(), "战斗中短按棋子不弹面板")
	assert_false(demo._paused)
	await _long_press(sv, _slot_center(demo, Board.Slot.FRONT_LEFT))
	assert_true(panel.is_open(), "战斗中长按棋子看只读详情")
	assert_true(panel.get_title_text().find("水獭") >= 0)
	assert_false(panel.has_buy_button())
	assert_false(demo._paused, "战斗中看说明不暂停")
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE)
