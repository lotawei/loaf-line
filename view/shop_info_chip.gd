class_name ShopInfoChip
extends RefCounted

## 货架卡左上角方形「?」小签：只开说明，不买入、不改冻结。与右上「冻」对称。

const SHOP_SIZE := Vector2(32, 28)
const SHOP_INSET := 6.0
const SHOP_FONT := 14
## 备战席格子约 72 宽：同款小签按比例缩小，仍是方形小签、小圆角、1px 描边。
const BENCH_SIZE := Vector2(23, 20)
const BENCH_INSET := 3.0
const BENCH_FONT := 11


static func wire(btn: Button, index: int, on_info: Callable) -> void:
	_attach(btn, index, on_info, SHOP_SIZE, SHOP_INSET, SHOP_FONT)


static func wire_bench(btn: Button, index: int, on_info: Callable) -> void:
	## 备战席格子左上角：同一套「?」样子，缩小版。子按钮自己吃掉点击，不传给格子。
	_attach(btn, index, on_info, BENCH_SIZE, BENCH_INSET, BENCH_FONT)


static func _attach(
	btn: Button, index: int, on_info: Callable, size: Vector2, inset: float, font_size: int
) -> void:
	if btn.get_node_or_null("InfoChip") != null:
		return
	var chip := Button.new()
	chip.name = "InfoChip"
	chip.text = "?"
	chip.tooltip_text = "查看技能说明"
	chip.focus_mode = Control.FOCUS_NONE
	chip.custom_minimum_size = size
	chip.add_theme_font_size_override("font_size", font_size)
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
	chip.offset_left = inset
	chip.offset_right = inset + size.x
	chip.offset_top = inset
	chip.offset_bottom = inset + size.y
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
