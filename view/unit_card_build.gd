class_name UnitCardBuild
extends RefCounted

## 通用棋子卡构建块（从 view/unit_card.gd 迁出，原样搬迁、行为逐字不变）：
## 半透明圆角底 + 大精灵 + 11px 暗名字 + 细血条 + 药丸状态 + 气泡/贴花/跳字浮层 + 可点击热区。
## 节点路径（VBoxContainer/Sprite|Name|Hp|Bar|Status|Bubble|Decal|Float）是既有契约，别改名。
## UnitCard 保留同名薄委托与常量别名；本文件不反向引用 UnitCard（避免 class_name 双向引用）。

const CARD_WIDTH := 152.0
const SPRITE_SIZE := 112.0
const NAME_HEIGHT := 26.0


static func build(
	parent: Control,
	clickable: bool,
	slot: int,
	on_press: Callable,
	fill_alpha := 0.16,
	on_long_press: Callable = Callable()
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	panel.clip_contents = true
	## 静止填充由调用方给（敌方格位更实、我方更淡），状态切换时按同一档位加减。
	panel.set_meta("fill_alpha", fill_alpha)
	panel.add_theme_stylebox_override("panel", UiArt.wood_pad_style(fill_alpha, 8))
	var col := VBoxContainer.new()
	col.name = "VBoxContainer"
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	panel.add_child(col)
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.custom_minimum_size = Vector2(SPRITE_SIZE, SPRITE_SIZE)
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.texture_filter = UnitArtFlat.FILTER_FLAT
	## 落地柔影画在精灵后面：只加子节点，不动 VBoxContainer/Sprite 的既有路径
	var shadow := TextureRect.new()
	shadow.name = "Pedestal"
	shadow.texture = UiArt.soft_shadow()
	shadow.show_behind_parent = true
	shadow.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shadow.offset_left = 14
	shadow.offset_right = -14
	shadow.offset_top = -16
	shadow.offset_bottom = -2
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.add_child(shadow)
	## 命中星花：受击瞬间由 BattleFx 打开，平时隐藏
	var spark := TextureRect.new()
	spark.name = "Spark"
	spark.texture = UiArt.hit_spark()
	spark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spark.offset_left = -14
	spark.offset_top = -14
	spark.offset_right = 14
	spark.offset_bottom = 14
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spark.visible = false
	sprite.add_child(spark)
	## 空格位的站位记号（极淡「+」+ 前/后）：只加子节点，不动既有节点路径
	EmptySlotMark.attach(sprite)
	panel.set_meta("board_slot", slot)
	col.add_child(sprite)
	for child_name in ["Name", "Hp", "Bar", "Status"]:
		match child_name:
			"Bar":
				var bar := ProgressBar.new()
				bar.name = child_name
				bar.min_value = 0
				bar.max_value = 1
				bar.value = 1
				bar.show_percentage = false
				bar.custom_minimum_size = Vector2(0, 4)
				bar.add_theme_stylebox_override("background", UiArt.bar_bg_style())
				bar.add_theme_stylebox_override("fill", UiArt.bar_fill_style())
				bar.visible = false
				col.add_child(bar)
			"Name":
				var name_l := Label.new()
				name_l.name = child_name
				name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
				name_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.88))
				name_l.add_theme_stylebox_override("normal", UiArt.nameplate_style())
				col.add_child(name_l)
			"Hp":
				var hp_l := Label.new()
				hp_l.name = child_name
				hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				hp_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
				hp_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
				hp_l.visible = false
				col.add_child(hp_l)
			"Status":
				var pill := Label.new()
				pill.name = child_name
				pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				pill.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
				pill.add_theme_color_override("font_color", Color(UiArt.COL_CARD, 0.95))
				pill.add_theme_stylebox_override(
					"normal", UiArt.chip_style(Color(UiArt.COL_TEAL, 0.88))
				)
				pill.visible = false
				col.add_child(pill)
	## 气泡 / 贴花 / 跳字压在立绘上的浮层
	var badge := Label.new()
	badge.name = "Bubble"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	badge.add_theme_color_override("font_color", UiArt.COL_INK)
	badge.add_theme_stylebox_override("normal", UiArt.chip_style(UiArt.COL_CREAM))
	badge.set_anchors_preset(Control.PRESET_TOP_WIDE)
	badge.offset_top = -8
	badge.offset_bottom = 12
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	sprite.add_child(badge)

	var decal := TextureRect.new()
	decal.name = "Decal"
	decal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	decal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	decal.custom_minimum_size = Vector2(28, 28)
	decal.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	decal.offset_top = -28
	decal.offset_bottom = 0
	decal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decal.visible = false
	sprite.add_child(decal)

	var flo := Label.new()
	flo.name = "Float"
	flo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	## 参数化字号：固定 24px 会让两位数的伤害占掉半张卡，体量由 FloatNumberStyle 决定
	flo.add_theme_font_size_override("font_size", int(FloatNumberStyle.config()["font_size_max"]))
	flo.add_theme_color_override("font_color", UiArt.COL_PINK)
	flo.add_theme_color_override("font_outline_color", UiArt.COL_SHADOW)
	flo.add_theme_constant_override("outline_size", 4)
	flo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flo.visible = false
	sprite.add_child(flo)

	if clickable:
		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if on_long_press.is_valid():
			PieceGestures.wire(btn, on_press.bind(slot), on_long_press.bind(slot))
		else:
			btn.pressed.connect(on_press.bind(slot))
		panel.add_child(btn)
	parent.add_child(panel)
	return panel
