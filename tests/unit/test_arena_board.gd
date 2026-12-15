extends GutTest

## 竞技场棋盘：底图草垫 ↔ 热区同源对齐（data/ui/arena_pads.json 由 Blender 渲染脚本投射写入）。
## 棋盘不画矩形格位 / 卡片壳 / 「前/后」小标签：站位由草垫表达，棋子只留立绘 + 脚下投影 + 头顶血条。
## 点击走真实鼠标事件（SubViewport 投递按下/抬起），证明透明热区命中且落到正确槽位。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const ALIGN_PX := 8.0


func _mouse(pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	return e


func _boot() -> Array:
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1560)
	sv.handle_input_locally = true
	add_child_autofree(sv)
	var demo: Node = RUN_DEMO.instantiate()
	sv.add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})))
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	for _i in 3:
		await get_tree().process_frame
	return [sv, demo]


func _click(sv: SubViewport, pos: Vector2) -> void:
	sv.push_input(_mouse(true, pos), true)
	await get_tree().process_frame
	sv.push_input(_mouse(false, pos), true)
	for _i in 3:
		await get_tree().process_frame


func _stage(demo: Node) -> Control:
	return demo.find_child("ArenaStage", true, false) as Control


func _pad_center_px(demo: Node, side: String, slot: int) -> Vector2:
	var stage := _stage(demo)
	var r := stage.get_global_rect()
	return r.position + ArenaBoard.pad_center_uv(side, slot) * r.size


func test_board_has_five_player_hotspots_over_arena_background() -> void:
	var boot := await _boot()
	var demo: Node = boot[1]
	var stage := _stage(demo)
	assert_not_null(stage, "棋盘要有 ArenaStage 舞台")
	var bg := stage.get_node_or_null("ArenaBg") as TextureRect
	assert_not_null(bg, "棋盘底图须是渲染的 arena_bg.png")
	assert_true(bg.texture is AtlasTexture, "只取底图的方形裁切带")
	var atlas := bg.texture as AtlasTexture
	assert_eq(atlas.atlas, ArenaBoard.arena_texture(), "底图来自 ArenaBoard.BG_PATH")
	assert_eq(Rect2i(atlas.region), ArenaBoard.band(), "裁切带与 data/ui/arena_pads.json 一致")
	assert_eq(demo._player_slots.size(), 5, "我方 5 个热区")
	assert_eq(demo._enemy_slots.size(), 5, "敌方 5 个热区")
	for side in ArenaBoard.SIDES:
		assert_eq((ArenaBoard.config()["pads"][side] as Dictionary).size(), 5, "%s 侧 5 块草垫" % side)
		for slot in Board.SLOT_COUNT:
			assert_false(ArenaBoard.pad_entry(side, slot).is_empty(), "%s:%d 有投射坐标" % [side, slot])
	## 舞台保持裁切带长宽比（底图不被拉伸）
	var band := ArenaBoard.band()
	var stage_rect := stage.get_global_rect()
	var want_aspect := float(band.size.x) / float(band.size.y)
	assert_almost_eq(stage_rect.size.x / stage_rect.size.y, want_aspect, 0.02, "舞台长宽比 = 底图裁切带")


func test_hotspot_centers_align_with_grass_pads_within_8px() -> void:
	var boot := await _boot()
	var demo: Node = boot[1]
	var stage_rect := _stage(demo).get_global_rect()
	assert_gt(stage_rect.size.x, 300.0, "舞台须真实渲染出来（不是 0 尺寸）")
	var worst := 0.0
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var c := panel.get_global_rect().get_center()
			var want := stage_rect.position + ArenaBoard.pad_center_uv(side, slot) * stage_rect.size
			var err := c.distance_to(want)
			worst = maxf(worst, err)
			assert_lte(err, ALIGN_PX, "%s:%d 热区中心 %s 须对齐草垫中心 %s" % [side, slot, str(c), str(want)])
	assert_lte(worst, ALIGN_PX, "全部 10 个热区与草垫中心最大误差 ≤ 8px，实测 %.2fpx" % worst)


func test_board_pieces_have_no_card_shell_and_no_station_labels() -> void:
	var boot := await _boot()
	var demo: Node = boot[1]
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			assert_true(UnitCard.is_arena(panel), "%s:%d 是竞技场面板" % [side, slot])
			var style := panel.get_theme_stylebox("panel")
			assert_true(style is StyleBoxEmpty, "%s:%d 不画矩形格位底/框" % [side, slot])
			var mark := EmptySlotMark.of(panel)
			assert_true(
				mark == null or not mark.is_visible_in_tree(), "%s:%d 不画空位记号" % [side, slot]
			)
			var name_l: Label = panel.get_node("VBoxContainer/Name")
			assert_false(name_l.visible, "%s:%d 棋盘不显示棋子名" % [side, slot])
			assert_eq(name_l.text, "", "%s:%d 名字标签文本清空" % [side, slot])
			var star_l: Label = panel.get_node_or_null("VBoxContainer/Star") as Label
			assert_not_null(star_l, "%s:%d 保留星级标签节点" % [side, slot])
	## 有棋的格子：立绘 + 脚下椭圆投影 + 头顶小血条 + 极小星级；不显示名字
	var occupied: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	var sprite := occupied.get_node("VBoxContainer/Sprite") as TextureRect
	assert_not_null(sprite.texture, "有棋的草垫显示立绘")
	var pedestal := occupied.get_node_or_null("VBoxContainer/Sprite/Pedestal") as TextureRect
	assert_not_null(pedestal)
	assert_true(pedestal.is_visible_in_tree(), "脚下要有椭圆投影")
	assert_true(pedestal.show_behind_parent, "投影画在立绘后面")
	var bar := occupied.get_node("VBoxContainer/Bar") as ProgressBar
	assert_lte(
		bar.get_global_rect().end.y, sprite.get_global_rect().position.y + 1.0, "血条压在立绘头顶上方，不挡立绘"
	)
	var name_l: Label = occupied.get_node("VBoxContainer/Name")
	assert_false(name_l.visible, "棋盘棋子不显示名字")
	assert_eq(name_l.text, "", "棋盘棋子的名字标签清空")
	var star_l: Label = occupied.get_node("VBoxContainer/Star")
	assert_true(star_l.is_visible_in_tree(), "棋盘棋子保留极小星级")
	assert_string_contains(star_l.text, "★1", "星级文本带 ★ 与星数")
	assert_lte(
		star_l.get_theme_font_size("font_size"),
		UiThemeConfig.font_size("small"),
		"棋盘星级走极小档（≤ small）"
	)
	## 去掉名字后立绘放大并压在草垫中心，不留一块大空白
	var sprite_rect := sprite.get_global_rect()
	var panel_rect := occupied.get_global_rect()
	assert_gte(sprite_rect.size.x, 100.0, "去掉名字后立绘放大（≥100px 宽）")
	## 立绘脚底枢轴（parts.json pivot_feet）水平对草垫中轴：柯基/水獭的尾巴把画布内容推右了 12 单位，
	## 直接以画布中心对齐会让它们整体偏右 ~5px（龙伟报的「精灵和格子错位」）
	var unit_id := str(occupied.get_meta("arena_unit_id", ""))
	var pivot := UnitArtFlat.pivot_feet(unit_id)
	var pivot_x := sprite_rect.position.x + sprite_rect.size.x * pivot.x / UnitArtFlat.UNIT_SPACE
	assert_almost_eq(pivot_x, panel_rect.get_center().x, 1.0, "立绘脚底枢轴水平居中于草垫")
	## 脚底锚点 = 草墩下沿（center.y + ry*0.55）：立绘框是方形，图内实际有像素的最低点
	## （parts.json bbox 底）落在脚底锚点上，所以「框底 = 锚点 + 图内基线空边」
	var foot_local := UnitCard.arena_foot_local(occupied)
	var ink_gap: float = (
		(UnitArtFlat.UNIT_SPACE - UnitArtFlat.ground_bottom(unit_id)) / UnitArtFlat.UNIT_SPACE
	)
	var sprite_len: float = UnitCard.ARENA_SPRITE * UnitCard.arena_scale(occupied)
	var sprite_layout := Rect2(sprite.position, sprite.size)
	assert_almost_eq(
		sprite_layout.end.y,
		foot_local.y + sprite_len * ink_gap,
		1.0,
		"立绘底边 = 脚底锚点 + 图内基线空边（画出来的脚底正压锚点上）"
	)
	## 空位：名字与星级都收起（站位由草垫表达）
	var empty: PanelContainer = demo._player_slots[Board.Slot.BACK_MIDDLE]
	var empty_name: Label = empty.get_node("VBoxContainer/Name")
	assert_false(empty_name.visible, "空格不显示名字/站位字")
	assert_eq(empty_name.text, "", "空格名字标签为空")
	var empty_star: Label = empty.get_node("VBoxContainer/Star")
	assert_false(empty_star.visible, "空格不显示星级")


func test_clicking_pad_places_piece_in_that_slot() -> void:
	var boot := await _boot()
	var sv: SubViewport = boot[0]
	var demo: Node = boot[1]
	var run: RunLoop = demo._run
	assert_true(run.recall_field_to_bench(Board.Slot.FRONT_LEFT), "准备：清空我方前排左")
	demo._refresh_phase()
	for _i in 3:
		await get_tree().process_frame
	## 选备战席最右一只（水獭毛巾），点后排右草垫中心 → 落到 BACK_RIGHT
	assert_eq(demo._selected_bench, -1)
	demo._selected_bench = run.bench_count() - 1
	demo._refresh_selection_chrome()
	for _i in 2:
		await get_tree().process_frame
	var want_id := str(run.bench_piece(demo._selected_bench).get("unit_id", ""))
	await _click(sv, _pad_center_px(demo, "player", Board.Slot.BACK_RIGHT))
	assert_eq(run.field_unit_id(Board.Slot.BACK_RIGHT), want_id, "点后排右草垫 → 棋子落在 BACK_RIGHT")
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), "", "相邻空位不被误落")
	assert_eq(demo._selected_bench, -1, "落子后清空选中")
	demo.queue_free()


func test_clicking_empty_pad_selects_and_moves_to_correct_slot() -> void:
	var boot := await _boot()
	var sv: SubViewport = boot[0]
	var demo: Node = boot[1]
	var run: RunLoop = demo._run
	## 点已上阵的前排左（真实点击选中）
	await _click(sv, _pad_center_px(demo, "player", Board.Slot.FRONT_LEFT))
	assert_eq(demo._selected_field, Board.Slot.FRONT_LEFT, "点草垫选中该槽位")
	## 再点空的后排中 → 棋子移过去
	var moved_id := run.field_unit_id(Board.Slot.FRONT_LEFT)
	await _click(sv, _pad_center_px(demo, "player", Board.Slot.BACK_MIDDLE))
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), moved_id, "点空草垫 → 移到该槽位")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "原位腾空")
	## 点敌方格只开只读详情语义，不改我方布阵（短按不选中、不移动）
	var before := run.field_unit_id(Board.Slot.BACK_MIDDLE)
	await _click(sv, _pad_center_px(demo, "enemy", Board.Slot.FRONT_LEFT))
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), before, "点敌方格不改我方布阵")
	assert_eq(demo._selected_field, -1, "点敌方格不选中")
	demo.queue_free()
