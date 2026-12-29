extends GutTest

## 首页块构建按 顶栏/主体块 二分后的直测：
## view/title_screen_bar.gd（TitleScreenBar：flat/transparent_button_style/place/build_top_bar/
## fit_settings_row/build_title_plaque/build_boss/build_bubble）与
## view/title_screen_main.gd（TitleScreenMain：build_cta/secondary_visual/build_secondary/build_stats）。
## 节点名 / 坐标 / 文案 key / 信号接线逐字不变；TitleScreenParts 只留 12 个同名薄委托 + 常量别名。

const BAR_SRC := "res://view/title_screen_bar.gd"
const MAIN_SRC := "res://view/title_screen_main.gd"
const PARTS_SRC := "res://view/title_screen_parts.gd"

var _rec: Dictionary = {}


func before_each() -> void:
	_rec = {}
	I18n.reset()
	DailyChallenge.override_today("")
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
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


func _title(data: Dictionary = {}) -> Control:
	var host := Control.new()
	add_child_autofree(host)
	return TitleScreen.new().build(host, _hooks(), data)


func _node(root: Control, node_name: String) -> Control:
	return root.find_child(node_name, true, false) as Control


func test_bar_blocks_nodes_coordinates_and_wiring_baseline() -> void:
	var title := _title()
	var top_bar := _node(title, "HomeTopBar")
	assert_not_null(top_bar, "TopBar 节点")
	if top_bar != null:
		assert_eq(top_bar.position, Vector2(28, 44))
		assert_eq(top_bar.size, Vector2(664, 72))
	assert_eq(_node(title, "HomeProfilePill").position, Vector2(0, 4), "等级纸胶囊 (0,4) 高 64")
	assert_eq(_node(title, "HomeProfilePill").size.y, 64.0)
	assert_eq(_node(title, "HomeAvatar").position, Vector2(16, 6))
	assert_eq(_node(title, "HomeAvatar").size, Vector2(52, 52))
	assert_eq(_node(title, "HomeCoinPill").size.y, 64.0, "金币胶囊高 64")
	assert_eq(_node(title, "HomeCoinPill").position, Vector2(0, 0), "在 HomeTopRight 内左上")
	assert_eq(_node(title, "HomeCoinIcon").position, Vector2(18, 18))
	assert_eq(_node(title, "HomeCoinsLabel").position, Vector2(54, 17))
	var settings := _node(title, "BtnSettings") as Button
	assert_not_null(settings)
	if settings != null:
		assert_eq(settings.size, Vector2(64, 64), "设置圆钮 64×64")
		assert_eq(settings.position.y, 0.0, "在 HomeTopRight 内")
		assert_eq(settings.get_global_rect().end.x, 692.0)
		assert_eq(settings.text, I18n.t("title.settings"))
	var plaque := _node(title, "TitlePlaque")
	assert_eq(plaque.position, Vector2(222, 120))
	assert_eq(plaque.size, Vector2(276, 88))
	assert_eq((_node(title, "TitleMain") as Label).text, I18n.t("title.main"))
	assert_eq((_node(title, "TitleSub") as Label).text, I18n.t("title.sub"))
	var boss := _node(title, "BossLady")
	assert_not_null(boss)
	if boss != null:
		assert_eq(boss.position, Vector2(158, 214))
		assert_eq(boss.size, BossLady.DESIGN_SIZE)
	assert_eq(_node(title, "BossNamePlate").position, Vector2(210, 688))
	assert_eq(_node(title, "BossNamePlate").size, Vector2(196, 40))
	assert_eq((_node(title, "BossNameLabel") as Label).text, I18n.t("home.boss_name"))
	var bubble := _node(title, "BossBubble")
	assert_eq(bubble.position, Vector2(404, 212))
	assert_eq(bubble.size, Vector2(280, 128))
	var bubble_label := _node(title, "BossBubbleLabel") as Label
	assert_eq(bubble_label.text, I18n.t("home.bubble"))
	assert_eq(bubble_label.position, Vector2(16, 12))
	(_node(title, "BtnSettings") as Button).pressed.emit()
	assert_eq(int(_rec.get("settings", 0)), 1, "设置钮仍触发 on_settings")


func test_bar_boss_tap_restarts_bubble_and_standalone_build() -> void:
	var screen := TitleScreen.new()
	var content := Control.new()
	add_child_autofree(content)
	TitleScreenBar.build_title_plaque(content)
	TitleScreenBar.build_boss(screen, content)
	TitleScreenBar.build_bubble(screen, content)
	assert_not_null(content.find_child("TitlePlaque", true, false), "独立 build_title_plaque")
	assert_not_null(content.find_child("BossLady", true, false), "独立 build_boss")
	var bubble := content.find_child("BossBubble", true, false) as Control
	assert_not_null(bubble, "独立 build_bubble")
	assert_true(screen._bubble_anim != null, "气泡 pop 动效已挂")
	if screen._bubble_anim != null:
		screen._bubble_anim.restart()
	screen._on_boss_tapped()
	assert_eq((content.find_child("TitleMain", true, false) as Label).text, I18n.t("title.main"))


func test_main_blocks_nodes_coordinates_and_signals_baseline() -> void:
	var title := _title()
	var cta := _node(title, "HomeCta")
	assert_eq(cta.position, TitleScreenParts.CTA_POS)
	assert_eq(cta.size, TitleScreenParts.CTA_SIZE)
	assert_not_null(_node(title, "HomeCtaGradient"))
	var start := _node(title, "BtnStartAdventure") as Button
	assert_eq(start.text, I18n.t("title.start"))
	var tag := _node(title, "HomeStageTag")
	assert_eq(tag.position, Vector2(500, 46))
	assert_eq(tag.size, Vector2(104, 40))
	var cont := _node(title, "BtnContinueRun") as Button
	assert_eq(cont.position, Vector2(48, 1158))
	assert_eq(cont.size, Vector2(316, 80))
	assert_false(cont.visible)
	var daily := _node(title, "BtnDailyChallenge") as Button
	assert_eq(daily.position, Vector2(372, 1158))
	assert_eq(daily.size, Vector2(300, 80))
	var badge := _node(title, "HomeStreakBadge")
	assert_eq(badge.position, Vector2(590, 1148))
	assert_eq(badge.size, Vector2(76, 32))
	var card_w := (656.0 - 24.0) / 3.0
	for i in 3:
		var id: String = ["wins", "codex", "deepest"][i]
		var card := _node(title, "HomeStatCard_%s" % id)
		assert_not_null(card, "数据条卡片 %s" % id)
		if card != null:
			assert_eq(card.get_parent().name, "HomeStats")
			assert_almost_eq(card.position.x, float(i) * (card_w + 12.0), 0.01)
			assert_eq(card.position.y, 0.0)
			assert_almost_eq(card.size.x, card_w, 0.01)
			assert_eq(card.size.y, 100.0)
		var caption := _node(title, "HomeStatCaption_%s" % id) as Label
		assert_eq(caption.text, I18n.t("home.stat.%s" % id))
		assert_eq(caption.position, Vector2(0, 0))
		assert_eq((_node(title, "HomeStatValue_%s" % id) as Label).position, Vector2(12, 46))
	start.pressed.emit()
	cont.pressed.emit()
	daily.pressed.emit()
	assert_eq(int(_rec.get("start", 0)), 1, "主 CTA 仍触发 on_start")
	assert_eq(int(_rec.get("continue", 0)), 1, "继续按钮仍触发 on_continue")
	assert_eq(int(_rec.get("daily", 0)), 1, "今日挑战仍触发 on_daily")


func test_refresh_home_values_and_en_us_settings_fit() -> void:
	var title := _title(
		{
			"level": 4,
			"coins": 1260,
			"stage_no": 2,
			"wins": 9,
			"codex_done": 12,
			"codex_total": 24,
			"deepest": 5,
			"daily_streak": 3,
		}
	)
	assert_eq((_node(title, "HomeLevelLabel") as Label).text, "Lv.4 小老板")
	assert_eq((_node(title, "HomeCoinsLabel") as Label).text, "1,260")
	assert_eq((_node(title, "HomeStageTagLabel") as Label).text, "第 2 关")
	assert_eq((_node(title, "HomeStatValue_wins") as Label).text, "9")
	assert_eq((_node(title, "HomeStatValue_codex") as Label).text, "12 / 24")
	assert_eq(
		(_node(title, "HomeStatValue_deepest") as Label).text,
		I18n.t("home.stat.deepest_value", {"n": 5})
	)
	assert_true(_node(title, "HomeStreakBadge").visible, "有连签显示小签")
	assert_eq((_node(title, "HomeStreakLabel") as Label).text, I18n.t("home.streak_days", {"n": 3}))
	## en_US 长文案：只有越界时整组左移，金币胶囊与设置钮不重叠。
	assert_true(I18n.set_locale("en_US"), "盘上英文表可切换")
	var en := TitleScreen.new()
	var content := Control.new()
	add_child_autofree(content)
	TitleScreenBar.build_top_bar(en, content)
	var en_settings := content.find_child("BtnSettings", true, false) as Button
	var en_pill := content.find_child("HomeCoinPill", true, false) as Control
	assert_not_null(en_settings)
	assert_not_null(en_pill)
	if en_settings != null and en_pill != null:
		assert_eq(en_settings.size, Vector2(64, 64), "en_US 设置圆钮仍 64×64 不撑宽")
		assert_true(en_settings.get_global_rect().end.x <= 692.5, "en_US 不出屏")
		assert_almost_eq(
			en_settings.get_global_rect().position.x - en_pill.get_global_rect().end.x,
			12.0,
			0.01,
			"en_US 金币与设置 gap 12"
		)
	I18n.reset()
	var zh_screen := TitleScreen.new()
	var zh_content := Control.new()
	add_child_autofree(zh_content)
	TitleScreenBar.build_top_bar(zh_screen, zh_content)
	var zh_settings := zh_content.find_child("BtnSettings", true, false) as Button
	assert_eq(zh_settings.size, Vector2(64, 64), "zh_CN 设置圆钮 64×64")
	assert_eq(zh_settings.get_global_rect().end.x, 692.0, "zh_CN 设置钮右缘 692")


func test_thin_delegates_match_helpers_and_source_contract() -> void:
	assert_eq(TitleScreenParts.DESIGN_SIZE, TitleScreenBar.DESIGN_SIZE, "DESIGN_SIZE 别名同源")
	assert_eq(TitleScreenParts.CTA_POS, TitleScreenBar.CTA_POS, "CTA_POS 别名同源")
	assert_eq(TitleScreenParts.CTA_SIZE, TitleScreenBar.CTA_SIZE, "CTA_SIZE 别名同源")
	assert_eq(TitleScreenBar.DESIGN_SIZE, Vector2(720, 1560))
	assert_eq(TitleScreenBar.CTA_POS, Vector2(48, 1004))
	assert_eq(TitleScreenBar.CTA_SIZE, Vector2(624, 132))
	var via_parts := TitleScreenParts.flat(
		UiArt.COL_PAPER_HI, 24, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6)
	)
	var via_bar := TitleScreenBar.flat(
		UiArt.COL_PAPER_HI, 24, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6)
	)
	assert_eq(via_parts.bg_color, via_bar.bg_color, "flat 薄委托同源")
	assert_eq(via_parts.corner_radius_top_left, via_bar.corner_radius_top_left)
	assert_eq(via_parts.shadow_size, via_bar.shadow_size)
	assert_eq(
		TitleScreenParts.transparent_button_style(40).bg_color,
		TitleScreenBar.transparent_button_style(40).bg_color,
		"transparent_button_style 薄委托同源"
	)
	var c1 := Control.new()
	add_child_autofree(c1)
	var c2 := Control.new()
	add_child_autofree(c2)
	TitleScreenParts.build_title_plaque(c1)
	TitleScreenBar.build_title_plaque(c2)
	var p1 := c1.find_child("TitlePlaque", true, false) as Control
	var p2 := c2.find_child("TitlePlaque", true, false) as Control
	assert_not_null(p1)
	assert_not_null(p2)
	if p1 != null and p2 != null:
		assert_eq(p1.position, p2.position, "build_title_plaque 委托产物与 bar 一致")
		assert_eq(p1.size, p2.size)
	var b1 := Button.new()
	var b2 := Button.new()
	TitleScreenParts.secondary_visual(b1, "flame", UiArt.COL_ACCENT, "标签")
	TitleScreenMain.secondary_visual(b2, "flame", UiArt.COL_ACCENT, "标签")
	assert_eq(b1.get_child_count(), b2.get_child_count(), "secondary_visual 委托产物与 main 一致")
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	var bar_src := FileAccess.get_file_as_string(BAR_SRC)
	var main_src := FileAccess.get_file_as_string(MAIN_SRC)
	assert_ne(parts_src, "")
	assert_ne(bar_src, "")
	assert_ne(main_src, "")
	assert_lte(parts_src.split("\n").size(), 90, "title_screen_parts.gd ≤ 90 行（薄委托）")
	assert_lte(bar_src.split("\n").size(), 360, "title_screen_bar.gd 行数上限（首页 v2 顶栏 + 纸卡）")
	assert_lte(main_src.split("\n").size(), 280, "title_screen_main.gd 行数上限（首页 v2 统计条）")
	var bar_body := bar_src.replace("TitleScreenBar", "").replace("TitleScreenBadge", "")
	assert_true(bar_body.find("TitleScreen") < 0, "bar 不反向引用宿主类/parts")
	assert_true(bar_body.find("TitleScreenMain") < 0, "bar 不引用 main（单向依赖）")
	var main_body := main_src.replace("TitleScreenMain", "").replace("TitleScreenBar", "")
	assert_true(main_body.find("TitleScreen") < 0, "main 不反向引用宿主类/parts")
	for src in [bar_src, main_src, parts_src]:
		assert_true(src.find("\nfunc ") < 0, "helper 全部为 static func")
	assert_true(bar_src.find("static func build_top_bar(") >= 0, "bar 提供 build_top_bar")
	assert_true(bar_src.find("static func layout_top_bar(") >= 0, "bar 提供 layout_top_bar")
	assert_true(bar_src.find("static func build_top_bar(") >= 0, "bar 提供 build_top_bar")
	assert_true(bar_src.find("static func build_boss(") >= 0, "bar 提供 build_boss")
	assert_true(bar_src.find("static func build_bubble(") >= 0, "bar 提供 build_bubble")
	assert_true(main_src.find("static func build_cta(") >= 0, "main 提供 build_cta")
	assert_true(main_src.find("static func build_secondary(") >= 0, "main 提供 build_secondary")
	assert_true(main_src.find("static func build_stats(") >= 0, "main 提供 build_stats")
	assert_true(main_src.find("TitleScreenBar.") >= 0, "main 单向复用 TitleScreenBar")
	for moved in ["HomeStatCard_", "HomeCtaGradient", "BossNamePlate"]:
		assert_true(parts_src.find(moved) < 0, "实现已迁出 title_screen_parts.gd：%s" % moved)
