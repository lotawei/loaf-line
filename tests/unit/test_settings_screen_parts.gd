extends GutTest

## settings-screen-parts-extract：view/settings_screen.gd 的静态样式与行构建块拆出到
## view/settings_screen_parts.gd（SettingsScreenParts）后的行为契约。
## 只验证原样搬迁（样式基线 / 节点名 / 文案 / 持久化 / 薄委托同源 / 源码红线），画面零变化。

const VIEW_SRC := "res://view/settings_screen.gd"
const PARTS_SRC := "res://view/settings_screen_parts.gd"

var _bgm: Bgm
var _back_calls: int = 0


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.set_locale("zh_CN")
	_bgm = Bgm.shared()
	assert_not_null(_bgm, "常驻 Bgm 单例应可用")
	_bgm.reload_settings()
	Sfx.muted = false
	_back_calls = 0


func after_each() -> void:
	I18n.set_locale("zh_CN")
	SaveStore.set_shared(MemorySaveStore.new())
	if _bgm != null and is_instance_valid(_bgm):
		_bgm.reload_settings()
	Sfx.muted = false


func _build_screen() -> SettingsScreen:
	var holder := Control.new()
	add_child_autofree(holder)
	var screen := SettingsScreen.new()
	screen.build(holder, {"on_back": func() -> void: _back_calls += 1})
	return screen


func _style_bg(btn: Button, state: String = "normal") -> Color:
	var sb := btn.get_theme_stylebox(state) as StyleBoxFlat
	return sb.bg_color if sb != null else Color(0, 0, 0, 0)


func test_constants_alias_and_static_styles_match_baseline() -> void:
	assert_eq(SettingsScreen.BGM_SLIDER_WIDTH, SettingsScreenParts.BGM_SLIDER_WIDTH)
	assert_eq(SettingsScreen.CARD_RADIUS, SettingsScreenParts.CARD_RADIUS)
	assert_eq(SettingsScreen.PILL_RADIUS, SettingsScreenParts.PILL_RADIUS)
	assert_eq(SettingsScreen.TOGGLE_BUTTON_SIZE, SettingsScreenParts.TOGGLE_BUTTON_SIZE)
	assert_eq(SettingsScreen.LOCALE_BUTTON_MIN_WIDTH, SettingsScreenParts.LOCALE_BUTTON_MIN_WIDTH)
	assert_eq(SettingsScreenParts.CARD_RADIUS, 36)
	assert_eq(SettingsScreenParts.PILL_RADIUS, 26)
	assert_eq(SettingsScreenParts.TOGGLE_BUTTON_SIZE, Vector2(88, 52))
	var card := SettingsScreenParts.card_style()
	assert_eq(card.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "高光纸底")
	assert_eq(card.corner_radius_top_left, SettingsScreenParts.CARD_RADIUS)
	assert_eq(card.border_width_top + card.border_width_left, 0, "无描边")
	assert_eq(card.shadow_size, 18, "柔和投影")
	assert_eq(card.shadow_offset, Vector2(0, 8))
	var on_normal := SettingsScreenParts.pill_style(true, "normal")
	assert_eq(on_normal.bg_color, UiArt.COL_ACCENT, "选中 = 焦糖橙")
	assert_eq(SettingsScreenParts.pill_style(true, "hover").bg_color, UiArt.COL_ACCENT_LT)
	assert_eq(SettingsScreenParts.pill_style(true, "pressed").bg_color, UiArt.COL_ACCENT_DK)
	assert_eq(
		SettingsScreenParts.pill_style(false, "normal").bg_color, Color(UiArt.COL_PAPER_MID, 0.86)
	)
	assert_eq(
		SettingsScreenParts.pill_style(false, "hover").bg_color, Color(UiArt.COL_PAPER_HI, 0.96)
	)
	assert_eq(SettingsScreenParts.pill_style(false, "pressed").bg_color, UiArt.COL_PAPER)
	assert_eq(on_normal.corner_radius_top_left, SettingsScreenParts.PILL_RADIUS)
	assert_eq(on_normal.border_width_top, 0, "胶囊无描边")
	assert_eq(on_normal.content_margin_left, 16.0)
	assert_eq(on_normal.content_margin_top, 10.0)
	var trans := SettingsScreenParts.transparent_style(40)
	assert_eq(trans.bg_color, Color(0, 0, 0, 0))
	assert_eq(trans.corner_radius_top_left, 40)
	assert_eq(trans.border_width_top, 0)
	var grab := SettingsScreenParts.grabber_texture()
	assert_not_null(grab, "程序化圆形滑块贴图")
	assert_eq(grab.get_size(), Vector2(36, 36))
	assert_eq(SettingsScreenParts.grabber_texture(), grab, "滑块贴图缓存复用")


func test_style_pill_sets_state_colors_and_slider_theme() -> void:
	var btn := Button.new()
	SettingsScreenParts.style_pill(btn, true)
	assert_eq(_style_bg(btn, "normal"), UiArt.COL_ACCENT)
	assert_eq(_style_bg(btn, "hover"), UiArt.COL_ACCENT_LT)
	assert_eq(_style_bg(btn, "pressed"), UiArt.COL_ACCENT_DK)
	assert_eq(_style_bg(btn, "disabled"), UiArt.COL_ACCENT)
	assert_eq(_style_bg(btn, "focus"), UiArt.COL_ACCENT)
	assert_eq(btn.get_theme_color("font_color"), UiArt.COL_PAPER_HI)
	assert_eq(btn.get_theme_color("font_disabled_color"), UiArt.COL_PAPER_HI)
	SettingsScreenParts.style_pill(btn, false)
	assert_eq(_style_bg(btn, "normal"), Color(UiArt.COL_PAPER_MID, 0.86))
	assert_eq(btn.get_theme_color("font_color"), UiArt.COL_WOOD_DK)
	var slider := HSlider.new()
	SettingsScreenParts.style_slider(slider)
	var track := slider.get_theme_stylebox("slider") as StyleBoxFlat
	assert_not_null(track)
	assert_eq(track.bg_color, Color(UiArt.COL_PAPER_MID, 0.88))
	assert_eq(track.corner_radius_top_left, 6)
	var fill := slider.get_theme_stylebox("grabber_area") as StyleBoxFlat
	assert_eq(fill.bg_color, UiArt.COL_ACCENT, "已填段焦糖橙")
	assert_eq(slider.get_theme_stylebox("grabber_area_highlight"), fill)
	assert_not_null(slider.get_theme_icon("grabber"))
	assert_eq(slider.get_theme_icon("grabber_disabled"), slider.get_theme_icon("grabber"))
	btn.free()
	slider.free()


func test_toggle_button_and_row_baseline() -> void:
	var on_btn := SettingsScreenParts.toggle_button("BtnSfxOn")
	var off_btn := SettingsScreenParts.toggle_button("BtnSfxOff")
	assert_eq(on_btn.name, "BtnSfxOn")
	assert_eq(on_btn.text, I18n.t("settings.on"))
	assert_eq(off_btn.text, I18n.t("settings.off"))
	assert_eq(on_btn.custom_minimum_size, SettingsScreenParts.TOGGLE_BUTTON_SIZE)
	assert_eq(on_btn.get_theme_font_size("font_size"), 22)
	assert_eq(on_btn.focus_mode, Control.FOCUS_NONE)
	var row := SettingsScreenParts.toggle_row(I18n.t("settings.sfx"), "SfxToggle", on_btn, off_btn)
	assert_true(row is HBoxContainer)
	assert_eq(row.custom_minimum_size, Vector2(0, 72))
	assert_eq((row as HBoxContainer).get_theme_constant("separation"), 12)
	assert_eq(row.get_child_count(), 2)
	var label := row.get_child(0) as Label
	assert_eq(label.text, I18n.t("settings.sfx"))
	assert_eq(label.get_theme_font_size("font_size"), 28)
	assert_eq(label.get_theme_color("font_color"), UiArt.COL_INK)
	var toggle := row.get_child(1) as HBoxContainer
	assert_eq(toggle.name, "SfxToggle")
	assert_eq(toggle.get_theme_constant("separation"), 8)
	assert_eq(toggle.get_child_count(), 2)
	assert_eq(toggle.get_child(0), on_btn)
	assert_eq(toggle.get_child(1), off_btn)
	row.free()


func test_bgm_volume_row_reads_and_writes_bgm() -> void:
	var screen := _build_screen()
	var row := screen._root.find_child("BgmVolumeRow", true, false) as Control
	assert_not_null(row, "音量行节点")
	if row == null:
		return
	assert_eq(row.get_theme_constant("separation"), 6, "行间距")
	var slider := row.find_child("BgmVolumeSlider", true, false) as HSlider
	var value := row.find_child("BgmVolumeValue", true, false) as Label
	assert_not_null(slider)
	assert_not_null(value)
	assert_eq(slider.min_value, 0.0)
	assert_eq(slider.max_value, 100.0)
	assert_eq(slider.step, 1.0)
	assert_eq(slider.custom_minimum_size, Vector2(220.0, 44))
	assert_eq(int(slider.value), _bgm.volume_percent, "滑条回填当前音量")
	assert_eq(value.text, "%d%%" % _bgm.volume_percent)
	assert_true(slider.value_changed.is_connected(screen._on_bgm_volume_changed), "滑条接音量回调")
	slider.value = 48.0
	assert_eq(_bgm.volume_percent, 48, "滑条即时生效")
	assert_eq(value.text, "48%", "百分比文案同步")


func test_language_row_buttons_and_selection() -> void:
	var screen := _build_screen()
	var row := screen._root.find_child("LanguageRow", true, false) as Control
	assert_not_null(row, "语言行（有第二种语言时）")
	if row == null:
		return
	assert_eq(
		(row.find_child("LanguageLabel", true, false) as Label).text, I18n.t("settings.language")
	)
	var zh_btn := row.find_child("BtnLocale_zh_CN", true, false) as Button
	var en_btn := row.find_child("BtnLocale_en_US", true, false) as Button
	assert_not_null(zh_btn)
	assert_not_null(en_btn)
	assert_eq(zh_btn.text, I18n.locale_name("zh_CN"))
	assert_eq(en_btn.text, I18n.locale_name("en_US"))
	assert_eq(zh_btn.custom_minimum_size.y, SettingsScreenParts.TOGGLE_BUTTON_SIZE.y)
	assert_true(zh_btn.size.x >= SettingsScreenParts.LOCALE_BUTTON_MIN_WIDTH - 0.5)
	assert_eq(_style_bg(zh_btn), UiArt.COL_ACCENT, "当前语言选中橙")
	assert_eq(_style_bg(en_btn), Color(UiArt.COL_PAPER_MID, 0.86))
	en_btn.pressed.emit()
	assert_eq(I18n.locale(), "en_US", "点英文胶囊切语言（LocalePrefs 统一入口）")
	assert_eq(_style_bg(en_btn), UiArt.COL_ACCENT, "刷新后英文选中")
	assert_eq(_style_bg(zh_btn), Color(UiArt.COL_PAPER_MID, 0.86))
	screen._on_locale_pressed("zh_CN")
	assert_eq(I18n.locale(), "zh_CN", "切回中文")
	assert_eq(screen._locale_buttons.size(), 2)


func test_back_cta_and_thin_delegates_match_helper() -> void:
	var screen := _build_screen()
	var cta := screen._root.find_child("SettingsBackCta", true, false) as Control
	assert_not_null(cta)
	if cta != null:
		assert_eq(cta.custom_minimum_size, Vector2(0, 108))
		assert_not_null(cta.find_child("SettingsBackGradient", true, false) as UiGradientRect)
		var back := cta.find_child("BtnSettingsBack", true, false) as Button
		assert_not_null(back)
		assert_eq(back.text, I18n.t("settings.back"))
		assert_eq(back.get_theme_font_size("font_size"), 32)
		assert_not_null(back.icon)
		back.pressed.emit()
		assert_eq(_back_calls, 1, "返回按钮接 hooks.on_back")
	## 静态薄委托与 helper 同源
	var host_card := SettingsScreen._card_style()
	var helper_card := SettingsScreenParts.card_style()
	assert_eq(host_card.bg_color, helper_card.bg_color)
	assert_eq(host_card.corner_radius_top_left, helper_card.corner_radius_top_left)
	assert_eq(host_card.shadow_size, helper_card.shadow_size)
	assert_eq(SettingsScreen._pill_style(true).bg_color, helper_card_bg(true))
	assert_eq(SettingsScreen._transparent_style(40).corner_radius_top_left, 40)
	assert_not_null(SettingsScreen._grabber_texture())
	var on_btn := screen._toggle_button("BtnProbeOn")
	var off_btn := screen._toggle_button("BtnProbeOff")
	assert_eq(on_btn.text, I18n.t("settings.on"))
	var row := screen._toggle_row("探测", "ProbeToggle", on_btn, off_btn)
	var probe := row.find_child("ProbeToggle", true, false) as HBoxContainer
	assert_not_null(probe)
	if probe != null:
		assert_eq(probe.get_child_count(), 2)
	## 实例薄委托同样生效
	screen._refresh_pair(on_btn, off_btn, true)
	assert_eq(_style_bg(on_btn), UiArt.COL_ACCENT)
	assert_eq(_style_bg(off_btn), Color(UiArt.COL_PAPER_MID, 0.86))
	Sfx.muted = true
	screen._refresh_toggle(on_btn, off_btn)
	assert_eq(_style_bg(off_btn), UiArt.COL_ACCENT, "静音时关选中")
	Sfx.muted = false
	screen._haptic_on = false
	screen._refresh_haptic()
	assert_eq(_style_bg(screen._haptic_off_btn), UiArt.COL_ACCENT, "触觉刷新走 _haptic_on")
	screen._bgm_value_label = Label.new()
	_bgm.set_volume_percent(35)
	screen._refresh_bgm_value()
	assert_eq(screen._bgm_value_label.text, "35%")
	screen._refresh_locale_buttons()
	assert_eq(_style_bg(screen._locale_buttons["zh_CN"]), UiArt.COL_ACCENT, "语言刷新走当前 locale")
	row.free()
	screen._bgm_value_label.free()


func helper_card_bg(active: bool) -> Color:
	return SettingsScreenParts.pill_style(active).bg_color


func test_source_contract_lines_and_helper_boundaries() -> void:
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	assert_ne(view_src, "", "读 settings_screen.gd")
	assert_ne(parts_src, "", "读 settings_screen_parts.gd")
	var lines := view_src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	assert_true(lines.size() <= 300, "settings_screen.gd ≤300 行（实际 %d）" % lines.size())
	for line in [
		"const BGM_SLIDER_WIDTH := SettingsScreenParts.BGM_SLIDER_WIDTH",
		"const CARD_RADIUS := SettingsScreenParts.CARD_RADIUS",
		"const PILL_RADIUS := SettingsScreenParts.PILL_RADIUS",
		"const TOGGLE_BUTTON_SIZE := SettingsScreenParts.TOGGLE_BUTTON_SIZE",
		"const LOCALE_BUTTON_MIN_WIDTH := SettingsScreenParts.LOCALE_BUTTON_MIN_WIDTH",
		"SettingsScreenParts.card_style()",
		"SettingsScreenParts.pill_style(active, state)",
		"SettingsScreenParts.style_pill(btn, active)",
		"SettingsScreenParts.style_slider(slider)",
		"SettingsScreenParts.grabber_texture()",
		"SettingsScreenParts.transparent_style(radius)",
		"SettingsScreenParts.build_language_row(self)",
		"SettingsScreenParts.refresh_locale_buttons(self)",
		"SettingsScreenParts.toggle_button(node_name)",
		"SettingsScreenParts.toggle_row(label_text, toggle_name, on_btn, off_btn)",
		"SettingsScreenParts.build_bgm_volume_row(self)",
		"SettingsScreenParts.build_back_cta(hooks)",
		"SettingsScreenParts.refresh_bgm_value(self)",
		"SettingsScreenParts.refresh_haptic(self)",
		"SettingsScreenParts.refresh_toggle(on_btn, off_btn)",
		"SettingsScreenParts.refresh_pair(on_btn, off_btn, on)",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托 / 常量别名存在：%s" % line)
	for moved in ["BgmVolumeRow", "SettingsBackCta", "Image.create", "_locale_buttons[locale_id]"]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 settings_screen.gd：%s" % moved)
	for fn in [
		"static func card_style(",
		"static func pill_style(",
		"static func style_pill(",
		"static func style_slider(",
		"static func grabber_texture(",
		"static func transparent_style(",
		"static func toggle_button(",
		"static func toggle_row(",
		"static func build_bgm_volume_row(",
		"static func build_language_row(",
		"static func build_back_cta(",
		"static func refresh_pair(",
		"static func refresh_toggle(",
		"static func refresh_locale_buttons(",
		"static func refresh_bgm_value(",
		"static func refresh_haptic(",
	]:
		assert_true(parts_src.find(fn) >= 0, "helper 提供 %s" % fn)
	assert_true(parts_src.contains("class_name SettingsScreenParts"), "helper 声明 class_name")
	var helper_body := parts_src.replace("SettingsScreenParts", "")
	assert_true(helper_body.find("SettingsScreen") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(parts_src.find("\nfunc ") < 0, "helper 全部为 static func")
