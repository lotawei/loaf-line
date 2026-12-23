class_name TopMenuSettings
extends RefCounted

## TopMenu 的设置面板 / 开关文案块：原样从 view/top_menu.gd 迁出（行为零变化）。
## 全 static，`host` 为 TopMenu 实例：动态读写 `host._layer` / `host._settings_layer` / `host._sound_btn` /
## `host._bgm_btn` / `host._bgm_slider` / `host._bgm_value` / `host._haptic_btn` / `host._demo`
## 并调 host 既有方法（不写具体类型以避免 class_name 循环引用，同 view/battle_fx_card.gd /
## view/stall_screen_parts.gd）。top_menu.gd 保留同名薄委托，调用路径不变。


static func build_settings(host) -> void:
	host._settings_layer = CenterContainer.new()
	host._settings_layer.name = "TopMenuSettings"
	host._settings_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._layer.add_child(host._settings_layer)
	host._settings_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._settings_layer.visible = false
	var card := PanelContainer.new()
	card.name = "SettingsCard"
	card.custom_minimum_size = Vector2(440, 0)
	card.add_theme_stylebox_override("panel", UiArt.paper_style(20, 0.98))
	host._settings_layer.add_child(card)
	var col := VBoxContainer.new()
	col.name = "SettingsBody"
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	card.add_child(col)
	var title := Label.new()
	title.text = I18n.t("settings.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(title)
	host._sound_btn = Button.new()
	host._sound_btn.name = "BtnSettingsSound"
	host._sound_btn.custom_minimum_size = Vector2(0, 54)
	host._sound_btn.text = sound_text()
	host._sound_btn.pressed.connect(host._on_toggle_sound)
	UiArt.set_button_icon(host._sound_btn, "accept")
	UiArt.style_button(host._sound_btn, "paper")
	col.add_child(host._sound_btn)
	host._bgm_btn = Button.new()
	host._bgm_btn.name = "BtnSettingsBgm"
	host._bgm_btn.custom_minimum_size = Vector2(0, 54)
	host._bgm_btn.text = bgm_text()
	host._bgm_btn.pressed.connect(host._on_toggle_bgm)
	UiArt.set_button_icon(host._bgm_btn, "accept")
	UiArt.style_button(host._bgm_btn, "paper")
	col.add_child(host._bgm_btn)
	col.add_child(build_bgm_volume_row(host))
	host._haptic_btn = Button.new()
	host._haptic_btn.name = "BtnSettingsHaptics"
	host._haptic_btn.custom_minimum_size = Vector2(0, 54)
	host._haptic_btn.text = haptic_text(host)
	host._haptic_btn.pressed.connect(host._on_toggle_haptics)
	UiArt.set_button_icon(host._haptic_btn, "accept")
	UiArt.style_button(host._haptic_btn, "paper")
	col.add_child(host._haptic_btn)
	var close_btn := Button.new()
	close_btn.name = "BtnSettingsClose"
	close_btn.text = I18n.t("top_menu.close")
	close_btn.custom_minimum_size = Vector2(0, 50)
	close_btn.pressed.connect(host.close)
	UiArt.set_button_icon(close_btn, "back")
	UiArt.style_button(close_btn, "primary")
	col.add_child(close_btn)


static func build_bgm_volume_row(host) -> Control:
	## 音乐音量：0~100% 滑条 + 当前百分比；改动即时写进 Bgm（同时落盘）。
	var row := HBoxContainer.new()
	row.name = "TopMenuBgmVolumeRow"
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	var label := Label.new()
	label.text = I18n.t("top_menu.volume")
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(label)
	host._bgm_slider = HSlider.new()
	host._bgm_slider.name = "BgmVolumeSlider"
	host._bgm_slider.min_value = 0.0
	host._bgm_slider.max_value = 100.0
	host._bgm_slider.step = 1.0
	host._bgm_slider.custom_minimum_size = Vector2(0, 40)
	host._bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host._bgm_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host._bgm_slider.value_changed.connect(host._on_bgm_volume_changed)
	row.add_child(host._bgm_slider)
	host._bgm_value = Label.new()
	host._bgm_value.name = "BgmVolumeValue"
	host._bgm_value.custom_minimum_size = Vector2(60, 0)
	host._bgm_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	host._bgm_value.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	host._bgm_value.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(host._bgm_value)
	var bgm := Bgm.shared()
	if bgm != null:
		host._bgm_slider.value = float(bgm.volume_percent)
		host._bgm_value.text = "%d%%" % bgm.volume_percent
	return row


static func toggle_text(label_key: String, on: bool) -> String:
	return (
		I18n
		. t(
			"top_menu.toggle",
			{
				"label": I18n.t(label_key),
				"state": I18n.t("settings.on" if on else "settings.off"),
			}
		)
	)


static func sound_text() -> String:
	return toggle_text("settings.sfx", not Sfx.muted)


static func bgm_text() -> String:
	var bgm := Bgm.shared()
	return toggle_text("settings.bgm", bgm != null and bgm.enabled)


static func haptics_on(host) -> bool:
	if host._demo != null and host._demo._shell != null:
		return bool(host._demo._shell.haptic_enabled)
	return GameSave.new().haptics_enabled()


static func haptic_text(host) -> String:
	return toggle_text("settings.haptic", haptics_on(host))


static func refresh_settings(host) -> void:
	## 打开设置卡前把开关文案与音量条对齐当前真实值。
	host._sound_btn.text = sound_text()
	host._bgm_btn.text = bgm_text()
	var bgm := Bgm.shared()
	if bgm != null and host._bgm_slider != null:
		host._bgm_slider.set_value_no_signal(float(bgm.volume_percent))
		if host._bgm_value != null:
			host._bgm_value.text = "%d%%" % bgm.volume_percent
	if host._haptic_btn != null:
		host._haptic_btn.text = haptic_text(host)


static func on_toggle_sound(host) -> void:
	var muted := Sfx.toggle_mute()
	GameSave.new().set_sfx_muted(muted)
	host._sound_btn.text = sound_text()
	if not muted and host._demo != null and host._demo._sfx != null:
		host._demo._sfx.play("click")


static func on_toggle_bgm(host) -> void:
	var bgm := Bgm.shared()
	if bgm == null:
		return
	bgm.set_enabled(not bgm.enabled)
	host._bgm_btn.text = bgm_text()
	if bgm.enabled and host._demo != null and host._demo._sfx != null:
		host._demo._sfx.play("click")


static func on_bgm_volume_changed(host, value: float) -> void:
	var bgm := Bgm.shared()
	if bgm == null:
		return
	bgm.set_volume_percent(int(round(value)))
	if host._bgm_value != null:
		host._bgm_value.text = "%d%%" % bgm.volume_percent


static func on_toggle_haptics(host) -> void:
	var enabled := not haptics_on(host)
	GameSave.new().set_haptics(enabled)
	if host._demo != null and host._demo._shell != null:
		host._demo._shell.haptic_enabled = enabled
	host._haptic_btn.text = haptic_text(host)
