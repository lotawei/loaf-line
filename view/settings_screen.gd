class_name SettingsScreen
extends RefCounted

## 设置页：音效开/关、音乐开/关 + 音乐音量（0~100%）、震动开/关，以及返回标题。
## 读写走 GameSave 的 settings 槽（重启后保持）；音效接现有全局 Sfx.muted，
## 音乐接常驻 autoload Bgm（即时生效并落盘，默认 60% 比音效轻），震动通知外壳转给触觉壳。
## 每次打开设置页由外壳调 refresh()，别处（局内环形菜单 / M 键）改过也显示当前值。

const BGM_SLIDER_WIDTH := 220.0

var _sfx_on_btn: Button
var _sfx_off_btn: Button
var _bgm_on_btn: Button
var _bgm_off_btn: Button
var _bgm_slider: HSlider
var _bgm_value_label: Label
var _haptic_on: bool = true
var _haptic_on_btn: Button
var _haptic_off_btn: Button
var _locale_buttons: Dictionary = {}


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
	title.name = "SettingsTitle"
	title.text = I18n.t("settings.title")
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

	_sfx_on_btn = _toggle_button("BtnSfxOn")
	_sfx_off_btn = _toggle_button("BtnSfxOff")
	rows.add_child(_toggle_row(I18n.t("settings.sfx"), "SfxToggle", _sfx_on_btn, _sfx_off_btn))
	_sfx_on_btn.pressed.connect(
		func() -> void:
			Sfx.muted = false
			GameSave.new().set_sfx_muted(false)
			_refresh_toggle(_sfx_on_btn, _sfx_off_btn)
	)
	_sfx_off_btn.pressed.connect(
		func() -> void:
			Sfx.muted = true
			GameSave.new().set_sfx_muted(true)
			_refresh_toggle(_sfx_on_btn, _sfx_off_btn)
	)
	_refresh_toggle(_sfx_on_btn, _sfx_off_btn)

	_bgm_on_btn = _toggle_button("BtnBgmOn")
	_bgm_off_btn = _toggle_button("BtnBgmOff")
	rows.add_child(_toggle_row(I18n.t("settings.bgm"), "BgmToggle", _bgm_on_btn, _bgm_off_btn))
	_bgm_on_btn.pressed.connect(func() -> void: _set_bgm_enabled(true))
	_bgm_off_btn.pressed.connect(func() -> void: _set_bgm_enabled(false))
	rows.add_child(_build_bgm_volume_row())

	_haptic_on = bool(GameSave.new().load_settings().get("haptics", true))
	_haptic_on_btn = _toggle_button("BtnHapticOn")
	_haptic_off_btn = _toggle_button("BtnHapticOff")
	rows.add_child(
		_toggle_row(I18n.t("settings.haptic"), "HapticToggle", _haptic_on_btn, _haptic_off_btn)
	)
	_haptic_on_btn.pressed.connect(func() -> void: _set_haptics(true, hooks))
	_haptic_off_btn.pressed.connect(func() -> void: _set_haptics(false, hooks))

	## 语言选择行：只有存在第二种可用语言时才加进布局（当前仅 zh_CN → 画面逐像素不变）。
	if I18n.available_locales().size() > 1:
		rows.add_child(_build_language_row())

	var back := Button.new()
	back.name = "BtnSettingsBack"
	back.text = I18n.t("settings.back")
	back.custom_minimum_size = Vector2(0, 48)
	UiArt.set_button_icon(back, "back")
	UiArt.style_button(back, "paper")
	back.pressed.connect(hooks["on_back"])
	col.add_child(back)

	refresh()
	return root


func refresh() -> void:
	## 打开设置页时从全局当前状态回填（音效 / 音乐开关与音量 / 震动）。
	if _sfx_on_btn == null:
		return
	_refresh_toggle(_sfx_on_btn, _sfx_off_btn)
	var bgm := Bgm.shared()
	if bgm != null and _bgm_slider != null:
		_refresh_pair(_bgm_on_btn, _bgm_off_btn, bgm.enabled)
		_bgm_slider.set_value_no_signal(float(bgm.volume_percent))
	_refresh_bgm_value()
	_haptic_on = GameSave.new().haptics_enabled()
	_refresh_haptic()
	_refresh_locale_buttons()


func _build_language_row() -> Control:
	## 语言行：每个可用语言一枚按钮（名字读 I18n.locale_name），选中走 LocalePrefs 统一入口；
	## 语言真的变化时 locale_changed 会让外壳重建整页，所以这里不手动改其它行文案。
	var row := HBoxContainer.new()
	row.name = "LanguageRow"
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	var label := Label.new()
	label.name = "LanguageLabel"
	label.text = I18n.t("settings.language")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(label)
	var options := HBoxContainer.new()
	options.name = "LanguageOptions"
	options.add_theme_constant_override("separation", 0)
	row.add_child(options)
	for raw_id in I18n.available_locales():
		var locale_id := str(raw_id)
		if locale_id == "":
			continue
		var btn := Button.new()
		btn.name = "BtnLocale_%s" % locale_id
		btn.text = I18n.locale_name(locale_id)
		btn.custom_minimum_size = Vector2(96, 44)
		btn.pressed.connect(_on_locale_pressed.bind(locale_id))
		options.add_child(btn)
		_locale_buttons[locale_id] = btn
	_refresh_locale_buttons()
	return row


func _on_locale_pressed(locale_id: String) -> void:
	## 统一入口：校验有表 → 切 I18n → 写 settings.locale → 变化时发 locale_changed。
	if LocalePrefs.set_locale(locale_id):
		_refresh_locale_buttons()


func _refresh_locale_buttons() -> void:
	if _locale_buttons.is_empty():
		return
	var current := I18n.locale()
	for raw_id in _locale_buttons.keys():
		var locale_id := str(raw_id)
		var btn: Button = _locale_buttons[raw_id]
		UiArt.style_button(btn, "primary" if locale_id == current else "paper")


func _toggle_button(node_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = I18n.t("settings.on") if node_name.ends_with("On") else I18n.t("settings.off")
	btn.custom_minimum_size = Vector2(72, 44)
	return btn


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


func _build_bgm_volume_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "BgmVolumeRow"
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	var label := Label.new()
	label.text = I18n.t("settings.bgm_volume")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(label)
	_bgm_value_label = Label.new()
	_bgm_value_label.name = "BgmVolumeValue"
	_bgm_value_label.custom_minimum_size = Vector2(64, 0)
	_bgm_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bgm_value_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_bgm_value_label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(_bgm_value_label)
	_bgm_slider = HSlider.new()
	_bgm_slider.name = "BgmVolumeSlider"
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 100.0
	_bgm_slider.step = 1.0
	_bgm_slider.custom_minimum_size = Vector2(BGM_SLIDER_WIDTH, 44)
	_bgm_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bgm := Bgm.shared()
	if bgm != null:
		_bgm_slider.value = float(bgm.volume_percent)
	_bgm_slider.value_changed.connect(_on_bgm_volume_changed)
	row.add_child(_bgm_slider)
	return row


func _set_bgm_enabled(on: bool) -> void:
	var bgm := Bgm.shared()
	if bgm == null:
		return
	bgm.set_enabled(on)
	_refresh_pair(_bgm_on_btn, _bgm_off_btn, bgm.enabled)


func _on_bgm_volume_changed(value: float) -> void:
	var bgm := Bgm.shared()
	if bgm == null:
		return
	bgm.set_volume_percent(int(round(value)))
	_refresh_bgm_value()


func _refresh_bgm_value() -> void:
	var bgm := Bgm.shared()
	if _bgm_value_label != null and bgm != null:
		_bgm_value_label.text = "%d%%" % bgm.volume_percent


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
