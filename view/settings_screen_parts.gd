class_name SettingsScreenParts
extends RefCounted

## settings_screen.gd 的静态样式与行构建块：原样从 view/settings_screen.gd 迁出（行为零变化）。
## 全 static，`host` 为 settings_screen.gd 的实例：动态读写 `host._bgm_slider` /
## `host._bgm_value_label` / `host._haptic_on` / `host._haptic_on_btn` / `host._haptic_off_btn` /
## `host._locale_buttons` 并调 host 既有方法（不写具体类型以避免 class_name 循环引用，同
## view/top_menu_settings.gd / view/title_screen_parts.gd）。宿主保留同名薄委托与常量别名。

const BGM_SLIDER_WIDTH := 220.0
const CARD_RADIUS := 36
const PILL_RADIUS := 26
const TOGGLE_BUTTON_SIZE := Vector2(88, 52)
const LOCALE_BUTTON_MIN_WIDTH := 96.0

static var _grabber_tex: Texture2D


static func card_style() -> StyleBoxFlat:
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


static func pill_style(active: bool, state: String = "normal") -> StyleBoxFlat:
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


static func style_pill(btn: Button, active: bool) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var state_key: String = "normal" if state == "disabled" or state == "focus" else state
		btn.add_theme_stylebox_override(state, pill_style(active, state_key))
	var font := UiArt.COL_PAPER_HI if active else UiArt.COL_WOOD_DK
	for color_key in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"font_disabled_color",
	]:
		btn.add_theme_color_override(color_key, font)


static func transparent_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	return sb


static func toggle_button(node_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = I18n.t("settings.on") if node_name.ends_with("On") else I18n.t("settings.off")
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = TOGGLE_BUTTON_SIZE
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_font_override("font", HomeTabBar.bold_font())
	return btn


static func toggle_row(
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


static func build_language_row(host) -> Control:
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
		btn.pressed.connect(host._on_locale_pressed.bind(locale_id))
		options.add_child(btn)
		host._locale_buttons[locale_id] = btn
	refresh_locale_buttons(host)
	return row


static func refresh_locale_buttons(host) -> void:
	if host._locale_buttons.is_empty():
		return
	var current := I18n.locale()
	for raw_id in host._locale_buttons.keys():
		var locale_id := str(raw_id)
		var btn: Button = host._locale_buttons[raw_id]
		style_pill(btn, locale_id == current)


static func build_bgm_volume_row(host) -> Control:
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
	host._bgm_value_label = Label.new()
	host._bgm_value_label.name = "BgmVolumeValue"
	host._bgm_value_label.custom_minimum_size = Vector2(72, 0)
	host._bgm_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	host._bgm_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._bgm_value_label.add_theme_font_size_override("font_size", 26)
	host._bgm_value_label.add_theme_font_override("font", HomeTabBar.bold_font())
	host._bgm_value_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	top.add_child(host._bgm_value_label)
	host._bgm_slider = HSlider.new()
	host._bgm_slider.name = "BgmVolumeSlider"
	host._bgm_slider.min_value = 0.0
	host._bgm_slider.max_value = 100.0
	host._bgm_slider.step = 1.0
	host._bgm_slider.custom_minimum_size = Vector2(BGM_SLIDER_WIDTH, 44)
	host._bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host._bgm_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	style_slider(host._bgm_slider)
	var bgm := Bgm.shared()
	if bgm != null:
		host._bgm_slider.value = float(bgm.volume_percent)
	host._bgm_slider.value_changed.connect(host._on_bgm_volume_changed)
	wrap.add_child(host._bgm_slider)
	return wrap


static func style_slider(slider: HSlider) -> void:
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
	var grab := grabber_texture()
	slider.add_theme_icon_override("grabber", grab)
	slider.add_theme_icon_override("grabber_highlight", grab)
	slider.add_theme_icon_override("grabber_disabled", grab)


static func grabber_texture() -> Texture2D:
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


static func build_back_cta(hooks: Dictionary) -> Control:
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
		back.add_theme_stylebox_override(state, transparent_style(40))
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


static func refresh_bgm_value(host) -> void:
	var bgm := Bgm.shared()
	if host._bgm_value_label != null and bgm != null:
		host._bgm_value_label.text = "%d%%" % bgm.volume_percent


static func refresh_haptic(host) -> void:
	refresh_pair(host._haptic_on_btn, host._haptic_off_btn, host._haptic_on)


static func refresh_toggle(on_btn: Button, off_btn: Button) -> void:
	refresh_pair(on_btn, off_btn, not Sfx.muted)


static func refresh_pair(on_btn: Button, off_btn: Button, on: bool) -> void:
	style_pill(on_btn, on)
	style_pill(off_btn, not on)
