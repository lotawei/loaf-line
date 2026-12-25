class_name TopMenu
extends RefCounted

## 顶部常驻环形功能菜单：HUD 右上角的圆形主按钮（⋯）→ 点开后四枚圆钮沿 90° 环形弧散开。
## 选项数据驱动（设置 / 回主页 / 退出 / 预留）：以后加功能只在 OPTIONS 末尾添一行 + 补一个角度。
## 整层压在 HUD、结算/暂停弹层、技能说明之上，战斗/布阵/商店/结算任一状态都可见；
## 点遮罩或再点主按钮收起。回主页 / 退出都先弹确认（view/battle_exit.gd），不直接丢进度。
## 环菜单构建 / 样式 / 展开动效在 view/top_menu_ring.gd（TopMenuRing），设置面板在
## view/top_menu_settings.gd（TopMenuSettings）；这里只留字段、开关状态与同名薄委托。

## 环几何常量真值在 TopMenuRing（既有直调路径与测试用 TopMenu.XXX 别名）。
const MAIN_SIZE := TopMenuRing.MAIN_SIZE
const OPTION_SIZE := TopMenuRing.OPTION_SIZE
const RING_RADIUS := TopMenuRing.RING_RADIUS
const OPTION_ANGLES := TopMenuRing.OPTION_ANGLES
const ARC_PAD_DEG := TopMenuRing.ARC_PAD_DEG
const OPEN_SEC := TopMenuRing.OPEN_SEC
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


# —— 构建 / 样式 / 动效（TopMenuRing 薄委托）——


func _build_mask() -> void:
	TopMenuRing.build_mask(self)


func _build_ring() -> void:
	TopMenuRing.build_ring(self)


func _draw_ring() -> void:
	TopMenuRing.draw_ring(self)


func _build_options() -> void:
	TopMenuRing.build_options(self)


func _make_option(spec: Dictionary) -> Button:
	return TopMenuRing.make_option(spec)


func _build_main_button() -> void:
	TopMenuRing.build_main_button(self)


func _style_circle(btn: Button, diameter: float, palette: Dictionary) -> void:
	TopMenuRing.style_circle(btn, diameter, palette)


func _option_palette(kind: String) -> Dictionary:
	return TopMenuRing.option_palette(kind)


func _set_main_icon(icon_name: String) -> void:
	TopMenuRing.set_main_icon(self, icon_name)


func _place_option(btn: Button, index: int) -> void:
	TopMenuRing.place_option(self, btn, index)


func _play_open_anim() -> void:
	TopMenuRing.play_open_anim(self)


func _kill_tween() -> void:
	TopMenuRing.kill_tween(self)


# —— 设置面板 / 开关文案（TopMenuSettings 薄委托）——


func _build_settings() -> void:
	TopMenuSettings.build_settings(self)


func _build_bgm_volume_row() -> Control:
	return TopMenuSettings.build_bgm_volume_row(self)


func _toggle_text(label_key: String, on: bool) -> String:
	return TopMenuSettings.toggle_text(label_key, on)


func _sound_text() -> String:
	return TopMenuSettings.sound_text()


func _bgm_text() -> String:
	return TopMenuSettings.bgm_text()


func _haptics_on() -> bool:
	return TopMenuSettings.haptics_on(self)


func _haptic_text() -> String:
	return TopMenuSettings.haptic_text(self)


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
	TopMenuSettings.refresh_settings(self)
	_settings_layer.visible = true
	_set_main_icon("exit")


func _on_toggle_sound() -> void:
	TopMenuSettings.on_toggle_sound(self)


func _on_toggle_bgm() -> void:
	TopMenuSettings.on_toggle_bgm(self)


func _on_bgm_volume_changed(value: float) -> void:
	TopMenuSettings.on_bgm_volume_changed(self, value)


func _on_toggle_haptics() -> void:
	TopMenuSettings.on_toggle_haptics(self)
