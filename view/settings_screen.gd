class_name SettingsScreen
extends RefCounted

## 设置页（首页同风格：森林底图 + 暖纸洗色 + 扁平纸卡 + 焦糖橙主按钮 + 圆角胶囊开关）。
## 音效开/关、音乐开/关 + 音乐音量（0~100%）、震动开/关、动效开/关、可选语言行，以及返回标题。
## 读写走 GameSave 的 settings 槽（重启后保持）；音效接现有全局 Sfx.muted，
## 音乐接常驻 autoload Bgm（即时生效并落盘，默认 60% 比音效轻），震动通知外壳转给触觉壳。
## 每次打开设置页由外壳调 refresh()，别处（局内环形菜单 / M 键）改过也显示当前值。
## 静态样式与行构建块已拆到 view/settings_screen_parts.gd（SettingsScreenParts），这里保留同名薄委托。

const BGM_SLIDER_WIDTH := SettingsScreenParts.BGM_SLIDER_WIDTH
const CARD_RADIUS := SettingsScreenParts.CARD_RADIUS
const PILL_RADIUS := SettingsScreenParts.PILL_RADIUS
const TOGGLE_BUTTON_SIZE := SettingsScreenParts.TOGGLE_BUTTON_SIZE
const LOCALE_BUTTON_MIN_WIDTH := SettingsScreenParts.LOCALE_BUTTON_MIN_WIDTH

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
var _motion_on: bool = true
var _motion_on_btn: Button
var _motion_off_btn: Button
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

	_motion_on = GameSave.new().motion_enabled()
	_motion_on_btn = _toggle_button("BtnMotionOn")
	_motion_off_btn = _toggle_button("BtnMotionOff")
	rows.add_child(
		_toggle_row(I18n.t("settings.motion"), "MotionToggle", _motion_on_btn, _motion_off_btn)
	)
	_motion_on_btn.pressed.connect(func() -> void: _set_motion(true))
	_motion_off_btn.pressed.connect(func() -> void: _set_motion(false))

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
	_motion_on = GameSave.new().motion_enabled()
	UiMotion.enabled = _motion_on
	_refresh_pair(_motion_on_btn, _motion_off_btn, _motion_on)
	_refresh_locale_buttons()


func _on_locale_pressed(locale_id: String) -> void:
	## 统一入口：校验有表 → 切 I18n → 写 settings.locale → 变化时发 locale_changed。
	if LocalePrefs.set_locale(locale_id):
		_refresh_locale_buttons()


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


func _set_haptics(enabled: bool, hooks: Dictionary) -> void:
	_haptic_on = enabled
	GameSave.new().set_haptics(enabled)
	_refresh_haptic()
	if hooks.has("on_haptics_changed"):
		hooks["on_haptics_changed"].call(enabled)


func _set_motion(enabled: bool) -> void:
	## 界面动效开关：写存档 + 立刻同步全局 UiMotion.enabled（首页/图鉴动效读它早退）。
	_motion_on = enabled
	UiMotion.enabled = enabled
	GameSave.new().set_motion_enabled(enabled)
	_refresh_pair(_motion_on_btn, _motion_off_btn, _motion_on)


static func _card_style() -> StyleBoxFlat:
	return SettingsScreenParts.card_style()


static func _pill_style(active: bool, state: String = "normal") -> StyleBoxFlat:
	return SettingsScreenParts.pill_style(active, state)


static func _style_pill(btn: Button, active: bool) -> void:
	SettingsScreenParts.style_pill(btn, active)


static func _style_slider(slider: HSlider) -> void:
	SettingsScreenParts.style_slider(slider)


static func _grabber_texture() -> Texture2D:
	return SettingsScreenParts.grabber_texture()


static func _transparent_style(radius: int) -> StyleBoxFlat:
	return SettingsScreenParts.transparent_style(radius)


func _build_language_row() -> Control:
	return SettingsScreenParts.build_language_row(self)


func _refresh_locale_buttons() -> void:
	SettingsScreenParts.refresh_locale_buttons(self)


func _toggle_button(node_name: String) -> Button:
	return SettingsScreenParts.toggle_button(node_name)


func _toggle_row(
	label_text: String, toggle_name: String, on_btn: Button, off_btn: Button
) -> Control:
	return SettingsScreenParts.toggle_row(label_text, toggle_name, on_btn, off_btn)


func _build_bgm_volume_row() -> Control:
	return SettingsScreenParts.build_bgm_volume_row(self)


func _build_back_cta(hooks: Dictionary) -> Control:
	return SettingsScreenParts.build_back_cta(hooks)


func _refresh_bgm_value() -> void:
	SettingsScreenParts.refresh_bgm_value(self)


func _refresh_haptic() -> void:
	SettingsScreenParts.refresh_haptic(self)


func _refresh_toggle(on_btn: Button, off_btn: Button) -> void:
	SettingsScreenParts.refresh_toggle(on_btn, off_btn)


func _refresh_pair(on_btn: Button, off_btn: Button, on: bool) -> void:
	SettingsScreenParts.refresh_pair(on_btn, off_btn, on)
