class_name HudBar
extends HBoxContainer

## 顶部 HUD：两侧木框小牌（左：标题 + 心/胜/利息 · 右：回合 + 金币）。
## 图标化：金币 / 利息走 PixelIcons 图标 + 数字，不写「金」「利息」长文字；
## 回合标签半透明低对比，把主次让给金币与生命。字号/间距全部走 data/ui/theme.json token。

## 回合标签：低对比退后（不和金币/生命争主次）
const ALPHA_ROUND := 0.5
## 状态里的分隔点：更淡一档
const ALPHA_DOT := 0.32

var _hearts: Label
var _wins: Label
var _interest: Label
var _round: Label
var _gold: Label


func build(parent: Control) -> void:
	name = "HudBar"
	add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	parent.add_child(self)
	_left_pill()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(spacer)
	_right_pill()


func _left_pill() -> void:
	var pill := PanelContainer.new()
	pill.name = "HudLeft"
	pill.custom_minimum_size = Vector2(320, 76)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.add_theme_stylebox_override("panel", _frame_style())
	add_child(pill)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	pill.add_child(box)
	var title := Label.new()
	title.text = "趴趴战线"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	box.add_child(title)
	var stats := HBoxContainer.new()
	stats.name = "HudStats"
	stats.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.add_child(stats)
	_hearts = _stat_label("HudHearts")
	_hearts.add_theme_color_override("font_color", UiArt.COL_PINK)
	stats.add_child(_hearts)
	stats.add_child(_stat_dot())
	_wins = _stat_label("HudWins")
	_wins.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	stats.add_child(_wins)
	stats.add_child(_stat_dot())
	stats.add_child(_stat_icon("interest", UiArt.COL_ACCENT))
	_interest = _stat_label("HudInterest")
	_interest.add_theme_color_override("font_color", UiArt.COL_ACCENT)
	stats.add_child(_interest)


func _right_pill() -> void:
	var pill := PanelContainer.new()
	pill.name = "HudRight"
	pill.custom_minimum_size = Vector2(158, 0)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.add_theme_stylebox_override("panel", _frame_style())
	add_child(pill)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(box)
	## 回合：小号 + 半透明低对比，层级退到金币/生命之后
	_round = Label.new()
	_round.name = "HudRound"
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_round.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	_round.add_theme_color_override("font_color", Color(UiArt.COL_INK, ALPHA_ROUND))
	box.add_child(_round)
	var row := HBoxContainer.new()
	row.name = "HudGoldRow"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.add_child(row)
	row.add_child(_stat_icon("coin", UiArt.COL_ACCENT))
	_gold = Label.new()
	_gold.name = "HudGold"
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold.add_theme_font_size_override("font_size", UiThemeConfig.font_size("number"))
	_gold.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(_gold)


func _stat_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	return label


func _stat_dot() -> Label:
	var dot := _stat_label("HudDot")
	dot.text = "·"
	dot.add_theme_color_override("font_color", Color(UiArt.COL_INK, ALPHA_DOT))
	return dot


func _stat_icon(icon_name: String, color: Color) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "HudIcon_%s" % icon_name
	icon.texture = PixelIcons.texture(icon_name, color)
	icon.custom_minimum_size = Vector2(PixelIcons.SIZE, PixelIcons.SIZE)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func refresh(snap: Dictionary) -> void:
	var hearts := int(snap["hearts"])
	var wins := int(snap["wins"])
	var interest := int(snap.get("interest", 0))
	_hearts.text = "❤ %d/%d" % [hearts, RunEconomy.starting_hearts()]
	_wins.text = "胜 %d/%d" % [wins, RunEconomy.wins_to_clear()]
	_interest.text = "+%d" % interest
	_round.text = "第 %d 回合" % int(snap["round_index"])
	_gold.text = str(int(snap["gold"]))


func _frame_style() -> StyleBox:
	return UiArt.wood_frame_style(12, 1.0)
