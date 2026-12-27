extends GutTest

## ui-art-flat-table-extract 契约：UiArt 的五张扁平样式 const 表 + `_flat_spec` 纯解析
## 原样迁到 UiArtFlatTable（全 static 纯函数：只读常量表返回字典、不碰 StyleBox/节点/缓存/静态状态，
## 不反向引用 UiArt）；UiArt 保留同名 const 别名与 `_flat_spec` 薄委托，行为/画面零变化。

const ART_SCRIPT := "res://view/ui_art.gd"
const TABLE_SCRIPT := "res://view/ui_art_flat_table.gd"
const TABLE_NAMES := ["FLAT_FILLS", "FLAT_ALPHA", "FLAT_RADIUS", "FLAT_SHADOW", "FLAT_PADS"]


func test_table_aliases_match_helper_key_by_key() -> void:
	var art_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART_SCRIPT))
	var art_tables := {
		"FLAT_FILLS": UiArt.FLAT_FILLS,
		"FLAT_ALPHA": UiArt.FLAT_ALPHA,
		"FLAT_RADIUS": UiArt.FLAT_RADIUS,
		"FLAT_SHADOW": UiArt.FLAT_SHADOW,
		"FLAT_PADS": UiArt.FLAT_PADS,
	}
	var helper_tables := {
		"FLAT_FILLS": UiArtFlatTable.FLAT_FILLS,
		"FLAT_ALPHA": UiArtFlatTable.FLAT_ALPHA,
		"FLAT_RADIUS": UiArtFlatTable.FLAT_RADIUS,
		"FLAT_SHADOW": UiArtFlatTable.FLAT_SHADOW,
		"FLAT_PADS": UiArtFlatTable.FLAT_PADS,
	}
	for tname in TABLE_NAMES:
		var art_table: Dictionary = art_tables[tname]
		var helper_table: Dictionary = helper_tables[tname]
		assert_eq(art_table.size(), helper_table.size(), "%s 键数一致" % tname)
		assert_eq(art_table.keys().size(), helper_table.keys().size(), "%s 键集一致" % tname)
		for key in helper_table.keys():
			assert_true(art_table.has(key), "UiArt.%s 含 %s" % [tname, key])
			assert_eq(art_table[key], helper_table[key], "%s[%s] 逐键相等" % [tname, key])
		assert_true(
			art_src.contains("const %s := UiArtFlatTable.%s" % [tname, tname]),
			"UiArt 保留 %s 的 const 别名" % tname
		)
	assert_eq(UiArtFlatTable.FLAT_FILLS.size(), 37, "FLAT_FILLS 37 项基线")
	assert_eq(UiArtFlatTable.FLAT_ALPHA.size(), 15, "FLAT_ALPHA 15 项基线")
	assert_eq(UiArtFlatTable.FLAT_RADIUS.size(), 37, "FLAT_RADIUS 37 项基线")
	assert_eq(UiArtFlatTable.FLAT_SHADOW.size(), 16, "FLAT_SHADOW 16 项基线")
	assert_eq(UiArtFlatTable.FLAT_PADS.size(), 10, "FLAT_PADS 10 项基线")


func test_flat_spec_known_styles_baseline() -> void:
	var wood := UiArtFlatTable.flat_spec("panel_wood")
	assert_eq(wood.size(), 4, "返回 4 个键")
	assert_eq(wood["fill"], Color(Color("FFF6E6"), 0.97), "panel_wood 底色 + alpha 0.97")
	assert_eq(wood["radius"], "lg", "panel_wood 圆角 token")
	assert_eq(wood["shadow"], "card", "panel_wood 缺省主投影")
	assert_false(wood["pressed"], "非按下")
	var frost := UiArtFlatTable.flat_spec("panel_frost")
	assert_eq(frost["fill"], Color(Color("241811"), 0.92), "panel_frost 深底 0.92")
	assert_eq(frost["radius"], "xl", "panel_frost 圆角 xl")
	assert_eq(frost["shadow"], "card", "panel_frost 无显式档 → card")
	var chip := UiArtFlatTable.flat_spec("chip_paper")
	assert_eq(chip["fill"], Color(Color("FFF6E6"), 0.94), "chip_paper 0.94")
	assert_eq(chip["radius"], "pill", "chip_paper 胶囊圆角")
	assert_eq(chip["shadow"], "chip", "chip_paper 小投影")
	var disabled := UiArtFlatTable.flat_spec("btn_primary_disabled")
	assert_eq(disabled["fill"], Color(Color("3B2A28"), 0.55), "主 CTA 禁用 0.55")
	assert_eq(disabled["shadow"], "", "主 CTA 禁用无投影")
	var pad := UiArtFlatTable.flat_spec("wood_pad_empty")
	assert_eq(pad["fill"], Color(Color("EAD3AE"), 0.62), "空槽 0.62")
	assert_eq(pad["radius"], "md", "空槽 md")
	assert_eq(UiArtFlatTable.flat_spec("card_shop_disabled")["shadow"], "chip", "禁用卡 chip 投影")


func test_flat_spec_hover_brightens_normal() -> void:
	var hover := UiArtFlatTable.flat_spec("card_shop_hover")
	var normal_fill: Color = UiArtFlatTable.FLAT_FILLS["card_shop_normal"]
	assert_eq(hover["fill"], Color(normal_fill.lightened(0.07), 1.0), "*_hover 自动提亮一档")
	assert_eq(hover["radius"], "md", "hover 继承 base 圆角")
	assert_eq(hover["shadow"], "card", "hover 继承 base 投影")
	assert_false(hover["pressed"], "hover 非按下")
	var explicit := UiArtFlatTable.flat_spec("btn_primary_hover")
	assert_eq(explicit["fill"], Color(Color("F7B065"), 1.0), "显式表项 hover 不被二次提亮")
	assert_eq(explicit["radius"], "lg", "显式 hover 圆角")


func test_flat_spec_unknown_falls_back_to_panel_paper() -> void:
	var unknown := UiArtFlatTable.flat_spec("no_such_style_xyz")
	assert_eq(unknown["fill"], Color(Color("FFF6E6"), 0.97), "未知样式回退 panel_paper")
	assert_eq(unknown["radius"], "lg", "回退 panel_paper 圆角")
	assert_eq(unknown["shadow"], "card", "回退 panel_paper 缺省投影")
	assert_false(unknown["pressed"], "未知样式非按下")
	var pressed := UiArtFlatTable.flat_spec("no_such_style_pressed")
	assert_eq(pressed["fill"], Color(Color("FFF6E6"), 0.97), "未知 pressed 仍回退 panel_paper")
	assert_true(pressed["pressed"], "名字 *_pressed 即 pressed=true")


func test_pressed_flag_and_thin_delegate_same_source() -> void:
	assert_true(
		UiArtFlatTable.flat_spec("btn_primary_pressed")["pressed"], "btn_primary_pressed 按下"
	)
	assert_true(UiArtFlatTable.flat_spec("btn_paper_pressed")["pressed"], "btn_paper_pressed 按下")
	assert_false(UiArtFlatTable.flat_spec("btn_primary_normal")["pressed"], "normal 非按下")
	assert_true(UiArtFlatTable.flat_spec("chip_pressed")["pressed"], "未知名 *_pressed 也判按下")
	for name in ["panel_wood", "chip_paper", "card_shop_hover", "btn_primary_pressed", "unknown_x"]:
		assert_eq(
			UiArt._flat_spec(name), UiArtFlatTable.flat_spec(name), "_flat_spec(%s) 薄委托同源" % name
		)
	assert_true(UiArt.flat_style("chip_paper") is StyleBoxFlat, "flat_style 经薄委托仍可用")


func test_source_contract_helper_has_no_side_effects() -> void:
	var art_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(ART_SCRIPT))
	var helper_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(TABLE_SCRIPT))
	assert_ne(art_src, "", "读到 ui_art.gd 源码")
	assert_ne(helper_src, "", "读到 ui_art_flat_table.gd 源码")
	var art_lines := art_src.split("\n").size()
	assert_true(art_lines <= 250, "view/ui_art.gd 应 ≤250 行（现 %d）" % art_lines)
	assert_true(
		helper_src.contains("class_name UiArtFlatTable"), "helper 声明 class_name UiArtFlatTable"
	)
	assert_true(helper_src.contains("extends RefCounted"), "helper 是纯 RefCounted")
	assert_false(helper_src.contains("UiArt."), "helper 不反向引用 UiArt")
	assert_false(helper_src.contains("UiArtFlatTable."), "helper 不自引用静态路径")
	for token in [
		"StyleBox",
		"Control",
		"Node",
		"_style_cache",
		"_tex_cache",
		"static var",
		"Image",
		"Texture",
		"UiThemeConfig",
	]:
		assert_false(helper_src.contains(token), "helper 不碰 %s（纯常量表 + 解析）" % token)
	for tname in TABLE_NAMES:
		assert_true(helper_src.contains("const %s := {" % tname), "helper 持有 %s 真值" % tname)
	assert_true(
		helper_src.contains("static func flat_spec(name: String) -> Dictionary:"),
		"helper 暴露 flat_spec"
	)
	assert_true(helper_src.contains("push_warning("), "未知样式告警随迁")
	assert_false(art_src.contains('push_warning("UiArt: 未知扁平样式'), "UiArt 不再保留未知样式告警")
	for tname in TABLE_NAMES:
		assert_true(
			art_src.contains("const %s := UiArtFlatTable.%s" % [tname, tname]), "别名 %s" % tname
		)
	assert_true(
		art_src.contains("return UiArtFlatTable.flat_spec(name)"), "_flat_spec 薄委托转调 helper"
	)
	assert_true(art_src.contains("static func _build_flat("), "UiArt 保留 _build_flat")
	var styles_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/ui_art_styles.gd")
	)
	assert_true(
		styles_src.contains("UiArtFlatTable.flat_spec(name)"), "_build_flat 仍经 flat_spec 解析"
	)
	assert_true(
		art_src.contains("return UiArtStyles._build_flat(name, pad_l, pad_t, pad_r, pad_b)"),
		"_build_flat 薄委托转调 UiArtStyles"
	)
