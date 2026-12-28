extends GutTest

## view/unit_card_build.gd（从 view/unit_card.gd 迁出的通用棋子卡 build 块）直测 +
## UnitCard 同名薄委托 / 常量契约。节点路径、meta、样式、手势接线与原实现逐字一致。

const BUILD_SCRIPT := preload("res://view/unit_card_build.gd")
const CARD_SCRIPT := preload("res://view/unit_card.gd")


func _build(
	clickable := false,
	slot := 0,
	on_press: Callable = Callable(),
	fill_alpha := 0.16,
	on_long_press: Callable = Callable()
) -> PanelContainer:
	var host := Control.new()
	add_child_autofree(host)
	return UnitCardBuild.build(host, clickable, slot, on_press, fill_alpha, on_long_press)


func test_build_keeps_node_paths_meta_and_panel_shell() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var panel := UnitCardBuild.build(host, false, Board.Slot.BACK_MIDDLE, Callable(), 0.32)
	assert_not_null(panel, "build 返回 panel")
	assert_eq(panel.get_parent(), host, "panel 挂到 parent")
	assert_eq(panel.custom_minimum_size, Vector2(152.0, 0.0), "卡宽 152 固定")
	assert_eq(panel.custom_minimum_size, Vector2(UnitCard.CARD_WIDTH, 0.0), "CARD_WIDTH 常量别名")
	assert_true(panel.clip_contents, "卡片裁切内容")
	assert_almost_eq(float(panel.get_meta("fill_alpha", -1.0)), 0.32, 0.0001, "fill_alpha meta")
	assert_eq(int(panel.get_meta("board_slot", -1)), Board.Slot.BACK_MIDDLE, "board_slot meta")
	var box := panel.get_node_or_null("VBoxContainer") as VBoxContainer
	assert_not_null(box, "VBoxContainer 路径契约")
	var names: Array = []
	for ch in box.get_children():
		names.append(str(ch.name))
	assert_eq(names, ["Sprite", "Name", "Hp", "Bar", "Status"], "列内节点顺序契约")
	var sprite := box.get_node_or_null("Sprite") as TextureRect
	assert_not_null(sprite, "Sprite 节点")
	assert_eq(sprite.custom_minimum_size, Vector2(112.0, 112.0), "立绘 112")
	assert_eq(sprite.custom_minimum_size, Vector2(UnitCard.SPRITE_SIZE, 112.0), "SPRITE_SIZE 常量别名")
	assert_eq(sprite.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "立绘等比居中")
	assert_eq(sprite.expand_mode, TextureRect.EXPAND_IGNORE_SIZE, "立绘忽略尺寸")
	assert_eq(sprite.texture_filter, UnitArtFlat.FILTER_FLAT, "立绘扁平滤镜")
	assert_eq(UnitCard.NAME_HEIGHT, UnitCardBuild.NAME_HEIGHT, "NAME_HEIGHT 常量别名")
	for node_name in ["Pedestal", "Spark", "Bubble", "Decal", "Float", EmptySlotMark.NODE_NAME]:
		assert_not_null(sprite.get_node_or_null(node_name), "立绘浮层 %s 仍在" % node_name)
	assert_eq(panel.get_child_count(), 1, "不可点击时只有 VBoxContainer 一个子节点")


func test_build_clickable_wires_press_and_long_press() -> void:
	var taps: Array = []
	var longs: Array = []
	var host := Control.new()
	add_child_autofree(host)
	var panel := UnitCardBuild.build(
		host,
		true,
		3,
		func(s: int) -> void: taps.append(s),
		0.16,
		func(s: int) -> void: longs.append(s)
	)
	var btn := panel.get_node_or_null("VBoxContainer") as Control
	assert_not_null(btn, "VBoxContainer 仍在")
	var click := panel.get_child(panel.get_child_count() - 1) as Button
	assert_not_null(click, "可点击时末尾挂 Button 热区")
	assert_eq(click.flat, true, "热区 flat")
	assert_true(bool(click.get_meta(PieceGestures.META_WIRED, false)), "有长按时走 PieceGestures.wire")
	click.pressed.emit()
	assert_eq(taps, [3], "短按回调带 slot")
	longs.clear()
	click.set_meta(PieceGestures.META_LONG_FIRED, true)
	click.pressed.emit()
	assert_eq(taps, [3], "长按后松手不再触发 tap")
	assert_false(longs.has(3), "长按不误当短按")
	# 无长按时只连 pressed
	var taps2: Array = []
	var host2 := Control.new()
	add_child_autofree(host2)
	var panel2 := UnitCardBuild.build(host2, true, 1, func(s: int) -> void: taps2.append(s))
	var click2 := panel2.get_child(panel2.get_child_count() - 1) as Button
	assert_not_null(click2, "无长按时同样有热区")
	assert_false(bool(click2.get_meta(PieceGestures.META_WIRED, false)), "无长按不走 PieceGestures")
	click2.pressed.emit()
	assert_eq(taps2, [1], "pressed 直连回调带 slot")


func test_overlay_and_sublabel_properties_baseline() -> void:
	var panel := _build(false, Board.Slot.FRONT_LEFT)
	var box := panel.get_node("VBoxContainer")
	var sprite := box.get_node("Sprite")
	var pedestal := sprite.get_node_or_null("Pedestal") as TextureRect
	assert_not_null(pedestal, "Pedestal 存在")
	assert_true(pedestal.show_behind_parent, "落地柔影画在精灵后")
	assert_eq(pedestal.texture, UiArt.soft_shadow(), "柔影贴图")
	assert_eq(pedestal.mouse_filter, Control.MOUSE_FILTER_IGNORE, "柔影不挡点击")
	var spark := sprite.get_node_or_null("Spark") as TextureRect
	assert_false(spark.visible, "星花初始隐藏")
	assert_eq(spark.texture, UiArt.hit_spark(), "星花贴图")
	var bubble := sprite.get_node_or_null("Bubble") as Label
	assert_false(bubble.visible, "气泡初始隐藏")
	assert_eq(bubble.offset_top, -8.0, "气泡上缘 -8")
	assert_eq(bubble.offset_bottom, 12.0, "气泡下缘 12")
	var decal := sprite.get_node_or_null("Decal") as TextureRect
	assert_false(decal.visible, "贴花初始隐藏")
	assert_eq(decal.custom_minimum_size, Vector2(28.0, 28.0), "贴花 28")
	assert_eq(decal.offset_top, -28.0, "贴花上缘 -28")
	var flo := sprite.get_node_or_null("Float") as Label
	assert_false(flo.visible, "跳字初始隐藏")
	assert_eq(
		flo.get_theme_font_size("font_size"),
		int(FloatNumberStyle.config()["font_size_max"]),
		"跳字字号取 FloatNumberStyle"
	)
	assert_eq(flo.get_theme_constant("outline_size"), 4, "跳字描边宽 4")
	var name_l := box.get_node_or_null("Name") as Label
	assert_eq(name_l.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.88), "名字墨色")
	assert_eq(name_l.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "名字字号")
	var bar := box.get_node_or_null("Bar") as ProgressBar
	assert_false(bar.visible, "血条初始隐藏")
	assert_eq(bar.custom_minimum_size, Vector2(0.0, 4.0), "血条高 4")
	var pill := box.get_node_or_null("Status") as Label
	assert_false(pill.visible, "状态药丸初始隐藏")
	assert_eq(pill.get_theme_color("font_color"), Color(UiArt.COL_CARD, 0.95), "药丸字色")


func test_name_color_and_section_label_baseline() -> void:
	var plain := _build(false, 0)
	assert_eq(UnitCard.name_color(plain), Color(UiArt.COL_INK, 0.88), "名单卡名字用墨色")
	var arena_host := Control.new()
	add_child_autofree(arena_host)
	var arena := UnitCardArena.build_arena(arena_host, true, 0, func(_s: int) -> void: pass)
	assert_eq(UnitCard.name_color(arena), Color(UiArt.COL_PAPER_HI, 0.88), "棋盘卡名字用亮纸色")
	assert_eq(UnitCard.name_color(plain, 0.5), Color(UiArt.COL_INK, 0.5), "alpha 参数透传")
	var label := UnitCard.section_label("备战席")
	assert_eq(label.text, "备战席", "标题文本")
	assert_eq(label.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "左对齐")
	assert_eq(label.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "标题字号")
	assert_eq(label.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.86), "标题墨色")


func test_thin_delegate_source_contract_and_line_locks() -> void:
	var card_text := FileAccess.get_file_as_string("res://view/unit_card.gd")
	var build_text := FileAccess.get_file_as_string("res://view/unit_card_build.gd")
	var card_lines := card_text.split("\n").size() - 1
	var build_lines := build_text.split("\n").size() - 1
	assert_lte(card_lines, 160, "view/unit_card.gd ≤160 行（实得 %d）" % card_lines)
	assert_lte(build_lines, 165, "view/unit_card_build.gd ≤165 行（实得 %d）" % build_lines)
	var card: Script = CARD_SCRIPT
	var build: Script = BUILD_SCRIPT
	var card_names: Array = []
	for m in card.get_script_method_list():
		card_names.append(str(m.get("name", "")))
	var build_names: Array = []
	for m in build.get_script_method_list():
		build_names.append(str(m.get("name", "")))
	assert_true(card_names.has("build"), "UnitCard.build 薄委托仍在")
	assert_true(build_names.has("build"), "UnitCardBuild.build 为迁出实现")
	assert_true(build_text.find("UnitCard.") < 0, "helper 不反向引用 UnitCard")
	assert_true(build_text.find("class_name UnitCardBuild") >= 0, "class_name 仍是 UnitCardBuild")
	assert_true(build_text.find("\nfunc ") < 0, "helper 无实例方法（全 static）")
	assert_true(build_text.find("static func build(") >= 0, "build 声明为 static")
	var delegate := "return UnitCardBuild.build("
	assert_true(card_text.find(delegate) >= 0, "UnitCard.build 为一行委托")
	assert_eq(UnitCard.CARD_WIDTH, UnitCardBuild.CARD_WIDTH, "CARD_WIDTH 别名同源")
	assert_eq(UnitCard.SPRITE_SIZE, UnitCardBuild.SPRITE_SIZE, "SPRITE_SIZE 别名同源")
	assert_eq(UnitCard.NAME_HEIGHT, UnitCardBuild.NAME_HEIGHT, "NAME_HEIGHT 别名同源")
