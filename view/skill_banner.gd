class_name SkillBanner
extends RefCounted

## 技能释放横幅：常驻占位（不显现时透明），弹入 + 停留 + 淡出。
## 只做表现，不依赖规则层；run_demo 每次技能事件调 show_cast()。

var _label: Label
var _left: float = 0.0
var _hold: float = 1.4


func build(parent: Control, hold_sec: float) -> void:
	_hold = maxf(hold_sec, 0.2)
	_label = Label.new()
	_label.name = "SkillBanner"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(0, 40)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_label.add_theme_color_override("font_outline_color", UiArt.COL_PAPER)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_stylebox_override("normal", UiArt.pill_style(UiArt.COL_CREAM))
	_label.modulate = Color(1, 1, 1, 0)
	parent.add_child(_label)


func show_cast(text: String) -> void:
	if _label == null:
		return
	_label.text = text
	_label.pivot_offset = _label.size * 0.5
	_label.modulate = Color(1, 1, 1, 1)
	_label.scale = Vector2(0.9, 0.9)
	_left = _hold


func tick(delta: float) -> void:
	if _label == null or _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		_label.modulate.a = 0.0
		_label.text = ""
		return
	var t := _hold - _left
	if t < 0.2:
		_label.scale = Vector2(0.9, 0.9) * (1.0 + 0.12 * (t / 0.2))
	else:
		_label.scale = Vector2.ONE
	_label.modulate.a = clampf(_left / 0.4, 0.0, 1.0)


func is_active() -> bool:
	return _left > 0.0
