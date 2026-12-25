class_name TopMenuRing
extends RefCounted

## TopMenu 的环菜单构建 / 样式 / 展开动效块：原样从 view/top_menu.gd 迁出（行为零变化）。
## 全 static，`host` 为 TopMenu 实例：动态读写 `host._layer` / `host._mask` / `host._ring` /
## `host._main_btn` / `host._main_icon` / `host._options` / `host._tween`
## 并调 host 既有方法（不写具体类型以避免 class_name 循环引用，同 view/top_menu_settings.gd）。
## top_menu.gd 保留同名薄委托，调用路径不变。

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


static func build_mask(host) -> void:
	host._mask = ColorRect.new()
	host._mask.name = "TopMenuMask"
	host._mask.color = Color(UiArt.COL_SHADOW, 0.52)
	host._mask.mouse_filter = Control.MOUSE_FILTER_STOP
	host._layer.add_child(host._mask)
	host._mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._mask.visible = false
	host._mask.gui_input.connect(host._on_mask_input)


static func build_ring(host) -> void:
	host._ring = Control.new()
	host._ring.name = "TopMenuRing"
	host._ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._ring.clip_contents = true
	host._layer.add_child(host._ring)
	host._ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._ring.visible = false
	host._ring.draw.connect(host._draw_ring)


static func draw_ring(host) -> void:
	## 环形导轨：以主按钮为圆心、沿圆钮排列的那段弧（不扫过右上信息框），
	## 软纸底 + 亮纸芯两道弧，圆钮就落在这圈环上。
	var center := RunDemoLayout.menu_button_rect().get_center()
	var start_deg := float(OPTION_ANGLES[OPTION_ANGLES.size() - 1]) - ARC_PAD_DEG
	var end_deg := float(OPTION_ANGLES[0]) + ARC_PAD_DEG
	var start_rad := deg_to_rad(start_deg)
	var end_rad := deg_to_rad(end_deg)
	host._ring.draw_arc(
		center, RING_RADIUS, start_rad, end_rad, 96, Color(UiArt.COL_PAPER_HI, 0.22), 20.0, true
	)
	host._ring.draw_arc(
		center, RING_RADIUS, start_rad, end_rad, 96, Color(UiArt.COL_PAPER_HI, 0.78), 6.0, true
	)


static func build_options(host) -> void:
	for i in host.OPTIONS.size():
		var spec: Dictionary = host.OPTIONS[i]
		var btn := make_option(spec)
		host._options.append(btn)
		host._layer.add_child(btn)
		place_option(host, btn, i)
		btn.visible = false
		if not bool(spec.get("disabled", false)):
			btn.pressed.connect(host._on_option_pressed.bind(str(spec.get("id", ""))))


static func make_option(spec: Dictionary) -> Button:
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
	style_circle(btn, OPTION_SIZE, option_palette(str(spec.get("style", "paper"))))
	var col := VBoxContainer.new()
	col.name = "Content"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(col)
	var text_color: Color = option_palette(str(spec.get("style", "paper")))["text"]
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


static func build_main_button(host) -> void:
	host._main_btn = Button.new()
	host._main_btn.name = "BtnTopMenu"
	host._main_btn.text = ""
	host._main_btn.tooltip_text = I18n.t("top_menu.menu_tip")
	host._main_btn.focus_mode = Control.FOCUS_NONE
	host._main_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rect := RunDemoLayout.menu_button_rect()
	host._main_btn.custom_minimum_size = rect.size
	host._main_btn.position = rect.position
	host._main_btn.size = rect.size
	host._main_btn.pivot_offset = rect.size * 0.5
	style_circle(
		host._main_btn,
		MAIN_SIZE,
		{
			"normal": UiArt.COL_ACCENT,
			"hover": UiArt.COL_ACCENT_LT,
			"pressed": UiArt.COL_ACCENT_DK,
		}
	)
	host._main_btn.pressed.connect(host.toggle)
	var center := CenterContainer.new()
	center.name = "IconWrap"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._main_btn.add_child(center)
	host._main_icon = TextureRect.new()
	host._main_icon.name = "Icon"
	host._main_icon.custom_minimum_size = Vector2(38.0, 38.0)
	host._main_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host._main_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	host._main_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	host._main_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_main_icon(host, "menu")
	center.add_child(host._main_icon)
	host._layer.add_child(host._main_btn)


# —— 样式 ——


static func style_circle(btn: Button, diameter: float, palette: Dictionary) -> void:
	## 圆形扁平按钮：无描边，圆角 = 半径；主/悬停/按下只换底色 + 柔影。
	var radius := diameter * 0.5
	for state in ["normal", "hover", "pressed", "disabled"]:
		var key: String = state if palette.has(state) else "normal"
		var fill: Color = palette[key]
		btn.add_theme_stylebox_override(state, UiArt.soft_panel_style(fill, radius, 0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func option_palette(kind: String) -> Dictionary:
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


static func set_main_icon(host, icon_name: String) -> void:
	if host._main_icon != null:
		host._main_icon.texture = UiIcons.texture(icon_name, UiArt.COL_PAPER_HI)


static func place_option(host, btn: Button, index: int) -> void:
	btn.size = Vector2(OPTION_SIZE, OPTION_SIZE)
	btn.pivot_offset = btn.size * 0.5
	btn.position = host.option_center(index) - btn.size * 0.5


static func play_open_anim(host) -> void:
	## 从主按钮中心散开到环上：位置 + 缩放 + 淡入一起走，错拍 30ms。
	kill_tween(host)
	var origin := (
		RunDemoLayout.menu_button_rect().get_center() - Vector2(OPTION_SIZE, OPTION_SIZE) * 0.5
	)
	host._tween = host._layer.create_tween()
	host._tween.set_parallel(true)
	for i in host._options.size():
		var btn: Button = host._options[i]
		var target: Vector2 = host.option_center(i) - Vector2(OPTION_SIZE, OPTION_SIZE) * 0.5
		var delay := 0.03 * float(i)
		btn.position = origin
		btn.scale = Vector2(0.55, 0.55)
		btn.modulate = Color(1, 1, 1, 0.0)
		(
			host
			. _tween
			. tween_property(btn, "position", target, OPEN_SEC)
			. set_delay(delay)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
		(
			host
			. _tween
			. tween_property(btn, "scale", Vector2.ONE, OPEN_SEC)
			. set_delay(delay)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
		host._tween.tween_property(btn, "modulate", Color(1, 1, 1, 1), OPEN_SEC * 0.6).set_delay(
			delay
		)


static func kill_tween(host) -> void:
	if host._tween != null and host._tween.is_valid():
		host._tween.kill()
	host._tween = null
