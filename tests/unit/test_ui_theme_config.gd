extends GutTest

## UI 主题配置（data/ui/theme.json）：
## JSON 可读、缺文件/缺字段回退内置默认、改字号与间距能全局生效、圆角/投影 token 可读、矢量图标平滑齐整。

const THEME_JSON := "res://data/ui/theme.json"
const TMP_THEME := "user://ui_theme_test_partial.json"
const RUN_DEMO := preload("res://view/run_demo.tscn")


func after_each() -> void:
	UiThemeConfig.reset()
	UiThemeConfig.reload()


func test_theme_json_ships_required_tokens_and_readable_sizes() -> void:
	assert_true(FileAccess.file_exists(THEME_JSON), "须跟踪 data/ui/theme.json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(THEME_JSON))
	assert_true(parsed is Dictionary, "theme.json 须是合法 JSON 对象")
	var raw: Dictionary = parsed
	assert_true(str(raw.get("font_family", "")).begins_with("res://"), "font_family 须是资源路径")
	var sizes: Dictionary = raw.get("font_size", {})
	for token in ["title", "h1", "h2", "body", "caption", "small", "number"]:
		assert_true(sizes.has(token), "缺字号 token：%s" % token)
	assert_gte(int(sizes.get("body", 0)), 16, "默认正文字号至少 16")
	assert_gte(int(sizes.get("caption", 0)), 13, "默认注释字号至少 13")
	assert_gt(int(sizes.get("title", 0)), int(sizes.get("h1", 0)), "标题层级须递减")
	var spacing: Dictionary = raw.get("spacing", {})
	for token in ["xs", "sm", "md", "lg", "xl"]:
		assert_true(spacing.has(token), "缺间距 token：%s" % token)
	assert_eq(int(spacing.get("xs", 0)), 4)
	assert_eq(int(spacing.get("sm", 0)), 8)
	assert_eq(int(spacing.get("md", 0)), 12)
	assert_eq(int(spacing.get("lg", 0)), 16)
	assert_eq(int(spacing.get("xl", 0)), 24)
	var radius: Dictionary = raw.get("radius", {})
	for token in ["xs", "sm", "md", "lg", "xl", "pill"]:
		assert_true(radius.has(token), "缺圆角 token：%s" % token)
	assert_eq(int(radius.get("md", 0)), 12, "卡面圆角 12")
	assert_eq(int(radius.get("lg", 0)), 16, "面板/按钮圆角 16")
	assert_eq(int(radius.get("pill", 0)), 999, "胶囊全圆角")
	var shadow: Dictionary = raw.get("shadow", {})
	for token in ["blur", "offset_y", "alpha_pct", "small_blur", "small_alpha_pct"]:
		assert_true(shadow.has(token), "缺投影 token：%s" % token)
	assert_eq(int(shadow.get("blur", 0)), 8, "柔和投影 blur 8")
	assert_eq(int(shadow.get("offset_y", 0)), 2, "柔和投影向下偏移 2")
	assert_eq(int(shadow.get("alpha_pct", 0)), 18, "柔和投影 alpha 18%")


func test_loader_reads_json_values() -> void:
	var data := UiThemeConfig.load_data(THEME_JSON)
	assert_eq(int(data["font_size"]["body"]), 16)
	assert_eq(int(data["font_size"]["caption"]), 13)
	assert_eq(int(data["spacing"]["md"]), 12)
	assert_eq(int(data["radius"]["md"]), 12)
	assert_eq(int(data["shadow"]["blur"]), 8)
	assert_eq(int(data["shadow"]["alpha_pct"]), 18)


func test_missing_file_and_fields_fall_back_to_defaults() -> void:
	var missing := UiThemeConfig.load_data("res://data/ui/__not_there__.json")
	assert_eq(int(missing["font_size"]["body"]), 16, "缺文件回退内置正文字号")
	assert_eq(int(missing["spacing"]["md"]), 12, "缺文件回退内置间距")
	assert_eq(int(missing["radius"]["md"]), 12, "缺文件回退内置圆角")
	assert_eq(int(missing["shadow"]["blur"]), 8, "缺文件回退内置柔影")

	var f := FileAccess.open(TMP_THEME, FileAccess.WRITE)
	assert_not_null(f)
	f.store_string('{"font_size": {"body": 21}, "spacing": {"md": 20}}')
	f.close()
	var partial := UiThemeConfig.load_data(TMP_THEME)
	assert_eq(int(partial["font_size"]["body"]), 21, "有值的字段生效")
	assert_eq(int(partial["font_size"]["title"]), 40, "缺的字段回退默认")
	assert_eq(int(partial["spacing"]["md"]), 20, "间距有值字段生效")
	assert_eq(int(partial["spacing"]["lg"]), 16, "缺的间距回退默认")
	assert_eq(int(partial["radius"]["md"]), 12, "缺 radius 整组回退默认")
	assert_eq(int(partial["shadow"]["blur"]), 8, "缺 shadow 整组回退默认")
	assert_eq(str(partial["font_family"]), "res://fonts/cjk_ui_font.tres", "缺字体回退默认")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_THEME))


func test_changing_font_size_takes_effect_everywhere() -> void:
	UiThemeConfig.use_data({"font_size": {"body": 22, "caption": 15, "title": 44}})
	assert_eq(UiArt.font_size("body"), 22)
	assert_eq(UiArt.font_size("caption"), 15)
	assert_eq(UiArt.font_size("title"), 44)
	assert_eq(UiThemeConfig.build_theme().default_font_size, 22, "Theme 默认字号跟 JSON 走")
	var btn := Button.new()
	UiArt.style_button(btn, "primary")
	assert_eq(btn.get_theme_font_size("font_size"), 22, "按钮字号跟 body token 走")
	var label := Label.new()
	UiArt.ink_text(label, UiThemeConfig.font_size("caption"))
	assert_eq(label.get_theme_font_size("font_size"), 15)
	btn.free()
	label.free()


func test_changing_spacing_tokens_reflows_ui() -> void:
	UiThemeConfig.use_data({"spacing": {"xs": 5, "sm": 9, "md": 20, "lg": 26, "xl": 30}})
	assert_eq(UiArt.space("md"), 20)
	var st := UiArt.button_styles("primary")
	var normal := st["normal"] as StyleBoxFlat
	assert_eq(normal.content_margin_left, 26.0, "按钮左右内边距跟 lg token 走")
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	var body_sep: int = (demo._shop_panel as Control).get_theme_constant("separation")
	assert_eq(body_sep, 9, "商店面板块间距跟 sm token 走（压矮货架）")
	var offers_sep: int = (demo._shop_row as Control).get_theme_constant("separation")
	assert_eq(offers_sep, 9, "商店 5 张卡间距跟 sm token 走")
	var hud: HBoxContainer = demo._hud_bar as HBoxContainer
	assert_eq(hud.get_theme_constant("separation"), 20, "HUD 左右两组间距跟 md token 走")
	var board_block := demo._board_block as Control
	assert_eq(board_block.get_theme_constant("separation"), 9, "棋盘区块间距跟 sm token 走")


func test_vector_icons_are_smooth_not_pixel_hard() -> void:
	assert_gte(UiIcons.names().size(), 8, "主要按钮都要有图标")
	for required in ["coin", "interest", "exit", "refresh", "deploy", "sell", "freeze", "back"]:
		assert_true(UiIcons.has_icon(required), "缺图标：%s" % required)
	for key in UiIcons.names():
		var tex := UiIcons.texture(str(key))
		assert_not_null(tex, "%s 贴图应生成" % key)
		if tex == null:
			continue
		var img := tex.get_image()
		assert_eq(img.get_width(), UiIcons.SIZE, "%s 矢量光栅宽度" % key)
		assert_eq(img.get_height(), UiIcons.SIZE, "%s 矢量光栅高度" % key)
		var solid := 0
		var soft := 0
		for y in img.get_height():
			for x in img.get_width():
				var a := img.get_pixel(x, y).a
				if a >= 0.99:
					solid += 1
				elif a > 0.01:
					soft += 1
		var total := img.get_width() * img.get_height()
		assert_gt(solid, int(total * 0.04), "%s 不许是空图" % key)
		assert_lt(solid, int(total * 0.80), "%s 不许是实心方框" % key)
		assert_gt(soft, 40, "%s 边缘须有抗锯齿过渡（不是 0/255 硬像素）" % key)
	assert_null(UiIcons.texture("__no_such_icon__"), "未知图标返回空，不画方框")


func test_main_buttons_carry_icons_and_short_labels() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	if str(demo._run.shop_event().get("state", "")) == "pending":
		demo._run.skip_shop_event()
	demo._refresh_phase()
	await get_tree().process_frame
	for btn in [
		demo._shop_sheet.reroll,
		demo._shop_sheet.auto,
		demo._btn_sell,
		demo._btn_shop_cta,
		demo._shop_sheet.accept,
		demo._shop_sheet.skip,
	]:
		var b := btn as Button
		assert_not_null(b, "主按钮须存在")
		assert_not_null(b.icon, "按钮 %s 须带平滑矢量图标" % b.text)
		assert_lte(b.text.length(), 6, "按钮 %s 文案须短，不做细长条纯文字" % b.text)
		assert_eq(b.icon.get_width(), UiIcons.SIZE)
		assert_eq(b.icon.get_height(), UiIcons.SIZE)
	## 货架卡顶只留「?」一个入口：不再叠「冻」小按钮（触屏冻结走长按，见 test_shop_freeze_long_press）
	var offer_btn: Button = demo._shop_row.get_child(0) as Button
	assert_null(offer_btn.get_node_or_null("FreezeChip"), "货架卡不再叠「冻」小按钮")
	assert_not_null(offer_btn.get_node_or_null("InfoChip"), "货架卡只保留左上「?」入口")
