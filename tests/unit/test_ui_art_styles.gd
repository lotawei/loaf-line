extends GutTest

## ui-art-styles-extract 契约：UiArt 里的扁平样式构建块（面板族 / 胶囊 / 按钮三态 / 棋盘格 / 浮层）
## 原样迁到 UiArtStyles（全 static、仅 StyleBox 构建 + _style_cache 缓存 + 主题读值；不碰节点树、不反向引用 UiArt）；
## UiArt 保留同名 static 薄委托与色板/样式表/贴图/文本小件别名，_style_cache 不再留在宿主，438 → ≤250 行。
## 样式属性（底色 / 圆角 / 描边 0 / 投影 / 内边距 / meta）与拆分前逐值一致（probe 逐字节基线）。

const ART_SCRIPT := "res://view/ui_art.gd"
const STYLES_SCRIPT := "res://view/ui_art_styles.gd"

const DELEGATES := [
	"flat_style",
	"_build_flat",
	"_with_alpha",
	"card_style",
	"paper_style",
	"sheet_style",
	"soft_panel_style",
	"wood_frame_style",
	"frost_style",
	"_pill",
	"chip_style",
	"mini_chip_style",
	"grabber_style",
	"nameplate_style",
	"bench_tag_style",
	"wood_pad_style",
	"wood_pad_state_style",
	"pill_style",
	"bar_bg_style",
	"bar_fill_style",
	"button_styles",
	"_text_button_styles",
	"_text_button_style",
	"style_button",
	"floating_panel",
]


func _src(path: String) -> String:
	return FileAccess.get_file_as_string(ProjectSettings.globalize_path(path))


func _code_only(src: String) -> String:
	var lines: Array = []
	for line in src.split("\n"):
		var text := line.strip_edges()
		if text == "" or text.begins_with("#"):
			continue
		lines.append(text)
	return "\n".join(lines)


func _margins(sb: StyleBoxFlat) -> Array:
	return [
		sb.content_margin_left,
		sb.content_margin_top,
		sb.content_margin_right,
		sb.content_margin_bottom,
	]


func test_helpers_are_static_pure_and_host_delegates() -> void:
	var art_src := _src(ART_SCRIPT)
	var styles_src := _src(STYLES_SCRIPT)
	assert_ne(art_src, "", "读到 ui_art.gd 源码")
	assert_ne(styles_src, "", "读到 ui_art_styles.gd 源码")
	var art_lines := art_src.split("\n").size()
	var styles_lines := styles_src.split("\n").size()
	assert_true(art_lines <= 250, "view/ui_art.gd 应 ≤250 行（现 %d）" % art_lines)
	assert_true(styles_lines <= 330, "view/ui_art_styles.gd 应 ≤330 行（现 %d）" % styles_lines)
	assert_true(styles_src.contains("class_name UiArtStyles"), "helper 声明 class_name UiArtStyles")
	assert_true(styles_src.contains("extends RefCounted"), "helper 是纯 RefCounted")
	assert_true(styles_src.contains("static var _style_cache: Dictionary = {}"), "缓存随迁到 helper")
	assert_false(_code_only(styles_src).contains("UiArt."), "helper 不反向引用 UiArt")
	for token in ["Node", "Control", "get_node", "add_child", "TextureRect"]:
		assert_false(styles_src.contains(token), "helper 不碰节点树（%s）" % token)
	assert_false(_code_only(art_src).contains("_style_cache"), "宿主不再持有 _style_cache")
	## 迁出的函数体实现只在 helper，宿主只留一行委托
	assert_false(art_src.contains("StyleBoxFlat.new()"), "宿主不再 new StyleBoxFlat")
	for fname in DELEGATES:
		assert_true(styles_src.contains("static func %s(" % fname), "helper 持有 %s" % fname)
		assert_true(art_src.contains("static func %s(" % fname), "宿主保留 %s 薄委托" % fname)
		assert_true(art_src.contains("UiArtStyles.%s(" % fname), "宿主 %s 薄委托转调 helper" % fname)
		assert_true(styles_src.contains("static func %s(" % fname), "helper 的 %s 可被静态调用" % fname)
	## 全部 helper 方法均为 static func（无实例方法）
	for line in styles_src.split("\n"):
		var text: String = line
		if text.begins_with("func "):
			assert_true(false, "helper 不应有实例方法：%s" % text)
	assert_true(art_src.contains("static func _theme_sig() -> String:"), "宿主保留 _theme_sig")
	assert_true(art_src.contains("return UiThemeConfig.theme_sig()"), "_theme_sig 仍转调主题表")
	assert_true(styles_src.contains("UiArtFlatTable.flat_spec(name)"), "helper 经 flat_spec 解析")
	assert_true(art_src.contains("return UiArtFlatTable.flat_spec(name)"), "_flat_spec 薄委托保留在宿主")


func test_flat_paper_sheet_soft_panel_styles_no_border_and_meta() -> void:
	var chip := UiArt.flat_style("chip_paper", 10, 6, 10, 6) as StyleBoxFlat
	assert_not_null(chip, "flat_style 返回 StyleBoxFlat")
	assert_eq(chip.bg_color, UiArtFlatTable.flat_spec("chip_paper")["fill"], "chip_paper 底色")
	assert_eq(chip.get_border_width(0), 0, "无描边 left")
	assert_eq(chip.get_border_width(1), 0, "无描边 top")
	assert_eq(chip.get_border_width(2), 0, "无描边 right")
	assert_eq(chip.get_border_width(3), 0, "无描边 bottom")
	assert_eq(chip.get_meta("flat"), "chip_paper", "meta flat 基线")
	assert_eq(chip.get_meta("flat_shadow"), "chip", "meta flat_shadow 基线")
	assert_eq(_margins(chip), [10.0, 6.0, 10.0, 6.0], "显式内边距")
	## 缺省边距走 FLAT_PADS 族默认
	var def := UiArt.flat_style("card_shop_normal") as StyleBoxFlat
	var pads: Array = UiArtFlatTable.FLAT_PADS.get("card_shop_normal", [4, 4, 4, 4])
	assert_eq(_margins(def), [float(pads[0]), float(pads[1]), float(pads[2]), float(pads[3])])
	assert_eq(
		(def as StyleBoxFlat).get_corner_radius(0),
		UiThemeConfig.radius(str(UiArtFlatTable.flat_spec("card_shop_normal")["radius"])),
		"圆角跟 spec radius token"
	)
	## card_style 忽略参数，等价 card_shop_normal 默认族
	assert_eq(UiArt.card_style().bg_color, def.bg_color, "card_style 底色基线")
	assert_eq(_margins(UiArt.card_style() as StyleBoxFlat), [6.0, 5.0, 6.0, 5.0])
	## paper_style：模态亮卡 + alpha 调底 + meta flat_alpha
	var paper := UiArt.paper_style(18, 0.94) as StyleBoxFlat
	assert_not_null(paper, "paper_style 返回 StyleBoxFlat")
	assert_almost_eq(paper.bg_color.a, 0.94, 0.001, "paper_style alpha")
	assert_eq(paper.get_meta("flat"), "panel_modal", "paper_style meta flat")
	assert_eq(paper.get_meta("flat_shadow"), "card", "paper_style meta flat_shadow")
	assert_eq(_margins(paper), [18.0, 16.0, 18.0, 16.0], "paper_style 边距（pad-2 上下）")
	assert_eq(paper.get_border_width(0), 0, "paper_style 无描边")
	assert_true(paper.shadow_size > 0.0, "paper_style 有柔和投影")
	## sheet_style 兼容旧名 → wood_frame_style
	var sheet := UiArt.sheet_style(20, 0.7) as StyleBoxFlat
	var frame := UiArt.wood_frame_style(20, 0.7) as StyleBoxFlat
	assert_eq(sheet.bg_color, frame.bg_color, "sheet_style 走 wood_frame")
	assert_eq(sheet.get_meta("flat"), "panel_wood", "wood_frame meta flat")
	## frost_style 深色磨砂
	var frost := UiArt.frost_style(8, 0.7) as StyleBoxFlat
	assert_eq(frost.get_meta("flat"), "panel_frost", "frost meta flat")
	assert_almost_eq(frost.bg_color.a, 0.7, 0.001, "frost alpha")
	## soft_panel_style：透明 → StyleBoxEmpty；非透明 → 圆角块 + chip 柔影
	assert_true(UiArt.soft_panel_style(Color(1, 1, 1, 0.0)) is StyleBoxEmpty, "透明 → 空样式")
	var soft := UiArt.soft_panel_style(Color("EAD3AE"), 0, 10) as StyleBoxFlat
	assert_not_null(soft, "非透明 → StyleBoxFlat")
	assert_eq(soft.bg_color, Color("EAD3AE"), "软面板底色")
	assert_eq(soft.get_corner_radius(0), UiThemeConfig.radius("md"), "缺省圆角走 md")
	assert_eq(soft.get_meta("flat"), "soft_panel", "软面板 meta flat")
	assert_eq(soft.get_meta("flat_shadow"), "chip", "软面板 meta flat_shadow")
	assert_eq(_margins(soft), [10.0, 5.0, 10.0, 6.0], "软面板内边距基线")
	assert_eq(soft.get_border_width(3), 0, "软面板无描边")
	var soft_r := UiArt.soft_panel_style(Color("FFF6E6"), 12, 8) as StyleBoxFlat
	assert_eq(soft_r.get_corner_radius(3), 12, "显式圆角生效")


func test_with_alpha_tier_cache_and_clamp() -> void:
	var a1 := UiArt._with_alpha("panel_modal", 18, 0.94, "t_case")
	var a2 := UiArt._with_alpha("panel_modal", 18, 0.94, "t_case")
	assert_eq(a1, a2, "同参返回缓存同一实例")
	assert_almost_eq((a1 as StyleBoxFlat).bg_color.a, 0.94, 0.001, "alpha 透传")
	assert_eq((a1 as StyleBoxFlat).get_meta("flat_alpha"), 0.94, "meta flat_alpha 记录")
	## alpha 夹到 [0.5, 1.0]：0.1 → 0.5、2.0 → 1.0，同档同实例
	var low1 := UiArt._with_alpha("panel_modal", 18, 0.1, "t_case")
	var low2 := UiArt._with_alpha("panel_modal", 18, 0.5, "t_case")
	assert_eq(low1, low2, "alpha 下限夹到 0.5 同档缓存")
	assert_almost_eq((low1 as StyleBoxFlat).bg_color.a, 0.5, 0.001, "alpha 下限 0.5")
	var high1 := UiArt._with_alpha("panel_modal", 18, 2.0, "t_case")
	var high2 := UiArt._with_alpha("panel_modal", 18, 1.0, "t_case")
	assert_eq(high1, high2, "alpha 上限夹到 1.0 同档缓存")
	assert_almost_eq((high1 as StyleBoxFlat).bg_color.a, 1.0, 0.001, "alpha 上限 1.0")
	assert_ne(a1, low1, "不同档不等同")
	var base := UiArt.flat_style("panel_modal", 18, 16, 18, 16) as StyleBoxFlat
	var dup := a1 as StyleBoxFlat
	assert_eq(dup.get_corner_radius(0), base.get_corner_radius(0), "继承 base 圆角")
	assert_eq(dup.get_border_width(2), 0, "继承无描边")
	assert_eq(dup.get_meta("flat"), "panel_modal", "继承 base meta")
	## paper_style 走同一缓存键族：同参同实例、与 _with_alpha 同档一致
	assert_eq(UiArt.paper_style(18, 0.94), UiArt.paper_style(18, 0.94), "paper_style 同参缓存")
	assert_eq(
		(UiArt.paper_style(18, 0.94) as StyleBoxFlat).bg_color.a,
		(UiArt._with_alpha("panel_modal", 18, 0.94, "modal") as StyleBoxFlat).bg_color.a,
		"paper_style 与 modal 族同档"
	)


func test_button_styles_three_kinds_and_style_button_applies() -> void:
	var primary := UiArt.button_styles("primary")
	for key in ["normal", "hover", "pressed", "disabled", "focus", "_font", "_disabled_font"]:
		assert_true(primary.has(key), "primary 字典含 %s" % key)
	assert_true(primary["focus"] is StyleBoxEmpty, "focus 空样式")
	var h := UiArt.space("lg")
	var v := UiArt.space("sm")
	var sink := maxi(UiArt.space("xs") / 2, 1)
	var p_normal := primary["normal"] as StyleBoxFlat
	var p_pressed := primary["pressed"] as StyleBoxFlat
	assert_eq(p_normal.get_meta("flat"), "btn_primary_normal", "主 CTA normal meta")
	assert_eq(p_normal.bg_color, Color("EE8640"), "主 CTA 焦糖橙")
	assert_eq(_margins(p_normal), [float(h), float(v), float(h), float(v + sink)], "normal 边距")
	assert_eq(_margins(p_pressed), [float(h), float(v + sink), float(h), float(v)], "pressed 边距下沉")
	assert_true(p_pressed.shadow_size < p_normal.shadow_size, "按下投影收小")
	assert_eq(p_normal.get_border_width(0), 0, "按钮无描边")
	assert_eq(primary["_font"], UiArt.COL_PAPER_HI, "主 CTA 浅纸字")
	assert_eq(primary["_disabled_font"], Color(UiArt.COL_PAPER_HI, 0.55), "主 CTA 禁用浅纸半透明")
	var paper_btn := UiArt.button_styles("paper")
	assert_eq((paper_btn["normal"] as StyleBoxFlat).get_meta("flat"), "btn_paper_normal")
	assert_eq(paper_btn["_font"], UiArt.COL_OUTLINE, "次按钮墨字")
	var ghost := UiArt.button_styles("ghost")
	assert_eq((ghost["normal"] as StyleBoxFlat).get_meta("flat"), "btn_text", "文字按钮 meta")
	assert_eq((ghost["normal"] as StyleBoxFlat).bg_color.a, 0.0, "文字按钮透明底")
	assert_true(ghost["focus"] is StyleBoxEmpty, "文字按钮 focus 空")
	assert_eq(ghost["_font"], UiArt.COL_OUTLINE, "浅底文字按钮墨字")
	var dark := UiArt.button_styles("ghost_light")
	assert_eq(dark["_font"], Color(UiArt.COL_PAPER_HI, 0.94), "深色容器文字按钮浅纸字")
	assert_almost_eq((dark["hover"] as StyleBoxFlat).bg_color.a, 0.14, 0.001, "深色文字按钮悬停淡纸光")
	assert_eq(UiArt.button_styles("text")["_font"], ghost["_font"], "text 与 ghost 同档")
	## style_button 落盘：五态样式 + 字色 + 字号 + 间距 + 图标色
	var btn := Button.new()
	UiArt.set_button_icon(btn, "go")
	UiArt.style_button(btn, "primary")
	var st := UiArt.button_styles("primary")
	for key in ["normal", "hover", "pressed", "disabled"]:
		assert_eq(btn.get_theme_stylebox(key), st[key], "按钮 %s 样式落盘" % key)
	assert_true(btn.get_theme_stylebox("focus") is StyleBoxEmpty, "focus 空样式落盘")
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		assert_eq(btn.get_theme_color(key), st["_font"], "按钮 %s 字色落盘" % key)
	assert_eq(btn.get_theme_color("font_disabled_color"), st["_disabled_font"], "禁用字色")
	assert_eq(btn.get_theme_font_size("font_size"), UiArt.font_size("body"), "字号走 body token")
	assert_eq(btn.get_theme_constant("h_separation"), UiArt.space("xs"), "图标字间距走 xs")
	assert_not_null(btn.icon, "测试按钮带图标")
	assert_eq(btn.get_theme_color("icon_normal_color"), st["_font"], "图标色随字色")
	assert_eq(btn.get_theme_color("icon_disabled_color"), st["_disabled_font"], "图标禁用色")
	btn.free()
	var plain := Button.new()
	UiArt.style_button(plain, "ghost")
	assert_eq(plain.get_theme_color("font_color"), UiArt.COL_OUTLINE, "ghost 按钮墨字落盘")
	assert_eq(plain.get_theme_stylebox("normal").get_meta("flat"), "btn_text", "ghost 样式落盘")
	plain.free()


func test_pill_chip_bar_grabber_nameplate_wood_pad_baselines() -> void:
	var chip := UiArt.chip_style(Color("F5D15A")) as StyleBoxFlat
	assert_eq(chip.get_meta("flat"), "chip", "chip meta")
	assert_eq(chip.get_meta("flat_shadow"), "chip", "chip 柔影档")
	assert_eq(chip.get_corner_radius(0), UiThemeConfig.radius("pill"), "chip 全圆角")
	assert_eq(
		_margins(chip),
		[
			float(UiArt.space("sm")),
			float(maxi(UiArt.space("xs") / 2, 1)),
			float(UiArt.space("sm")),
			float(maxi(UiArt.space("xs") / 2, 1) + 1),
		],
		"chip 内边距跟 token"
	)
	assert_eq(chip.get_border_width(0), 0, "chip 无描边")
	var mini := UiArt.mini_chip_style(Color("F5D15A")) as StyleBoxFlat
	assert_eq(mini.get_meta("flat"), "mini_chip", "mini_chip meta")
	assert_eq(mini.get_corner_radius(0), UiThemeConfig.radius("sm"), "mini_chip 小圆角")
	assert_eq(_margins(mini), [float(UiArt.space("xs")), 0.0, float(UiArt.space("xs")), 0.0])
	var pill := UiArt.pill_style(Color("FFF6E6")) as StyleBoxFlat
	assert_eq(pill.get_meta("flat"), "pill", "pill meta")
	assert_eq(pill.get_corner_radius(0), UiThemeConfig.radius("pill"), "pill 全圆角")
	assert_eq(_margins(pill), [float(UiArt.space("sm")), 2.0, float(UiArt.space("sm")), 3.0])
	var grab := UiArt.grabber_style() as StyleBoxFlat
	assert_eq(grab.get_meta("flat"), "grabber", "grabber meta")
	assert_eq(grab.bg_color, Color(UiArt.COL_PAPER_MID, 0.85), "grabber 淡纸色")
	assert_eq(_margins(grab), [0.0, 2.0, 0.0, 2.0])
	var plate := UiArt.nameplate_style() as StyleBoxFlat
	assert_eq(plate.get_meta("flat"), "nameplate", "nameplate meta")
	assert_eq(_margins(plate), [4.0, 1.0, 4.0, 2.0])
	var tag := UiArt.bench_tag_style() as StyleBoxFlat
	assert_eq(tag.get_meta("flat"), "bench_tag", "bench_tag meta")
	assert_eq(tag.bg_color, Color(0.0, 0.0, 0.0, 0.55), "bench_tag 半透明深色")
	assert_eq(tag.get_corner_radius(0), UiThemeConfig.radius("sm"), "bench_tag 小圆角")
	assert_eq(tag.get_border_width(0), 0, "bench_tag 无描边")
	## wood_pad：旧签名 alpha 分档 + 状态名映射，未知状态回落 empty
	assert_eq(UiArt.wood_pad_style(0.22).get_meta("flat"), "wood_pad_empty", "低 alpha → 空槽")
	assert_eq(UiArt.wood_pad_style(0.30).get_meta("flat"), "wood_pad_occupied", "亮毡 → 占用格")
	assert_eq(UiArt.wood_pad_state_style("selected").get_meta("flat"), "wood_pad_selected", "选中格")
	assert_eq(UiArt.wood_pad_state_style("nope").get_meta("flat"), "wood_pad_empty", "未知状态回退空槽")
	assert_eq(_margins(UiArt.wood_pad_state_style("ghost") as StyleBoxFlat), [4.0, 4.0, 4.0, 4.0])
	assert_eq(UiArt.bar_bg_style().get_meta("flat"), "bar_bg", "bar_bg meta")
	assert_eq(UiArt.bar_fill_style().get_meta("flat"), "bar_fill", "bar_fill meta")
	assert_eq(UiArt.bar_fill_style(true).get_meta("flat"), "bar_fill_heal", "bar_fill_heal meta")
	assert_eq(_margins(UiArt.bar_bg_style() as StyleBoxFlat), [0.0, 0.0, 0.0, 0.0], "血条无内边距")
	assert_eq(UiArt.floating_panel(0.7).get_meta("flat"), "panel_modal", "floating_panel 走模态卡")
	assert_almost_eq(
		(UiArt.floating_panel(0.7) as StyleBoxFlat).bg_color.a, 0.7, 0.001, "floating_panel alpha"
	)
