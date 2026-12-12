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
## 备战席「?」可点区域：只放大命中，不放大外观。贴本格左上角，40×40 落在 72×87 格内，
## 不伸进相邻格（间距 8），也不盖住格子主体点击点（约 0.62 宽、0.55 高）。
const BENCH_HIT_SIZE := Vector2(40, 40)


static func wire(btn: Button, index: int, on_info: Callable) -> void:
	_attach(btn, index, on_info, SHOP_SIZE, SHOP_INSET, SHOP_FONT)


static func wire_bench(btn: Button, index: int, on_info: Callable) -> void:
	## 备战席格子左上角：同一套「?」样子，缩小版。
	## 「?」是透明的 40×40 命中按钮，内部子节点 InfoChipFace 只负责画约 23×23 的外观。
	## 命中按钮自己吃掉点击，不传给格子。
	if btn.get_node_or_null("InfoChip") != null:
		return
	var chip := Button.new()
	chip.name = "InfoChip"
	chip.tooltip_text = "查看技能说明"
	chip.focus_mode = Control.FOCUS_NONE
	var clear := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		chip.add_theme_stylebox_override(state, clear)
	_place_top_left(chip, 0.0, BENCH_HIT_SIZE)
	chip.pressed.connect(func() -> void: on_info.call(index))
	btn.add_child(chip)
	var face := Button.new()
	face.name = "InfoChipFace"
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.focus_mode = Control.FOCUS_NONE
	_style_chip(face, BENCH_SIZE, BENCH_FONT)
	_place_top_left(face, BENCH_INSET, BENCH_SIZE)
	chip.add_child(face)
	_sync_face(chip, face)
	for sig in ["mouse_entered", "mouse_exited", "button_down", "button_up"]:
		chip.connect(sig, func() -> void: _sync_face(chip, face))


static func _sync_face(chip: Button, face: Button) -> void:
	## 外观不接收鼠标，悬停/按下的样子跟随命中按钮，保持原来小签的反馈。
	var hovered := chip.is_hovered()
	if chip.button_pressed:
		face.add_theme_stylebox_override("normal", face.get_theme_stylebox("pressed"))
	elif hovered:
		face.add_theme_stylebox_override("normal", face.get_theme_stylebox("hover"))
	else:
		face.add_theme_stylebox_override("normal", _chip_style(Color(UiArt.COL_CARD, 0.98)))


static func _attach(
	btn: Button, index: int, on_info: Callable, size: Vector2, inset: float, font_size: int
) -> void:
	if btn.get_node_or_null("InfoChip") != null:
		return
	var chip := Button.new()
	chip.name = "InfoChip"
	chip.focus_mode = Control.FOCUS_NONE
	_style_chip(chip, size, font_size)
	_place_top_left(chip, inset, size)
	chip.pressed.connect(func() -> void: on_info.call(index))
	btn.add_child(chip)


static func _style_chip(chip: Button, size: Vector2, font_size: int) -> void:
	chip.text = "?"
	chip.tooltip_text = "查看技能说明"
	chip.custom_minimum_size = size
	chip.add_theme_font_size_override("font_size", font_size)
	chip.add_theme_color_override("font_color", UiArt.COL_INK)
	chip.add_theme_color_override("font_hover_color", UiArt.COL_INK)
	chip.add_theme_color_override("font_pressed_color", UiArt.COL_INK)
	chip.add_theme_stylebox_override("normal", _chip_style(Color(UiArt.COL_CARD, 0.98)))
	chip.add_theme_stylebox_override("hover", _chip_style(Color(UiArt.COL_CREAM, 1.0)))
	chip.add_theme_stylebox_override("pressed", _chip_style(Color(UiArt.COL_CREAM, 0.92)))
	chip.add_theme_stylebox_override("focus", UiArt.soft_panel_style(Color(0, 0, 0, 0), 4, 0))


static func _place_top_left(c: Control, inset: float, size: Vector2) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.anchor_left = 0.0
	c.anchor_right = 0.0
	c.anchor_top = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = inset
	c.offset_right = inset + size.x
	c.offset_top = inset
	c.offset_bottom = inset + size.y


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
