class_name SettingsScreen
extends RefCounted

## 设置页（首页同风格：森林底图 + 暖纸洗色 + 扁平纸卡 + 焦糖橙主按钮 + 圆角胶囊开关）。
## 音效开/关、音乐开/关 + 音乐音量（0~100%）、震动开/关、可选语言行，以及返回标题。
## 读写走 GameSave 的 settings 槽（重启后保持）；音效接现有全局 Sfx.muted，
## 音乐接常驻 autoload Bgm（即时生效并落盘，默认 60% 比音效轻），震动通知外壳转给触觉壳。
## 每次打开设置页由外壳调 refresh()，别处（局内环形菜单 / M 键）改过也显示当前值。

const BGM_SLIDER_WIDTH := 220.0
const CARD_RADIUS := 36
const PILL_RADIUS := 26
const TOGGLE_BUTTON_SIZE := Vector2(88, 52)
const LOCALE_BUTTON_MIN_WIDTH := 96.0

static var _grabber_tex: Texture2D

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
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
	_root = Control.new()
	_root.name = "SettingsScreen"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	parent.add_child(_root)

	_root.add_child(UiArt.make_background())
	## 与首页一致：森林底图上罩一层暖纸洗色，纸卡与深色字在浅底上稳定可读。
	var scrim := ColorRect.new()
	scrim.name = "SettingsScrim"
	scrim.color = Color(UiArt.COL_PAPER, 0.68)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(scrim)

	## 安全区：逻辑画布 720×1560 整体缩进刘海 / 底部横条安全区内（同首页 / 图鉴 / 选关）。
	_canvas = LogicalCanvas.new()
	_canvas.name = "SettingsCanvas"
	_root.add_child(_canvas)
	_canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := _root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_insets):
		vp.size_changed.connect(_apply_safe_insets)

	_content = Control.new()
	_content.name = "SettingsContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_content)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 52)
	margin.add_theme_constant_override("margin_bottom", 48)
	_content.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	margin.add_child(col)

	var title := Label.new()
	title.name = "SettingsTitle"
	title.text = I18n.t("settings.title")
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_font_override("font", HomeTabBar.bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title.custom_minimum_size = Vector2(0, 84)
	col.add_child(title)

	var gap_top := Control.new()
	gap_top.custom_minimum_size = Vector2(0, 16)
	gap_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap_top)

	var panel := PanelContainer.new()
	panel.name = "SettingsCard"
	panel.add_theme_stylebox_override("panel", _card_style())
	col.add_child(panel)

	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 24)
	card_margin.add_theme_constant_override("margin_right", 24)
	card_margin.add_theme_constant_override("margin_top", 20)
	card_margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(card_margin)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 18)
	card_margin.add_child(rows)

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

	## 语言选择行：只有存在第二种可用语言时才加进布局（单语言画面不变）。
	if I18n.available_locales().size() > 1:
		rows.add_child(_build_language_row())

	var spacer := Control.new()
	spacer.name = "SettingsSpacer"
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	col.add_child(_build_back_cta(hooks))

	refresh()
	return _root


func _apply_safe_insets() -> void:
	if _canvas != null and is_instance_valid(_canvas):
		_canvas.set_safe_insets(DisplayLayout.current_insets())


func apply_safe_insets(insets: Dictionary) -> void:
	if _canvas == null:
		return
	_canvas.set_safe_insets(insets)


func refresh() -> void:
	## 打开设置页时从全局当前状态回填（音效 / 音乐开关与音量 / 震动 / 语言）。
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


static func _card_style() -> StyleBoxFlat:
	## 首页同款纸卡：高光纸底 + 大圆角 + 柔和投影，无描边。
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER_HI, 0.95)
	sb.set_corner_radius_all(CARD_RADIUS)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.shadow_color = Color(UiArt.COL_SHADOW, 0.12)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 8)
	return sb


static func _pill_style(active: bool, state: String = "normal") -> StyleBoxFlat:
	## 胶囊开关：选中 = 焦糖橙实心 + 纸白字；未选 = 纸中调实底 + 深木字。只用色块区分，无描边。
	var fill := UiArt.COL_ACCENT
	if active:
		if state == "hover":
			fill = UiArt.COL_ACCENT_LT
		elif state == "pressed":
			fill = UiArt.COL_ACCENT_DK
	else:
		fill = Color(UiArt.COL_PAPER_MID, 0.86)
		if state == "hover":
			fill = Color(UiArt.COL_PAPER_HI, 0.96)
		elif state == "pressed":
			fill = UiArt.COL_PAPER
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(PILL_RADIUS)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	return sb


static func _style_pill(btn: Button, active: bool) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var state_key: String = "normal" if state == "disabled" or state == "focus" else state
		btn.add_theme_stylebox_override(state, _pill_style(active, state_key))
	var font := UiArt.COL_PAPER_HI if active else UiArt.COL_WOOD_DK
	for color_key in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"font_disabled_color",
	]:
		btn.add_theme_color_override(color_key, font)


func _build_language_row() -> Control:
	## 语言行：每个可用语言一枚胶囊按钮（名字读 I18n.locale_name），选中走 LocalePrefs 统一入口；
	## 语言真的变化时 locale_changed 会让外壳重建整页，所以这里不手动改其它行文案。
	var row := HBoxContainer.new()
	row.name = "LanguageRow"
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.name = "LanguageLabel"
	label.text = I18n.t("settings.language")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(label)
	var options := HBoxContainer.new()
	options.name = "LanguageOptions"
	options.add_theme_constant_override("separation", 8)
	row.add_child(options)
	for raw_id in I18n.available_locales():
		var locale_id := str(raw_id)
		if locale_id == "":
			continue
		var btn := Button.new()
		btn.name = "BtnLocale_%s" % locale_id
		btn.text = I18n.locale_name(locale_id)
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(LOCALE_BUTTON_MIN_WIDTH, TOGGLE_BUTTON_SIZE.y)
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_font_override("font", HomeTabBar.bold_font())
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
		_style_pill(btn, locale_id == current)


func _toggle_button(node_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = I18n.t("settings.on") if node_name.ends_with("On") else I18n.t("settings.off")
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = TOGGLE_BUTTON_SIZE
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_font_override("font", HomeTabBar.bold_font())
	return btn


func _toggle_row(
	label_text: String, toggle_name: String, on_btn: Button, off_btn: Button
) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 72)
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(label)
	var toggle := HBoxContainer.new()
	toggle.name = toggle_name
	toggle.add_theme_constant_override("separation", 8)
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(toggle)
	toggle.add_child(on_btn)
	toggle.add_child(off_btn)
	return row


func _build_bgm_volume_row() -> Control:
	var wrap := VBoxContainer.new()
	wrap.name = "BgmVolumeRow"
	wrap.add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	wrap.add_child(top)
	var label := Label.new()
	label.text = I18n.t("settings.bgm_volume")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	top.add_child(label)
	_bgm_value_label = Label.new()
	_bgm_value_label.name = "BgmVolumeValue"
	_bgm_value_label.custom_minimum_size = Vector2(72, 0)
	_bgm_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bgm_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bgm_value_label.add_theme_font_size_override("font_size", 26)
	_bgm_value_label.add_theme_font_override("font", HomeTabBar.bold_font())
	_bgm_value_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	top.add_child(_bgm_value_label)
	_bgm_slider = HSlider.new()
	_bgm_slider.name = "BgmVolumeSlider"
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 100.0
	_bgm_slider.step = 1.0
	_bgm_slider.custom_minimum_size = Vector2(BGM_SLIDER_WIDTH, 44)
	_bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bgm_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_slider(_bgm_slider)
	var bgm := Bgm.shared()
	if bgm != null:
		_bgm_slider.value = float(bgm.volume_percent)
	_bgm_slider.value_changed.connect(_on_bgm_volume_changed)
	wrap.add_child(_bgm_slider)
	return wrap


static func _style_slider(slider: HSlider) -> void:
	## 扁平滑条：纸中调轨道 + 焦糖橙已填段 + 纸白圆滑块（程序化抗锯齿圆，不引位图）。
	var track := StyleBoxFlat.new()
	track.bg_color = Color(UiArt.COL_PAPER_MID, 0.88)
	track.set_corner_radius_all(6)
	track.set_border_width_all(0)
	track.anti_aliasing = true
	track.content_margin_top = 6.0
	track.content_margin_bottom = 6.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiArt.COL_ACCENT
	fill.set_corner_radius_all(6)
	fill.set_border_width_all(0)
	fill.anti_aliasing = true
	fill.content_margin_top = 6.0
	fill.content_margin_bottom = 6.0
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	var grab := _grabber_texture()
	slider.add_theme_icon_override("grabber", grab)
	slider.add_theme_icon_override("grabber_highlight", grab)
	slider.add_theme_icon_override("grabber_disabled", grab)


static func _grabber_texture() -> Texture2D:
	if _grabber_tex != null:
		return _grabber_tex
	var n := 36
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(float(n - 1) * 0.5, float(n - 1) * 0.5)
	var r := float(n) * 0.5 - 2.0
	for y in n:
		for x in n:
			var d := Vector2(float(x), float(y)).distance_to(c)
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(UiArt.COL_PAPER_HI, a))
	_grabber_tex = ImageTexture.create_from_image(img)
	return _grabber_tex


func _build_back_cta(hooks: Dictionary) -> Control:
	## 首页主 CTA 同款：渐变焦糖橙圆角胶囊 + 左下柔影 + 纸白字/图标。
	var cta := Control.new()
	cta.name = "SettingsBackCta"
	cta.custom_minimum_size = Vector2(0, 108)
	cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := UiGradientRect.new()
	bg.name = "SettingsBackGradient"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.setup(
		UiArt.COL_ACCENT_LT,
		UiArt.COL_ACCENT,
		40,
		Color(UiArt.COL_ACCENT_DK, 0.33),
		Vector2(0, 12),
		28
	)
	cta.add_child(bg)
	var back := Button.new()
	back.name = "BtnSettingsBack"
	back.text = I18n.t("settings.back")
	back.focus_mode = Control.FOCUS_NONE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		back.add_theme_stylebox_override(state, _transparent_style(40))
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		back.add_theme_color_override(key, UiArt.COL_PAPER_HI)
	back.add_theme_color_override("font_pressed_color", Color(UiArt.COL_PAPER_HI, 0.86))
	back.add_theme_font_size_override("font_size", 32)
	back.add_theme_font_override("font", HomeTabBar.bold_font())
	back.icon = UiIcons.texture("back", UiArt.COL_PAPER_HI)
	back.add_theme_constant_override("icon_max_width", 34)
	back.add_theme_constant_override("h_separation", 14)
	back.pressed.connect(hooks["on_back"])
	cta.add_child(back)
	return cta


static func _transparent_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	return sb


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
	_style_pill(on_btn, on)
	_style_pill(off_btn, not on)
