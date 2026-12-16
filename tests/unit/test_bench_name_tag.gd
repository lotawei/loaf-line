extends GutTest

## 备战席棋子名标签：统一亮奶白字（主题 COL_PAPER_HI），不按精灵逐只变色；
## 文字叠半透明深色小药丸（alpha 0.45~0.55、圆角 6~8、无描边），
## 对最浅草窝底色的合成背景对比度仍 ≥ 4.5:1；字号走 theme.json 的 caption 档。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func after_each() -> void:
	UiThemeConfig.reset()
	UiThemeConfig.reload()


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _live_buttons(row: Container) -> Array:
	var out: Array = []
	for c in row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _channel(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


func _luminance(c: Color) -> float:
	return 0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b)


func _contrast_ratio(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _composite(fg: Color, bg: Color) -> Color:
	var a := fg.a
	return Color(
		fg.r * a + bg.r * (1.0 - a), fg.g * a + bg.g * (1.0 - a), fg.b * a + bg.b * (1.0 - a), 1.0
	)


func test_bench_piece_name_tag_is_bright_on_dark_pill_with_contrast() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2})
	demo._refresh_phase()
	await get_tree().process_frame
	var btn: Button = _live_buttons(demo._shop_bench_row)[0]
	assert_almost_eq(btn.size.x, BenchRowView.SLOT_WIDTH, 1.0, "备战席格子仍是 76 宽")
	var tag := btn.get_node_or_null("NameTag") as Label
	assert_not_null(tag, "有棋子的备战席格位应有 NameTag")
	if tag == null:
		return
	assert_eq(tag.text, "仓鼠腮帮★2", "标签显示名字+星级")
	var fs := tag.get_theme_font_size("font_size")
	assert_eq(fs, UiThemeConfig.font_size("caption"), "字号走 theme.json 的 caption 档")
	assert_gte(fs, 13, "字号不小于 caption 档（默认 13）")
	var text_col := tag.get_theme_color("font_color")
	assert_eq(text_col, UiArt.COL_PAPER_HI, "统一亮奶白字（主题 COL_PAPER_HI），不逐精灵配色")
	assert_gt(text_col.get_luminance(), 0.85, "文字是亮色")
	var sb := tag.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(sb, "名字标签叠半透明深色小药丸")
	if sb != null:
		## float32 下 0.55 会略大于 0.55，留 1e-4 容差
		assert_gte(sb.bg_color.a, 0.45, "药丸 alpha ≥ 0.45")
		assert_lte(sb.bg_color.a, 0.55 + 0.0001, "药丸 alpha ≤ 0.55")
		assert_lt(sb.bg_color.get_luminance(), 0.05, "药丸是深色")
		assert_between(sb.corner_radius_top_left, 6, 8, "药丸圆角 6~8")
		assert_eq(sb.corner_radius_bottom_right, sb.corner_radius_top_left, "四角同圆角")
		var borders := (
			sb.border_width_left
			+ sb.border_width_top
			+ sb.border_width_right
			+ sb.border_width_bottom
		)
		assert_eq(borders, 0, "药丸无描边")
		## 最坏情况：药丸压在元素最亮的草窝色 #FFF6E6 上，合成底与亮字仍须 ≥ 4.5:1
		var worst := _composite(sb.bg_color, UiArt.COL_PAPER_HI)
		assert_gte(
			_contrast_ratio(text_col, worst),
			4.5,
			"最浅草窝上合成底对比度须 ≥ 4.5:1（实得 %.2f）" % _contrast_ratio(text_col, worst)
		)
		var on_dock := _composite(sb.bg_color, UiArt.COL_SHADOW)
		assert_gte(
			_contrast_ratio(text_col, on_dock),
			4.5,
			"深色磨砂底上对比度须 ≥ 4.5:1（实得 %.2f）" % _contrast_ratio(text_col, on_dock)
		)
	var br := btn.get_global_rect()
	var tr := tag.get_global_rect()
	assert_true(br.grow(0.5).encloses(tr), "标签完整落在格位内：%s vs %s" % [tr, br])
	assert_lte(tr.size.x, BenchRowView.SLOT_WIDTH + 0.5, "标签不超出格位宽度")
	assert_gt(tr.position.y, btn.global_position.y + 54.0, "标签在棋子立绘下方")
	assert_almost_eq(btn.get_theme_color("font_color").a, 0.0, 0.01, "按钮自绘深墨字已隐藏")
	## 空位没有名字标签，仍是透明的「+」
	var empty: Button = _live_buttons(demo._shop_bench_row)[1]
	assert_null(empty.get_node_or_null("NameTag"), "空格位不画名字标签")
	assert_almost_eq(empty.get_theme_color("font_color").a, 0.0, 0.01, "空格「+」仍透明")


func test_bench_name_tag_is_identical_for_all_six_units() -> void:
	var tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var host := Control.new()
	add_child_autofree(host)
	var colors: Array = []
	for unit_id in [
		"snore_cotton",
		"possum_flop",
		"hamster_cheek",
		"corgi_wiggle",
		"otter_towel",
		"sparrow_chorus"
	]:
		var btn := UnitCard.bench_slot_button(
			"%s★1" % UnitSprites.LEAN_NAMES[unit_id], tex, false, 76.0, 0
		)
		host.add_child(btn)
		var tag := btn.get_node("NameTag") as Label
		assert_not_null(tag)
		if tag != null:
			colors.append(tag.get_theme_color("font_color"))
			assert_eq(tag.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	for i in colors.size():
		assert_eq(colors[i], UiArt.COL_PAPER_HI, "所有棋子统一同一个亮色字，不按精灵变色 #%d" % i)


func test_bench_piece_with_item_keeps_width_and_star_and_shows_in_lineup() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("equip_bench_item", {"index": 0, "item_id": "lemon_slice"})
	demo._refresh_phase()
	await get_tree().process_frame
	var btn: Button = _live_buttons(demo._shop_bench_row)[0]
	assert_true(btn.text.find("·柠檬片") >= 0, "完整文案仍保留在 btn.text：%s" % btn.text)
	assert_almost_eq(btn.size.x, BenchRowView.SLOT_WIDTH, 1.0, "长文案不把备战席格子撑宽")
	var tag := btn.get_node_or_null("NameTag") as Label
	assert_not_null(tag)
	if tag != null:
		assert_eq(tag.text, "水獭毛巾★1", "标签保留名字+星级，不被饰品后缀挤掉")
		assert_true(btn.get_global_rect().grow(0.5).encloses(tag.get_global_rect()), "标签不出格")
	## 旧 LINEUP 入口会被 view 收回商店，商店底部队列仍是同一条亮色 NameTag。
	run.go_to_lineup()
	demo._refresh_phase()
	await get_tree().process_frame
	var again_btn: Button = _live_buttons(demo._shop_bench_row)[0]
	var again_tag := again_btn.get_node_or_null("NameTag") as Label
	assert_not_null(again_tag, "收回到商店后备战席仍使用亮色 NameTag")
	if again_tag != null:
		assert_eq(again_tag.text, "水獭毛巾★1")
		assert_eq(again_tag.get_theme_color("font_color"), UiArt.COL_PAPER_HI)
		var sb := again_tag.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(sb.border_width_left, 0, "备战席药丸也无描边")


func test_bench_name_tag_font_size_follows_theme_json() -> void:
	UiThemeConfig.use_data({"font_size": {"caption": 15}})
	var tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var btn := UnitCard.bench_slot_button("呼噜棉棉★1", tex, false, 76.0, 0)
	add_child_autofree(btn)
	var tag := btn.get_node_or_null("NameTag") as Label
	assert_not_null(tag)
	if tag != null:
		assert_eq(tag.get_theme_font_size("font_size"), 15, "字号跟 theme.json caption 走，不写死")
