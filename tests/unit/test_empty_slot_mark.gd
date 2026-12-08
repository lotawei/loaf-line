extends GutTest

## 空格位观感：极淡「+」+ 9~10px 站位提示，平时安静、可放置时提亮；
## 敌我两区同宽同轴；整屏不出现描边框线。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _boot() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})))
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	return demo


func test_empty_slot_has_quiet_station_mark() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var panel: PanelContainer = demo._player_slots[Board.Slot.BACK_MIDDLE]
	var mark: EmptySlotMark = EmptySlotMark.of(panel)
	assert_not_null(mark, "空格要有站位记号节点")
	assert_true(mark.is_visible_in_tree(), "空格记号默认可见")
	assert_false(mark.is_active(), "平时不亮")
	assert_eq(EmptySlotMark.station_text(Board.Slot.BACK_MIDDLE), "后")
	assert_eq(EmptySlotMark.station_text(Board.Slot.FRONT_LEFT), "前")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	assert_eq(name_l.text, "后", "空格写站位提示，不再写「空」")
	assert_eq(name_l.get_theme_font_size("font_size"), 10, "站位提示 9~10px")
	var alpha := name_l.get_theme_color("font_color").a
	assert_between(alpha, 0.30, 0.40, "平时整体 alpha 落在 0.30~0.40")
	assert_between(EmptySlotMark.ALPHA_IDLE_CROSS, 0.30, 0.40, "「+」平时也在同一档")
	demo.queue_free()


func test_occupied_slot_hides_the_mark() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var panel: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	var mark: EmptySlotMark = EmptySlotMark.of(panel)
	assert_false(mark.is_visible_in_tree(), "有棋的格子不留空格记号")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	assert_eq(name_l.get_theme_font_size("font_size"), 11, "棋子名仍是 11px")
	assert_string_contains(name_l.text, "柯基摇摇", "棋子名照旧")
	demo.queue_free()


func test_bench_selection_brightens_only_player_empty_slots() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var player_empty: PanelContainer = demo._player_slots[Board.Slot.BACK_LEFT]
	var enemy_empty: PanelContainer = demo._enemy_slots[Board.Slot.BACK_LEFT]
	var player_mark: EmptySlotMark = EmptySlotMark.of(player_empty)
	var enemy_mark: EmptySlotMark = EmptySlotMark.of(enemy_empty)
	assert_false(player_mark.is_active(), "没拿棋时不亮")
	var bench_btn: Button = demo._bench_row.get_child(0) as Button
	assert_not_null(bench_btn, "备战席须有棋可点")
	bench_btn.pressed.emit()
	await get_tree().process_frame
	assert_true(player_mark.is_active(), "选中备战棋后我方空格提亮")
	var name_l: Label = player_empty.get_node("VBoxContainer/Name")
	assert_almost_eq(
		name_l.get_theme_color("font_color").a, EmptySlotMark.ALPHA_ACTIVE, 0.001, "提亮到 0.7"
	)
	assert_false(enemy_mark.is_active(), "敌方格不可放置，不得跟着亮")
	demo.queue_free()


func test_both_zones_share_one_frame_geometry() -> void:
	var demo := _boot()
	await get_tree().process_frame
	await get_tree().process_frame
	var enemy_zone: Control = demo._board_block.find_child("EnemyZone", true, false)
	var player_zone: Control = demo._board_block.find_child("PlayerZone", true, false)
	assert_not_null(enemy_zone)
	assert_not_null(player_zone)
	var er := enemy_zone.get_global_rect()
	var pr := player_zone.get_global_rect()
	assert_almost_eq(er.size.x, pr.size.x, 0.5, "两区外框同宽")
	assert_almost_eq(er.size.y, pr.size.y, 0.5, "两区外框同高")
	assert_almost_eq(er.position.x, pr.position.x, 0.5, "两区左缘对齐")
	assert_almost_eq(er.get_center().x, pr.get_center().x, 0.5, "两区同一水平轴")
	assert_almost_eq(er.size.x, BoardBuilder.ZONE_WIDTH, 1.0, "外框宽度来自同一常量")
	for zone in [enemy_zone, player_zone]:
		var rows: Control = zone.get_node("Rows")
		for row in rows.get_children():
			var rr := (row as Control).get_global_rect()
			assert_almost_eq(
				rr.size.x, BoardBuilder.ZONE_WIDTH - BoardBuilder.ZONE_PAD * 2, 1.0, "每行同宽"
			)
			assert_almost_eq(rr.get_center().x, er.get_center().x, 0.5, "每行同一中轴")
			assert_almost_eq(rr.size.y, BoardBuilder.ROW_HEIGHT, 1.0, "每行同高")
	demo.queue_free()


func test_no_hard_border_lines_on_board_frames_or_slots() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var panels: Array = [
		demo._board_block.find_child("EnemyZone", true, false),
		demo._board_block.find_child("PlayerZone", true, false),
		demo._player_slots[Board.Slot.FRONT_LEFT],
		demo._enemy_slots[Board.Slot.BACK_LEFT],
	]
	for node in panels:
		var card := node as PanelContainer
		assert_not_null(card)
		var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		assert_eq(
			[
				sb.border_width_left,
				sb.border_width_top,
				sb.border_width_right,
				sb.border_width_bottom
			],
			[0, 0, 0, 0],
			"%s 不得描边" % card.name
		)
	demo.queue_free()
