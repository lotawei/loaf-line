class_name ShopInfoChip
extends RefCounted

## 货架卡左上角方形「?」小签：只开说明，不买入、不改冻结。与右上「冻」对称。


static func wire(btn: Button, index: int, on_info: Callable) -> void:
	if btn.get_node_or_null("InfoChip") != null:
		return
	var chip := Button.new()
	chip.name = "InfoChip"
	chip.text = "?"
	chip.tooltip_text = "查看技能说明"
	chip.focus_mode = Control.FOCUS_NONE
	chip.custom_minimum_size = Vector2(32, 28)
	chip.add_theme_font_size_override("font_size", 14)
	chip.add_theme_color_override("font_color", UiArt.COL_INK)
	chip.add_theme_color_override("font_hover_color", UiArt.COL_INK)
	chip.add_theme_color_override("font_pressed_color", UiArt.COL_INK)
	var normal := _chip_style(Color(UiArt.COL_CARD, 0.98))
	var hover := _chip_style(Color(UiArt.COL_CREAM, 1.0))
	var pressed := _chip_style(Color(UiArt.COL_CREAM, 0.92))
	chip.add_theme_stylebox_override("normal", normal)
	chip.add_theme_stylebox_override("hover", hover)
	chip.add_theme_stylebox_override("pressed", pressed)
	chip.add_theme_stylebox_override("focus", UiArt.soft_panel_style(Color(0, 0, 0, 0), 4, 0))
	chip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	chip.anchor_left = 0.0
	chip.anchor_right = 0.0
	chip.anchor_top = 0.0
	chip.anchor_bottom = 0.0
	chip.offset_left = 6.0
	chip.offset_right = 38.0
	chip.offset_top = 6.0
	chip.offset_bottom = 34.0
	chip.pressed.connect(func() -> void: on_info.call(index))
	btn.add_child(chip)


static func _chip_style(fill: Color) -> StyleBoxFlat:
	## 方形小签：小圆角 + 1px #3B2A28 描边。不要圆徽章，不要四角小圆点。
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(4)
	s.border_width_left = 1
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.border_color = Color("3B2A28")
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s
