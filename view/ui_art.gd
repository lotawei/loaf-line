class_name UiArt
extends RefCounted

## 像素风 UI 美术（规范见 designs/pixel-ui-spec.md）：
## 24 色暖垫色板 + 无描边像素面板（色块分层、左上内高光、右下硬投影、阶梯圆角、硬像素）。
## 9-slice 贴图由 scripts/build_pixel_ui.py 生成到 art/ui/pixel/，manifest.json 存切边与投影像素数。
## 只做「画」的活，不碰规则。所有尺寸按 720×1560 设计坐标给。

# —— 24 色主色板（与 scripts/build_pixel_ui.py 的 PALETTE 同步；暖垫 16 + 暖纸/焦糖/深棕补色）——
const COL_OUTLINE := Color("3B2A28")  ## 最深墨：正文 / 棋子 1px 描边（美术契约锁定色）
const COL_SHADOW := Color("241811")  ## 硬投影块（右下，无模糊）
const COL_WOOD_DK := Color("6A4338")  ## 深木 / 厚度边最外 1px
const COL_WOOD := Color("B5784E")  ## 木主色 / 面板右下厚度边
const COL_WOOD_LT := Color("E8B889")  ## 浅木 / 亮面
const COL_KRAFT := Color("C4A06A")  ## 牛皮纸中调 / 纸厚边
const COL_PAPER_HI := Color("FFF6E6")  ## 卡面最高光
const COL_PAPER := Color("F7E8CE")  ## 主纸底
const COL_PAPER_MID := Color("EAD3AE")  ## 纸暗一档（分区底 / 平底条）
const COL_PAPER_DEEP := Color("D1B184")  ## 纸深两档（纸厚边）
const COL_PAPER_LINE := Color("E0C79E")  ## 格线 / 纸纹
const COL_BELLY := Color("F6C7B0")  ## 肚皮 / 选中暖底
const COL_PINK_LT := Color("F29AA8")  ## 腮红 / 受击底
const COL_PINK := Color("C85A6A")  ## 深粉：敌方 / 伤害 / 代价
const COL_ROSE_DK := Color("9C3446")  ## 玫瑰暗
const COL_YELLOW := Color("F5D15A")  ## 金币 / 星
const COL_ACCENT := Color("EE8640")  ## 焦糖橙：主 CTA / 选中
const COL_ACCENT_DK := Color("B4561F")  ## 橙暗：CTA 厚度边 / 按下底
const COL_ACCENT_LT := Color("F7B065")  ## 橙亮：CTA 高光 / 悬停
const COL_LEAF := Color("7DAF5A")  ## 竹叶：我方 / 血条
const COL_LEAF_DK := Color("3F6F3A")  ## 深绿：治疗
const COL_TEAL_LT := Color("7EC8C4")  ## 水洼青
const COL_TEAL_DK := Color("3A7A8C")  ## 水深：状态 / 我方标识
const COL_GREY := Color("9A8378")  ## 暖灰：禁用 / 次要

## —— 兼容旧名（调用点与测试沿用的公开常量；值全部落回上面的 24 色）——
const COL_INK := Color("3B2A28")
const COL_WOOD_DARK := Color("6A4338")
const COL_CREAM := Color("E8B889")
const COL_CARD := Color("FFF6E6")
const COL_PAPER_DEEP_OLD := Color("EAD3AE")
const COL_LINE := Color("E0C79E")
const COL_SURFACE := Color("EAD3AE")
const COL_TEAL := Color("3A7A8C")
const COL_BASE_RIM := Color("B5784E")

const PIXEL_DIR := "res://art/ui/pixel/"
const MANIFEST_PATH := "res://art/ui/pixel/manifest.json"
const SCENE_BG_PATH := "res://art/ui/forest_bg.jpg"

## floor/填充色 → 胶囊贴图变体（软面板取色时按最近色归类，不另开颜色）
const FILL_VARIANTS := [
	[Color("FFF6E6"), "paper"],
	[Color("F7E8CE"), "paper"],
	[Color("F6C7B0"), "cream"],
	[Color("E8B889"), "cream"],
	[Color("EE8640"), "accent"],
	[Color("F7B065"), "accent"],
	[Color("3A7A8C"), "teal"],
	[Color("7EC8C4"), "teal"],
	[Color("C85A6A"), "pink"],
	[Color("F29AA8"), "pink"],
	[Color("7DAF5A"), "leaf"],
	[Color("3F6F3A"), "leaf"],
	[Color("F5D15A"), "yellow"],
	[Color("6A4338"), "dark"],
	[Color("241811"), "dark"],
	[Color("3B2A28"), "dark"],
	[Color("EAD3AE"), "muted"],
	[Color("D1B184"), "muted"],
	[Color("C4A06A"), "muted"],
	[Color("9A8378"), "muted"],
]

static var _paper_tex: Texture2D
static var _scene_bg_tex: Texture2D
static var _shadow_tex: Texture2D
static var _spark_tex: Texture2D
static var _manifest: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _style_cache: Dictionary = {}
static var _scrim_tex: Dictionary = {}


## —— 背景：像素格纸（缺场景底图时的兜底） ——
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
		img.set_pixel(px, py, COL_PAPER_DEEP)
	_paper_tex = ImageTexture.create_from_image(img)
	return _paper_tex


static func scene_background_texture() -> Texture2D:
	if _scene_bg_tex != null:
		return _scene_bg_tex
	if ResourceLoader.exists(SCENE_BG_PATH):
		_scene_bg_tex = load(SCENE_BG_PATH) as Texture2D
	if _scene_bg_tex == null:
		return paper_tile()
	return _scene_bg_tex


static func make_background() -> TextureRect:
	var bg := TextureRect.new()
	bg.name = "PaperBg"
	var tex := scene_background_texture()
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if tex == _paper_tex:
		bg.stretch_mode = TextureRect.STRETCH_TILE
		bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		## 森林底图是照片感插画，保留线性过滤；UI 其余部分由根节点统一 NEAREST
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


static func room_background() -> TextureRect:
	## 已弃用：保留函数以免旧调用崩；新底图走 make_background。
	var bg := TextureRect.new()
	bg.name = "RoomBg"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


static func use_pixel_filter(root: Control) -> void:
	## 像素 UI 统一最近邻采样（子节点继承；底图自己覆盖成 LINEAR）。
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func _dither_scrim(height: int, top: bool) -> Texture2D:
	## 上/下压暗条：2×2 拜耳点阵抖动（硬像素），不是渐变。
	var key := "%s:%d" % ["top" if top else "bottom", height]
	if _scrim_tex.has(key):
		return _scrim_tex[key]
	var w := 8
	var h := maxi(height, 8)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bayer := [[0, 2], [3, 1]]
	for y in h:
		var t := float(y) / float(h - 1)
		var density := (1.0 - t) * 0.62 if top else t * 0.62
		for x in w:
			if float(bayer[y % 2][x % 2] + 0.5) / 4.0 < density:
				img.set_pixel(x, y, COL_SHADOW)
	_scrim_tex[key] = ImageTexture.create_from_image(img)
	return _scrim_tex[key]


static func scrim_top(height := 300) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = _dither_scrim(height, true)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_TILE
	rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.set_anchors_preset(Control.PRESET_TOP_WIDE)
	rect.offset_bottom = float(height)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func scrim_bottom(height := 360) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = _dither_scrim(height, false)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_TILE
	rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	rect.offset_top = -float(height)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## —— 像素 9-slice：读 manifest 拼 StyleBoxTexture ——
static func _manifest_data() -> Dictionary:
	if not _manifest.is_empty():
		return _manifest
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if parsed is Dictionary:
		_manifest = parsed
	return _manifest


static func pixel_texture(name: String) -> Texture2D:
	if _tex_cache.has(name):
		return _tex_cache[name]
	var path := "%s%s.png" % [PIXEL_DIR, name]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_tex_cache[name] = tex
	return tex


static func pixel_style(
	name: String, pad_l := -1, pad_t := -1, pad_r := -1, pad_b := -1
) -> StyleBox:
	## 按名字取 9-slice 像素样式；内容边距缺省用贴图切边。
	var key := "%s|%d|%d|%d|%d" % [name, pad_l, pad_t, pad_r, pad_b]
	if _style_cache.has(key):
		return _style_cache[key]
	var sb := _build_pixel_style(name, pad_l, pad_t, pad_r, pad_b)
	_style_cache[key] = sb
	return sb


static func _build_pixel_style(
	name: String, pad_l: int, pad_t: int, pad_r: int, pad_b: int
) -> StyleBox:
	var m: Dictionary = _manifest_data().get(name, {})
	var tex := pixel_texture(name)
	if tex == null or m.is_empty():
		return _fallback_style(name, pad_l, pad_t, pad_r, pad_b)
	var cap: Array = m.get("cap", [8, 8, 8, 8])
	var sh := int(m.get("shadow", 0))
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = float(cap[0])
	sb.texture_margin_top = float(cap[1])
	sb.texture_margin_right = float(int(cap[2]) + sh)
	sb.texture_margin_bottom = float(int(cap[3]) + sh)
	## 投影落在控件矩形右下外侧：本体刚好铺满控件，投影多出 sh px
	sb.expand_margin_left = 0.0
	sb.expand_margin_top = 0.0
	sb.expand_margin_right = float(sh)
	sb.expand_margin_bottom = float(sh)
	sb.content_margin_left = float(int(cap[0]) if pad_l < 0 else pad_l)
	sb.content_margin_top = float(int(cap[1]) if pad_t < 0 else pad_t)
	sb.content_margin_right = float(int(cap[2]) if pad_r < 0 else pad_r)
	sb.content_margin_bottom = float(int(cap[3]) if pad_b < 0 else pad_b)
	sb.set_meta("pixel", name)
	sb.set_meta("pixel_shadow", sh)
	return sb


static func _fallback_style(
	name: String, pad_l: int, pad_t: int, pad_r: int, pad_b: int
) -> StyleBoxFlat:
	## 贴图缺失时的兜底：仍是硬直角平涂块（无圆角、无柔影），不让界面崩。
	var s := StyleBoxFlat.new()
	s.bg_color = COL_PAPER
	s.set_corner_radius_all(0)
	s.set_border_width_all(0)
	s.anti_aliasing = false
	s.content_margin_left = float(maxi(pad_l, 0))
	s.content_margin_top = float(maxi(pad_t, 0))
	s.content_margin_right = float(maxi(pad_r, 0))
	s.content_margin_bottom = float(maxi(pad_b, 0))
	s.set_meta("pixel", name)
	return s


static func _fill_variant(fill: Color) -> String:
	var best := "paper"
	var best_d := INF
	for pair in FILL_VARIANTS:
		var c: Color = pair[0]
		var d := absf(c.r - fill.r) + absf(c.g - fill.g) + absf(c.b - fill.b)
		if d < best_d:
			best_d = d
			best = str(pair[1])
	return best


## —— 面板族（全部无描边：亮面 + 左上内高光 + 右下厚度边 + 硬投影） ——
static func card_style(_alpha := 0.30, _radius := 20, _shadow := true) -> StyleBox:
	return pixel_style("card_shop_normal", 6, 5, 6, 5)


static func paper_style(pad := 10, _alpha := 0.96) -> StyleBox:
	## 弹层大卡（结算 / 暂停 / 退出确认）：亮纸 + 牛皮厚边 + 6px 硬投影。
	return pixel_style("panel_modal", pad, maxi(pad - 2, 0), pad, maxi(pad - 2, 0))


static func sheet_style(pad := 18, _alpha := 0.88) -> StyleBox:
	## 兼容旧名：贴底 sheet 已废弃，统一走木面板。
	return wood_frame_style(pad, 1.0)


static func soft_panel_style(fill: Color, _radius := 16, pad := 10) -> StyleBox:
	## 软面板：透明色 → 空样式（焦点框不乱画底）；其余按最近色归到 9 种胶囊变体。
	if fill.a <= 0.02:
		return StyleBoxEmpty.new()
	return pixel_style("chip_" + _fill_variant(fill), pad, maxi(pad - 2, 1), pad, maxi(pad - 2, 1))


static func wood_frame_style(pad := 16, _alpha := 1.0) -> StyleBox:
	## 厚木面板：商店整屏 / 标题卡 / 带队人卡 / HUD 小牌 / 棋盘底板。
	return pixel_style("panel_wood", pad, maxi(pad - 2, 0), pad, maxi(pad - 2, 0))


static func chip_style(fill: Color) -> StyleBox:
	return pixel_style("chip_" + _fill_variant(fill), 8, 2, 8, 3)


static func mini_chip_style(fill: Color) -> StyleBox:
	## 小号方形签（「?」/ 角标）：同一套胶囊贴图，边距收到 4/2。
	return pixel_style("chip_" + _fill_variant(fill), 4, 2, 4, 2)


static func grabber_style() -> StyleBox:
	return pixel_style("bar_bg", 0, 0, 0, 0)


static func nameplate_style() -> StyleBox:
	## 名字牌：垫在棋子脚下的小纸牌（无描边，靠亮纸 + 硬投影）。
	return pixel_style("nameplate", 4, 1, 4, 2)


static func wood_pad_style(fill_alpha := 0.22, _radius := 8) -> StyleBox:
	## 保留旧签名：亮毡（alpha ≥ 0.30）当占用格，其余当空槽。
	return wood_pad_state_style("occupied" if fill_alpha >= 0.30 else "empty")


static func wood_pad_state_style(state: String) -> StyleBox:
	## 棋盘格状态：empty / occupied / selected / ghost / hit。
	## 选中、受击都靠底色换挡（肚皮底 / 粉底）+ 厚度边换色，不描边。
	var key := "wood_pad_%s" % state
	if not _manifest_data().has(key):
		key = "wood_pad_empty"
	return pixel_style(key, 4, 4, 4, 4)


static func pill_style(fill: Color) -> StyleBox:
	return chip_style(fill)


static func bar_bg_style() -> StyleBox:
	return pixel_style("bar_bg", 0, 0, 0, 0)


static func bar_fill_style(heal := false) -> StyleBox:
	return pixel_style("bar_fill_heal" if heal else "bar_fill", 0, 0, 0, 0)


## —— 按钮：主 CTA 焦糖橙，次按钮纸面；按下投影收窄 + 文字下沉 2px ——
## 字号 / 内边距 / 阴影全部从 UiThemeConfig 取（data/ui/theme.json 改一处全局生效）。
static func font_size(token: String) -> int:
	return UiThemeConfig.font_size(token)


static func space(token: String) -> int:
	return UiThemeConfig.spacing(token)


static func apply_theme_config(root: Control) -> void:
	UiThemeConfig.apply_to(root)


static func set_button_icon(btn: Button, icon_name: String) -> void:
	## 16×16 程序化像素图标；图标名缺失时不加图（退化为短文案按钮，不画方框）。
	var tex := PixelIcons.texture(icon_name)
	if tex == null:
		return
	btn.icon = tex
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", 18)


static func button_styles(kind := "primary") -> Dictionary:
	var primary := kind == "primary"
	var fam := "btn_primary" if primary else "btn_paper"
	var font: Color = COL_PAPER_HI if primary else COL_OUTLINE
	var h := space("lg")
	var v := space("sm")
	var sink := maxi(space("xs") / 2, 1)
	return {
		"normal": pixel_style("%s_normal" % fam, h, v, h, v + sink),
		"hover": pixel_style("%s_hover" % fam, h, v, h, v + sink),
		"pressed": pixel_style("%s_pressed" % fam, h, v + sink, h, v),
		"disabled": pixel_style("%s_disabled" % fam, h, v, h, v + sink),
		"focus": StyleBoxEmpty.new(),
		"_font": font,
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
	btn.add_theme_color_override("font_disabled_color", COL_GREY)
	btn.add_theme_font_size_override("font_size", font_size("body"))
	btn.add_theme_constant_override("h_separation", space("xs"))
	if btn.icon != null:
		for key in [
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"
		]:
			btn.add_theme_color_override(key, font)
		btn.add_theme_color_override("icon_disabled_color", COL_GREY)


## —— 棋子落地投影：2×2 抖动硬椭圆（无模糊、无描边） ——
static func soft_shadow() -> Texture2D:
	if _shadow_tex != null:
		return _shadow_tex
	var tex := pixel_texture("pedestal")
	if tex != null:
		_shadow_tex = tex
		return _shadow_tex
	## 兜底：贴图缺失时现场画一枚抖动椭圆
	var w := 48
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var dx := (x + 0.5 - w * 0.5) / (w * 0.5 - 1.0)
			var dy := (y + 0.5 - h * 0.5) / (h * 0.5 - 1.0)
			if dx * dx + dy * dy <= 1.0 and (x / 2 + y / 2) % 2 == 0:
				img.set_pixel(x, y, COL_SHADOW)
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


static func pedestal() -> Texture2D:
	return soft_shadow()


## —— 浮层窗口：亮纸模态卡 ——
static func floating_panel(_alpha: float = 0.94) -> StyleBox:
	return paper_style(18, 1.0)


## —— 命中星花：像素四角星芒（硬像素） ——
static func hit_spark() -> Texture2D:
	if _spark_tex != null:
		return _spark_tex
	var tex := pixel_texture("hit_spark")
	if tex != null:
		_spark_tex = tex
		return _spark_tex
	## 兜底：贴图缺失时画 24×24 像素十字星
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var dx := absf(x - c)
			var dy := absf(y - c)
			if dx + dy <= 3.5:
				img.set_pixel(x, y, COL_PAPER_HI)
			elif (dx <= 1.0 and dy <= 10.0) or (dy <= 1.0 and dx <= 10.0):
				img.set_pixel(x, y, COL_YELLOW)
	_spark_tex = ImageTexture.create_from_image(img)
	return _spark_tex


static func stars(star: int) -> String:
	return "★".repeat(clampi(star, 1, 3))


## 所有滚动视图的统一入口：隐藏水平/垂直滚动条（不画灰条），但保留滑动本身。
## 新建 ScrollContainer 后调用一次，别再逐处手写 scroll_mode。
static func style_scroll(scroll: ScrollContainer) -> void:
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER


static func ink_text(label: Label, size := -1) -> void:
	if size < 0:
		size = font_size("caption")
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", COL_OUTLINE)
