class_name UiArt
extends RefCounted

## 扁平矢量 UI 皮肤（与 pen.dev 扁平棋子同一设计语言）：
## 纯平色块 + 圆角（半径读 data/ui/theme.json radius）+ 无描边 + 柔和投影（shadow_size/offset/alpha 读 theme.json）。
## 全部样式由代码生成 StyleBoxFlat，不再贴像素 9-slice 贴图；图标的平滑矢量实现见 UiIcons。
## 只做「画」的活，不碰规则。所有尺寸按 720×1560 设计坐标给。

# —— 24 色暖垫主色板（暖纸/焦糖/深棕/叶绿/水青/玫瑰；文字与棋子共用同一套色）——
const COL_OUTLINE := Color("3B2A28")  ## 最深墨：正文 / 重点文字
const COL_SHADOW := Color("241811")  ## 投影色（柔和投影的底色，靠 alpha 衰减）
const COL_WOOD_DK := Color("6A4338")  ## 深木 / 弱文字
const COL_WOOD := Color("B5784E")  ## 木主色 / 栅栏
const COL_WOOD_LT := Color("E8B889")  ## 浅木 / 亮面
const COL_KRAFT := Color("C4A06A")  ## 牛皮纸中调
const COL_PAPER_HI := Color("FFF6E6")  ## 卡面最高光（卡面主色）
const COL_PAPER := Color("F7E8CE")  ## 主纸底
const COL_PAPER_MID := Color("EAD3AE")  ## 纸暗一档（分区底 / 空槽）
const COL_PAPER_DEEP := Color("D1B184")  ## 纸深两档
const COL_PAPER_LINE := Color("E0C79E")  ## 格线 / 纸纹
const COL_BELLY := Color("F6C7B0")  ## 肚皮 / 选中暖底
const COL_PINK_LT := Color("F29AA8")  ## 腮红 / 受击底
const COL_PINK := Color("C85A6A")  ## 深粉：敌方 / 伤害 / 代价
const COL_ROSE_DK := Color("9C3446")  ## 玫瑰暗
const COL_YELLOW := Color("F5D15A")  ## 金币 / 星
const COL_ACCENT := Color("EE8640")  ## 焦糖橙：主 CTA / 选中
const COL_ACCENT_DK := Color("B4561F")  ## 橙暗：CTA 按下底
const COL_ACCENT_LT := Color("F7B065")  ## 橙亮：CTA 悬停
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

const SCENE_BG_PATH := "res://art/ui/forest_bg.jpg"

## —— 扁平样式表：名称 → 底色 / 透明度 / 圆角 token / 投影档（card 主投影、chip 小投影、"" 无） ——
const FLAT_FILLS := {
	"panel_wood": Color("FFF6E6"),
	"panel_modal": Color("FFF6E6"),
	"panel_paper": Color("FFF6E6"),
	"panel_flat": Color("F7E8CE"),
	"panel_frost": Color("241811"),
	"card_shop_normal": Color("FFF6E6"),
	"card_shop_pressed": Color("F7E8CE"),
	"card_shop_disabled": Color("EAD3AE"),
	"card_shop_t2_normal": Color("F6C7B0"),
	"card_shop_t3_normal": Color("F5D15A"),
	"card_selected": Color("F6C7B0"),
	"wood_pad_empty": Color("EAD3AE"),
	"wood_pad_occupied": Color("FFF6E6"),
	"wood_pad_selected": Color("F6C7B0"),
	"wood_pad_ghost": Color("FFF6E6"),
	"wood_pad_hit": Color("F29AA8"),
	"nameplate": Color("FFF6E6"),
	"bar_bg": Color("6A4338"),
	"bar_fill": Color("7DAF5A"),
	"bar_fill_heal": Color("7EC8C4"),
	"chip_paper": Color("FFF6E6"),
	"chip_cream": Color("E8B889"),
	"chip_accent": Color("EE8640"),
	"chip_teal": Color("3A7A8C"),
	"chip_leaf": Color("7DAF5A"),
	"chip_pink": Color("C85A6A"),
	"chip_yellow": Color("F5D15A"),
	"chip_dark": Color("6A4338"),
	"chip_muted": Color("EAD3AE"),
	"btn_primary_normal": Color("EE8640"),
	"btn_primary_hover": Color("F7B065"),
	"btn_primary_pressed": Color("B4561F"),
	"btn_primary_disabled": Color("3B2A28"),
	"btn_paper_normal": Color("F7E8CE"),
	"btn_paper_hover": Color("FFF6E6"),
	"btn_paper_pressed": Color("EAD3AE"),
	"btn_paper_disabled": Color("EAD3AE"),
}
const FLAT_ALPHA := {
	"panel_wood": 0.97,
	"panel_paper": 0.97,
	"panel_flat": 0.88,
	"panel_frost": 0.92,
	"card_shop_disabled": 0.86,
	"wood_pad_empty": 0.62,
	"wood_pad_occupied": 0.92,
	"wood_pad_selected": 0.96,
	"wood_pad_ghost": 0.34,
	"wood_pad_hit": 0.96,
	"nameplate": 0.94,
	"bar_bg": 0.32,
	"chip_paper": 0.94,
	"btn_primary_disabled": 0.55,
	"btn_paper_disabled": 0.80,
}
const FLAT_RADIUS := {
	"panel_wood": "lg",
	"panel_modal": "xl",
	"panel_paper": "lg",
	"panel_flat": "md",
	"panel_frost": "xl",
	"card_shop_normal": "md",
	"card_shop_pressed": "md",
	"card_shop_disabled": "md",
	"card_shop_t2_normal": "md",
	"card_shop_t3_normal": "md",
	"card_selected": "md",
	"wood_pad_empty": "md",
	"wood_pad_occupied": "md",
	"wood_pad_selected": "md",
	"wood_pad_ghost": "md",
	"wood_pad_hit": "md",
	"nameplate": "sm",
	"bar_bg": "xs",
	"bar_fill": "xs",
	"bar_fill_heal": "xs",
	"chip_paper": "pill",
	"chip_cream": "pill",
	"chip_accent": "pill",
	"chip_teal": "pill",
	"chip_leaf": "pill",
	"chip_pink": "pill",
	"chip_yellow": "pill",
	"chip_dark": "pill",
	"chip_muted": "pill",
	"btn_primary_normal": "lg",
	"btn_primary_hover": "lg",
	"btn_primary_pressed": "lg",
	"btn_primary_disabled": "lg",
	"btn_paper_normal": "lg",
	"btn_paper_hover": "lg",
	"btn_paper_pressed": "lg",
	"btn_paper_disabled": "lg",
}
const FLAT_SHADOW := {
	"panel_flat": "chip",
	"btn_primary_disabled": "",
	"card_shop_disabled": "chip",
	"wood_pad_occupied": "chip",
	"wood_pad_selected": "chip",
	"wood_pad_hit": "chip",
	"nameplate": "chip",
	"chip_paper": "chip",
	"chip_cream": "chip",
	"chip_accent": "chip",
	"chip_teal": "chip",
	"chip_leaf": "chip",
	"chip_pink": "chip",
	"chip_yellow": "chip",
	"chip_dark": "chip",
	"chip_muted": "chip",
}
const FLAT_PADS := {
	"panel_wood": [16, 12, 16, 12],
	"panel_modal": [20, 18, 20, 18],
	"panel_paper": [14, 10, 14, 10],
	"panel_flat": [10, 6, 10, 6],
	"card_shop_normal": [6, 6, 6, 6],
	"card_selected": [6, 6, 6, 6],
	"wood_pad_empty": [4, 4, 4, 4],
	"nameplate": [4, 1, 4, 2],
	"chip_paper": [8, 2, 8, 3],
	"btn_primary_normal": [16, 8, 16, 10],
}

static var _paper_tex: Texture2D
static var _scene_bg_tex: Texture2D
static var _shadow_tex: Texture2D
static var _spark_tex: Texture2D
static var _style_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


## —— 背景：素纸（缺场景底图时的兜底） ——
static func paper_tile() -> Texture2D:
	if _paper_tex != null:
		return _paper_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	img.fill(COL_PAPER)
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


## —— 扁平样式：按名字取 StyleBoxFlat（圆角 + 无描边 + 柔和投影），内容边距缺省用族默认 ——
static func flat_style(
	name: String, pad_l := -1, pad_t := -1, pad_r := -1, pad_b := -1
) -> StyleBox:
	var key := "%s|%d|%d|%d|%d|%s" % [name, pad_l, pad_t, pad_r, pad_b, _theme_sig()]
	if _style_cache.has(key):
		return _style_cache[key]
	var sb := _build_flat(name, pad_l, pad_t, pad_r, pad_b)
	_style_cache[key] = sb
	return sb


static func _theme_sig() -> String:
	## 圆角 / 投影跟随 theme.json：主题值一变，样式缓存键就变。
	return (
		"%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"
		% [
			UiThemeConfig.radius("xs"),
			UiThemeConfig.radius("sm"),
			UiThemeConfig.radius("md"),
			UiThemeConfig.radius("lg"),
			UiThemeConfig.radius("xl"),
			UiThemeConfig.radius("pill"),
			UiThemeConfig.shadow_blur(),
			UiThemeConfig.shadow_offset_y(),
			UiThemeConfig.shadow_alpha() * 100.0,
			UiThemeConfig.shadow_small_blur(),
			UiThemeConfig.shadow_small_alpha() * 100.0,
		]
	)


static func _flat_spec(name: String) -> Dictionary:
	## 解析样式名：显式表项直接用；"*_hover" 自动提亮一档（卡面悬停）。
	var base := name
	var fill: Color
	if FLAT_FILLS.has(name):
		fill = FLAT_FILLS[name]
	else:
		var hover := name.ends_with("_hover")
		if hover:
			base = name.trim_suffix("_hover") + "_normal"
		if not FLAT_FILLS.has(base):
			push_warning("UiArt: 未知扁平样式 %s，回退 panel_paper" % name)
			base = "panel_paper"
			fill = FLAT_FILLS[base]
		else:
			fill = FLAT_FILLS[base]
			if hover:
				fill = fill.lightened(0.07)
	var alpha := float(FLAT_ALPHA.get(name, FLAT_ALPHA.get(base, 1.0)))
	return {
		"fill": Color(fill, alpha),
		"radius": str(FLAT_RADIUS.get(base, "md")),
		"shadow": str(FLAT_SHADOW.get(base, "card")),
		"pressed": name.ends_with("_pressed"),
	}


static func _build_flat(
	name: String, pad_l: int, pad_t: int, pad_r: int, pad_b: int
) -> StyleBoxFlat:
	var spec := _flat_spec(name)
	var sb := StyleBoxFlat.new()
	sb.bg_color = spec["fill"]
	sb.set_corner_radius_all(UiThemeConfig.radius(str(spec["radius"])))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	var tier := str(spec["shadow"])
	if tier == "card":
		sb.shadow_color = Color(COL_SHADOW, UiThemeConfig.shadow_alpha())
		sb.shadow_size = UiThemeConfig.shadow_blur()
		sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y()))
	elif tier == "chip":
		sb.shadow_color = Color(COL_SHADOW, UiThemeConfig.shadow_small_alpha())
		sb.shadow_size = UiThemeConfig.shadow_small_blur()
		sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y() / 2))
	if bool(spec["pressed"]):
		## 按下：投影收小贴地，配合内容边距下沉 2px（见 button_styles）
		sb.shadow_size = maxi(sb.shadow_size - 4, 1)
		sb.shadow_offset = Vector2.ZERO
	var pads: Array = FLAT_PADS.get(name, [4, 4, 4, 4])
	sb.content_margin_left = float(pads[0] if pad_l < 0 else pad_l)
	sb.content_margin_top = float(pads[1] if pad_t < 0 else pad_t)
	sb.content_margin_right = float(pads[2] if pad_r < 0 else pad_r)
	sb.content_margin_bottom = float(pads[3] if pad_b < 0 else pad_b)
	sb.set_meta("flat", name)
	sb.set_meta("flat_shadow", tier)
	return sb


static func _with_alpha(base_name: String, pad: int, alpha: float, key: String) -> StyleBox:
	## 模态卡 / 主面板按调用方给的 alpha 调底色（同一套圆角与柔影，缓存按 alpha 分档）。
	var a := clampf(alpha, 0.5, 1.0)
	var cache_key := "%s|%d|%.2f|%s" % [key, pad, a, _theme_sig()]
	if _style_cache.has(cache_key):
		return _style_cache[cache_key]
	var base := flat_style(base_name, pad, maxi(pad - 2, 0), pad, maxi(pad - 2, 0)) as StyleBoxFlat
	var sb := base.duplicate() as StyleBoxFlat
	sb.bg_color = Color(sb.bg_color, a)
	sb.set_meta("flat_alpha", a)
	_style_cache[cache_key] = sb
	return sb


## —— 面板族（全部无描边：纯平色块 + 圆角 + 柔和投影） ——
static func card_style(_alpha := 0.30, _radius := 0, _shadow := true) -> StyleBox:
	return flat_style("card_shop_normal", 6, 5, 6, 5)


static func paper_style(pad := 10, alpha := 0.96) -> StyleBox:
	## 弹层大卡（结算 / 暂停 / 退出确认 / 技能面板）：亮卡面 + 大圆角 + 柔和投影。
	return _with_alpha("panel_modal", pad, alpha, "modal")


static func sheet_style(pad := 18, alpha := 0.88) -> StyleBox:
	## 兼容旧名：贴底 sheet 已废弃，统一走主面板。
	return wood_frame_style(pad, alpha)


static func soft_panel_style(fill: Color, radius := 0, pad := 10) -> StyleBox:
	## 软面板：透明色 → 空样式（焦点框不乱画底）；其余按给定色直接生成圆角小块。
	if fill.a <= 0.02:
		return StyleBoxEmpty.new()
	var r := radius if radius > 0 else UiThemeConfig.radius("md")
	var cache_key := "soft|%s|%d|%d|%s" % [fill.to_html(true), r, pad, _theme_sig()]
	if _style_cache.has(cache_key):
		return _style_cache[cache_key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(r)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.shadow_color = Color(COL_SHADOW, UiThemeConfig.shadow_small_alpha())
	sb.shadow_size = UiThemeConfig.shadow_small_blur()
	sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y() / 2))
	sb.content_margin_left = float(pad)
	sb.content_margin_top = float(maxi(pad / 2, 1))
	sb.content_margin_right = float(pad)
	sb.content_margin_bottom = float(maxi(pad / 2, 1) + 1)
	sb.set_meta("flat", "soft_panel")
	sb.set_meta("flat_shadow", "chip")
	_style_cache[cache_key] = sb
	return sb


static func wood_frame_style(pad := 16, alpha := 1.0) -> StyleBox:
	## 主面板（商店卡片外框 / 标题卡 / 带队人卡 / HUD 小牌 / 棋盘底板）：亮卡面 + 大圆角 + 柔影。
	return _with_alpha("panel_wood", pad, alpha, "frame")


static func frost_style(pad := 0, alpha := 0.92) -> StyleBox:
	## 深色磨砂容器（商店整屏浮层 / 上阵备战席 + 动作塢 / 战斗底栏共用）：
	## 暖墨底遮住背后木屋小路，浅纸字才有稳定对比；圆角 + 柔影、无描边。
	return _with_alpha("panel_frost", pad, alpha, "frost")


static func _pill(fill: Color, radius_token: String, pads: Array, key: String) -> StyleBox:
	var cache_key := "%s|%s|%s" % [key, fill.to_html(true), _theme_sig()]
	if _style_cache.has(cache_key):
		return _style_cache[cache_key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(UiThemeConfig.radius(radius_token))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.shadow_color = Color(COL_SHADOW, UiThemeConfig.shadow_small_alpha())
	sb.shadow_size = UiThemeConfig.shadow_small_blur()
	sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y() / 2))
	sb.content_margin_left = float(pads[0])
	sb.content_margin_top = float(pads[1])
	sb.content_margin_right = float(pads[2])
	sb.content_margin_bottom = float(pads[3])
	sb.set_meta("flat", key)
	sb.set_meta("flat_shadow", "chip")
	_style_cache[cache_key] = sb
	return sb


static func chip_style(fill: Color) -> StyleBox:
	## 胶囊小签：全圆角，内边距跟 spacing token 走。
	var h := space("sm")
	var v := maxi(space("xs") / 2, 1)
	return _pill(fill, "pill", [h, v, h, v + 1], "chip")


static func mini_chip_style(fill: Color) -> StyleBox:
	## 小号圆角方签（「?」/ 角标）：小圆角，不是圆徽章；上下不留空，避免按钮行高把方签撑高。
	var p := space("xs")
	return _pill(fill, "sm", [p, 0, p, 0], "mini_chip")


static func grabber_style() -> StyleBox:
	## 底部抓条（旧组件兼容）：一条淡纸色胶囊。
	return _pill(Color(COL_PAPER_MID, 0.85), "pill", [0, 2, 0, 2], "grabber")


static func nameplate_style() -> StyleBox:
	## 名字牌：垫在棋子脚下的小纸牌（无描边，圆角 + 小柔影）。
	return flat_style("nameplate", 4, 1, 4, 2)


static func bench_tag_style() -> StyleBox:
	## 备战席棋子名标签：半透明深色小药丸（alpha 0.55、圆角 radius.sm=8、无描边）。
	## 亮奶白字压在药丸上，对最浅草窝 #FFF6E6 的合成底对比度仍 ≥ 4.5:1。
	var cache_key := "bench_tag|%s" % _theme_sig()
	if _style_cache.has(cache_key):
		return _style_cache[cache_key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.set_corner_radius_all(UiThemeConfig.radius("sm"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 0.0
	sb.content_margin_top = 1.0
	sb.content_margin_right = 0.0
	sb.content_margin_bottom = 1.0
	sb.set_meta("flat", "bench_tag")
	_style_cache[cache_key] = sb
	return sb


static func wood_pad_style(fill_alpha := 0.22, _radius := 8) -> StyleBox:
	## 保留旧签名：亮毡（alpha ≥ 0.30）当占用格，其余当空槽。
	return wood_pad_state_style("occupied" if fill_alpha >= 0.30 else "empty")


static func wood_pad_state_style(state: String) -> StyleBox:
	## 棋盘 / 名单格状态：empty / occupied / selected / ghost / hit。
	## 状态靠底色明度 + 柔影换挡，不描边、不换描边色。
	var key := "wood_pad_%s" % state
	if not FLAT_FILLS.has(key):
		key = "wood_pad_empty"
	return flat_style(key, 4, 4, 4, 4)


static func pill_style(fill: Color) -> StyleBox:
	return _pill(fill, "pill", [space("sm"), 2, space("sm"), 3], "pill")


static func bar_bg_style() -> StyleBox:
	return flat_style("bar_bg", 0, 0, 0, 0)


static func bar_fill_style(heal := false) -> StyleBox:
	return flat_style("bar_fill_heal" if heal else "bar_fill", 0, 0, 0, 0)


## —— 按钮：主 CTA 焦糖橙实心，次按钮纸面，文字按钮无底；按下投影收小 + 文字下沉 ——
## 字号 / 内边距 / 圆角 / 阴影全部从 UiThemeConfig 取（data/ui/theme.json 改一处全局生效）。
static func font_size(token: String) -> int:
	return UiThemeConfig.font_size(token)


static func space(token: String) -> int:
	return UiThemeConfig.spacing(token)


static func apply_theme_config(root: Control) -> void:
	UiThemeConfig.apply_to(root)


static func set_button_icon(btn: Button, icon_name: String) -> void:
	## 平滑矢量图标；图标名缺失时不加图（退化为短文案按钮，不画方框）。
	var tex := UiIcons.texture(icon_name)
	if tex == null:
		return
	btn.icon = tex
	btn.expand_icon = false
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.add_theme_constant_override("icon_max_width", 20)


static func button_styles(kind := "primary") -> Dictionary:
	if kind == "ghost" or kind == "text":
		return _text_button_styles(false)
	if kind == "ghost_light" or kind == "text_light":
		## 深色磨砂容器上的文字按钮：透明底 + 浅纸字，只悬停垫一层淡纸光。
		return _text_button_styles(true)
	var primary := kind == "primary"
	var fam := "btn_primary" if primary else "btn_paper"
	var font: Color = COL_PAPER_HI if primary else COL_OUTLINE
	var h := space("lg")
	var v := space("sm")
	var sink := maxi(space("xs") / 2, 1)
	var disabled_font: Color = Color(COL_PAPER_HI, 0.55) if primary else Color(COL_WOOD_DK, 0.62)
	return {
		"normal": flat_style("%s_normal" % fam, h, v, h, v + sink),
		"hover": flat_style("%s_hover" % fam, h, v, h, v + sink),
		"pressed": flat_style("%s_pressed" % fam, h, v + sink, h, v),
		"disabled": flat_style("%s_disabled" % fam, h, v, h, v + sink),
		"focus": StyleBoxEmpty.new(),
		"_font": font,
		"_disabled_font": disabled_font,
	}


static func _text_button_styles(on_dark := false) -> Dictionary:
	## 第三档：文字按钮（只悬停/按下时垫一层极淡底，不抢主 CTA）。
	var h := space("lg")
	var v := space("sm")
	var font: Color = Color(COL_PAPER_HI, 0.94) if on_dark else COL_OUTLINE
	var hover: Color = Color(COL_PAPER_HI, 0.14) if on_dark else Color(COL_INK, 0.08)
	var pressed: Color = Color(COL_PAPER_HI, 0.24) if on_dark else Color(COL_INK, 0.14)
	var disabled_font: Color = Color(COL_PAPER_HI, 0.55) if on_dark else Color(COL_INK, 0.45)
	return {
		"normal": _text_button_style(Color(0, 0, 0, 0), h, v, h, v),
		"hover": _text_button_style(hover, h, v, h, v),
		"pressed": _text_button_style(pressed, h, v, h, v),
		"disabled": _text_button_style(Color(0, 0, 0, 0), h, v, h, v),
		"focus": StyleBoxEmpty.new(),
		"_font": font,
		"_disabled_font": disabled_font,
	}


static func _text_button_style(fill: Color, l: int, t: int, r: int, b: int) -> StyleBox:
	var key := "text_btn|%s|%d|%d|%d|%d|%s" % [fill.to_html(true), l, t, r, b, _theme_sig()]
	if _style_cache.has(key):
		return _style_cache[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(UiThemeConfig.radius("lg"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = float(l)
	sb.content_margin_top = float(t)
	sb.content_margin_right = float(r)
	sb.content_margin_bottom = float(b)
	sb.set_meta("flat", "btn_text")
	sb.set_meta("flat_shadow", "")
	_style_cache[key] = sb
	return sb


static func style_button(btn: Button, kind := "primary") -> void:
	var st := button_styles(kind)
	var font: Color = st["_font"]
	for key in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(key, st[key])
	btn.add_theme_color_override("font_color", font)
	btn.add_theme_color_override("font_hover_color", font)
	btn.add_theme_color_override("font_pressed_color", font)
	btn.add_theme_color_override("font_focus_color", font)
	btn.add_theme_color_override("font_disabled_color", st["_disabled_font"])
	btn.add_theme_font_size_override("font_size", font_size("body"))
	btn.add_theme_constant_override("h_separation", space("xs"))
	if btn.icon != null:
		for key in [
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"
		]:
			btn.add_theme_color_override(key, font)
		btn.add_theme_color_override("icon_disabled_color", st["_disabled_font"])


## —— 脚下 / 草墩柔和投影：径向平滑衰减的椭圆（无点阵、无硬边）。贴图配色 #241811，alpha 峰值 0.42 ——
static func soft_shadow() -> Texture2D:
	if _shadow_tex != null:
		return _shadow_tex
	var w := 64
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var dx := (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var dy := (float(y) + 0.5) / float(h) * 2.0 - 1.0
			var d := sqrt(dx * dx + dy * dy)
			var t := clampf((1.0 - d) / 0.38, 0.0, 1.0)
			var falloff := t * t * (3.0 - 2.0 * t)
			img.set_pixel(x, y, Color(COL_SHADOW, falloff * 0.42))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


static func pedestal() -> Texture2D:
	return soft_shadow()


## —— 浮层窗口：亮卡模态 ——
static func floating_panel(alpha: float = 0.94) -> StyleBox:
	return paper_style(18, alpha)


## —— 命中星花：平滑四角星（外圈暖黄、芯亮纸色），解析抗锯齿 ——
static func hit_spark() -> Texture2D:
	if _spark_tex != null:
		return _spark_tex
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var step := 2.0 / float(n)
	for y in n:
		for x in n:
			var px := (float(x) + 0.5) * step - 1.0
			var py := (float(y) + 0.5) * step - 1.0
			var d := _spark_sdf(Vector2(px, py))
			var cov := clampf(0.5 - d / (step * 2.2), 0.0, 1.0)
			if cov <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var core := clampf(0.5 + (d + 0.17) / (step * 2.2), 0.0, 1.0)
			var col := COL_YELLOW.lerp(COL_PAPER_HI, core)
			img.set_pixel(x, y, Color(col, cov))
	img.generate_mipmaps()
	_spark_tex = ImageTexture.create_from_image(img)
	return _spark_tex


static func _spark_sdf(p: Vector2) -> float:
	## 四角星 = 一横一竖两枚细菱形取并集。
	var ax := absf(p.x)
	var ay := absf(p.y)
	var arm := 0.86
	var thin := 0.20
	var d1 := (ax / arm + ay / thin - 1.0) * thin
	var d2 := (ax / thin + ay / arm - 1.0) * thin
	return minf(d1, d2)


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
