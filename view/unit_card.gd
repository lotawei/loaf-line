class_name UnitCard
extends RefCounted

## 棋子卡的唯一构造点：木牌面板 + 椭圆底座 + 卷轴名牌 + 血条 + 药丸状态。
## 节点路径（VBoxContainer/Sprite|Name|Hp|Bar|Status|Decal|Bubble|Float）是既有契约，别改名。


static func section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", UiArt.COL_WOOD_DARK)
	return label


static func build(
	parent: Control, clickable: bool, slot: int, on_press: Callable
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(118, 116)
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", UiArt.card_style())
	var col := VBoxContainer.new()
	col.name = "VBoxContainer"
	col.add_theme_constant_override("separation", 1)
	panel.add_child(col)
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.custom_minimum_size = Vector2(UnitSprites.FRAME, UnitSprites.FRAME)
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	## 底座画在精灵后面：只加子节点，不动 VBoxContainer/Sprite 的既有路径
	var pedestal := TextureRect.new()
	pedestal.name = "Pedestal"
	pedestal.texture = UiArt.pedestal()
	pedestal.show_behind_parent = true
	pedestal.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pedestal.offset_top = -18
	pedestal.offset_bottom = 0
	pedestal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pedestal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pedestal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pedestal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.add_child(pedestal)
	col.add_child(sprite)
	for child_name in ["Name", "Hp", "Bar", "Status", "Decal", "Bubble", "Float"]:
		var lab: Control
		match child_name:
			"Bar":
				var bar := ProgressBar.new()
				bar.name = child_name
				bar.min_value = 0
				bar.max_value = 1
				bar.value = 1
				bar.show_percentage = false
				bar.custom_minimum_size = Vector2(0, 9)
				bar.add_theme_stylebox_override("background", UiArt.bar_bg_style())
				bar.add_theme_stylebox_override("fill", UiArt.bar_fill_style())
				lab = bar
			"Name":
				var name_l := Label.new()
				name_l.name = child_name
				name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				name_l.add_theme_font_size_override("font_size", 12)
				name_l.add_theme_color_override("font_color", UiArt.COL_INK)
				name_l.add_theme_stylebox_override("normal", UiArt.nameplate_style())
				lab = name_l
			"Hp":
				var hp_l := Label.new()
				hp_l.name = child_name
				hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				hp_l.add_theme_font_size_override("font_size", 11)
				hp_l.add_theme_color_override("font_color", UiArt.COL_PAPER)
				lab = hp_l
			"Status", "Bubble":
				var pill := Label.new()
				pill.name = child_name
				pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				pill.add_theme_font_size_override("font_size", 10)
				pill.add_theme_color_override("font_color", UiArt.COL_INK)
				pill.add_theme_stylebox_override(
					"normal",
					UiArt.pill_style(UiArt.COL_TEAL if child_name == "Status" else UiArt.COL_PAPER)
				)
				lab = pill
			"Float":
				var flo := Label.new()
				flo.name = child_name
				flo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				flo.add_theme_font_size_override("font_size", 17)
				flo.add_theme_color_override("font_color", UiArt.COL_PINK)
				flo.add_theme_color_override("font_outline_color", UiArt.COL_INK)
				flo.add_theme_constant_override("outline_size", 4)
				lab = flo
			_:
				var decal := Label.new()
				decal.name = child_name
				decal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				decal.add_theme_font_size_override("font_size", 10)
				decal.add_theme_color_override("font_color", UiArt.COL_TEAL)
				lab = decal
		col.add_child(lab)
	if clickable:
		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.pressed.connect(on_press.bind(slot))
		panel.add_child(btn)
	parent.add_child(panel)
	return panel
