class_name UiArt
extends RefCounted

## 程序化 UI 美术（零外部贴图）：纸纹背景、柔光曲面、药丸按钮、椭圆投影。
## 只做「画」的活，不碰规则。所有尺寸按 720×1560 设计坐标给。
## 分层原则：整屏不用硬描边，靠底色明度 + 透明度 + 投影拉开层级。

const COL_PAPER := Color("F6EBD7")
const COL_PAPER_LINE := Color("E4D5B9")
const COL_PAPER_DEEP := Color("E9D9BC")
const COL_SURFACE := Color("E9D9BC")
const COL_CARD := Color("FFFDF8")
const COL_LINE := Color("E4D5B9")
const COL_INK := Color("3A2A1E")
const COL_WOOD := Color("8A6242")
const COL_WOOD_DARK := Color("54352B")
const COL_CREAM := Color("EFD7B0")
const COL_ACCENT := Color("D98324")
const COL_TEAL := Color("3F7F78")
const COL_PINK := Color("B8485C")
const COL_LEAF := Color("6F9A5E")
const COL_BASE_RIM := Color("A9895F")

static var _paper_tex: Texture2D
static var _shadow_tex: Texture2D
static var _spark_tex: Texture2D


## —— 背景：方格纸（缺底图时的兜底） ——
static func paper_tile() -> Texture2D:
	if _paper_tex != null:
		return _paper_tex
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(COL_PAPER)
	for x in range(0, n, 24):
		for y in n:
			img.set_pixel(x, y, COL_PAPER_LINE)
	for y in range(0, n, 24):
		for x in n:
			img.set_pixel(x, y, COL_PAPER_LINE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261206
	for _i in 18:
		var px := rng.randi_range(2, n - 3)
		var py := rng.randi_range(2, n - 3)
		img.set_pixel(px, py, Color(COL_INK, 0.10))
	_paper_tex = ImageTexture.create_from_image(img)
	return _paper_tex


static func make_background() -> TextureRect:
	var bg := TextureRect.new()
	bg.name = "PaperBg"
	bg.texture = paper_tile()
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


static func room_background() -> TextureRect:
	## 已弃用：v1.0 去掉 3D 房间底图。保留函数以免旧调用崩，但不再挂贴图。
	var bg := TextureRect.new()
	bg.name = "RoomBg"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


static func scrim_top(height := 300) -> TextureRect:
	## 顶部柔光压暗：让 HUD 胶囊在亮墙上也能读，边缘不外露直线。
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(COL_INK, 0.34), Color(COL_INK, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 8
	tex.height = 256
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_TOP_WIDE)
	rect.offset_bottom = float(height)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func scrim_bottom(height := 360) -> TextureRect:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(COL_INK, 0.0), Color(COL_INK, 0.40)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 8
	tex.height = 256
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	rect.offset_top = -float(height)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## —— 曲面：无描边，只留底色 + 柔投影 ——
static func card_style(alpha := 0.30, radius := 20, shadow := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COL_CARD, alpha)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	if shadow:
		s.shadow_color = Color(COL_INK, 0.10)
		s.shadow_size = 9
		s.shadow_offset = Vector2(0, 4)
	return s


static func paper_style(pad := 10, alpha := 0.96) -> StyleBoxFlat:
	## 结算等浮层：木框切角，不要四角铆钉。
	var s := wood_frame_style(pad, alpha)
	s.shadow_color = Color(COL_INK, 0.20)
	s.shadow_size = 16
	s.shadow_offset = Vector2(0, 6)
	return s


static func sheet_style(pad := 18, alpha := 0.88) -> StyleBoxFlat:
	## 贴底半透明 sheet：上方圆角、向上投影，让棋盘从下面透上来。
	var s := paper_style(pad, alpha)
	s.set_corner_radius_all(0)
	s.corner_radius_top_left = 30
	s.corner_radius_top_right = 30
	s.shadow_color = Color(COL_INK, 0.26)
	s.shadow_size = 22
	s.shadow_offset = Vector2(0, -4)
	return s


static func soft_panel_style(fill: Color, radius := 16, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad - 3
	s.content_margin_bottom = pad - 3
	return s


static func wood_frame_style(pad := 16, alpha := 1.0) -> StyleBoxFlat:
	## v3 木框纸面：切角小圆、木色描边。不要铆钉、不要四角小圆点。
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COL_CARD, alpha)
	s.set_corner_radius_all(10)
	s.border_width_left = 3
	s.border_width_top = 3
	s.border_width_right = 3
	s.border_width_bottom = 3
	s.border_color = COL_WOOD_DARK
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad - 2
	s.content_margin_bottom = pad - 2
	s.shadow_color = Color(COL_INK, 0.14)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 4)
	return s


static func chip_style(fill: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(14)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 3
	return s


static func grabber_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COL_INK, 0.16)
	s.set_corner_radius_all(3)
	return s


static func nameplate_style() -> StyleBoxFlat:
	## 名字牌：垫子下方的浅纸小牌，不要透明到贴在脚上。
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COL_CARD, 0.96)
	s.set_corner_radius_all(4)
	s.border_width_left = 2
	s.border_width_top = 2
	s.border_width_right = 2
	s.border_width_bottom = 2
	s.border_color = COL_WOOD_DARK
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 1
	s.content_margin_bottom = 2
	return s


static func wood_pad_style(fill_alpha := 0.22, radius := 8) -> StyleBoxFlat:
	## 棋盘木垫：小圆角 + 木描边。空位靠垫子本身，不要灰色大凹槽。
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COL_CREAM, maxf(fill_alpha, 0.55))
	s.set_corner_radius_all(radius)
	s.border_width_left = 2
	s.border_width_top = 2
	s.border_width_right = 2
	s.border_width_bottom = 2
	s.border_color = COL_WOOD_DARK
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


static func pill_style(fill: Color) -> StyleBoxFlat:
	return chip_style(fill)


static func bar_bg_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(COL_INK, 0.12)
	s.set_corner_radius_all(3)
	return s


static func bar_fill_style(heal := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = COL_TEAL if heal else COL_LEAF
	s.set_corner_radius_all(3)
	return s


## —— 按钮：主 CTA 实心 accent，其余淡底无框 ——
static func button_styles(kind := "primary") -> Dictionary:
	## 切角木框按钮：主 CTA 实心 accent，其余纸面。不要两端圆点/铆钉装饰。
	var primary := kind == "primary"
	var face := COL_ACCENT if primary else Color(COL_CARD, 0.96)
	var font := COL_CARD if primary else Color(COL_INK, 0.90)
	var normal := StyleBoxFlat.new()
	normal.bg_color = face
	normal.set_corner_radius_all(8)
	normal.border_width_left = 3
	normal.border_width_top = 3
	normal.border_width_right = 3
	normal.border_width_bottom = 3
	normal.border_color = COL_WOOD_DARK if not primary else Color(COL_WOOD_DARK, 0.85)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 8
	normal.content_margin_bottom = 10
	if primary:
		normal.shadow_color = Color(COL_ACCENT, 0.34)
		normal.shadow_size = 8
		normal.shadow_offset = Vector2(0, 4)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = face.lightened(0.08) if primary else Color(COL_CARD, 1.0)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = face.darkened(0.08) if primary else Color(COL_CREAM, 0.90)
	pressed.shadow_offset = Vector2(0, 1)
	pressed.content_margin_top = 10
	pressed.content_margin_bottom = 8

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(COL_ACCENT, 0.42) if primary else Color(COL_CARD, 0.40)
	disabled.shadow_size = 0
	disabled.border_color = Color(COL_WOOD_DARK, 0.45)

	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.set_corner_radius_all(8)

	return {
		"normal": normal,
		"hover": hover,
		"pressed": pressed,
		"disabled": disabled,
		"focus": focus,
		"_font": font
	}


static func style_button(btn: Button, kind := "primary") -> void:
	var st := button_styles(kind)
	var font: Color = st["_font"]
	for key in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(key, st[key])
	btn.add_theme_color_override("font_color", font)
	btn.add_theme_color_override("font_hover_color", font)
	btn.add_theme_color_override("font_pressed_color", font)
	btn.add_theme_color_override("font_focus_color", font)
	btn.add_theme_color_override(
		"font_disabled_color", Color(COL_CARD, 0.88) if kind == "primary" else Color(COL_INK, 0.34)
	)


## —— 棋子落地投影：柔和椭圆，代替硬描边底座 ——
static func soft_shadow() -> Texture2D:
	if _shadow_tex != null:
		return _shadow_tex
	var w := 96
	var h := 28
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := w * 0.5
	var cy := h * 0.5
	for y in h:
		for x in w:
			var dx := (x + 0.5 - cx) / (w * 0.5 - 1.0)
			var dy := (y + 0.5 - cy) / (h * 0.5 - 1.0)
			var d := sqrt(dx * dx + dy * dy)
			if d > 1.0:
				continue
			var a := pow(1.0 - d, 1.6) * 0.42
			img.set_pixel(x, y, Color(0.10, 0.07, 0.05, a))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


static func pedestal() -> Texture2D:
	return soft_shadow()


## —— 浮层窗口：圆角 + 半透明纸面 + 厚投影 ——
static func floating_panel(alpha: float = 0.94) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_CARD.r, COL_CARD.g, COL_CARD.b, alpha)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 16
	sb.shadow_color = Color(0.18, 0.11, 0.06, 0.40)
	sb.shadow_size = 20
	sb.shadow_offset = Vector2(0, 8)
	return sb


## —— 命中星花：四向星芒 + 亮芯 ——
static func hit_spark() -> Texture2D:
	if _spark_tex != null:
		return _spark_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var dx := (x - c) / c
			var dy := (y - c) / c
			var r := sqrt(dx * dx + dy * dy)
			if r > 1.0:
				continue
			var ang := atan2(dy, dx)
			var spikes := 0.42 + 0.58 * pow(abs(cos(2.0 * ang)), 5.0)
			var edge := 1.0 - smoothstep(spikes * 0.62, spikes * 0.96, r)
			if edge <= 0.02:
				continue
			var col := COL_PAPER.lerp(COL_ACCENT, clampf((r - 0.45) / 0.5, 0.0, 1.0))
			col.a = edge
			if r < 0.26:
				col = Color(1.0, 0.99, 0.94, 1.0 - r * 2.4)
			img.set_pixel(x, y, col)
	_spark_tex = ImageTexture.create_from_image(img)
	return _spark_tex


static func stars(star: int) -> String:
	return "★".repeat(clampi(star, 1, 3))


static func ink_text(label: Label, size := 13) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", COL_INK)
