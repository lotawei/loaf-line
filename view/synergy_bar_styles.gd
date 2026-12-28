class_name SynergyBarStyles
extends RefCounted

## 羁绊顶条的静态样式 / 标签 helper（从 view/synergy_bar_parts.gd 原样迁出，
## 行为 / 配色 / 字号 / 圆角 / 无描边 / 投影 / 行高逐字不变）。
## 全 static：入参只有节点（不要求入树）/ 数值 / 颜色 / 文案 / 布尔，
## 不触碰宿主字段、不反向引用 SynergyBarParts / SynergyBar（避免 class_name 循环）。
## SynergyBarParts 保留 8 个同名 static 薄委托与 CHIP_HEIGHT / DETAIL_WIDTH 别名，调用路径不变。

const CHIP_HEIGHT := 28.0
const DETAIL_WIDTH := 448.0


static func style_near_tag(tag: Label) -> void:
	## 「差1」实心焦糖橙小胶囊 + 深墨字（对比 ≥ 4.5:1），淡底 chip 上也能一眼看到。
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tag.add_theme_color_override("font_color", UiArt.COL_INK)
	tag.add_theme_stylebox_override("normal", near_tag_style())
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func small_label(text: String, ink_alpha: float) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, ink_alpha))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func wrap_label(text: String, token: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = DETAIL_WIDTH - 40.0
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size(token))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func bar_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER, 0.90)
	sb.set_corner_radius_all(UiThemeConfig.radius("md"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.shadow_color = Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_small_alpha())
	sb.shadow_size = UiThemeConfig.shadow_small_blur()
	sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y() / 2))
	return sb


static func chip_style(active: bool, hover: bool) -> StyleBoxFlat:
	## 已激活 = 实心深木底（不透明）+ 亮纸字 + 亮黄「✓档位」，一眼看出凑成了；
	## 差 1 = 低饱和半透明纸白淡底，靠实心橙色「差1」小胶囊提醒还差一只。
	## 两种都无描边，靠底色明度 / 饱和度拉开差距（沿用既有圆角 = 胶囊）。
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = UiArt.COL_WOOD_DK.lightened(0.10) if hover else UiArt.COL_WOOD_DK
	else:
		sb.bg_color = Color(UiArt.COL_PAPER_HI, 0.70 if hover else 0.46)
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 7.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	if active:
		sb.shadow_color = Color(UiArt.COL_SHADOW, 0.20)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(0.0, 1.0)
	return sb


static func near_tag_style() -> StyleBoxFlat:
	## 「差1」：实心焦糖橙小胶囊（和主 CTA 同色），深墨字对比 ≥ 4.5:1。
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_ACCENT
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	return sb


static func more_style(hover: bool) -> StyleBoxFlat:
	## 「+N」展开按钮：实心焦糖橙小胶囊（可点），深墨字对比 ≥ 4.5:1。
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_ACCENT_LT if hover else UiArt.COL_ACCENT
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 2.0
	return sb


static func banner_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER_HI, 0.97)
	sb.set_corner_radius_all(UiThemeConfig.radius("xl"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 14.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	sb.shadow_color = Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_alpha())
	sb.shadow_size = UiThemeConfig.shadow_blur()
	sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y()))
	return sb
