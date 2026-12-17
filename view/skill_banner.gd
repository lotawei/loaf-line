class_name SkillBanner
extends RefCounted

## 敌我之间的横幅：空场时是低调的「VS · 第 N 回合」胶囊，施放时炸开技能名。
## 只做表现，不依赖规则层；run_demo 每次技能事件调 show_cast()。

## 2★/3★ 星阶徽章贴片尺寸：沿用 StarBadge 的银/金配色与星数，不另画一套。
const BADGE_SIZE := Vector2(44, 22)
const BADGE_OFFSET := Vector2(-52, 6)

var _label: Label
var _badge: StarBadge
var _left: float = 0.0
var _hold: float = 1.4
var _idle_text: String = ""
var _cast_star: int = 0


func build(parent: Control, hold_sec: float) -> void:
	_hold = maxf(hold_sec, 0.2)
	_label = Label.new()
	_label.name = "SkillBanner"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(0, 34)
	_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	_label.add_theme_stylebox_override("normal", UiArt.flat_style("chip_paper", 10, 4, 10, 5))
	_label.modulate = Color(1, 1, 1, 0)
	parent.add_child(_label)
	_badge = StarBadge.new()
	_badge.name = "StarBadge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.size = BADGE_SIZE
	_badge.position = BADGE_OFFSET
	_badge.visible = false
	_label.add_child(_badge)


func set_idle_text(text: String) -> void:
	_idle_text = text
	_cast_star = 0
	_hide_badge()
	if _left <= 0.0:
		_label.text = text
		_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		_label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.76))
		_label.modulate = Color(1, 1, 1, 0.94)


func show_cast(text: String, star: int = 1) -> void:
	if _label == null:
		return
	_cast_star = clampi(star, 1, 3)
	_show_badge(_cast_star)
	_label.text = text
	_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_label.pivot_offset = _label.size * 0.5
	_label.modulate = Color(1, 1, 1, 1)
	_label.scale = Vector2(0.9, 0.9)
	_left = _hold


func show_event_notice(text: String) -> void:
	## 开战事件生效提示：沿用同一胶囊横幅，body 字号保证一句话一行可读。
	if _label == null:
		return
	_cast_star = 0
	_hide_badge()
	_label.text = text
	_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_label.pivot_offset = _label.size * 0.5
	_label.modulate = Color(1, 1, 1, 1)
	_label.scale = Vector2.ONE
	_left = _hold


func _show_badge(star: int) -> void:
	if _badge == null:
		return
	_badge.visible = star >= 2
	if not _badge.visible:
		return
	_badge.star = star
	_badge.queue_redraw()


func _hide_badge() -> void:
	if _badge != null:
		_badge.visible = false


## 当前正在展示的施法星级（0 = 待机 / 事件提示，1..3 = 技能施放）。
func cast_star() -> int:
	return _cast_star


func star_badge_visible() -> bool:
	return _badge != null and _badge.visible


func star_badge() -> StarBadge:
	return _badge


func tick(delta: float) -> void:
	if _label == null or _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		set_idle_text(_idle_text)
		_label.scale = Vector2.ONE
		return
	var t := _hold - _left
	if t < 0.2:
		_label.scale = Vector2(0.9, 0.9) * (1.0 + 0.12 * (t / 0.2))
	else:
		_label.scale = Vector2.ONE
	_label.modulate.a = clampf(_left / 0.4, 0.0, 1.0)


func is_active() -> bool:
	return _left > 0.0
