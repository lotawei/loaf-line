extends GutTest

## ui-palette-extract 契约：UiArt 的 33 个色板常量（24 色主色板 + 9 兼容旧名）真值前移到
## UiPalette（仅 const 纯数据、不引用任何脚本）；UiArt 保留 33 个同名 const 别名（≤440 行），
## UiArtTextures 的 COL_PAPER/COL_SHADOW/COL_YELLOW/COL_PAPER_HI 改 const 别名指向 UiPalette。
## 拆前录 33 色 to_html(true) 与 theme_sig 基线，拆后逐值一致；顺带把 theme_sig/图标贴按钮/文本小件
## 这三枚无状态小件移到各自所属模块（UiThemeConfig/UiIcons/UiArtText），UiArt 只留同名薄委托。

const ART_SCRIPT := "res://view/ui_art.gd"
const PAL_SCRIPT := "res://view/ui_palette.gd"
const TEX_SCRIPT := "res://view/ui_art_textures.gd"
const TEXT_SCRIPT := "res://view/ui_art_text.gd"
const ICON_SCRIPT := "res://view/ui_icons.gd"
const THEME_SCRIPT := "res://view/ui_theme_config.gd"

## 拆前探针录的 33 色基线（Color.to_html(true)，小写 #rrggbbaa）
const COLOR_BASELINE := {
	"COL_OUTLINE": "3b2a28ff",
	"COL_SHADOW": "241811ff",
	"COL_WOOD_DK": "6a4338ff",
	"COL_WOOD": "b5784eff",
	"COL_WOOD_LT": "e8b889ff",
	"COL_KRAFT": "c4a06aff",
	"COL_PAPER_HI": "fff6e6ff",
	"COL_PAPER": "f7e8ceff",
	"COL_PAPER_MID": "ead3aeff",
	"COL_PAPER_DEEP": "d1b184ff",
	"COL_PAPER_LINE": "e0c79eff",
	"COL_BELLY": "f6c7b0ff",
	"COL_PINK_LT": "f29aa8ff",
	"COL_PINK": "c85a6aff",
	"COL_ROSE_DK": "9c3446ff",
	"COL_YELLOW": "f5d15aff",
	"COL_ACCENT": "ee8640ff",
	"COL_ACCENT_DK": "b4561fff",
	"COL_ACCENT_LT": "f7b065ff",
	"COL_LEAF": "7daf5aff",
	"COL_LEAF_DK": "3f6f3aff",
	"COL_TEAL_LT": "7ec8c4ff",
	"COL_TEAL_DK": "3a7a8cff",
	"COL_GREY": "9a8378ff",
	"COL_INK": "3b2a28ff",
	"COL_WOOD_DARK": "6a4338ff",
	"COL_CREAM": "e8b889ff",
	"COL_CARD": "fff6e6ff",
	"COL_PAPER_DEEP_OLD": "ead3aeff",
	"COL_LINE": "e0c79eff",
	"COL_SURFACE": "ead3aeff",
	"COL_TEAL": "3a7a8cff",
	"COL_BASE_RIM": "b5784eff",
}

## 24 色主色板（与 test_flat_ui_skin.gd 的 PALETTE 同序）
const MAIN_24 := [
	"COL_OUTLINE",
	"COL_SHADOW",
	"COL_WOOD_DK",
	"COL_WOOD",
	"COL_WOOD_LT",
	"COL_KRAFT",
	"COL_PAPER_HI",
	"COL_PAPER",
	"COL_PAPER_MID",
	"COL_PAPER_DEEP",
	"COL_PAPER_LINE",
	"COL_BELLY",
	"COL_PINK_LT",
	"COL_PINK",
	"COL_ROSE_DK",
	"COL_YELLOW",
	"COL_ACCENT",
	"COL_ACCENT_DK",
	"COL_ACCENT_LT",
	"COL_LEAF",
	"COL_LEAF_DK",
	"COL_TEAL_LT",
	"COL_TEAL_DK",
	"COL_GREY",
]
const LEGACY_9 := [
	"COL_INK",
	"COL_WOOD_DARK",
	"COL_CREAM",
	"COL_CARD",
	"COL_PAPER_DEEP_OLD",
	"COL_LINE",
	"COL_SURFACE",
	"COL_TEAL",
	"COL_BASE_RIM",
]


func _src(path: String) -> String:
	return FileAccess.get_file_as_string(ProjectSettings.globalize_path(path))


func _html_of(script_path: String, const_name: String) -> String:
	var scr = load(script_path)
	var c: Color = scr.get(const_name)
	return c.to_html(true)


func _color_of(script_path: String, const_name: String) -> Color:
	var scr = load(script_path)
	return scr.get(const_name)


func test_ui_art_33_aliases_same_source_as_palette() -> void:
	var art_src := _src(ART_SCRIPT)
	assert_eq(COLOR_BASELINE.size(), 33, "33 个色板常量（24 + 9）")
	var names: Array = MAIN_24 + LEGACY_9
	for n in names:
		assert_eq(
			_color_of(ART_SCRIPT, n),
			_color_of(PAL_SCRIPT, n),
			"UiArt.%s 与 UiPalette.%s 逐值相等" % [n, n]
		)
		assert_true(
			art_src.contains("const %s := UiPalette.%s" % [n, n]), "UiArt 保留 %s 的 UiPalette 别名" % n
		)


func test_palette_33_color_baseline_and_compat_map_to_main() -> void:
	var pal_src := _src(PAL_SCRIPT)
	assert_eq(pal_src.count("const COL_"), 33, "UiPalette 持有 33 个 COL_ 常量真值")
	for n in COLOR_BASELINE.keys():
		assert_eq(_html_of(PAL_SCRIPT, n), COLOR_BASELINE[n], "UiPalette.%s 颜色基线" % n)
	var main_hex: Dictionary = {}
	for n in MAIN_24:
		assert_eq(pal_src.count("const %s := Color(" % n), 1, "%s 真值只在 UiPalette 写一次" % n)
		main_hex[_html_of(PAL_SCRIPT, n)] = true
	assert_eq(main_hex.size(), 24, "24 色主色板互不重复")
	for n in LEGACY_9:
		assert_true(main_hex.has(_html_of(PAL_SCRIPT, n)), "兼容旧名 %s 落回 24 色板" % n)


func test_textures_color_aliases_point_to_palette() -> void:
	var tex_src := _src(TEX_SCRIPT)
	for n in ["COL_PAPER", "COL_SHADOW", "COL_YELLOW", "COL_PAPER_HI"]:
		assert_eq(
			_color_of(TEX_SCRIPT, n),
			_color_of(PAL_SCRIPT, n),
			"UiArtTextures.%s 与 UiPalette.%s 同源" % [n, n]
		)
		assert_true(
			tex_src.contains("const %s := UiPalette.%s" % [n, n]),
			"UiArtTextures.%s 是 UiPalette 别名" % n
		)
		assert_false(tex_src.contains("const %s := Color(" % n), "UiArtTextures 不再写字面量 %s" % n)
	assert_true(
		tex_src.contains('const SCENE_BG_PATH := "res://art/ui/forest_bg.jpg"'),
		"SCENE_BG_PATH 真值仍在 UiArtTextures"
	)
	assert_eq(
		load(ART_SCRIPT).get("SCENE_BG_PATH"),
		load(TEX_SCRIPT).get("SCENE_BG_PATH"),
		"SCENE_BG_PATH 同源"
	)


func test_palette_is_pure_const_data_without_script_refs() -> void:
	var pal_src := _src(PAL_SCRIPT)
	assert_true(pal_src.contains("class_name UiPalette"), "声明 class_name UiPalette")
	assert_true(pal_src.contains("extends RefCounted"), "纯 RefCounted")
	## 只看代码行（注释里可以提 UiArt 保留别名，不算引用）
	var code_lines: Array = []
	for line in pal_src.split("\n"):
		var text := line.strip_edges()
		if text == "" or text.begins_with("#"):
			continue
		code_lines.append(text)
	var code := "\n".join(code_lines)
	for token in [
		"func ",
		"static var",
		"var ",
		"UiArt",
		"UiIcons",
		"UiThemeConfig",
		"UiPalette.",
		"preload",
		"load(",
		"GameAssets",
		"push_warning",
		"Node",
		"Control",
	]:
		assert_false(code.contains(token), "UiPalette 代码是纯 const 数据，不含 %s" % token)


func test_small_pieces_moved_with_thin_delegates() -> void:
	var art_src := _src(ART_SCRIPT)
	var txt_src := _src(TEXT_SCRIPT)
	var icon_src := _src(ICON_SCRIPT)
	var theme_src := _src(THEME_SCRIPT)
	## theme_sig：签名拼装挪到 UiThemeConfig，UiArt 薄委托，输出与拆前基线一致
	assert_eq(UiArt._theme_sig(), UiThemeConfig.theme_sig(), "_theme_sig 薄委托同源")
	assert_eq(UiArt._theme_sig(), "4,8,12,16,22,999,8,2,18,4,12", "默认主题签名基线")
	assert_true(
		theme_src.contains("static func theme_sig() -> String:"), "UiThemeConfig 持有 theme_sig"
	)
	assert_true(art_src.contains("return UiThemeConfig.theme_sig()"), "_theme_sig 薄委托转调")
	assert_false(art_src.contains('UiThemeConfig.radius("pill")'), "签名拼装不再留在 UiArt")
	UiThemeConfig.use_data({"radius": {"md": 19}})
	assert_ne(UiThemeConfig.theme_sig(), "4,8,12,16,22,999,8,2,18,4,12", "theme.json 值一变签名就变")
	UiThemeConfig.reset()
	UiThemeConfig.reload()
	## set_button_icon：实现在 UiIcons（图标模块），UiArt 薄委托
	assert_true(
		icon_src.contains("static func set_button_icon(btn: Button, icon_name: String)"),
		"UiIcons 持有 set_button_icon"
	)
	assert_true(art_src.contains("UiIcons.set_button_icon(btn, icon_name)"), "UiArt 薄委托转调")
	var btn := Button.new()
	UiArt.set_button_icon(btn, "go")
	assert_not_null(btn.icon, "薄委托仍把图标贴到按钮")
	assert_eq(btn.icon, UiIcons.texture("go"), "用的是 UiIcons 同一张贴图")
	btn.free()
	var missing := Button.new()
	UiArt.set_button_icon(missing, "no_such_icon")
	assert_null(missing.icon, "未知图标不加图，退化为纯文字按钮")
	missing.free()
	## stars / style_scroll / ink_text：实现在 UiArtText，UiArt 薄委托
	for fname in ["stars", "style_scroll", "ink_text"]:
		assert_true(txt_src.contains("static func %s(" % fname), "UiArtText 持有 %s" % fname)
	assert_eq(UiArt.stars(2), UiArtText.stars(2), "stars 薄委托同源")
	assert_eq(UiArt.stars(0), "★", "星级夹取 1..3")
	assert_eq(UiArt.stars(9), "★★★", "星级夹取 1..3")
	assert_false(txt_src.contains("UiArt."), "UiArtText 不反向引用 UiArt")
	var lbl := Label.new()
	UiArt.ink_text(lbl, 13)
	assert_eq(lbl.get_theme_font_size("font_size"), 13, "ink_text 薄委托设字号")
	assert_eq(lbl.get_theme_color("font_color"), UiArt.COL_OUTLINE, "ink_text 用墨色")
	lbl.free()
	var scroll := ScrollContainer.new()
	UiArt.style_scroll(scroll)
	assert_eq(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER, "无灰条横滚")
	assert_eq(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER, "无灰条竖滚")
	scroll.free()


func test_source_contract_ui_art_line_budget() -> void:
	var art_src := _src(ART_SCRIPT)
	var art_lines: int = art_src.split("\n").size()
	assert_true(art_lines <= 440, "view/ui_art.gd 应 ≤440 行（现 %d）" % art_lines)
	for n in MAIN_24 + LEGACY_9:
		assert_true(art_src.contains("const %s := UiPalette.%s" % [n, n]), "别名 %s" % n)
	assert_true(art_src.contains("static func _build_flat("), "样式构建仍在宿主")
	assert_true(art_src.contains("static func flat_style("), "flat_style 仍在宿主")
	assert_true(art_src.contains("static func paper_tile() -> Texture2D"), "贴图薄委托仍在宿主")
	assert_true(art_src.contains("static func set_button_icon("), "set_button_icon 薄委托保留")
	assert_true(art_src.contains("static func stars(star: int) -> String"), "stars 薄委托保留")
	assert_true(
		art_src.contains("static func style_scroll(scroll: ScrollContainer)"), "style_scroll 薄委托保留"
	)
	assert_true(
		art_src.contains("static func ink_text(label: Label, size := -1)"), "ink_text 薄委托保留"
	)
