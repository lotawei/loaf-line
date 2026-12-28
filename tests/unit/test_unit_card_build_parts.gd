extends GutTest

## view/unit_card_build_parts.gd（UnitCardBuildParts：build_sprite_overlays / build_text_rows）
## 与 view/unit_card_build.gd 骨架（调两组 helper）源码/行为契约。

const PARTS_SCRIPT := preload("res://view/unit_card_build_parts.gd")
const BUILD_SCRIPT := preload("res://view/unit_card_build.gd")


func _overlays_sprite() -> TextureRect:
	var sprite := TextureRect.new()
	sprite.size = Vector2(112, 112)
	add_child_autofree(sprite)
	UnitCardBuildParts.build_sprite_overlays(sprite)
	return sprite


func _text_rows_col() -> VBoxContainer:
	var col := VBoxContainer.new()
	add_child_autofree(col)
	UnitCardBuildParts.build_text_rows(col)
	return col


func test_source_contract_line_locks_and_static_only() -> void:
	var parts_text := FileAccess.get_file_as_string("res://view/unit_card_build_parts.gd")
	var build_text := FileAccess.get_file_as_string("res://view/unit_card_build.gd")
	var parts_lines := parts_text.split("\n").size() - 1
	var build_lines := build_text.split("\n").size() - 1
	assert_lte(parts_lines, 130, "helper ≤130 行（实得 %d）" % parts_lines)
	assert_lte(build_lines, 65, "view/unit_card_build.gd ≤65 行（实得 %d）" % build_lines)
	assert_true(parts_text.find("class_name UnitCardBuildParts") >= 0, "class_name")
	assert_true(parts_text.find("\nfunc ") < 0, "helper 全 static 无实例方法")
	assert_true(
		parts_text.find("static func build_sprite_overlays(") >= 0, "build_sprite_overlays static"
	)
	assert_true(parts_text.find("static func build_text_rows(") >= 0, "build_text_rows static")
	assert_true(parts_text.find("UnitCard.") < 0, "helper 不反向引用 UnitCard")
	assert_true(parts_text.find("UnitCardBuild.") < 0, "helper 不反向引用 UnitCardBuild")
	assert_true(
		build_text.find("UnitCardBuildParts.build_sprite_overlays(sprite)") >= 0, "骨架调精灵浮层 helper"
	)
	assert_true(build_text.find("UnitCardBuildParts.build_text_rows(col)") >= 0, "骨架调文字行 helper")
	assert_true(build_text.find("Pedestal") < 0 and build_text.find("decal.name") < 0, "浮层实现已迁出骨架")
	assert_true(build_text.find("ProgressBar.new()") < 0, "文字行实现已迁出骨架")
	var parts: Script = PARTS_SCRIPT
	var names: Array = []
	for m in parts.get_script_method_list():
		names.append(str(m.get("name", "")))
	assert_true(names.has("build_sprite_overlays"), "helper 方法可反射到")
	assert_true(names.has("build_text_rows"), "helper 方法可反射到")
	var build: Script = BUILD_SCRIPT
	var build_names: Array = []
	for m in build.get_script_method_list():
		build_names.append(str(m.get("name", "")))
	assert_true(build_names.has("build"), "宿主 build 仍在")


func test_build_sprite_overlays_node_order_and_anchors() -> void:
	var sprite := _overlays_sprite()
	var names: Array = []
	for ch in sprite.get_children():
		names.append(str(ch.name))
	assert_eq(
		names,
		["Pedestal", "Spark", EmptySlotMark.NODE_NAME, "Bubble", "Decal", "Float"],
		"立绘浮层顺序契约"
	)
	var pedestal := sprite.get_node("Pedestal") as TextureRect
	assert_true(pedestal.show_behind_parent, "柔影画在精灵后")
	assert_eq(pedestal.texture, UiArt.soft_shadow(), "柔影贴图")
	assert_eq(pedestal.offset_left, 14.0, "柔影左 14")
	assert_eq(pedestal.offset_right, -14.0, "柔影右 -14")
	assert_eq(pedestal.offset_top, -16.0, "柔影上 -16")
	assert_eq(pedestal.offset_bottom, -2.0, "柔影下 -2")
	assert_almost_eq(pedestal.anchor_left, 0.0, 0.0001, "柔影锚左 0")
	assert_almost_eq(pedestal.anchor_right, 1.0, 0.0001, "柔影锚右 1")
	assert_eq(pedestal.mouse_filter, Control.MOUSE_FILTER_IGNORE, "柔影不挡点击")
	var spark := sprite.get_node("Spark") as TextureRect
	assert_false(spark.visible, "星花初始隐藏")
	assert_eq(spark.texture, UiArt.hit_spark(), "星花贴图")
	assert_eq(spark.offset_left, -14.0, "星花左 -14")
	assert_eq(spark.offset_top, -14.0, "星花上 -14")
	assert_eq(spark.offset_right, 14.0, "星花右 14")
	assert_eq(spark.offset_bottom, 14.0, "星花下 14")
	assert_almost_eq(spark.anchor_left, 0.0, 0.0001, "星花锚左 0")
	assert_almost_eq(spark.anchor_right, 1.0, 0.0001, "星花锚右 1")
	assert_almost_eq(spark.anchor_bottom, 1.0, 0.0001, "星花锚下 1")
	var flo := sprite.get_node("Float") as Label
	assert_false(flo.visible, "跳字初始隐藏")
	assert_eq(flo.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "跳字居中")
	assert_eq(flo.vertical_alignment, VERTICAL_ALIGNMENT_CENTER, "跳字垂直居中")
	assert_eq(
		flo.get_theme_font_size("font_size"),
		int(FloatNumberStyle.config()["font_size_max"]),
		"跳字字号取 FloatNumberStyle"
	)
	assert_eq(flo.get_theme_color("font_color"), UiArt.COL_PINK, "跳字粉色")
	assert_eq(flo.get_theme_color("font_outline_color"), UiArt.COL_SHADOW, "跳字影色")
	assert_eq(flo.get_theme_constant("outline_size"), 4, "跳字描边宽 4")
	assert_eq(flo.mouse_filter, Control.MOUSE_FILTER_IGNORE, "跳字不挡点击")
	assert_almost_eq(flo.anchor_bottom, 1.0, 0.0001, "跳字满铺锚")
	assert_eq(flo.offset_left, 0.0, "跳字 offset 0")


func test_build_sprite_overlays_bubble_and_decal_baseline() -> void:
	var sprite := _overlays_sprite()
	var bubble := sprite.get_node("Bubble") as Label
	assert_false(bubble.visible, "气泡初始隐藏")
	assert_eq(bubble.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "气泡居中")
	assert_eq(bubble.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "气泡字号")
	assert_eq(bubble.get_theme_color("font_color"), UiArt.COL_INK, "气泡墨色")
	assert_eq(
		bubble.get_theme_stylebox("normal").bg_color,
		UiArt.chip_style(UiArt.COL_CREAM).bg_color,
		"气泡奶油底"
	)
	assert_almost_eq(bubble.anchor_right, 1.0, 0.0001, "气泡顶通宽")
	assert_almost_eq(bubble.anchor_top, 0.0, 0.0001, "气泡锚顶 0")
	assert_eq(bubble.offset_top, -8.0, "气泡上缘 -8")
	assert_eq(bubble.offset_bottom, 12.0, "气泡下缘 12")
	assert_eq(bubble.mouse_filter, Control.MOUSE_FILTER_IGNORE, "气泡不挡点击")
	var decal := sprite.get_node("Decal") as TextureRect
	assert_false(decal.visible, "贴花初始隐藏")
	assert_eq(decal.expand_mode, TextureRect.EXPAND_IGNORE_SIZE, "贴花忽略尺寸")
	assert_eq(decal.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "贴花等比居中")
	assert_eq(decal.custom_minimum_size, Vector2(28, 28), "贴花 28")
	assert_almost_eq(decal.anchor_top, 1.0, 0.0001, "贴花锚底 1")
	assert_almost_eq(decal.anchor_right, 1.0, 0.0001, "贴花通宽")
	assert_eq(decal.offset_top, -28.0, "贴花上缘 -28")
	assert_eq(decal.offset_bottom, 0.0, "贴花下缘 0")
	assert_eq(decal.mouse_filter, Control.MOUSE_FILTER_IGNORE, "贴花不挡点击")
	assert_not_null(sprite.get_node_or_null(EmptySlotMark.NODE_NAME), "空格位站位记号")


func test_build_text_rows_order_and_properties() -> void:
	var col := _text_rows_col()
	var names: Array = []
	for ch in col.get_children():
		names.append(str(ch.name))
	assert_eq(names, ["Name", "Hp", "Bar", "Status"], "文字行顺序契约")
	var name_l := col.get_node("Name") as Label
	assert_eq(name_l.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "名字居中")
	assert_eq(name_l.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "名字字号")
	assert_eq(name_l.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.88), "名字墨色")
	assert_eq(name_l.get_theme_stylebox("normal").bg_color, UiArt.nameplate_style().bg_color, "名牌底")
	assert_true(name_l.visible, "名字默认可见")
	var hp_l := col.get_node("Hp") as Label
	assert_false(hp_l.visible, "Hp 初始隐藏")
	assert_eq(hp_l.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "Hp 居中")
	assert_eq(hp_l.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "Hp 字号")
	assert_eq(hp_l.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.72), "Hp 墨色")
	var bar := col.get_node("Bar") as ProgressBar
	assert_false(bar.visible, "血条初始隐藏")
	assert_eq(bar.min_value, 0.0, "血条 min 0")
	assert_eq(bar.max_value, 1.0, "血条 max 1")
	assert_eq(bar.value, 1.0, "血条初始满")
	assert_false(bar.show_percentage, "血条不显百分比")
	assert_eq(bar.custom_minimum_size, Vector2(0, 4), "血条高 4")
	assert_eq(bar.get_theme_stylebox("background").bg_color, UiArt.bar_bg_style().bg_color, "血条底样")
	assert_eq(bar.get_theme_stylebox("fill").bg_color, UiArt.bar_fill_style().bg_color, "血条填样")
	var pill := col.get_node("Status") as Label
	assert_false(pill.visible, "状态药丸初始隐藏")
	assert_eq(pill.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "药丸居中")
	assert_eq(pill.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "药丸字号")
	assert_eq(pill.get_theme_color("font_color"), Color(UiArt.COL_CARD, 0.95), "药丸字色")
	assert_eq(
		pill.get_theme_stylebox("normal").bg_color,
		UiArt.chip_style(Color(UiArt.COL_TEAL, 0.88)).bg_color,
		"药丸青底"
	)


func test_helpers_match_host_build_nodes_and_keep_col_order() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var panel := UnitCardBuild.build(host, false, Board.Slot.FRONT_LEFT, Callable(), 0.2)
	var box := panel.get_node("VBoxContainer") as VBoxContainer
	var box_names: Array = []
	for ch in box.get_children():
		box_names.append(str(ch.name))
	assert_eq(box_names, ["Sprite", "Name", "Hp", "Bar", "Status"], "列内节点顺序不变")
	var sprite := box.get_node("Sprite") as TextureRect
	var sprite_names: Array = []
	for ch in sprite.get_children():
		sprite_names.append(str(ch.name))
	var direct_sprite := _overlays_sprite()
	var direct_names: Array = []
	for ch in direct_sprite.get_children():
		direct_names.append(str(ch.name))
	assert_eq(sprite_names, direct_names, "宿主建卡与 helper 直调浮层顺序同源")
	for node_name in ["Pedestal", "Spark", "Bubble", "Decal", "Float"]:
		var a := sprite.get_node(node_name) as Control
		var b := direct_sprite.get_node(node_name) as Control
		assert_eq(a.get_class(), b.get_class(), "%s 类型同源" % node_name)
		assert_eq(a.visible, b.visible, "%s 显隐同源" % node_name)
		assert_eq(a.mouse_filter, b.mouse_filter, "%s mouse_filter 同源" % node_name)
		assert_eq(a.anchor_left, b.anchor_left, "%s 锚左同源" % node_name)
		assert_eq(a.anchor_right, b.anchor_right, "%s 锚右同源" % node_name)
		assert_eq(a.anchor_top, b.anchor_top, "%s 锚顶同源" % node_name)
		assert_eq(a.anchor_bottom, b.anchor_bottom, "%s 锚底同源" % node_name)
		assert_eq(a.offset_left, b.offset_left, "%s 左 offset 同源" % node_name)
		assert_eq(a.offset_top, b.offset_top, "%s 上 offset 同源" % node_name)
		assert_eq(a.offset_right, b.offset_right, "%s 右 offset 同源" % node_name)
		assert_eq(a.offset_bottom, b.offset_bottom, "%s 下 offset 同源" % node_name)
		assert_eq(a.custom_minimum_size, b.custom_minimum_size, "%s 最小尺寸同源" % node_name)
	# 宿主建卡与 helper 直调的文字行同值
	var col := _text_rows_col()
	for node_name in ["Name", "Hp", "Bar", "Status"]:
		var a := box.get_node(node_name) as Control
		var b := col.get_node(node_name) as Control
		assert_eq(a.get_class(), b.get_class(), "%s 类型同源" % node_name)
		assert_eq(a.visible, b.visible, "%s 显隐同源" % node_name)
		assert_eq(a.custom_minimum_size, b.custom_minimum_size, "%s 最小尺寸同源" % node_name)
		if a is Label and b is Label:
			assert_eq(
				(a as Label).get_theme_font_size("font_size"),
				(b as Label).get_theme_font_size("font_size"),
				"%s 字号同源" % node_name
			)
			assert_eq(
				(a as Label).get_theme_color("font_color"),
				(b as Label).get_theme_color("font_color"),
				"%s 字色同源" % node_name
			)


func test_helpers_standalone_without_unit_card_build() -> void:
	# helper 入参只要节点：不依赖 UnitCardBuild.build 也能独立建组
	var sprite := TextureRect.new()
	add_child_autofree(sprite)
	UnitCardBuildParts.build_sprite_overlays(sprite)
	assert_eq(sprite.get_child_count(), 6, "浮层直调建 6 个节点")
	var col := VBoxContainer.new()
	add_child_autofree(col)
	UnitCardBuildParts.build_text_rows(col)
	assert_eq(col.get_child_count(), 4, "文字行直调建 4 个节点")
	var parts: Script = PARTS_SCRIPT
	assert_true(parts != null and parts.can_instantiate(), "helper 脚本可加载")
