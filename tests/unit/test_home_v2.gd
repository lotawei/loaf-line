extends GutTest

## 首页 v2（队列 `ux-home-v2`；规格 docs/design/ui-redesign/ux-refresh.md §1）：
## 顶部栏三件统一 64 高（HomeProfilePill 纸胶囊 + 52 头像 + 22 号等级 / HomeCoinPill 64 /
## BtnSettings 64×64 纯图标圆钮，右侧组 HomeTopRight gap 12 贴右）；
## 底部统计条 HomeStats 三张等宽×100 纸卡（上排标签 + 32 圆底图标、下排 32 号数值，
## 真实数据 + HomeValueRoller 保留）；TitlePlaque 改纸卡 276×88 圆角 26 柔影。
## 保留契约节点名与 HomeTitleBadge；无描边；en_US 不溢出；空 meta 不写死数字。

var _rec: Dictionary = {}


func before_each() -> void:
	_rec = {}
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	DailyChallenge.override_today("")
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	DailyChallenge.override_today("")
	SaveStore.set_shared(MemorySaveStore.new())


func _hooks() -> Dictionary:
	return {
		"on_start": func() -> void: _rec["start"] = int(_rec.get("start", 0)) + 1,
		"on_settings": func() -> void: _rec["settings"] = int(_rec.get("settings", 0)) + 1,
		"on_continue": func() -> void: _rec["continue"] = int(_rec.get("continue", 0)) + 1,
		"on_daily": func() -> void: _rec["daily"] = int(_rec.get("daily", 0)) + 1,
	}


func _title(data: Dictionary = {}, size: Vector2 = Vector2(720, 1560)) -> Control:
	var host := Control.new()
	host.size = size
	add_child_autofree(host)
	var root := TitleScreen.new().build(host, _hooks(), data)
	root.visible = true
	_settle(root)
	return root


func _settle(root: Node) -> void:
	for node in root.find_children("ValueRoller", "", true, false):
		var roller := node as HomeValueRoller
		if roller != null:
			roller.set_process(false)
			roller._process(10.0)


func _n(root: Node, node_name: String) -> Control:
	return root.find_child(node_name, true, false) as Control


func _label(root: Node, node_name: String) -> Label:
	return root.find_child(node_name, true, false) as Label


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4E00 and code <= 0x9FFF:
			return true
	return false


func _text_w(label: Label, text: String) -> float:
	var font := label.get_theme_font("font")
	if font == null:
		return 0.0
	return (
		font
		. get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")
		)
		. x
	)


func _is_borderless(sb: StyleBox) -> bool:
	if not (sb is StyleBoxFlat):
		return false
	var flat := sb as StyleBoxFlat
	return (
		(
			flat.border_width_left
			+ flat.border_width_right
			+ flat.border_width_top
			+ flat.border_width_bottom
		)
		== 0
	)


func test_top_bar_three_items_unified_64_high_and_vertically_centered() -> void:
	var title := _title({"level": 3, "coins": 1260})
	var bar := _n(title, "HomeTopBar")
	assert_not_null(bar, "HomeTopBar 存在")
	assert_eq(bar.get_global_rect().position, Vector2(28, 44), "TopBar 坐标 (28,44)")
	assert_eq(bar.size, Vector2(664, 72), "TopBar 尺寸 664×72")

	var pill := _n(title, "HomeProfilePill")
	var coin := _n(title, "HomeCoinPill")
	var settings := _n(title, "BtnSettings") as Button
	assert_not_null(pill, "HomeProfilePill 存在")
	assert_not_null(coin, "HomeCoinPill 存在")
	assert_not_null(settings, "BtnSettings 存在")
	if pill == null or coin == null or settings == null:
		return
	assert_eq(pill.size.y, 64.0, "等级胶囊高 64")
	assert_eq(coin.size.y, 64.0, "金币胶囊高 64")
	assert_eq(settings.size, Vector2(64, 64), "设置圆钮 64×64")

	## 三者垂直中心线一致（y=44+36=80）。
	for ctrl in [pill, coin, settings]:
		var r: Rect2 = ctrl.get_global_rect()
		assert_almost_eq(r.position.y + r.size.y * 0.5, 80.0, 0.01, "垂直中心 80")

	## 右侧组贴右：设置右缘 692（屏幕右边距 28），金币与设置 gap 12。
	var right := _n(title, "HomeTopRight")
	assert_not_null(right, "HomeTopRight 右侧组存在")
	if right == null:
		return
	assert_eq(right.get_global_rect().end.x, 692.0, "右侧组右缘贴 692")
	var sr: Rect2 = settings.get_global_rect()
	var cr: Rect2 = coin.get_global_rect()
	assert_eq(sr.position.x + sr.size.x, 692.0, "设置钮右缘 692")
	assert_almost_eq(sr.position.x - cr.end.x, 12.0, 0.01, "金币胶囊与设置钮 gap 12")
	assert_eq(coin.get_parent(), right, "HomeCoinPill 在 HomeTopRight 内")
	assert_eq(settings.get_parent(), right, "BtnSettings 在 HomeTopRight 内")
	assert_eq(pill.get_parent(), bar, "HomeProfilePill 在 HomeTopBar 内")
	assert_true(
		right.get_global_rect().position.x >= pill.get_global_rect().end.x + 8.0, "等级胶囊与右侧组不重叠"
	)


func test_profile_pill_avatar_level_and_flat_pill_styles() -> void:
	var title := _title({"level": 12, "coins": 1260})
	var pill := _n(title, "HomeProfilePill")
	var avatar := _n(title, "HomeAvatar")
	var level := _label(title, "HomeLevelLabel")
	assert_not_null(pill)
	assert_not_null(avatar)
	assert_not_null(level)
	if pill == null or avatar == null or level == null:
		return
	assert_eq(avatar.size, Vector2(52, 52), "头像 52×52")
	var av_sb := (avatar as Panel).get_theme_stylebox("panel")
	assert_true(av_sb is StyleBoxFlat, "头像纸底 StyleBoxFlat")
	if av_sb is StyleBoxFlat:
		assert_eq((av_sb as StyleBoxFlat).corner_radius_top_left, 26, "头像是圆形（圆角 26）")
		assert_true(_is_borderless(av_sb), "头像无描边")
	var icon := _n(title, "HomeAvatarIcon") as TextureRect
	assert_not_null(icon, "头像 cat 图标")
	if icon != null:
		assert_eq(icon.size, Vector2(28, 28), "cat 图标 28")
		assert_eq(icon.texture, UiIcons.texture("cat", UiArt.COL_WOOD), "cat 图标 #B5784E")
	assert_eq(level.text, "Lv.12 小老板", "等级明文")
	assert_eq(level.get_theme_font_size("font_size"), 22, "等级 22 号")
	assert_eq(level.get_theme_font("font"), HomeTabBar.bold_font(), "等级粗体")
	assert_true(_text_w(level, level.text) <= level.size.x + 0.5, "等级文本不溢出自身宽")
	var pill_sb := (pill as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(pill_sb, "等级胶囊纸底")
	if pill_sb != null:
		assert_true(_is_borderless(pill_sb), "等级胶囊无描边")
		assert_eq(pill_sb.corner_radius_top_left, 32, "胶囊圆角 32（高 64）")
		assert_eq(pill_sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.90), "纸底 #FFF6E6E6")
		assert_eq(pill_sb.shadow_size, 12, "柔影 blur 12")
		assert_eq(pill_sb.shadow_offset, Vector2(0, 4))
	## 头像与等级横向不重叠：头像 x=16、宽 52，等级从 x=78 起。
	var ar: Rect2 = avatar.get_global_rect()
	var lr: Rect2 = level.get_global_rect()
	assert_true(lr.position.x >= ar.end.x + 8.0, "等级在头像右侧不重叠")


func test_coin_pill_icon_label_and_settings_circle_button() -> void:
	var title := _title({"level": 3, "coins": 1260})
	var coin := _n(title, "HomeCoinPill")
	var icon := _n(title, "HomeCoinIcon") as TextureRect
	var label := _label(title, "HomeCoinsLabel")
	var settings := _n(title, "BtnSettings") as Button
	assert_not_null(coin)
	assert_not_null(icon)
	assert_not_null(label)
	assert_not_null(settings)
	if coin == null or icon == null or label == null or settings == null:
		return
	assert_eq(icon.size, Vector2(28, 28), "金币图标 28")
	assert_eq(icon.texture, UiIcons.texture("coin", Color("D99A1E")), "金币图标 #D99A1E")
	assert_true(icon.position.x >= 16.0 - 0.5, "金币图标左内边距约 18")
	assert_eq(label.text, "1,260", "金币千分位")
	assert_eq(label.get_theme_font_size("font_size"), 26, "金币数字 26 号")
	assert_eq(label.get_theme_font("font"), HomeTabBar.bold_font(), "金币数字粗体")
	assert_true(label.position.x >= icon.position.x + icon.size.x, "金币数字在图标右侧不重叠")
	assert_true(label.position.x + label.size.x <= coin.size.x + 0.5, "金币数字不越胶囊")

	var coin_sb := (coin as Panel).get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(coin_sb)
	if coin_sb != null:
		assert_true(_is_borderless(coin_sb), "金币胶囊无描边")
		assert_eq(coin_sb.corner_radius_top_left, 32, "胶囊圆角 32")
		assert_eq(coin_sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.90), "纸底 #FFF6E6E6")
		assert_eq(coin_sb.shadow_size, 12)
		assert_eq(coin_sb.shadow_offset, Vector2(0, 4))

	## 设置圆钮：纯图标（SettingsIcon 30×30），保留 title.settings 文本 / tooltip 供契约与无障碍。
	assert_eq(settings.text, I18n.t("title.settings"), "设置按钮 text 契约保留")
	assert_eq(settings.tooltip_text, I18n.t("title.settings"), "无障碍 tooltip")
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := settings.get_theme_stylebox(state)
		assert_true(sb is StyleBoxFlat, "设置钮 %s 是 StyleBoxFlat" % state)
		if sb is StyleBoxFlat:
			assert_true(_is_borderless(sb), "设置钮 %s 无描边" % state)
	var normal_sb := settings.get_theme_stylebox("normal") as StyleBoxFlat
	if normal_sb != null:
		assert_eq(normal_sb.corner_radius_top_left, 32, "圆形（圆角 32）")
		assert_eq(normal_sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.90), "纸底")
	var sicon := _n(title, "SettingsIcon") as TextureRect
	assert_not_null(sicon, "SettingsIcon 矢量图标")
	if sicon != null:
		assert_eq(sicon.size, Vector2(30, 30), "图标 30")
		assert_eq(sicon.texture, UiIcons.texture("settings", UiArt.COL_INK), "图标墨色")
	settings.pressed.emit()
	assert_eq(int(_rec.get("settings", 0)), 1, "设置钮仍触发 on_settings")


func test_stats_strip_three_equal_cards_210_by_100_with_icon_circles() -> void:
	var title := _title(
		{
			"level": 3,
			"coins": 1260,
			"wins": 46,
			"codex_done": 18,
			"codex_total": 24,
			"deepest": 6,
		}
	)
	var stats := _n(title, "HomeStats")
	assert_not_null(stats, "HomeStats 容器存在")
	if stats != null:
		assert_eq(stats.get_global_rect(), Rect2(32, 1274, 656, 100), "HomeStats (32,1274) 656×100")
	var widths: Array = []
	var ids := ["wins", "codex", "deepest"]
	var captions := {
		"wins": "home.stat.wins", "codex": "home.stat.codex", "deepest": "home.stat.deepest"
	}
	var icons := {"wins": "trophy", "codex": "book_open", "deepest": "flag"}
	for i in ids.size():
		var id: String = ids[i]
		var card := _n(title, "HomeStatCard_%s" % id)
		assert_not_null(card, "统计卡 %s" % id)
		if card == null:
			continue
		assert_eq(card.get_parent(), stats, "统计卡在 HomeStats 内")
		var r: Rect2 = card.get_global_rect()
		assert_eq(r.position.y, 1274.0, "%s y=1274" % id)
		assert_eq(r.size.y, 100.0, "%s 高 100" % id)
		assert_almost_eq(r.size.x, (656.0 - 24.0) / 3.0, 0.05, "%s 等宽 fill" % id)
		assert_almost_eq(r.position.x, 32.0 + float(i) * ((656.0 - 24.0) / 3.0 + 12.0), 0.05)
		widths.append(r.size.x)
		var sb := (card as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_true(_is_borderless(sb), "%s 无描边" % id)
			assert_eq(sb.corner_radius_top_left, 26, "%s 圆角 26" % id)
			assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.92), "%s 纸底 #FFF6E6EB" % id)
			assert_eq(sb.shadow_size, 14, "%s 柔影 14" % id)
			assert_eq(sb.shadow_offset, Vector2(0, 6))
		var top := _n(title, "HomeStatTop_%s" % id)
		assert_not_null(top, "%s 上排容器" % id)
		var caption := _label(title, "HomeStatCaption_%s" % id)
		assert_not_null(caption)
		if caption != null:
			assert_eq(caption.text, I18n.t(str(captions[id])), "%s 标签文案" % id)
			assert_eq(caption.get_theme_font_size("font_size"), 19, "%s 标签 19 号" % id)
			assert_true(_text_w(caption, caption.text) <= caption.size.x + 0.5, "%s 标签不溢出" % id)
		var icon_bg := _n(title, "HomeStatIconBg_%s" % id)
		assert_not_null(icon_bg, "%s 图标圆底" % id)
		if icon_bg != null:
			assert_eq(icon_bg.size, Vector2(32, 32), "%s 圆底 32×32" % id)
			var ib_sb := (icon_bg as Panel).get_theme_stylebox("panel") as StyleBoxFlat
			assert_not_null(ib_sb)
			if ib_sb != null:
				assert_eq(ib_sb.corner_radius_top_left, 16, "%s 圆底圆形" % id)
				assert_true(_is_borderless(ib_sb), "%s 圆底无描边" % id)
			var ib_rect: Rect2 = icon_bg.get_global_rect()
			var card_rect: Rect2 = card.get_global_rect()
			assert_true(card_rect.grow(0.5).encloses(ib_rect), "%s 图标圆底在卡内" % id)
			assert_true(ib_rect.end.x <= card_rect.end.x - 8.0, "%s 图标圆底靠右内边距" % id)
		var icon := _n(title, "HomeStatIcon_%s" % id) as TextureRect
		assert_not_null(icon, "%s 图标" % id)
		if icon != null:
			assert_eq(icon.size, Vector2(18, 18), "%s 图标 18" % id)
			assert_true(UiIcons.has_icon(str(icons[id])), "图标库有 %s" % str(icons[id]))
			assert_not_null(icon.texture, "%s 图标贴图非空" % id)
		var value := _label(title, "HomeStatValue_%s" % id)
		assert_not_null(value)
		if value != null:
			assert_eq(value.get_theme_font_size("font_size"), 32, "%s 数值 32 号" % id)
			assert_eq(value.get_theme_font("font"), HomeTabBar.bold_font(), "%s 数值粗体" % id)
			assert_true(_text_w(value, value.text) <= value.size.x + 0.5, "%s 数值不溢出" % id)
	assert_eq(widths.size(), 3)
	if widths.size() == 3:
		assert_almost_eq(float(widths[0]), float(widths[1]), 0.01, "三卡等宽")
		assert_almost_eq(float(widths[1]), float(widths[2]), 0.01, "三卡等宽")
	## 数据仍由真实 data 驱动：46 / 18 / 6。
	assert_eq(_label(title, "HomeStatValue_wins").text, "46")
	assert_eq(_label(title, "HomeStatValue_codex").text, "18 / 24")
	assert_eq(_label(title, "HomeStatValue_deepest").text, "6 回合")
	## 与底部 TabBar 留 22px。
	var bar := _n(title, "HomeTabBar") as Control
	if bar != null:
		assert_almost_eq(bar.get_global_rect().position.y - 1374.0, 22.0, 0.01, "统计条与 TabBar 留 22")


func test_title_plaque_is_paper_card_276_by_88() -> void:
	var title := _title()
	var plaque := _n(title, "TitlePlaque") as PanelContainer
	assert_not_null(plaque, "TitlePlaque 节点保留")
	if plaque == null:
		return
	assert_eq(plaque.position, Vector2(222, 120), "坐标不变")
	assert_eq(plaque.size, Vector2(276, 88), "尺寸不变 276×88")
	var sb := plaque.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "改为 StyleBoxFlat 纸卡")
	if sb != null:
		assert_eq(sb.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "纸底 #FFF6E6F2")
		assert_eq(sb.corner_radius_top_left, 26, "圆角 26")
		assert_eq(sb.shadow_size, 16, "柔影 blur 16")
		assert_eq(sb.shadow_offset, Vector2(0, 6))
		assert_true(_is_borderless(sb), "无描边")
		assert_eq(str(sb.get_meta("flat", "")), "", "不再是木框样式（无 panel_wood meta）")
	var main := _label(title, "TitleMain")
	assert_eq(main.text, I18n.t("title.main"))
	assert_eq(main.get_theme_font_size("font_size"), 40, "标题 40 号")
	var sub := _label(title, "TitleSub")
	assert_eq(sub.text, I18n.t("title.sub"))
	assert_eq(sub.get_theme_font_size("font_size"), 16, "副标 16 号")


func test_en_us_top_bar_and_stats_do_not_overflow_or_leak_cjk() -> void:
	assert_true(I18n.set_locale("en_US"), "盘上英文表可切换")
	var title := _title(
		{
			"level": 12,
			"coins": 1234567,
			"wins": 46,
			"codex_done": 18,
			"codex_total": 24,
			"deepest": 6,
		}
	)
	var bar := _n(title, "HomeTopBar")
	var pill := _n(title, "HomeProfilePill")
	var right := _n(title, "HomeTopRight")
	var settings := _n(title, "BtnSettings") as Control
	var level := _label(title, "HomeLevelLabel")
	var coins := _label(title, "HomeCoinsLabel")
	assert_not_null(bar)
	assert_not_null(pill)
	assert_not_null(right)
	assert_not_null(settings)
	assert_not_null(level)
	assert_not_null(coins)
	if bar == null or pill == null or right == null or settings == null or level == null:
		return
	assert_eq(settings.get_global_rect().end.x, 692.0, "en_US 设置圆钮右缘仍 692（不撑宽）")
	assert_true(settings.size.x == 64.0, "en_US 设置钮宽 64")
	assert_false(_has_cjk(level.text), "en_US 等级无中文：%s" % level.text)
	assert_false(_has_cjk(coins.text), "en_US 金币无中文：%s" % coins.text)
	assert_true(_text_w(level, level.text) <= level.size.x + 0.5, "en_US 等级不溢出")
	var pr: Rect2 = pill.get_global_rect()
	var rr: Rect2 = right.get_global_rect()
	assert_true(pr.end.x <= rr.position.x - 8.0, "en_US 等级胶囊不压右侧组（%s vs %s）" % [str(pr), str(rr)])
	assert_true(rr.end.x <= 692.5, "右侧组不出屏")
	for id in ["wins", "codex", "deepest"]:
		var caption := _label(title, "HomeStatCaption_%s" % id)
		var value := _label(title, "HomeStatValue_%s" % id)
		assert_not_null(caption)
		assert_not_null(value)
		if caption != null:
			assert_false(_has_cjk(caption.text), "en_US 标签无中文：%s" % caption.text)
			assert_true(_text_w(caption, caption.text) <= caption.size.x + 0.5, "%s en 标签不溢出" % id)
		if value != null:
			assert_false(_has_cjk(value.text), "en_US 数值无中文：%s" % value.text)
			assert_true(_text_w(value, value.text) <= value.size.x + 0.5, "%s en 数值不溢出" % id)


func test_empty_meta_shows_zero_values_and_badge_hidden() -> void:
	var title := _title({})
	assert_eq(_label(title, "HomeLevelLabel").text, "Lv.1 小老板", "默认等级 1")
	assert_eq(_label(title, "HomeCoinsLabel").text, "0", "金币 0")
	assert_eq(_label(title, "HomeStatValue_wins").text, "0")
	assert_eq(_label(title, "HomeStatValue_codex").text, "0 / 0")
	assert_eq(_label(title, "HomeStatValue_deepest").text, "—", "无最深记录 —")
	var badge := _n(title, "HomeTitleBadge")
	assert_not_null(badge, "HomeTitleBadge 节点保留")
	if badge != null:
		assert_false(badge.visible, "未佩戴隐藏不占位")


func test_title_badge_fits_new_top_bar_without_overlap() -> void:
	for locale in ["zh_CN", "en_US"]:
		I18n.reset()
		assert_true(I18n.set_locale(locale))
		var title_text := "午睡冠军" if locale == "zh_CN" else "Nap Champion"
		var title := _title({"level": 3, "coins": 12, "title": title_text})
		var badge := _n(title, "HomeTitleBadge")
		assert_not_null(badge, "[%s] HomeTitleBadge 存在" % locale)
		if badge == null:
			continue
		assert_true(badge.visible, "[%s] 佩戴后显示" % locale)
		var rect: Rect2 = badge.get_global_rect()
		var pill_rect: Rect2 = _n(title, "HomeProfilePill").get_global_rect()
		var coin_rect: Rect2 = _n(title, "HomeCoinPill").get_global_rect()
		var settings_rect: Rect2 = _n(title, "BtnSettings").get_global_rect()
		assert_false(rect.intersects(pill_rect), "[%s] 称号胶囊不压等级胶囊" % locale)
		assert_false(rect.intersects(coin_rect), "[%s] 称号胶囊不压金币胶囊" % locale)
		assert_false(rect.intersects(settings_rect), "[%s] 称号胶囊不压设置钮" % locale)
		assert_true(rect.end.x <= 720.5, "[%s] 称号胶囊不出屏" % locale)
		assert_true(rect.end.y <= 120.0, "[%s] 称号胶囊不压到标题木牌 y=120" % locale)
		var label := _label(title, "HomeTitleBadgeLabel")
		assert_eq(label.text, title_text, "[%s] 明文 = 佩戴称号" % locale)
		assert_true(_text_w(label, label.text) <= label.size.x + 0.5, "[%s] 明文不溢出" % locale)
	I18n.reset()
