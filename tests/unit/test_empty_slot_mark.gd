extends GutTest

## 竞技场棋盘的空位/占用观感：站位由底图草垫表达 —— 不画矩形格位、不写「前/后」、不亮「+」；
## 选中 / 手上拿棋（可放置）只亮草垫上的椭圆圈（Ring）。底图与热区的对齐见 test_arena_board。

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


func _ring(panel: PanelContainer) -> Control:
	return panel.get_node_or_null("VBoxContainer/Ring") as Control


func test_empty_slot_has_no_card_shell_and_no_station_label() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var panel: PanelContainer = demo._player_slots[Board.Slot.BACK_MIDDLE]
	assert_true(panel.get_theme_stylebox("panel") is StyleBoxEmpty, "空格不画矩形格位底/框")
	var mark: EmptySlotMark = EmptySlotMark.of(panel)
	assert_not_null(mark, "记号节点仍在（兼容旧路径），只是不画")
	assert_false(mark.is_visible_in_tree(), "竞技场空格不画「+」记号")
	assert_false(mark.is_active(), "平时不亮")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	assert_false(name_l.is_visible_in_tree(), "空格不写「前/后」站位标签")
	assert_ne(name_l.text, "前")
	assert_ne(name_l.text, "后")
	demo.queue_free()


func test_occupied_slot_hides_the_mark_name_and_shows_tiny_star() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var panel: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	var mark: EmptySlotMark = EmptySlotMark.of(panel)
	assert_false(mark.is_visible_in_tree(), "有棋的格子不留空格记号")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	assert_false(name_l.visible, "有棋的格子不显示棋子名")
	assert_eq(name_l.text, "", "棋盘棋子名文本清空")
	var star_l: Label = panel.get_node("VBoxContainer/Star")
	assert_true(star_l.visible, "有棋的格子显示极小星级")
	assert_string_contains(star_l.text, "★1", "星级带 ★ 与星数")
	assert_lte(
		star_l.get_theme_font_size("font_size"),
		UiThemeConfig.font_size("small"),
		"棋盘星级走极小档（≤ small）"
	)
	var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
	assert_not_null(sprite.texture, "有棋的格子显示立绘")
	var pedestal := panel.get_node_or_null("VBoxContainer/Sprite/Pedestal") as TextureRect
	assert_not_null(pedestal)
	assert_true(pedestal.visible, "有棋的格子脚下有椭圆投影")
	var bar := panel.get_node("VBoxContainer/Bar") as ProgressBar
	assert_false(bar.visible, "待机不摆血条（战斗里才在头顶亮）")
	demo.queue_free()


func test_holding_a_bench_piece_lights_only_player_empty_pads() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var player_empty: PanelContainer = demo._player_slots[Board.Slot.BACK_LEFT]
	var enemy_empty: PanelContainer = demo._enemy_slots[Board.Slot.BACK_LEFT]
	var player_ring := _ring(player_empty)
	var enemy_ring := _ring(enemy_empty)
	assert_not_null(player_ring)
	assert_not_null(enemy_ring)
	assert_false(player_ring.visible, "没拿棋时不亮")
	var bench_btn: Button = demo._shop_bench_row.get_child(0) as Button
	assert_not_null(bench_btn, "备战席须有棋可点")
	bench_btn.pressed.emit()
	await get_tree().process_frame
	assert_true(player_ring.visible, "选中备战棋后我方空格亮起可放置圈")
	assert_true(enemy_ring.visible == false, "敌方格不可放置，不得跟着亮")
	var occupied: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	assert_false(_ring(occupied).visible, "已占用的格子不亮可放置圈")
	demo.queue_free()


func test_selecting_field_piece_lights_only_that_pad() -> void:
	var demo := _boot()
	await get_tree().process_frame
	demo._on_player_board_pressed(Board.Slot.FRONT_LEFT)
	await get_tree().process_frame
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT)
	assert_true(_ring(demo._player_slots[Board.Slot.FRONT_LEFT]).visible, "选中格亮圈")
	for slot in Board.SLOT_COUNT:
		if slot != Board.Slot.FRONT_LEFT:
			assert_false(_ring(demo._player_slots[slot]).visible, "其他格不亮")
			assert_false(_ring(demo._enemy_slots[slot]).visible, "敌方格不亮")
	demo.queue_free()


func test_both_sides_share_one_center_axis_and_mirror_symmetric() -> void:
	var demo := _boot()
	await get_tree().process_frame
	await get_tree().process_frame
	var stage: Control = demo.find_child("ArenaStage", true, false) as Control
	assert_not_null(stage, "竞技场舞台存在")
	var sr := stage.get_global_rect()
	var axis := sr.get_center().x
	var mirror := {
		Board.Slot.FRONT_LEFT: Board.Slot.FRONT_RIGHT,
		Board.Slot.FRONT_RIGHT: Board.Slot.FRONT_LEFT,
		Board.Slot.BACK_LEFT: Board.Slot.BACK_RIGHT,
		Board.Slot.BACK_RIGHT: Board.Slot.BACK_LEFT,
		Board.Slot.BACK_MIDDLE: Board.Slot.BACK_MIDDLE,
	}
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		var rects: Dictionary = {}
		for slot in Board.SLOT_COUNT:
			rects[slot] = (slots[slot] as Control).get_global_rect()
			assert_true(sr.encloses(rects[slot]), "%s:%d 热区完整落在舞台内" % [side, slot])
		## 左右镜像：中心到中轴等距、同一行、同宽
		for slot in Board.SLOT_COUNT:
			var other: int = mirror.get(slot, slot)
			var c: Vector2 = (rects[slot] as Rect2).get_center()
			var m: Vector2 = (rects[other] as Rect2).get_center()
			assert_almost_eq(c.x - axis, axis - m.x, 1.0, "%s:%d 与镜像槽左右对称" % [side, slot])
			assert_almost_eq(c.y, m.y, 1.0, "%s:%d 与镜像槽同一行" % [side, slot])
			assert_almost_eq(
				(rects[slot] as Rect2).size.x,
				(rects[other] as Rect2).size.x,
				1.0,
				"%s:%d 与镜像槽同宽" % [side, slot]
			)
	demo.queue_free()


func test_board_slots_are_transparent_hotspots_not_wood_pads() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var panels: Array = [
		demo._player_slots[Board.Slot.FRONT_LEFT],
		demo._enemy_slots[Board.Slot.BACK_LEFT],
	]
	for node in panels:
		var card := node as PanelContainer
		assert_not_null(card)
		var sb := card.get_theme_stylebox("panel")
		assert_true(sb is StyleBoxEmpty, "%s 不再画 9-slice 木垫/边框" % card.name)
		assert_true(UnitCard.is_arena(card), "%s 是竞技场棋子面板" % card.name)
		assert_false(card.clip_contents, "%s 不裁切（冲刺与脚下投影不被切）" % card.name)
		var hotspot: Control = null
		for child in card.get_children():
			if child is Button:
				hotspot = child
		assert_not_null(hotspot, "%s 保留不可见点击热区" % card.name)
		assert_eq(hotspot.get_global_rect(), card.get_global_rect(), "%s 热区覆盖整个草垫框" % card.name)
		var name_l: Label = card.get_node("VBoxContainer/Name")
		assert_eq(name_l.text, "", "棋盘不显示名字")
		assert_false(name_l.visible, "名字标签隐藏")
		var star_l: Label = card.get_node("VBoxContainer/Star")
		var occupied := (card.get_node("VBoxContainer/Sprite") as TextureRect).texture != null
		assert_eq(star_l.visible, occupied, "有棋才显示星级，空位不显示星级")
	demo.queue_free()
