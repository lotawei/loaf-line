extends GutTest

## view/unit_card_arena.gd（从 view/unit_card.gd 迁出的竞技场棋盘卡块）直测 +
## UnitCard 同名薄委托 / 常量契约。节点路径、meta、等比缩放、椭圆圈配色与原实现逐字一致。

const FOOT := Vector2(60.0, 150.0)
const UNIT_ID := "otter_towel"
const CARD_SCRIPT := preload("res://view/unit_card.gd")
const ARENA_SCRIPT := preload("res://view/unit_card_arena.gd")


func _build(slot: int, is_player: bool, on_long: Callable = Callable()) -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	return UnitCardArena.build_arena(host, is_player, slot, func(_slot: int) -> void: pass, on_long)


func _panel(slot := Board.Slot.FRONT_LEFT, is_player := true) -> PanelContainer:
	var panel := _build(slot, is_player)
	panel.size = Vector2(120.0, 180.0)
	panel.set_meta("foot_local", FOOT)
	panel.set_meta("arena_unit_id", UNIT_ID)
	## stage_size 归零 → arena_scale 的 stage_k 回退 1.0，只留 piece_scale 这一份缩放因子
	panel.set_meta("stage_size", Vector2.ZERO)
	panel.set_meta("piece_scale", 0.7)
	return panel


func test_build_arena_keeps_node_paths_and_meta_contract() -> void:
	var panel := _build(Board.Slot.FRONT_LEFT, true)
	assert_eq(panel.name, "ArenaSlot%d" % Board.Slot.FRONT_LEFT, "面板节点名沿用 ArenaSlot<slot>")
	assert_true(bool(panel.get_meta(UnitCard.ARENA_META, false)), "竞技场标记 meta 仍在")
	assert_eq(int(panel.get_meta("board_slot", -1)), Board.Slot.FRONT_LEFT, "board_slot meta")
	assert_eq(str(panel.get_meta("arena_side", "")), "player", "我方 arena_side")
	assert_eq(float(panel.get_meta("fill_alpha", -1.0)), 0.0, "无卡片壳 fill_alpha = 0")
	assert_true(panel.get_theme_stylebox("panel") is StyleBoxEmpty, "竞技场面板无壳无描边")
	assert_false(panel.clip_contents, "竞技场面板不裁切立绘")
	assert_eq(panel.mouse_filter, Control.MOUSE_FILTER_IGNORE, "面板本身不挡点击")
	var enemy := _build(Board.Slot.BACK_RIGHT, false)
	assert_eq(str(enemy.get_meta("arena_side", "")), "enemy", "敌方 arena_side")
	var box := panel.get_node_or_null("VBoxContainer") as Control
	assert_not_null(box, "VBoxContainer 路径契约")
	for node_name in ["Ring", "Sprite", "Bar", HpBarFx.NODE_NAME, "Hp", "Name", "Star", "Status"]:
		assert_not_null(box.get_node_or_null(node_name), "棋盘节点 %s 仍在" % node_name)
	var ring := box.get_node_or_null("Ring")
	assert_true(ring is UnitCardArena.ArenaRing, "Ring 仍是 ArenaRing 自绘圈")
	assert_false(ring.visible, "Ring 初始隐藏")
	var sprite := box.get_node_or_null("Sprite") as Control
	for node_name in ["Pedestal", "Spark", "Bubble", "Decal", "Float"]:
		assert_not_null(sprite.get_node_or_null(node_name), "立绘浮层 %s 仍在" % node_name)
	assert_not_null(EmptySlotMark.of(panel), "空格记号挂在立绘上")
	assert_not_null(StarBadge.of(box.get_node("Star") as Label), "星级徽章接管 Star")
	var star_l := box.get_node("Star") as Label
	assert_eq(star_l.get_theme_color("font_color").a, 0.0, "Star 字形透明（由徽章画）")
	var hotspot := panel.get_node_or_null("Hotspot") as Button
	assert_not_null(hotspot, "透明热区 Hotspot 仍在")
	assert_eq(hotspot.focus_mode, Control.FOCUS_NONE, "热区不抢焦点")


func test_hotspot_press_and_long_press_wire_callbacks() -> void:
	var taps: Array = []
	var longs: Array = []
	var host := Control.new()
	add_child_autofree(host)
	var panel := UnitCardArena.build_arena(
		host,
		true,
		Board.Slot.BACK_LEFT,
		func(slot: int) -> void: taps.append(slot),
		func(slot: int) -> void: longs.append(slot)
	)
	var hotspot := panel.get_node("Hotspot") as Button
	assert_true(hotspot.has_meta(PieceGestures.META_WIRED), "长按路径仍由 PieceGestures 统一接管")
	hotspot.pressed.emit()
	assert_eq(taps, [Board.Slot.BACK_LEFT], "短按回传 slot")
	assert_eq(longs, [], "短按不触发长按")
	var plain := _build(Board.Slot.BACK_LEFT, false)
	var plain_btn := plain.get_node("Hotspot") as Button
	assert_false(plain_btn.has_meta(PieceGestures.META_WIRED), "无长按时不接管手势")
	assert_eq(plain_btn.get_signal_connection_list("pressed").size(), 1, "无长按时只接一条 pressed")
	var plain_taps: Array = []
	var plain2 := _build_plain(plain_taps)
	var plain2_btn := plain2.get_node("Hotspot") as Button
	plain2_btn.pressed.emit()
	assert_eq(plain_taps, [Board.Slot.BACK_LEFT], "无长按时短按同样回传 slot")


func _build_plain(taps: Array) -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	return UnitCardArena.build_arena(
		host, true, Board.Slot.BACK_LEFT, func(slot: int) -> void: taps.append(slot)
	)


func test_foot_local_and_sprite_star_rects_are_same_source() -> void:
	var panel := _panel()
	assert_eq(UnitCardArena.arena_scale(panel), 0.7, "k = 舞台缩放(1.0) × piece_scale")
	assert_eq(UnitCardArena.arena_foot_local(panel), FOOT, "显式 foot_local 直接采用")
	var bare := _build(Board.Slot.FRONT_LEFT, true)
	bare.size = Vector2(100.0, 200.0)
	bare.set_meta("foot_ratio", 0.6)
	assert_eq(
		UnitCardArena.arena_foot_local(bare), Vector2(50.0, 120.0), "无 foot_local 时按 foot_ratio 兜底"
	)
	var k := 0.7
	var art := UnitCardArena.arena_sprite_rect(panel, k)
	var s := UnitCardArena.ARENA_SPRITE * k
	var pivot := UnitArtFlat.pivot_feet(UNIT_ID)
	var bottom := UnitArtFlat.ground_bottom(UNIT_ID)
	assert_almost_eq(art.size.x, s, 0.0001, "立绘框边长 = ARENA_SPRITE × k")
	assert_almost_eq(art.size.y, s, 0.0001, "立绘框方形")
	assert_almost_eq(
		art.position.x, FOOT.x - s * pivot.x / UnitArtFlat.UNIT_SPACE, 0.0001, "枢轴 x 对草垫中轴"
	)
	assert_almost_eq(
		art.position.y, FOOT.y - s * bottom / UnitArtFlat.UNIT_SPACE, 0.0001, "实际最低点落锚点"
	)
	var star := UnitCardArena.arena_star_rect(panel, k)
	assert_almost_eq(star.size.x, UnitCardArena.STAR_SIZE.x * k, 0.0001, "星级宽随 k 缩放")
	assert_almost_eq(star.size.y, UnitCardArena.STAR_SIZE.y * k, 0.0001, "星级高随 k 缩放")
	assert_almost_eq(
		star.end.x, art.end.x - UnitCardArena.STAR_INSET.x * k, 0.0001, "星级右缘贴立绘框右上角内缩"
	)
	assert_almost_eq(
		star.position.y, art.position.y + UnitCardArena.STAR_INSET.y * k, 0.0001, "星级顶缘贴立绘框右上角内缩"
	)


func test_apply_arena_scale_relays_every_part_by_k() -> void:
	var panel := _panel()
	var k := 0.7
	UnitCardArena.apply_arena_scale(panel)
	var box := panel.get_node("VBoxContainer") as Control
	var ax := FOOT.x
	var ay := FOOT.y
	var info_dy := ArenaLayout.info_offset_y_for("player", Board.Slot.FRONT_LEFT) * k
	var ring := box.get_node("Ring") as Control
	assert_almost_eq(ring.offset_left, ax - 56.0 * k, 0.0001, "椭圆圈左")
	assert_almost_eq(ring.offset_top, ay - 18.0 * k, 0.0001, "椭圆圈上")
	assert_almost_eq(ring.offset_right, ax + 56.0 * k, 0.0001, "椭圆圈右")
	assert_almost_eq(ring.offset_bottom, ay + 18.0 * k, 0.0001, "椭圆圈下")
	var art := UnitCardArena.arena_sprite_rect(panel, k)
	var sprite := box.get_node("Sprite") as Control
	assert_almost_eq(sprite.offset_left, art.position.x, 0.0001, "立绘框左 = arena_sprite_rect")
	assert_almost_eq(sprite.offset_top, art.position.y, 0.0001, "立绘框上")
	assert_almost_eq(sprite.offset_right, art.end.x, 0.0001, "立绘框右")
	assert_almost_eq(sprite.offset_bottom, art.end.y, 0.0001, "立绘框下")
	var pedestal := sprite.get_node("Pedestal") as Control
	assert_almost_eq(pedestal.offset_left, 8.0 * k, 0.0001, "脚下投影随 k")
	assert_almost_eq(pedestal.offset_top, -19.0 * k, 0.0001, "脚下投影上沿")
	var spark := sprite.get_node("Spark") as Control
	assert_almost_eq(spark.offset_left, -14.0 * k, 0.0001, "星花外扩随 k")
	assert_almost_eq(spark.offset_right, 14.0 * k, 0.0001, "星花外扩右")
	var decal := sprite.get_node("Decal") as Control
	assert_eq(decal.custom_minimum_size, Vector2(28.0, 28.0) * k, "贴花尺寸随 k")
	assert_almost_eq(decal.offset_top, -28.0 * k, 0.0001, "贴花上沿随 k")
	var bar := box.get_node("Bar") as Control
	assert_almost_eq(bar.offset_left, ax - 36.0 * k, 0.0001, "血条左")
	assert_almost_eq(bar.offset_top, ay - 117.0 * k + info_dy, 0.0001, "血条上含行偏移")
	var bar_fx := box.get_node(HpBarFx.NODE_NAME) as Control
	assert_almost_eq(bar_fx.offset_top, ay - 117.0 * k + info_dy, 0.0001, "血条残影同矩形")
	assert_almost_eq(bar_fx.offset_bottom, ay - 112.0 * k + info_dy, 0.0001, "血条残影下沿")
	var hp_l := box.get_node("Hp") as Label
	assert_almost_eq(hp_l.offset_left, ax - 44.0 * k, 0.0001, "HP 文本左")
	assert_almost_eq(hp_l.offset_top, ay - 138.0 * k + info_dy, 0.0001, "HP 文本上含行偏移")
	assert_eq(
		hp_l.get_theme_font_size("font_size"),
		maxi(int(round(float(UiThemeConfig.font_size("caption")) * k)), 9),
		"HP 字号随 k 缩但不低于 9"
	)
	var name_l := box.get_node("Name") as Label
	assert_almost_eq(name_l.offset_left, ax - 60.0 * k, 0.0001, "Name 左")
	assert_almost_eq(name_l.offset_bottom, ay + 25.0 * k, 0.0001, "Name 下")
	var star_l := box.get_node("Star") as Label
	var star_r := UnitCardArena.arena_star_rect(panel, k)
	assert_almost_eq(star_l.offset_left, star_r.position.x, 0.0001, "Star 左 = arena_star_rect")
	assert_almost_eq(star_l.offset_bottom, star_r.end.y, 0.0001, "Star 下 = arena_star_rect")
	var pill := box.get_node("Status") as Label
	assert_almost_eq(pill.offset_left, ax - 66.0 * k, 0.0001, "Status 左")
	assert_almost_eq(pill.offset_top, ay - 162.0 * k + info_dy, 0.0001, "Status 上含行偏移")


func test_arena_scale_follows_stage_size_and_non_arena_is_skipped() -> void:
	var panel := _panel()
	panel.set_meta("piece_scale", 1.0)
	panel.set_meta("stage_size", Vector2(351.0, 400.0))
	assert_almost_eq(
		UnitCardArena.arena_scale(panel),
		ArenaBoard.stage_scale(Vector2(351.0, 400.0)),
		0.0001,
		"stage_size meta → stage_k"
	)
	panel.set_meta("stage_size", Vector2.ZERO)
	assert_eq(UnitCardArena.arena_scale(panel), 1.0, "stage_size 归零 → stage_k 回退 1.0")
	var other := PanelContainer.new()
	add_child_autofree(other)
	other.size = Vector2(120.0, 180.0)
	UnitCardArena.apply_arena_scale(other)
	assert_null(other.get_node_or_null("VBoxContainer"), "非竞技场面板 apply 早退不改结构")


func test_set_arena_ring_switches_ring_color_and_visibility() -> void:
	var panel := _panel()
	var ring := panel.get_node("VBoxContainer/Ring") as UnitCardArena.ArenaRing
	UnitCardArena.set_arena_ring(panel, "selected")
	assert_eq(ring.ring_color, Color(UiArt.COL_ACCENT, 0.95), "选中 → 焦糖橙圈")
	assert_true(ring.visible, "选中圈可见")
	UnitCardArena.set_arena_ring(panel, "hit")
	assert_eq(ring.ring_color, Color(UiArt.COL_PINK, 0.95), "受击 → 粉圈")
	UnitCardArena.set_arena_ring(panel, "placeable")
	assert_eq(ring.ring_color, Color(UiArt.COL_CREAM, 0.72), "可放置 → 奶白淡圈")
	UnitCardArena.set_arena_ring(panel, "")
	assert_false(ring.visible, "空态隐藏")
	assert_eq(ring.ring_color.a, 0.0, "空态圈色透明")
	var plain := PanelContainer.new()
	add_child_autofree(plain)
	UnitCardArena.set_arena_ring(plain, "selected")
	assert_null(plain.get_node_or_null("VBoxContainer/Ring"), "无 Ring 节点时安全早退")


func test_unit_card_keeps_thin_delegates_and_constant_aliases() -> void:
	var panel := _panel()
	assert_eq(UnitCard.ARENA_META, UnitCardArena.ARENA_META, "ARENA_META 常量仍可读")
	assert_eq(UnitCard.ARENA_SPRITE, UnitCardArena.ARENA_SPRITE, "ARENA_SPRITE 常量仍可读")
	assert_eq(UnitCard.STAR_SIZE, UnitCardArena.STAR_SIZE, "STAR_SIZE 常量仍可读")
	assert_eq(UnitCard.STAR_INSET, UnitCardArena.STAR_INSET, "STAR_INSET 常量仍可读")
	assert_true(UnitCard.is_arena(panel), "is_arena 委托")
	assert_true(UnitCard.empty_panel_style() is StyleBoxEmpty, "empty_panel_style 委托")
	assert_eq(UnitCard.name_color(panel), Color(UiArt.COL_PAPER_HI, 0.88), "竞技场名字用亮纸色")
	assert_eq(UnitCard.arena_scale(panel), UnitCardArena.arena_scale(panel), "arena_scale 委托一致")
	assert_eq(
		UnitCard.arena_foot_local(panel),
		UnitCardArena.arena_foot_local(panel),
		"arena_foot_local 一致"
	)
	assert_eq(
		UnitCard.arena_sprite_rect(panel, 0.7),
		UnitCardArena.arena_sprite_rect(panel, 0.7),
		"arena_sprite_rect 委托一致"
	)
	assert_eq(
		UnitCard.arena_star_rect(panel, 0.7),
		UnitCardArena.arena_star_rect(panel, 0.7),
		"arena_star_rect 委托一致"
	)
	UnitCard.apply_arena_scale(panel)
	var ring := panel.get_node("VBoxContainer/Ring") as Control
	assert_almost_eq(ring.offset_left, FOOT.x - 56.0 * 0.7, 0.0001, "apply_arena_scale 委托生效")
	UnitCard.set_arena_ring(panel, "selected")
	assert_true(ring.visible, "set_arena_ring 委托生效")
	var stub := PanelContainer.new()
	add_child_autofree(stub)
	stub.size = Vector2(120.0, 180.0)
	stub.set_meta(UnitCardArena.ARENA_META, true)
	stub.set_meta("stage_size", Vector2.ZERO)
	assert_true(UnitCard.is_arena(stub), "is_arena 只认 ARENA_META")
	assert_eq(UnitCard.name_color(stub), Color(UiArt.COL_PAPER_HI, 0.88), "盘上名字亮纸色")
	assert_eq(UnitCard.name_color(null), Color(UiArt.COL_INK, 0.88), "null 面板按名单卡墨色")


func test_arena_private_helpers_moved_out_of_unit_card() -> void:
	var card: Script = CARD_SCRIPT
	var arena: Script = ARENA_SCRIPT
	var names: Array = []
	for m in card.get_script_method_list():
		names.append(str(m.get("name", "")))
	for moved in ["_anchor_rect", "_scale_arena_font", "_scale_arena_font_token"]:
		assert_false(names.has(moved), "私有实现 %s 已不在 UnitCard（只留公有薄委托）" % moved)
	assert_false(names.has("_draw") or names.has("_ready"), "ArenaRing 内嵌类已迁出 UnitCard")
	for pub in [
		"build_arena",
		"arena_scale",
		"arena_foot_local",
		"arena_sprite_rect",
		"arena_star_rect",
		"apply_arena_scale",
		"set_arena_ring",
	]:
		assert_true(names.has(pub), "UnitCard.%s 薄委托仍在" % pub)
		assert_true(_arena_has_method(pub), "UnitCardArena.%s 为迁出实现" % pub)
	var cs: Dictionary = card.get_script_constant_map()
	assert_false(cs.has("ArenaRing"), "ArenaRing 不再挂在 UnitCard 常量表")
	assert_true(arena.get_script_constant_map().has("ArenaRing"), "ArenaRing 挂在 UnitCardArena")


func _arena_has_method(method_name: String) -> bool:
	var arena: Script = ARENA_SCRIPT
	for m in arena.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false
