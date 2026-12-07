class_name UiArt
extends RefCounted

## 程序化 UI 美术（零外部贴图）：纸纹背景、木牌面板、卷轴名牌、椭圆底座、卡通按钮。
## 只做「画」的活，不碰规则。所有尺寸按 720×1560 设计坐标给。

const COL_PAPER := Color("FFF3DC")
const COL_PAPER_LINE := Color("E7D3AC")
const COL_PAPER_DEEP := Color("EFDDBB")
const COL_CARD := Color("FFFDF8")
const COL_LINE := Color("E4D5B9")
const COL_INK := Color("3B2A28")
const COL_WOOD := Color("7A4E3E")
const COL_WOOD_DARK := Color("54352B")
const COL_CREAM := Color("E8B889")
const COL_ACCENT := Color("EE8640")
const COL_TEAL := Color("7EC8C4")
const COL_PINK := Color("F29AA8")
const COL_LEAF := Color("7DAF5A")
const COL_BASE_RIM := Color("B98C5E")

static var _paper_tex: Texture2D
static var _pedestal_tex: Texture2D
static var _spark_tex: Texture2D


## —— 背景：方格纸 ——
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
	## 实景底图（Blender 渲染的等距小屋）。渲出来就是 720×1560 的构图，cover 铺满不拉伸。
	var bg := TextureRect.new()
	bg.name = "RoomBg"
	var path := "res://art/ui/room_bg.jpg"
	if ResourceLoader.exists(path):
		bg.texture = load(path)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


## —— 面板 / 名牌 / 药丸 / 血条 ——
static func card_style(shadow := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = COL_CARD
	s.border_color = COL_LINE
	s.set_border_width_all(1)
	s.set_corner_radius_all(16)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	if shadow:
		s.shadow_color = Color(COL_INK, 0.14)
		s.shadow_size = 6
		s.shadow_offset = Vector2(0, 3)
	return s


static func paper_style(pad := 10) -> StyleBoxFlat:
	## 面板统一走「近白 + 细边」，商店卡用 sheet_style()（带透明度）
	var s := StyleBoxFlat.new()
	s.bg_color = COL_CARD
	s.border_color = COL_LINE
	s.set_border_width_all(1)
	s.set_corner_radius_all(20)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad - 2
	s.content_margin_bottom = pad - 2
	s.shadow_color = Color(COL_INK, 0.12)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 4)
	return s


static func sheet_style(pad := 10, alpha := 0.85) -> StyleBoxFlat:
	## 半透明底板：让下面的实景（地毯/地板）透上来，但不影响文字可读性
	var s := paper_style(pad)
	s.bg_color = Color(COL_CARD, alpha)
	s.set_corner_radius_all(24)
	return s


static func nameplate_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = COL_PAPER
	s.border_color = COL_INK
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	return s


static func pill_style(fill: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = COL_INK
	s.set_border_width_all(2)
	s.set_corner_radius_all(7)
	s.content_margin_left = 5
	s.content_margin_right = 5
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	return s


static func bar_bg_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = COL_WOOD_DARK
	s.border_color = COL_INK
	s.set_border_width_all(2)
	s.set_corner_radius_all(5)
	return s


static func bar_fill_style(heal := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = COL_LEAF if not heal else COL_TEAL
	s.set_corner_radius_all(4)
	return s


## —— 按钮：卡片化（粗描边 + 底部实心阴影 + 按下位移）——
static func button_styles(kind := "primary") -> Dictionary:
	var face := COL_ACCENT if kind == "primary" else COL_PAPER
	var normal := StyleBoxFlat.new()
	normal.bg_color = face
	normal.border_color = COL_INK
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 8
	normal.shadow_color = Color(COL_INK, 0.45)
	normal.shadow_size = 0
	normal.shadow_offset = Vector2(0, 4)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = face.lightened(0.12)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = face.darkened(0.08)
	pressed.shadow_offset = Vector2(0, 1)
	pressed.content_margin_top = 8
	pressed.content_margin_bottom = 6

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = COL_PAPER_DEEP
	disabled.border_color = Color(COL_INK, 0.45)

	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = COL_ACCENT
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(10)

	return {
		"normal": normal, "hover": hover, "pressed": pressed, "disabled": disabled, "focus": focus
	}


static func style_button(btn: Button, kind := "primary") -> void:
	var st := button_styles(kind)
	for key in st.keys():
		btn.add_theme_stylebox_override(key, st[key])
	var ink := COL_INK
	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", ink)
	btn.add_theme_color_override("font_pressed_color", ink)
	btn.add_theme_color_override("font_disabled_color", Color(COL_INK, 0.45))
	btn.add_theme_color_override("font_focus_color", ink)


## —— 棋子底座：椭圆木台 + 柔和投影 ——
static func pedestal() -> Texture2D:
	if _pedestal_tex != null:
		return _pedestal_tex
	var w := 84
	var h := 26
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := w * 0.5
	var cy := h * 0.5
	for y in h:
		for x in w:
			var dx := (x + 0.5 - cx) / (w * 0.5 - 1.0)
			var dy := (y + 0.5 - cy) / (h * 0.5 - 1.0)
			var d := dx * dx + dy * dy
			if d > 1.0:
				continue
			var ring := smoothstep(0.78, 1.0, d)
			var col := COL_CREAM.lerp(COL_BASE_RIM, ring)
			col.a = 1.0 - smoothstep(1.0, 0.985, d) * 0.0
			img.set_pixel(x, y, col)
	# 台面高光
	for y in range(2, int(h * 0.42)):
		for x in range(int(w * 0.2), int(w * 0.8)):
			var dx := (x + 0.5 - cx) / (w * 0.5 - 1.0)
			var dy := (y + 0.5 - cy) / (h * 0.5 - 1.0)
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, img.get_pixel(x, y).lightened(0.18))
	_pedestal_tex = ImageTexture.create_from_image(img)
	return _pedestal_tex


## —— 浮层窗口：圆角 + 半透明纸面 + 厚投影（商店用）——
static func floating_panel(alpha: float = 0.94) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_PAPER.r, COL_PAPER.g, COL_PAPER.b, alpha)
	sb.border_color = COL_WOOD_DARK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(0.18, 0.11, 0.06, 0.45)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	return sb


## —— 命中星花：四向星芒 + 亮芯（受击瞬间闪一下，替代不了音效但能立刻看见）——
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
