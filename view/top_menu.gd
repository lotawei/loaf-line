class_name TopMenu
extends RefCounted

## 顶部常驻环形功能菜单：HUD 右上角的圆形主按钮（⋯）→ 点开后四枚圆钮沿 90° 环形弧散开。
## 选项数据驱动（设置 / 回主页 / 退出 / 预留）：以后加功能只在 OPTIONS 末尾添一行 + 补一个角度。
## 整层压在 HUD、结算/暂停弹层、技能说明之上，战斗/布阵/商店/结算任一状态都可见；
## 点遮罩或再点主按钮收起。回主页 / 退出都先弹确认（view/battle_exit.gd），不直接丢进度。

## 主按钮逻辑边长（圆形直径）：与 HudBar 的 HudMenuSlot 槽位同源（见 RunDemoLayout）。
const MAIN_SIZE := RunDemoLayout.MENU_BUTTON_SIZE
const OPTION_SIZE := 76.0
## 选项圆钮中心到主按钮中心的距离：四枚沿 155°→90° 弧等距排开（弦长约 86 > 直径 76，留 10px 缝隙）；
## 整条弧落在右上角回合/金币信息框下方，展开时圆钮不压信息框。
const RING_RADIUS := 228.0
## 屏幕坐标（y 向下）：155° = 主按钮左下方，90° = 正下。顺序对应 OPTIONS。
const OPTION_ANGLES := [155.0, 133.3, 111.7, 90.0]
## 环形导轨两端比最外侧圆钮多画一小截弧（度）。
const ARC_PAD_DEG := 6.0
const OPEN_SEC := 0.2
const OPTIONS := [
	{"id": "settings", "label_key": "settings.title", "icon": "settings", "style": "paper"},
	{"id": "home", "label_key": "top_menu.home", "icon": "home", "style": "paper"},
	{"id": "quit", "label_key": "top_menu.quit", "icon": "power", "style": "danger"},
	{
		"id": "reserved",
		"label_key": "top_menu.reserved",
		"icon": "plus",
		"style": "muted",
		"disabled": true
	},
]

var _demo: Node
var _layer: Control
var _mask: ColorRect
var _ring: Control
var _main_btn: Button
var _main_icon: TextureRect
var _options: Array[Button] = []
var _settings_layer: CenterContainer
var _sound_btn: Button
var _bgm_btn: Button
var _bgm_slider: HSlider
var _bgm_value: Label
var _haptic_btn: Button
var _open: bool = false
var _settings_open: bool = false
var _tween: Tween


func setup(demo: Node) -> void:
	_demo = demo


func build(host: Control) -> void:
	_layer = Control.new()
	_layer.name = "TopMenuLayer"
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(_layer)
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_mask()
	_build_ring()
	_build_options()
	_build_settings()
	_build_main_button()
	_register_mask_bleed()


func get_mask() -> Control:
	return _mask


func _register_mask_bleed() -> void:
	if _demo == null or _mask == null:
		return
	var canvas: LogicalCanvas = _demo.get("_canvas") as LogicalCanvas
	if canvas != null:
		canvas.register_host_bleed(_mask)


func is_open() -> bool:
	return _open


func is_settings_open() -> bool:
	return _settings_open


func main_button() -> Button:
	return _main_btn


func option_button(id: String) -> Button:
	for i in OPTIONS.size():
		if str((OPTIONS[i] as Dictionary).get("id", "")) == id and i < _options.size():
			return _options[i]
	return null


func option_center(index: int) -> Vector2:
	var center := RunDemoLayout.menu_button_rect().get_center()
	var angle := deg_to_rad(float(OPTION_ANGLES[index % OPTION_ANGLES.size()]))
	return center + Vector2(cos(angle), sin(angle)) * RING_RADIUS


func toggle() -> void:
	if _open or _settings_open:
		close()
		return
	open()


func open() -> void:
	if _open:
		return
	if _demo != null and _demo._battle_exit != null:
		_demo._battle_exit.close()
	_open = true
	_settings_open = false
	_mask.visible = true
	_ring.visible = true
	_settings_layer.visible = false
	_set_main_icon("exit")
	for i in _options.size():
		_options[i].visible = true
	_play_open_anim()


func close() -> void:
	_kill_tween()
	_open = false
	_settings_open = false
	if _mask != null:
		_mask.visible = false
	if _ring != null:
		_ring.visible = false
	if _settings_layer != null:
		_settings_layer.visible = false
	for i in _options.size():
		var btn := _options[i]
		btn.visible = false
		btn.scale = Vector2.ONE
		btn.modulate = Color(1, 1, 1, 1)
		_place_option(btn, i)
	_set_main_icon("menu")


# —— 构建 ——


func _build_mask() -> void:
	_mask = ColorRect.new()
	_mask.name = "TopMenuMask"
	_mask.color = Color(UiArt.COL_SHADOW, 0.52)
	_mask.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_mask)
	_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mask.visible = false
	_mask.gui_input.connect(_on_mask_input)


func _build_ring() -> void:
	_ring = Control.new()
	_ring.name = "TopMenuRing"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.clip_contents = true
	_layer.add_child(_ring)
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.visible = false
	_ring.draw.connect(_draw_ring)


func _draw_ring() -> void:
	## 环形导轨：以主按钮为圆心、沿圆钮排列的那段弧（不扫过右上信息框），
	## 软纸底 + 亮纸芯两道弧，圆钮就落在这圈环上。
	var center := RunDemoLayout.menu_button_rect().get_center()
	var start_deg := float(OPTION_ANGLES[OPTION_ANGLES.size() - 1]) - ARC_PAD_DEG
	var end_deg := float(OPTION_ANGLES[0]) + ARC_PAD_DEG
	var start_rad := deg_to_rad(start_deg)
	var end_rad := deg_to_rad(end_deg)
	_ring.draw_arc(
		center, RING_RADIUS, start_rad, end_rad, 96, Color(UiArt.COL_PAPER_HI, 0.22), 20.0, true
	)
	_ring.draw_arc(
		center, RING_RADIUS, start_rad, end_rad, 96, Color(UiArt.COL_PAPER_HI, 0.78), 6.0, true
	)


func _build_options() -> void:
	for i in OPTIONS.size():
		var spec: Dictionary = OPTIONS[i]
		var btn := _make_option(spec)
		_options.append(btn)
		_layer.add_child(btn)
		_place_option(btn, i)
		btn.visible = false
		if not bool(spec.get("disabled", false)):
			btn.pressed.connect(_on_option_pressed.bind(str(spec.get("id", ""))))


func _make_option(spec: Dictionary) -> Button:
	var btn := Button.new()
	btn.name = "TopMenuItem_%s" % str(spec.get("id", ""))
	btn.text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	var disabled := bool(spec.get("disabled", false))
	if disabled:
		btn.disabled = true
		btn.tooltip_text = I18n.t("top_menu.reserved_tip")
	_style_circle(btn, OPTION_SIZE, _option_palette(str(spec.get("style", "paper"))))
	var col := VBoxContainer.new()
	col.name = "Content"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(col)
	var text_color: Color = _option_palette(str(spec.get("style", "paper")))["text"]
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = UiIcons.texture(str(spec.get("icon", "menu")), text_color)
	icon.custom_minimum_size = Vector2(30.0, 30.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(icon)
	var label := Label.new()
	label.name = "Label"
	label.text = I18n.t(str(spec.get("label_key", "")))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", text_color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(label)
	return btn


func _build_settings() -> void:
	_settings_layer = CenterContainer.new()
	_settings_layer.name = "TopMenuSettings"
	_settings_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_settings_layer)
	_settings_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_layer.visible = false
	var card := PanelContainer.new()
	card.name = "SettingsCard"
	card.custom_minimum_size = Vector2(440, 0)
	card.add_theme_stylebox_override("panel", UiArt.paper_style(20, 0.98))
	_settings_layer.add_child(card)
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
	_sound_btn = Button.new()
	_sound_btn.name = "BtnSettingsSound"
	_sound_btn.custom_minimum_size = Vector2(0, 54)
	_sound_btn.text = _sound_text()
	_sound_btn.pressed.connect(_on_toggle_sound)
	UiArt.set_button_icon(_sound_btn, "accept")
	UiArt.style_button(_sound_btn, "paper")
	col.add_child(_sound_btn)
	_bgm_btn = Button.new()
	_bgm_btn.name = "BtnSettingsBgm"
	_bgm_btn.custom_minimum_size = Vector2(0, 54)
	_bgm_btn.text = _bgm_text()
	_bgm_btn.pressed.connect(_on_toggle_bgm)
	UiArt.set_button_icon(_bgm_btn, "accept")
	UiArt.style_button(_bgm_btn, "paper")
	col.add_child(_bgm_btn)
	col.add_child(_build_bgm_volume_row())
	_haptic_btn = Button.new()
	_haptic_btn.name = "BtnSettingsHaptics"
	_haptic_btn.custom_minimum_size = Vector2(0, 54)
	_haptic_btn.text = _haptic_text()
	_haptic_btn.pressed.connect(_on_toggle_haptics)
	UiArt.set_button_icon(_haptic_btn, "accept")
	UiArt.style_button(_haptic_btn, "paper")
	col.add_child(_haptic_btn)
	var close_btn := Button.new()
	close_btn.name = "BtnSettingsClose"
	close_btn.text = I18n.t("top_menu.close")
	close_btn.custom_minimum_size = Vector2(0, 50)
	close_btn.pressed.connect(close)
	UiArt.set_button_icon(close_btn, "back")
	UiArt.style_button(close_btn, "primary")
	col.add_child(close_btn)


func _build_bgm_volume_row() -> Control:
	## 音乐音量：0~100% 滑条 + 当前百分比；改动即时写进 Bgm（同时落盘）。
	var row := HBoxContainer.new()
	row.name = "TopMenuBgmVolumeRow"
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	var label := Label.new()
	label.text = I18n.t("top_menu.volume")
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(label)
	_bgm_slider = HSlider.new()
	_bgm_slider.name = "BgmVolumeSlider"
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 100.0
	_bgm_slider.step = 1.0
	_bgm_slider.custom_minimum_size = Vector2(0, 40)
	_bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bgm_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bgm_slider.value_changed.connect(_on_bgm_volume_changed)
	row.add_child(_bgm_slider)
	_bgm_value = Label.new()
	_bgm_value.name = "BgmVolumeValue"
	_bgm_value.custom_minimum_size = Vector2(60, 0)
	_bgm_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bgm_value.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_bgm_value.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(_bgm_value)
	var bgm := Bgm.shared()
	if bgm != null:
		_bgm_slider.value = float(bgm.volume_percent)
		_bgm_value.text = "%d%%" % bgm.volume_percent
	return row


func _build_main_button() -> void:
	_main_btn = Button.new()
	_main_btn.name = "BtnTopMenu"
	_main_btn.text = ""
	_main_btn.tooltip_text = I18n.t("top_menu.menu_tip")
	_main_btn.focus_mode = Control.FOCUS_NONE
	_main_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rect := RunDemoLayout.menu_button_rect()
	_main_btn.custom_minimum_size = rect.size
	_main_btn.position = rect.position
	_main_btn.size = rect.size
	_main_btn.pivot_offset = rect.size * 0.5
	_style_circle(
		_main_btn,
		MAIN_SIZE,
		{
			"normal": UiArt.COL_ACCENT,
			"hover": UiArt.COL_ACCENT_LT,
			"pressed": UiArt.COL_ACCENT_DK,
		}
	)
	_main_btn.pressed.connect(toggle)
	var center := CenterContainer.new()
	center.name = "IconWrap"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_btn.add_child(center)
	_main_icon = TextureRect.new()
	_main_icon.name = "Icon"
	_main_icon.custom_minimum_size = Vector2(38.0, 38.0)
	_main_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_main_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_main_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_main_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_main_icon("menu")
	center.add_child(_main_icon)
	_layer.add_child(_main_btn)


# —— 样式 ——


func _style_circle(btn: Button, diameter: float, palette: Dictionary) -> void:
	## 圆形扁平按钮：无描边，圆角 = 半径；主/悬停/按下只换底色 + 柔影。
	var radius := diameter * 0.5
	for state in ["normal", "hover", "pressed", "disabled"]:
		var key: String = state if palette.has(state) else "normal"
		var fill: Color = palette[key]
		btn.add_theme_stylebox_override(state, UiArt.soft_panel_style(fill, radius, 0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _option_palette(kind: String) -> Dictionary:
	match kind:
		"danger":
			return {
				"normal": UiArt.COL_PINK,
				"hover": UiArt.COL_PINK.lightened(0.10),
				"pressed": UiArt.COL_ROSE_DK,
				"text": UiArt.COL_PAPER_HI,
			}
		"muted":
			## 预留钮：深木底 + 亮白字，禁用态也清楚可辨（不描边）。
			var base := UiArt.COL_WOOD_DK
			return {
				"normal": base,
				"hover": base,
				"pressed": base,
				"disabled": base,
				"text": UiArt.COL_PAPER_HI,
			}
		_:
			return {
				"normal": UiArt.COL_PAPER_HI,
				"hover": UiArt.COL_PAPER_HI.lightened(0.06),
				"pressed": UiArt.COL_PAPER_MID,
				"text": UiArt.COL_INK,
			}


func _set_main_icon(icon_name: String) -> void:
	if _main_icon != null:
		_main_icon.texture = UiIcons.texture(icon_name, UiArt.COL_PAPER_HI)


func _toggle_text(label_key: String, on: bool) -> String:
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


func _sound_text() -> String:
	return _toggle_text("settings.sfx", not Sfx.muted)


func _bgm_text() -> String:
	var bgm := Bgm.shared()
	return _toggle_text("settings.bgm", bgm != null and bgm.enabled)


func _haptics_on() -> bool:
	if _demo != null and _demo._shell != null:
		return bool(_demo._shell.haptic_enabled)
	return GameSave.new().haptics_enabled()


func _haptic_text() -> String:
	return _toggle_text("settings.haptic", _haptics_on())


# —— 交互 ——


func _on_mask_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		tapped = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		tapped = (event as InputEventScreenTouch).pressed
	if tapped:
		close()


func _on_option_pressed(id: String) -> void:
	match id:
		"settings":
			_open_settings()
		"home":
			close()
			if _demo != null and _demo._battle_exit != null:
				_demo._battle_exit.open_home()
		"quit":
			close()
			if _demo != null and _demo._battle_exit != null:
				_demo._battle_exit.open_quit()
		_:
			pass


func _open_settings() -> void:
	_kill_tween()
	_open = false
	_settings_open = true
	_ring.visible = false
	for i in _options.size():
		var btn := _options[i]
		btn.visible = false
		btn.scale = Vector2.ONE
		btn.modulate = Color(1, 1, 1, 1)
		_place_option(btn, i)
	_mask.visible = true
	_sound_btn.text = _sound_text()
	_bgm_btn.text = _bgm_text()
	var bgm := Bgm.shared()
	if bgm != null and _bgm_slider != null:
		_bgm_slider.set_value_no_signal(float(bgm.volume_percent))
		if _bgm_value != null:
			_bgm_value.text = "%d%%" % bgm.volume_percent
	if _haptic_btn != null:
		_haptic_btn.text = _haptic_text()
	_settings_layer.visible = true
	_set_main_icon("exit")


func _on_toggle_sound() -> void:
	var muted := Sfx.toggle_mute()
	GameSave.new().set_sfx_muted(muted)
	_sound_btn.text = _sound_text()
	if not muted and _demo != null and _demo._sfx != null:
		_demo._sfx.play("click")


func _on_toggle_bgm() -> void:
	var bgm := Bgm.shared()
	if bgm == null:
		return
	bgm.set_enabled(not bgm.enabled)
	_bgm_btn.text = _bgm_text()
	if bgm.enabled and _demo != null and _demo._sfx != null:
		_demo._sfx.play("click")


func _on_bgm_volume_changed(value: float) -> void:
	var bgm := Bgm.shared()
	if bgm == null:
		return
	bgm.set_volume_percent(int(round(value)))
	if _bgm_value != null:
		_bgm_value.text = "%d%%" % bgm.volume_percent


func _on_toggle_haptics() -> void:
	var enabled := not _haptics_on()
	GameSave.new().set_haptics(enabled)
	if _demo != null and _demo._shell != null:
		_demo._shell.haptic_enabled = enabled
	_haptic_btn.text = _haptic_text()


func _place_option(btn: Button, index: int) -> void:
	btn.size = Vector2(OPTION_SIZE, OPTION_SIZE)
	btn.pivot_offset = btn.size * 0.5
	btn.position = option_center(index) - btn.size * 0.5


func _play_open_anim() -> void:
	## 从主按钮中心散开到环上：位置 + 缩放 + 淡入一起走，错拍 30ms。
	_kill_tween()
	var origin := (
		RunDemoLayout.menu_button_rect().get_center() - Vector2(OPTION_SIZE, OPTION_SIZE) * 0.5
	)
	_tween = _layer.create_tween()
	_tween.set_parallel(true)
	for i in _options.size():
		var btn := _options[i]
		var target := option_center(i) - Vector2(OPTION_SIZE, OPTION_SIZE) * 0.5
		var delay := 0.03 * float(i)
		btn.position = origin
		btn.scale = Vector2(0.55, 0.55)
		btn.modulate = Color(1, 1, 1, 0.0)
		(
			_tween
			. tween_property(btn, "position", target, OPEN_SEC)
			. set_delay(delay)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
		(
			_tween
			. tween_property(btn, "scale", Vector2.ONE, OPEN_SEC)
			. set_delay(delay)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
		_tween.tween_property(btn, "modulate", Color(1, 1, 1, 1), OPEN_SEC * 0.6).set_delay(delay)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
