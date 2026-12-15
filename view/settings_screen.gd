class_name SettingsScreen
extends RefCounted

## 设置页：音效开/关、震动开/关，以及返回标题。
## 读写走 GameSave 的 settings 槽（重启后保持）；音效仍接到现有全局 Sfx.muted，震动通知外壳转给触觉壳。

var _haptic_on: bool = true
var _haptic_on_btn: Button
var _haptic_off_btn: Button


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
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	panel.add_child(rows)

	var sfx_on := Button.new()
	sfx_on.name = "BtnSfxOn"
	sfx_on.text = "开"
	sfx_on.custom_minimum_size = Vector2(72, 44)
	var sfx_off := Button.new()
	sfx_off.name = "BtnSfxOff"
	sfx_off.text = "关"
	sfx_off.custom_minimum_size = Vector2(72, 44)
	rows.add_child(_toggle_row("音效", "SfxToggle", sfx_on, sfx_off))
	sfx_on.pressed.connect(
		func() -> void:
			Sfx.muted = false
			GameSave.new().set_sfx_muted(false)
			_refresh_toggle(sfx_on, sfx_off)
	)
	sfx_off.pressed.connect(
		func() -> void:
			Sfx.muted = true
			GameSave.new().set_sfx_muted(true)
			_refresh_toggle(sfx_on, sfx_off)
	)
	_refresh_toggle(sfx_on, sfx_off)

	var settings: Dictionary = GameSave.new().load_settings()
	_haptic_on = bool(settings.get("haptics", true))
	_haptic_on_btn = Button.new()
	_haptic_on_btn.name = "BtnHapticOn"
	_haptic_on_btn.text = "开"
	_haptic_on_btn.custom_minimum_size = Vector2(72, 44)
	_haptic_off_btn = Button.new()
	_haptic_off_btn.name = "BtnHapticOff"
	_haptic_off_btn.text = "关"
	_haptic_off_btn.custom_minimum_size = Vector2(72, 44)
	rows.add_child(_toggle_row("震动", "HapticToggle", _haptic_on_btn, _haptic_off_btn))
	_haptic_on_btn.pressed.connect(func() -> void: _set_haptics(true, hooks))
	_haptic_off_btn.pressed.connect(func() -> void: _set_haptics(false, hooks))
	_refresh_haptic()

	var back := Button.new()
	back.name = "BtnSettingsBack"
	back.text = "返回"
	back.custom_minimum_size = Vector2(0, 48)
	UiArt.set_button_icon(back, "back")
	UiArt.style_button(back, "paper")
	back.pressed.connect(hooks["on_back"])
	col.add_child(back)

	return root


func _toggle_row(
	label_text: String, toggle_name: String, on_btn: Button, off_btn: Button
) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(label)
	var toggle := HBoxContainer.new()
	toggle.name = toggle_name
	toggle.add_theme_constant_override("separation", 0)
	row.add_child(toggle)
	toggle.add_child(on_btn)
	toggle.add_child(off_btn)
	return row


func _set_haptics(enabled: bool, hooks: Dictionary) -> void:
	_haptic_on = enabled
	GameSave.new().set_haptics(enabled)
	_refresh_haptic()
	if hooks.has("on_haptics_changed"):
		hooks["on_haptics_changed"].call(enabled)


func _refresh_haptic() -> void:
	_refresh_pair(_haptic_on_btn, _haptic_off_btn, _haptic_on)


func _refresh_toggle(on_btn: Button, off_btn: Button) -> void:
	_refresh_pair(on_btn, off_btn, not Sfx.muted)


func _refresh_pair(on_btn: Button, off_btn: Button, on: bool) -> void:
	if on:
		UiArt.style_button(on_btn, "primary")
		UiArt.style_button(off_btn, "paper")
	else:
		UiArt.style_button(on_btn, "paper")
		UiArt.style_button(off_btn, "primary")
