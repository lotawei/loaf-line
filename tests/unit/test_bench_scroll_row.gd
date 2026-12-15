extends GutTest

## 备战席改成一排水平滚动：不要第二行；软溢出第 9 格仍在同一排，可点可卖可上阵。
## 标题可标 8，不要标 6 或 9。上限规则仍是 BENCH_SLOT_COUNT=8。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _live_buttons(row: Container) -> Array:
	var out: Array = []
	for c in row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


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


func test_bench_rows_are_horizontal_boxes_not_wrapping_grids() -> void:
	var demo := _demo()
	await get_tree().process_frame
	assert_false(demo._shop_bench_row is GridContainer, "商店备战席不要再用会换行的 Grid")
	assert_false(demo._bench_row is GridContainer, "上阵备战席不要再用会换行的 Grid")
	assert_true(demo._shop_bench_row is HBoxContainer, "商店备战席应是一排 HBox")
	assert_true(demo._bench_row is HBoxContainer, "上阵备战席应是一排 HBox")
	var shop_scroll: ScrollContainer = demo._shop_bench_row.get_parent() as ScrollContainer
	var lineup_scroll: ScrollContainer = demo._bench_row.get_parent() as ScrollContainer
	assert_not_null(shop_scroll, "商店备战席须包在水平 ScrollContainer 里")
	assert_not_null(lineup_scroll, "上阵备战席须包在水平 ScrollContainer 里")
	assert_eq(shop_scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
	assert_eq(lineup_scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
	assert_eq(shop_scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
	assert_eq(lineup_scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
	assert_false(shop_scroll.get_h_scroll_bar().visible, "商店备战席不显示水平滚动条")
	assert_false(shop_scroll.get_v_scroll_bar().visible, "商店备战席不显示垂直滚动条")
	assert_false(lineup_scroll.get_h_scroll_bar().visible, "上阵备战席不显示水平滚动条")
	assert_false(lineup_scroll.get_v_scroll_bar().visible, "上阵备战席不显示垂直滚动条")


func test_skill_info_scroll_hides_bars_but_keeps_scrolling() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var panel = demo._skill_info.panel
	## 触发一次详情面板构建（_ready 时已建好 _scroll）
	var scroll: ScrollContainer = panel._scroll
	assert_not_null(scroll)
	assert_eq(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
	assert_eq(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
	assert_ne(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED, "滑动能力保留")
	assert_false(scroll.get_h_scroll_bar().visible, "技能说明面板不显示水平滚动条")
	assert_false(scroll.get_v_scroll_bar().visible, "技能说明面板不显示垂直滚动条")


func test_bench_title_marks_eight_not_six_or_nine() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var shop_title: Label = demo.find_child("BenchTitle", true, false) as Label
	assert_not_null(shop_title)
	assert_true(shop_title.text.find("8") >= 0, "标题可标 8")
	assert_true(shop_title.text.find("6") < 0, "不要标 6")
	assert_true(shop_title.text.find("9") < 0, "不要标 9")
	var lineup_labels := _labels_under(demo._bench_block)
	var joined := " ".join(lineup_labels)
	assert_true(joined.find("备战席") >= 0)
	assert_true(joined.find("8") >= 0)
	assert_true(joined.find(" · 6") < 0 and not joined.ends_with("6"))
	assert_true(joined.find("9") < 0)


func test_overflow_ninth_stays_on_same_hbox_row() -> void:
	var demo := _demo()
	_bandage_overflow_to_shop(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT + 1)
	var buttons := _live_buttons(demo._shop_bench_row)
	assert_eq(buttons.size(), run.bench_count(), "第 9 格仍画在同一 HBox 里")
	assert_eq(demo._shop_bench_row.get_child_count(), buttons.size())
	## 同一父节点 = 同一排；没有第二行容器
	for btn in buttons:
		assert_eq((btn as Node).get_parent(), demo._shop_bench_row)
	## 溢出时仍可横向滑动，但灰滚动条必须隐藏
	var scroll: ScrollContainer = demo._shop_bench_row.get_parent() as ScrollContainer
	assert_not_null(scroll)
	assert_gt(demo._shop_bench_row.size.x, scroll.size.x, "9 格溢出一排：内容宽于视口才有得滑")
	await get_tree().process_frame
	assert_false(scroll.get_h_scroll_bar().visible, "溢出时也不显示水平滚动条")
	assert_false(scroll.get_v_scroll_bar().visible, "溢出时也不显示垂直滚动条")
	scroll.scroll_horizontal = 9999
	await get_tree().process_frame
	assert_gt(scroll.scroll_horizontal, 0, "隐藏滚动条后滑动本身仍要可用")


func test_no_room_background_in_run_demo() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var room := demo.find_child("RoomBg", true, false)
	assert_null(room, "去掉 room_bg.jpg，不要再挂 RoomBg")


func _labels_under(node: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if node == null:
		return out
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		out.append_array(_labels_under(child))
	return out
