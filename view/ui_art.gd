class_name UiArt
extends RefCounted

## 扁平矢量 UI 皮肤（纯平色块 + 圆角 + 无描边 + 柔和投影，值读 data/ui/theme.json）；
## 样式族在 UiArtStyles（同名 static 薄委托），色板/样式表/贴图/文本小件在各自模块。

# —— 24 色暖垫主色板 + 9 兼容旧名：真值在 UiPalette（纯 const 数据），这里保留同名 const 别名 ——
const COL_OUTLINE := UiPalette.COL_OUTLINE
const COL_SHADOW := UiPalette.COL_SHADOW
const COL_WOOD_DK := UiPalette.COL_WOOD_DK
const COL_WOOD := UiPalette.COL_WOOD
const COL_WOOD_LT := UiPalette.COL_WOOD_LT
const COL_KRAFT := UiPalette.COL_KRAFT
const COL_PAPER_HI := UiPalette.COL_PAPER_HI
const COL_PAPER := UiPalette.COL_PAPER
const COL_PAPER_MID := UiPalette.COL_PAPER_MID
const COL_PAPER_DEEP := UiPalette.COL_PAPER_DEEP
const COL_PAPER_LINE := UiPalette.COL_PAPER_LINE
const COL_BELLY := UiPalette.COL_BELLY
const COL_PINK_LT := UiPalette.COL_PINK_LT
const COL_PINK := UiPalette.COL_PINK
const COL_ROSE_DK := UiPalette.COL_ROSE_DK
const COL_YELLOW := UiPalette.COL_YELLOW
const COL_ACCENT := UiPalette.COL_ACCENT
const COL_ACCENT_DK := UiPalette.COL_ACCENT_DK
const COL_ACCENT_LT := UiPalette.COL_ACCENT_LT
const COL_LEAF := UiPalette.COL_LEAF
const COL_LEAF_DK := UiPalette.COL_LEAF_DK
const COL_TEAL_LT := UiPalette.COL_TEAL_LT
const COL_TEAL_DK := UiPalette.COL_TEAL_DK
const COL_GREY := UiPalette.COL_GREY
const COL_INK := UiPalette.COL_INK
const COL_WOOD_DARK := UiPalette.COL_WOOD_DARK
const COL_CREAM := UiPalette.COL_CREAM
const COL_CARD := UiPalette.COL_CARD
const COL_PAPER_DEEP_OLD := UiPalette.COL_PAPER_DEEP_OLD
const COL_LINE := UiPalette.COL_LINE
const COL_SURFACE := UiPalette.COL_SURFACE
const COL_TEAL := UiPalette.COL_TEAL
const COL_BASE_RIM := UiPalette.COL_BASE_RIM

const SCENE_BG_PATH := UiArtTextures.SCENE_BG_PATH

## —— 扁平样式表（数据与纯解析在 UiArtFlatTable，这里保留同名 const 别名） ——
const FLAT_FILLS := UiArtFlatTable.FLAT_FILLS
const FLAT_ALPHA := UiArtFlatTable.FLAT_ALPHA
const FLAT_RADIUS := UiArtFlatTable.FLAT_RADIUS
const FLAT_SHADOW := UiArtFlatTable.FLAT_SHADOW
const FLAT_PADS := UiArtFlatTable.FLAT_PADS


## —— 背景：素纸（缺场景底图时的兜底） ——
static func paper_tile() -> Texture2D:
	return UiArtTextures.paper_tile()


static func scene_background_texture() -> Texture2D:
	return UiArtTextures.scene_background_texture()


static func make_background() -> TextureRect:
	var bg := TextureRect.new()
	bg.name = "PaperBg"
	var tex := scene_background_texture()
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if tex == paper_tile():
		bg.stretch_mode = TextureRect.STRETCH_TILE
		bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	else:
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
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


static func use_flat_filter(root: Control) -> void:
	## 扁平矢量 UI 统一线性采样（边角平滑，不再用像素最近邻）。
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


static func _theme_sig() -> String:
	return UiThemeConfig.theme_sig()


static func _flat_spec(name: String) -> Dictionary:
	return UiArtFlatTable.flat_spec(name)


## —— 扁平样式族：真值与构建在 UiArtStyles（缓存随之迁出），这里只留同名 static 薄委托 ——
static func flat_style(
	name: String, pad_l := -1, pad_t := -1, pad_r := -1, pad_b := -1
) -> StyleBox:
	return UiArtStyles.flat_style(name, pad_l, pad_t, pad_r, pad_b)


static func _build_flat(
	name: String, pad_l: int, pad_t: int, pad_r: int, pad_b: int
) -> StyleBoxFlat:
	return UiArtStyles._build_flat(name, pad_l, pad_t, pad_r, pad_b)


static func _with_alpha(base_name: String, pad: int, alpha: float, key: String) -> StyleBox:
	return UiArtStyles._with_alpha(base_name, pad, alpha, key)


static func card_style(_alpha := 0.30, _radius := 0, _shadow := true) -> StyleBox:
	return UiArtStyles.card_style(_alpha, _radius, _shadow)


static func paper_style(pad := 10, alpha := 0.96) -> StyleBox:
	return UiArtStyles.paper_style(pad, alpha)


static func sheet_style(pad := 18, alpha := 0.88) -> StyleBox:
	return UiArtStyles.sheet_style(pad, alpha)


static func soft_panel_style(fill: Color, radius := 0, pad := 10) -> StyleBox:
	return UiArtStyles.soft_panel_style(fill, radius, pad)


static func wood_frame_style(pad := 16, alpha := 1.0) -> StyleBox:
	return UiArtStyles.wood_frame_style(pad, alpha)


static func frost_style(pad := 0, alpha := 0.92) -> StyleBox:
	return UiArtStyles.frost_style(pad, alpha)


static func _pill(fill: Color, radius_token: String, pads: Array, key: String) -> StyleBox:
	return UiArtStyles._pill(fill, radius_token, pads, key)


static func chip_style(fill: Color) -> StyleBox:
	return UiArtStyles.chip_style(fill)


static func mini_chip_style(fill: Color) -> StyleBox:
	return UiArtStyles.mini_chip_style(fill)


static func grabber_style() -> StyleBox:
	return UiArtStyles.grabber_style()


static func nameplate_style() -> StyleBox:
	return UiArtStyles.nameplate_style()


static func bench_tag_style() -> StyleBox:
	return UiArtStyles.bench_tag_style()


static func wood_pad_style(fill_alpha := 0.22, _radius := 8) -> StyleBox:
	return UiArtStyles.wood_pad_style(fill_alpha, _radius)


static func wood_pad_state_style(state: String) -> StyleBox:
	return UiArtStyles.wood_pad_state_style(state)


static func pill_style(fill: Color) -> StyleBox:
	return UiArtStyles.pill_style(fill)


static func bar_bg_style() -> StyleBox:
	return UiArtStyles.bar_bg_style()


static func bar_fill_style(heal := false) -> StyleBox:
	return UiArtStyles.bar_fill_style(heal)


static func button_styles(kind := "primary") -> Dictionary:
	return UiArtStyles.button_styles(kind)


static func _text_button_styles(on_dark := false) -> Dictionary:
	return UiArtStyles._text_button_styles(on_dark)


static func _text_button_style(fill: Color, l: int, t: int, r: int, b: int) -> StyleBox:
	return UiArtStyles._text_button_style(fill, l, t, r, b)


static func style_button(btn: Button, kind := "primary") -> void:
	UiArtStyles.style_button(btn, kind)


static func floating_panel(alpha: float = 0.94) -> StyleBox:
	return UiArtStyles.floating_panel(alpha)


static func font_size(token: String) -> int:
	return UiThemeConfig.font_size(token)


static func space(token: String) -> int:
	return UiThemeConfig.spacing(token)


static func apply_theme_config(root: Control) -> void:
	UiThemeConfig.apply_to(root)


static func set_button_icon(btn: Button, icon_name: String) -> void:
	## 平滑矢量图标（实现在 UiIcons.set_button_icon）：图标名缺失时不加图，退化为短文案按钮。
	UiIcons.set_button_icon(btn, icon_name)


## —— 脚下 / 草墩柔和投影：贴图生成在 UiArtTextures ——
static func soft_shadow() -> Texture2D:
	return UiArtTextures.soft_shadow()


static func pedestal() -> Texture2D:
	return UiArtTextures.pedestal()


## —— 命中星花：平滑四角星（外圈暖黄、芯亮纸色），贴图生成在 UiArtTextures ——
static func hit_spark() -> Texture2D:
	return UiArtTextures.hit_spark()


static func _spark_sdf(p: Vector2) -> float:
	return UiArtTextures._spark_sdf(p)


static func stars(star: int) -> String:
	return UiArtText.stars(star)


static func style_scroll(scroll: ScrollContainer) -> void:
	UiArtText.style_scroll(scroll)


static func ink_text(label: Label, size := -1) -> void:
	UiArtText.ink_text(label, size)
