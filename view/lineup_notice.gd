class_name LineupNotice
extends PanelContainer

## 上阵页顶部提示条：结算自动补位之后给一句人话，点一下就收起来。
## 只做表现：文案由 SettleAutoPlace.note_text 给，这里不判断规则、不改棋盘。
## 隐藏时不占排版高度（visible=false 的 Control 不参与 VBox 最小尺寸）。

signal dismissed


static func make() -> LineupNotice:
	var notice := LineupNotice.new()
	notice.name = "LineupNotice"
	notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice.visible = false
	notice.mouse_filter = Control.MOUSE_FILTER_STOP
	notice.add_theme_stylebox_override("panel", UiArt.pixel_style("panel_paper", 10, 6, 10, 6))
	var row := HBoxContainer.new()
	row.name = "NoticeRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	notice.add_child(row)
	row.add_child(notice._build_text())
	row.add_child(notice._build_close())
	notice.gui_input.connect(notice._on_gui_input)
	return notice


func show_note(text: String) -> void:
	var label := find_child("NoticeText", true, false) as Label
	if label != null:
		label.text = text
	visible = text != ""


func dismiss() -> void:
	## 点「×」或点整条提示：收起，回到常规布阵提示。
	show_note("")
	dismissed.emit()


func note_text() -> String:
	var label := find_child("NoticeText", true, false) as Label
	return label.text if label != null else ""


func _build_text() -> Label:
	var label := Label.new()
	label.name = "NoticeText"
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.88))
	return label


func _build_close() -> Button:
	var btn := Button.new()
	btn.name = "NoticeClose"
	btn.text = "×"
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(40, 26)
	btn.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	UiArt.style_button(btn, "paper")
	btn.pressed.connect(dismiss)
	return btn


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		dismiss()
