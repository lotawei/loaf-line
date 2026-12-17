extends GutTest

## 商店底部备战席（LINEUP 中间页取消后的唯一备战席）：只一条，位于棋盘下方、动作条上方。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func test_lineup_shows_player_bench_below_boards_and_no_enemy_bench() -> void:
	var demo := _boot_with_bench()
	await get_tree().process_frame
	assert_true(demo._shop_bench_row.is_visible_in_tree(), "备战席须显示")
	var titles := _visible_bench_titles(demo)
	assert_eq(titles.size(), 1, "全屏只能有一处备战席，不得再摆敌方备战席；实为 %s" % str(titles))
	assert_eq(titles[0], "备战席 · 8")
	assert_true(_is_under(demo._shop_sheet.action_row, demo._shop_bench_row), "动作条应在备战席下方")
	assert_true(
		_is_under(demo._shop_bench_row, demo._player_slots[Board.Slot.FRONT_LEFT]),
		"备战席应在我方已上阵 5 格下方"
	)
	assert_true(
		(demo._shop_card as Control).get_global_rect().encloses(
			demo._shop_bench_row.get_global_rect()
		),
		"备战席在货架内"
	)
	_free_demo(demo)


func test_lineup_bench_gestures_place_and_recall() -> void:
	var demo := _boot_with_bench()
	await get_tree().process_frame
	var corgi := _bench_button_named(demo, "柯基摇摇")
	assert_true(corgi != null, "备战席须仍可点，且显示未上阵棋")
	corgi.pressed.emit()
	await get_tree().process_frame
	_player_slot_button(demo, Board.Slot.FRONT_RIGHT).pressed.emit()
	await get_tree().process_frame
	assert_eq(demo._run.field_unit_id(Board.Slot.FRONT_RIGHT), "corgi_wiggle", "先点备战再点空位须上阵")
	assert_eq(demo._run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel")
	_player_slot_button(demo, Board.Slot.FRONT_LEFT).pressed.emit()
	await get_tree().process_frame
	var empty := _empty_bench_button(demo)
	assert_true(empty != null, "空备战格须可点以撤回")
	empty.pressed.emit()
	await get_tree().process_frame
	assert_eq(demo._run.field_unit_id(Board.Slot.FRONT_LEFT), "", "场上棋点空备战须撤回")
	assert_eq(str(demo._run.bench_piece(0).get("unit_id", "")), "otter_towel")
	_free_demo(demo)


func test_shop_keeps_its_own_bench_row() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_true(demo._shop_panel.visible)
	assert_true(demo._shop_bench_row.is_visible_in_tree(), "商店屏自己的备战席仍在")
	var shop_bench_host: Node = demo._shop_bench_row.get_parent()
	if shop_bench_host is ScrollContainer:
		shop_bench_host = shop_bench_host.get_parent()
	assert_eq(shop_bench_host, demo._shop_panel, "备战席留在货架面板内")
	assert_null(demo.find_child("LineupBenchRow", true, false), "旧上阵备战席节点已移除")
	_free_demo(demo)


func _boot_with_bench() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})))
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	demo._refresh_phase()
	return demo


func _free_demo(demo: Node) -> void:
	demo.queue_free()


func _is_under(lower: Control, upper: Control) -> bool:
	return lower.global_position.y > upper.global_position.y


func _visible_bench_titles(root: Node) -> Array:
	var acc: Array = []
	_collect_bench_titles(root, acc)
	return acc


func _collect_bench_titles(n: Node, acc: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is Label:
		var t := str((n as Label).text).strip_edges()
		if t.find("备战席") >= 0:
			acc.append(t)
	for c in n.get_children():
		_collect_bench_titles(c, acc)


func _bench_button_named(demo: Node, official_name: String) -> Button:
	for child in demo._shop_bench_row.get_children():
		if child is Button and str((child as Button).text).find(official_name) >= 0:
			return child
	return null


func _empty_bench_button(demo: Node) -> Button:
	for child in demo._shop_bench_row.get_children():
		if child is Button:
			var btn := child as Button
			## 空格位不再写「空」字，只留一个淡「+」；用空文本或「+」判定
			if btn.icon == null and (str(btn.text) == "+" or str(btn.text).find("空") >= 0):
				return btn
	return null


func _player_slot_button(demo: Node, slot: int) -> Button:
	for child in demo._player_slots[slot].get_children():
		if child is Button:
			return child
	return null
