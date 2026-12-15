class_name SettingsScreen
extends RefCounted

## 设置页：只有音效开/关，以及返回标题。接到现有 Sfx.muted。


func build(parent: Control, hooks: Dictionary) -> Control:
	var root := Control.new()
	root.name = "SettingsScreen"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	parent.add_child(root)

	root.add_child(UiArt.make_background())

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xl"))
	col.custom_minimum_size = Vector2(560, 0)
	center.add_child(col)

	var title_card := PanelContainer.new()
	title_card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(16, 1.0))
	col.add_child(title_card)
	var title := Label.new()
	title.text = "设置"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title_card.add_child(title)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiArt.wood_frame_style(18, 1.0))
	col.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	panel.add_child(row)
	var label := Label.new()
	label.text = "音效"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(label)

	var toggle := HBoxContainer.new()
	toggle.name = "SfxToggle"
	toggle.add_theme_constant_override("separation", 0)
	row.add_child(toggle)

	var on_btn := Button.new()
	on_btn.name = "BtnSfxOn"
	on_btn.text = "开"
	on_btn.custom_minimum_size = Vector2(72, 44)
	toggle.add_child(on_btn)

	var off_btn := Button.new()
	off_btn.name = "BtnSfxOff"
	off_btn.text = "关"
	off_btn.custom_minimum_size = Vector2(72, 44)
	toggle.add_child(off_btn)

	on_btn.pressed.connect(
		func() -> void:
			Sfx.muted = false
			_refresh_toggle(on_btn, off_btn)
	)
	off_btn.pressed.connect(
		func() -> void:
			Sfx.muted = true
			_refresh_toggle(on_btn, off_btn)
	)
	_refresh_toggle(on_btn, off_btn)

	var back := Button.new()
	back.name = "BtnSettingsBack"
	back.text = "返回"
	back.custom_minimum_size = Vector2(0, 48)
	UiArt.set_button_icon(back, "back")
	UiArt.style_button(back, "paper")
	back.pressed.connect(hooks["on_back"])
	col.add_child(back)

	return root


func _refresh_toggle(on_btn: Button, off_btn: Button) -> void:
	if Sfx.muted:
		UiArt.style_button(on_btn, "paper")
		UiArt.style_button(off_btn, "primary")
	else:
		UiArt.style_button(on_btn, "primary")
		UiArt.style_button(off_btn, "paper")
