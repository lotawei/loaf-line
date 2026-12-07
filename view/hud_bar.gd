class_name HudBar
extends HBoxContainer

## 顶部 HUD：两枚半透明悬浮胶囊（左：标题 + 心/胜 · 右：回合 + 金币大字）。
## 不是整条横杆 —— 中间留空，让房间背景透上来。

var _sub: RichTextLabel
var _round: Label
var _gold: Label


func build(parent: Control) -> void:
	name = "HudBar"
	add_theme_constant_override("separation", 12)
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
	pill.add_theme_stylebox_override(
		"panel", _pill_style(Color(UiArt.COL_CARD, 0.58), 22, 12, Vector2(16, 16))
	)
	add_child(pill)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	pill.add_child(box)
	var title := Label.new()
	title.text = "趴趴战线"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	box.add_child(title)
	_sub = RichTextLabel.new()
	_sub.name = "HudStats"
	_sub.bbcode_enabled = true
	_sub.scroll_active = false
	_sub.fit_content = true
	_sub.custom_minimum_size = Vector2(0, 18)
	_sub.add_theme_font_size_override("normal_font_size", 11)
	_sub.add_theme_color_override("default_color", Color(UiArt.COL_INK, 0.62))
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_sub)


func _right_pill() -> void:
	var pill := PanelContainer.new()
	pill.name = "HudRight"
	pill.custom_minimum_size = Vector2(158, 0)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.add_theme_stylebox_override(
		"panel", _pill_style(Color(UiArt.COL_CARD, 0.72), 22, 12, Vector2(10, 16))
	)
	add_child(pill)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(box)
	_round = Label.new()
	_round.name = "HudRound"
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_round.add_theme_font_size_override("font_size", 10)
	_round.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.55))
	box.add_child(_round)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	_gold = Label.new()
	_gold.name = "HudGold"
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gold.add_theme_font_size_override("font_size", 26)
	_gold.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(_gold)
	var unit := Label.new()
	unit.text = "金"
	unit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	unit.add_theme_font_size_override("font_size", 11)
	unit.add_theme_color_override("font_color", UiArt.COL_ACCENT)
	row.add_child(unit)


func refresh(snap: Dictionary) -> void:
	var hearts := int(snap["hearts"])
	var wins := int(snap["wins"])
	var interest := int(snap.get("interest", 0))
	_sub.text = (
		"[color=#B8485C]❤[/color] %d/%d　·　胜 %d/%d　·　利息 +%d"
		% [hearts, RunEconomy.STARTING_HEARTS, wins, RunEconomy.WINS_TO_CLEAR, interest]
	)
	_round.text = "第 %d 回合" % int(snap["round_index"])
	_gold.text = str(int(snap["gold"]))


func _pill_style(fill: Color, radius: int, pad_v: int, pad_h: Vector2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.content_margin_left = int(pad_h.x)
	s.content_margin_right = int(pad_h.x)
	s.content_margin_top = pad_v - 4
	s.content_margin_bottom = pad_v
	s.shadow_color = Color(UiArt.COL_INK, 0.14)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 4)
	return s
