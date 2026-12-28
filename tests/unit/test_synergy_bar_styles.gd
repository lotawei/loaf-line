extends GutTest

## view/synergy_bar_styles.gd（从 view/synergy_bar_parts.gd 原样迁出的静态样式 / 标签 helper）直测
## + SynergyBarParts / SynergyBar 薄委托 / 常量别名 / 源码契约。配色 / 字号 / 圆角 / 无描边 / 投影逐字不变。

const STYLES_SRC := "res://view/synergy_bar_styles.gd"
const PARTS_SRC := "res://view/synergy_bar_parts.gd"
const BAR_SRC := "res://view/synergy_bar.gd"


func _sb_props(sb: StyleBoxFlat) -> Dictionary:
	return {
		"bg": sb.bg_color.to_html(true),
		"radius": sb.corner_radius_top_left,
		"border":
		sb.border_width_left + sb.border_width_top + sb.border_width_right + sb.border_width_bottom,
		"margin_l": sb.content_margin_left,
		"margin_r": sb.content_margin_right,
		"margin_t": sb.content_margin_top,
		"margin_b": sb.content_margin_bottom,
		"shadow_color": sb.shadow_color.to_html(true),
		"shadow_size": sb.shadow_size,
		"shadow_offset": "%.1f,%.1f" % [sb.shadow_offset.x, sb.shadow_offset.y],
		"anti": sb.anti_aliasing,
	}


func test_source_contract_thin_delegates_and_line_locks() -> void:
	var styles_src := FileAccess.get_file_as_string(STYLES_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	var bar_src := FileAccess.get_file_as_string(BAR_SRC)
	assert_ne(styles_src, "", "读到 synergy_bar_styles.gd")
	assert_ne(parts_src, "", "读到 synergy_bar_parts.gd")
	assert_ne(bar_src, "", "读到 synergy_bar.gd")
	assert_ne(styles_src.find("class_name SynergyBarStyles"), -1)
	# helper 全 static + 不反向引用宿主 / Parts（避免 class_name 循环）
	var re := RegEx.new()
	re.compile("(?m)^func ")
	assert_null(re.search(styles_src), "helper 全 static（没有非 static func）")
	re.compile("(:\\s*SynergyBarParts\\b|->\\s*SynergyBarParts\\b|\\bSynergyBarParts\\.)")
	assert_null(re.search(styles_src), "helper 不反向引用 SynergyBarParts")
	re.compile("(:\\s*SynergyBar\\b|->\\s*SynergyBar\\b|\\bSynergyBar\\.)")
	assert_null(re.search(styles_src), "helper 不反向引用 SynergyBar")
	var static_count := 0
	for line in styles_src.split("\n"):
		if str(line).begins_with("static func "):
			static_count += 1
	assert_true(static_count >= 8, "helper 承接 8 个 static 入口（实际 %d）" % static_count)
	# SynergyBarParts 保留 8 个同名薄委托
	for needle in [
		"SynergyBarStyles.style_near_tag(tag)",
		"SynergyBarStyles.small_label(text, ink_alpha)",
		"SynergyBarStyles.wrap_label(text, token, color)",
		"SynergyBarStyles.bar_style()",
		"SynergyBarStyles.chip_style(active, hover)",
		"SynergyBarStyles.near_tag_style()",
		"SynergyBarStyles.more_style(hover)",
		"SynergyBarStyles.banner_style()",
	]:
		assert_ne(parts_src.find(needle), -1, "SynergyBarParts 薄委托：%s" % needle)
	# 真值迁 helper、Parts 留 const 别名（SynergyBar 再别名不变）
	assert_ne(styles_src.find("const CHIP_HEIGHT := 28.0"), -1, "CHIP_HEIGHT 真值在 helper")
	assert_ne(styles_src.find("const DETAIL_WIDTH := 448.0"), -1, "DETAIL_WIDTH 真值在 helper")
	assert_ne(parts_src.find("const CHIP_HEIGHT := SynergyBarStyles.CHIP_HEIGHT"), -1)
	assert_ne(parts_src.find("const DETAIL_WIDTH := SynergyBarStyles.DETAIL_WIDTH"), -1)
	assert_ne(bar_src.find("const CHIP_HEIGHT := SynergyBarParts.CHIP_HEIGHT"), -1)
	assert_ne(bar_src.find("const DETAIL_WIDTH := SynergyBarParts.DETAIL_WIDTH"), -1)
	# 样式体已全部迁出 Parts
	for gone in ["StyleBoxFlat.new()", "lightened(0.10)", "COL_WOOD_DK", "content_margin_left"]:
		assert_eq(parts_src.find(gone), -1, "样式体已迁出 Parts：%s" % gone)
	var parts_lines := parts_src.split("\n").size()
	var styles_lines := styles_src.split("\n").size()
	# 保留 8 薄委托 × gdformat 4 行 + 既有 241 行构建块 ≈ 273 行下限（原估 ≤240 不可达）
	assert_true(parts_lines <= 280, "synergy_bar_parts.gd ≤280 行（实际 %d）" % parts_lines)
	assert_true(styles_lines <= 150, "synergy_bar_styles.gd ≤150 行（实际 %d）" % styles_lines)
	assert_true(parts_lines > 200, "构建块仍在 Parts（实际 %d 行）" % parts_lines)


func test_box_style_baselines() -> void:
	assert_eq(SynergyBarStyles.CHIP_HEIGHT, 28.0)
	assert_eq(SynergyBarStyles.DETAIL_WIDTH, 448.0)
	var bar := _sb_props(SynergyBarStyles.bar_style())
	assert_eq(bar.bg, Color(UiArt.COL_PAPER, 0.90).to_html(true))
	assert_eq(int(bar.radius), UiThemeConfig.radius("md"))
	assert_eq(int(bar.border), 0, "顶条无描边")
	assert_true(bool(bar.anti))
	assert_eq(float(bar.margin_l), 8.0)
	assert_eq(float(bar.margin_r), 8.0)
	assert_eq(float(bar.margin_t), 3.0)
	assert_eq(float(bar.margin_b), 3.0)
	assert_eq(
		str(bar.shadow_color),
		Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_small_alpha()).to_html(true)
	)
	assert_eq(int(bar.shadow_size), UiThemeConfig.shadow_small_blur())
	assert_eq(str(bar.shadow_offset), "0.0,%.1f" % float(UiThemeConfig.shadow_offset_y() / 2))

	var near := _sb_props(SynergyBarStyles.near_tag_style())
	assert_eq(near.bg, UiArt.COL_ACCENT.to_html(true))
	assert_eq(int(near.radius), int(SynergyBarStyles.CHIP_HEIGHT * 0.5))
	assert_eq(int(near.border), 0)
	assert_eq(float(near.margin_l), 6.0)
	assert_eq(float(near.margin_r), 6.0)
	assert_eq(float(near.margin_t), 0.0)
	assert_eq(float(near.margin_b), 0.0)

	var banner := _sb_props(SynergyBarStyles.banner_style())
	assert_eq(banner.bg, Color(UiArt.COL_PAPER_HI, 0.97).to_html(true))
	assert_eq(int(banner.radius), UiThemeConfig.radius("xl"))
	assert_eq(int(banner.border), 0)
	assert_eq(float(banner.margin_l), 14.0)
	assert_eq(float(banner.margin_r), 16.0)
	assert_eq(float(banner.margin_t), 6.0)
	assert_eq(float(banner.margin_b), 6.0)
	assert_eq(
		str(banner.shadow_color),
		Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_alpha()).to_html(true)
	)
	assert_eq(int(banner.shadow_size), UiThemeConfig.shadow_blur())
	assert_eq(str(banner.shadow_offset), "0.0,%.1f" % float(UiThemeConfig.shadow_offset_y()))


func test_chip_style_active_and_hover_branches() -> void:
	var act := _sb_props(SynergyBarStyles.chip_style(true, false))
	var act_hover := _sb_props(SynergyBarStyles.chip_style(true, true))
	var idle := _sb_props(SynergyBarStyles.chip_style(false, false))
	var idle_hover := _sb_props(SynergyBarStyles.chip_style(false, true))
	assert_eq(act.bg, UiArt.COL_WOOD_DK.to_html(true), "已激活实心深木底")
	assert_eq(act_hover.bg, UiArt.COL_WOOD_DK.lightened(0.10).to_html(true), "悬停亮一档")
	assert_eq(idle.bg, Color(UiArt.COL_PAPER_HI, 0.46).to_html(true), "差 1 淡底 0.46")
	assert_eq(idle_hover.bg, Color(UiArt.COL_PAPER_HI, 0.70).to_html(true), "差 1 悬停 0.70")
	for props in [act, act_hover, idle, idle_hover]:
		assert_eq(int(props.radius), int(SynergyBarStyles.CHIP_HEIGHT * 0.5), "圆角 = 胶囊")
		assert_eq(int(props.border), 0, "chip 无描边")
		assert_eq(float(props.margin_l), 7.0)
		assert_eq(float(props.margin_r), 8.0)
		assert_eq(float(props.margin_t), 2.0)
		assert_eq(float(props.margin_b), 2.0)
	# 只有已激活带轻投影（悬停沿用同一投影）
	assert_eq(str(act.shadow_color), Color(UiArt.COL_SHADOW, 0.20).to_html(true))
	assert_eq(int(act.shadow_size), 3)
	assert_eq(str(act.shadow_offset), "0.0,1.0")
	assert_eq(int(act_hover.shadow_size), 3)
	assert_eq(int(idle.shadow_size), 0, "差 1 无投影")
	assert_eq(int(idle_hover.shadow_size), 0)

	var more := _sb_props(SynergyBarStyles.more_style(false))
	var more_hover := _sb_props(SynergyBarStyles.more_style(true))
	assert_eq(more.bg, UiArt.COL_ACCENT.to_html(true))
	assert_eq(more_hover.bg, UiArt.COL_ACCENT_LT.to_html(true), "悬停亮一档")
	assert_eq(int(more.radius), int(SynergyBarStyles.CHIP_HEIGHT * 0.5))
	assert_eq(int(more.border), 0)
	assert_eq(float(more.margin_l), 10.0)
	assert_eq(float(more.margin_r), 10.0)
	assert_eq(float(more.margin_t), 1.0)
	assert_eq(float(more.margin_b), 2.0)


func test_small_and_wrap_label_baseline() -> void:
	var small := SynergyBarStyles.small_label("羁绊", 0.72)
	assert_eq(small.text, "羁绊")
	assert_eq(small.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)
	assert_eq(small.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(small.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.72))
	assert_eq(small.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	small.free()

	var wrap := SynergyBarStyles.wrap_label("两只好打盹", "caption", Color(UiArt.COL_INK, 0.62))
	assert_eq(wrap.text, "两只好打盹")
	assert_eq(wrap.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_eq(wrap.custom_minimum_size.x, SynergyBarStyles.DETAIL_WIDTH - 40.0)
	assert_eq(wrap.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(wrap.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.62))
	assert_eq(wrap.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	# 富文本原样保留（helper 不做关键字着色、不吞 BBCode）
	var rich := SynergyBarStyles.wrap_label(
		"[b]加粗[/b] [color=#ff8800]橙[/color]", "body", UiArt.COL_INK
	)
	assert_eq(rich.text, "[b]加粗[/b] [color=#ff8800]橙[/color]", "文本逐字保留不重写")
	assert_eq(rich.get_theme_font_size("font_size"), UiThemeConfig.font_size("body"))
	assert_eq(rich.get_theme_color("font_color"), UiArt.COL_INK)
	rich.free()
	wrap.free()


func test_style_near_tag_baseline() -> void:
	var tag := Label.new()
	tag.text = I18n.t("synergy.near_tag")
	SynergyBarStyles.style_near_tag(tag)
	assert_eq(tag.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)
	assert_eq(tag.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(tag.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(tag.get_theme_color("font_color"), UiArt.COL_INK)
	assert_eq(tag.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var sb := tag.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		assert_eq(sb.bg_color, UiArt.COL_ACCENT, "「差1」实心焦糖橙小胶囊")
		assert_eq(sb.corner_radius_top_left, int(SynergyBarStyles.CHIP_HEIGHT * 0.5))
		assert_eq(sb.border_width_left + sb.border_width_top, 0, "无描边")
		assert_eq(sb.content_margin_left, 6.0)
		assert_eq(sb.content_margin_right, 6.0)
	tag.free()


func test_helper_direct_and_host_thin_delegates_same_source() -> void:
	# 样式薄委托同源：Parts 与 Styles 逐属性一致
	assert_eq(_sb_props(SynergyBarParts.bar_style()), _sb_props(SynergyBarStyles.bar_style()))
	for active in [true, false]:
		for hover in [true, false]:
			assert_eq(
				_sb_props(SynergyBarParts.chip_style(active, hover)),
				_sb_props(SynergyBarStyles.chip_style(active, hover)),
				"chip_style(%s, %s) 同源" % [active, hover]
			)
	assert_eq(
		_sb_props(SynergyBarParts.near_tag_style()), _sb_props(SynergyBarStyles.near_tag_style())
	)
	for hover in [true, false]:
		assert_eq(
			_sb_props(SynergyBarParts.more_style(hover)),
			_sb_props(SynergyBarStyles.more_style(hover))
		)
	assert_eq(_sb_props(SynergyBarParts.banner_style()), _sb_props(SynergyBarStyles.banner_style()))
	# 标签薄委托同源
	var small_a := SynergyBarParts.small_label("羁绊", 0.6)
	var small_b := SynergyBarStyles.small_label("羁绊", 0.6)
	assert_eq(small_a.text, small_b.text)
	assert_eq(small_a.get_theme_color("font_color"), small_b.get_theme_color("font_color"))
	assert_eq(small_a.get_theme_font_size("font_size"), small_b.get_theme_font_size("font_size"))
	small_a.free()
	small_b.free()
	var wrap_a := SynergyBarParts.wrap_label("两只好打盹", "caption", Color(UiArt.COL_INK, 0.62))
	var wrap_b := SynergyBarStyles.wrap_label("两只好打盹", "caption", Color(UiArt.COL_INK, 0.62))
	assert_eq(wrap_a.text, wrap_b.text)
	assert_eq(wrap_a.custom_minimum_size.x, wrap_b.custom_minimum_size.x)
	assert_eq(wrap_a.autowrap_mode, wrap_b.autowrap_mode)
	wrap_a.free()
	wrap_b.free()
	var tag_a := Label.new()
	var tag_b := Label.new()
	SynergyBarParts.style_near_tag(tag_a)
	SynergyBarStyles.style_near_tag(tag_b)
	assert_eq(tag_a.get_theme_color("font_color"), tag_b.get_theme_color("font_color"))
	assert_eq(
		(tag_a.get_theme_stylebox("normal") as StyleBoxFlat).bg_color,
		(tag_b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
	)
	tag_a.free()
	tag_b.free()
	# 常量别名同源
	assert_eq(SynergyBarParts.CHIP_HEIGHT, SynergyBarStyles.CHIP_HEIGHT)
	assert_eq(SynergyBarParts.DETAIL_WIDTH, SynergyBarStyles.DETAIL_WIDTH)
	assert_eq(SynergyBar.CHIP_HEIGHT, SynergyBarStyles.CHIP_HEIGHT)
	assert_eq(SynergyBar.DETAIL_WIDTH, SynergyBarStyles.DETAIL_WIDTH)
