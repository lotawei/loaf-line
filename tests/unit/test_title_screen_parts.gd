extends GutTest

## view/title_screen_parts.gd（从 view/title_screen.gd 迁出的首页块构建与静态样式）直测
## + TitleScreen 薄委托 / 常量别名 / 源码契约。
## 行为 / 节点名 / 文案 key / 坐标 / 配色 / 无描边样式逐字不变：不新增 public 入口、不改布局参数。

const VIEW_SRC := "res://view/title_screen.gd"
const PARTS_SRC := "res://view/title_screen_parts.gd"

var _rec: Dictionary = {}


func before_each() -> void:
	_rec = {}
	I18n.reset()
	DailyChallenge.override_today("")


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


func test_title_screen_parts_build_nodes_and_coordinates_baseline() -> void:
	var title := _title()
	assert_eq(title.name, "TitleScreen")
	var top_bar := _node(title, "HomeTopBar")
	assert_not_null(top_bar, "TopBar 节点")
	if top_bar != null:
		assert_eq(top_bar.position, Vector2(28, 44), "TopBar 坐标")
		assert_eq(top_bar.size, Vector2(664, 72), "TopBar 尺寸")
	assert_eq(_node(title, "HomeProfilePill").size.y, 64.0, "等级纸胶囊高 64")
	assert_eq(_node(title, "HomeAvatar").position, Vector2(16, 6), "头像在纸胶囊内 (16,6)")
	assert_eq(_node(title, "HomeAvatar").size, Vector2(52, 52), "头像 52×52")
	var coin_pill := _node(title, "HomeCoinPill")
	assert_eq(coin_pill.size.y, 64.0, "金币胶囊高 64")
	assert_eq(_node(title, "HomeCoinIcon").position, Vector2(18, 18), "金币图标 (18,18)")
	assert_eq(_node(title, "HomeCoinsLabel").position, Vector2(54, 17), "金币数字在图标右")
	var settings := _node(title, "BtnSettings") as Button
	assert_not_null(settings, "设置钮节点")
	if settings != null:
		assert_eq(settings.size, Vector2(64, 64), "设置圆钮 64×64")
		assert_eq(settings.position.y, 0.0, "在 HomeTopRight 内垂直居中（组高 64）")
		assert_eq(settings.get_global_rect().end.x, 692.0, "设置钮右缘贴右 692")
		assert_eq(settings.text, I18n.t("title.settings"))
	var plaque := _node(title, "TitlePlaque")
	assert_eq(plaque.position, Vector2(222, 120), "标题木牌坐标")
	assert_eq(plaque.size, Vector2(276, 88), "标题木牌尺寸")
	assert_eq((_node(title, "TitleMain") as Label).text, I18n.t("title.main"))
	assert_eq((_node(title, "TitleSub") as Label).text, I18n.t("title.sub"))
	var boss := _node(title, "BossLady")
	assert_not_null(boss, "老板娘 BossLady 节点")
	if boss != null:
		assert_eq(boss.position, Vector2(158, 214), "老板娘坐标")
		assert_eq(boss.size, BossLady.DESIGN_SIZE)
	var plate := _node(title, "BossNamePlate")
	assert_eq(plate.position, Vector2(210, 688))
	assert_eq(plate.size, Vector2(196, 40))
	var bubble := _node(title, "BossBubble")
	assert_eq(bubble.position, Vector2(404, 212), "气泡坐标")
	assert_eq(bubble.size, Vector2(280, 128), "气泡尺寸")
	var bubble_label := _node(title, "BossBubbleLabel") as Label
	assert_eq(bubble_label.text, I18n.t("home.bubble"))
	assert_eq(bubble_label.position, Vector2(16, 12))
	var cta := _node(title, "HomeCta")
	assert_eq(cta.position, Vector2(48, 1004), "主 CTA 坐标")
	assert_eq(cta.size, Vector2(624, 132), "主 CTA 尺寸")
	assert_not_null(_node(title, "HomeCtaGradient"), "渐变底节点")
	var start := _node(title, "BtnStartAdventure") as Button
	assert_eq(start.text, I18n.t("title.start"))
	var tag := _node(title, "HomeStageTag")
	assert_eq(tag.position, Vector2(500, 46), "关卡小签坐标")
	assert_eq(tag.size, Vector2(104, 40))
	var cont := _node(title, "BtnContinueRun") as Button
	assert_eq(cont.position, Vector2(48, 1158), "继续按钮坐标")
	assert_eq(cont.size, Vector2(316, 80), "继续按钮尺寸")
	assert_false(cont.visible, "无断点时不显示继续按钮")
	var daily := _node(title, "BtnDailyChallenge") as Button
	assert_eq(daily.position, Vector2(372, 1158), "今日挑战按钮坐标")
	assert_eq(daily.size, Vector2(300, 80), "今日挑战按钮尺寸")
	var badge := _node(title, "HomeStreakBadge")
	assert_eq(badge.position, Vector2(590, 1148), "连签小签坐标")
	assert_eq(badge.size, Vector2(76, 32))
	var cards := {}
	for i in 3:
		var id: String = ["wins", "codex", "deepest"][i]
		var card := _node(title, "HomeStatCard_%s" % id)
		assert_not_null(card, "数据条卡片 %s" % id)
		cards[id] = card
		if card != null:
			var card_w := (656.0 - 24.0) / 3.0
			assert_eq(card.get_parent().name, "HomeStats", "统计卡在 HomeStats 内")
			assert_almost_eq(card.position.x, float(i) * (card_w + 12.0), 0.01, "数据条 %s 坐标" % id)
			assert_eq(card.position.y, 0.0)
			assert_almost_eq(card.size.x, card_w, 0.01, "数据条 %s 等宽" % id)
			assert_eq(card.size.y, 100.0, "数据条 %s 高 100" % id)
		var caption := _node(title, "HomeStatCaption_%s" % id) as Label
		assert_eq(caption.text, I18n.t("home.stat.%s" % id), "数据条 %s 标题 key" % id)
		assert_eq(caption.position, Vector2(0, 0), "标题在 HomeStatTop 内左上")
		var value := _node(title, "HomeStatValue_%s" % id) as Label
		assert_eq(value.position, Vector2(12, 46))
	for card in cards.values():
		var sb := (card as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(
				(
					sb.border_width_left
					+ sb.border_width_right
					+ sb.border_width_top
					+ sb.border_width_bottom
				),
				0,
				"数据条纸卡无描边"
			)
			assert_eq(sb.shadow_size, 14, "数据条柔影 14")


func test_title_screen_parts_signal_wiring_and_refresh_home() -> void:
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
	(_node(title, "BtnStartAdventure") as Button).pressed.emit()
	(_node(title, "BtnSettings") as Button).pressed.emit()
	(_node(title, "BtnContinueRun") as Button).pressed.emit()
	(_node(title, "BtnDailyChallenge") as Button).pressed.emit()
	assert_eq(int(_rec.get("start", 0)), 1, "主 CTA 仍触发 on_start")
	assert_eq(int(_rec.get("settings", 0)), 1, "设置钮仍触发 on_settings")
	assert_eq(int(_rec.get("continue", 0)), 1, "继续按钮仍触发 on_continue")
	assert_eq(int(_rec.get("daily", 0)), 1, "今日挑战仍触发 on_daily")
	assert_eq((_node(title, "HomeLevelLabel") as Label).text, "Lv.4 小老板")
	assert_eq((_node(title, "HomeCoinsLabel") as Label).text, "1,260", "金币千分位")
	assert_eq((_node(title, "HomeStageTagLabel") as Label).text, "第 2 关")
	assert_eq((_node(title, "HomeStatValue_wins") as Label).text, "9")
	assert_eq((_node(title, "HomeStatValue_codex") as Label).text, "12 / 24", "图鉴分数用真实总数")
	var deepest := _node(title, "HomeStatValue_deepest") as Label
	assert_eq(deepest.text, I18n.t("home.stat.deepest_value", {"n": 5}))
	var badge := _node(title, "HomeStreakBadge")
	assert_true(badge.visible, "有连签显示小签")
	assert_eq((_node(title, "HomeStreakLabel") as Label).text, I18n.t("home.streak_days", {"n": 3}))


func test_title_screen_parts_settings_row_fits_en_us_and_zh_unchanged() -> void:
	## 首页 v2：设置钮固定 64×64 纯图标圆钮，en_US「Settings」不再撑宽 → 右缘恒 692、与金币 gap 12。
	for locale in ["zh_CN", "en_US"]:
		I18n.reset()
		if locale == "en_US":
			assert_true(I18n.set_locale("en_US"), "盘上英文表可切换")
		var title := _title()
		var settings := _node(title, "BtnSettings") as Button
		var coin_pill := _node(title, "HomeCoinPill")
		assert_not_null(settings)
		assert_not_null(coin_pill)
		if settings == null or coin_pill == null:
			continue
		assert_eq(settings.size, Vector2(64, 64), "[%s] 设置圆钮 64×64" % locale)
		assert_eq(settings.get_global_rect().end.x, 692.0, "[%s] 设置钮右缘 692" % locale)
		var cr: Rect2 = coin_pill.get_global_rect()
		var sr: Rect2 = settings.get_global_rect()
		assert_almost_eq(sr.position.x - cr.end.x, 12.0, 0.01, "[%s] 金币与设置 gap 12" % locale)
	I18n.reset()


func test_title_screen_parts_styles_and_constant_aliases() -> void:
	assert_eq(TitleScreen.DESIGN_SIZE, TitleScreenParts.DESIGN_SIZE, "DESIGN_SIZE 别名同源")
	assert_eq(TitleScreen.CTA_POS, TitleScreenParts.CTA_POS, "CTA_POS 别名同源")
	assert_eq(TitleScreen.CTA_SIZE, TitleScreenParts.CTA_SIZE, "CTA_SIZE 别名同源")
	assert_eq(TitleScreenParts.DESIGN_SIZE, Vector2(720, 1560))
	var sb := TitleScreenParts.flat(
		UiArt.COL_PAPER_HI, 24, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6)
	)
	assert_eq(sb.bg_color, UiArt.COL_PAPER_HI)
	assert_eq(sb.corner_radius_top_left, 24)
	assert_eq(sb.border_width_left + sb.border_width_right + sb.border_width_top, 0, "无描边")
	assert_eq(sb.shadow_size, 16)
	assert_eq(sb.shadow_offset, Vector2(0, 6))
	var plain := TitleScreenParts.flat(UiArt.COL_PAPER_HI, 24)
	assert_eq(plain.shadow_size, 0, "无阴影参数时不设阴影")
	var trans := TitleScreenParts.transparent_button_style(40)
	assert_eq(trans.bg_color, Color(0, 0, 0, 0))
	assert_eq(trans.corner_radius_top_left, 40)
	assert_eq(trans.border_width_top, 0)
	var host_sb := TitleScreen._flat(
		UiArt.COL_PAPER_HI, 24, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6)
	)
	assert_eq(host_sb.bg_color, sb.bg_color, "TitleScreen._flat 薄委托等价")
	assert_eq(host_sb.corner_radius_top_left, sb.corner_radius_top_left)
	assert_eq(host_sb.shadow_size, sb.shadow_size)
	assert_eq(host_sb.shadow_offset, sb.shadow_offset)
	var host_trans := TitleScreen._transparent_button_style(40)
	assert_eq(host_trans.bg_color, trans.bg_color, "TitleScreen._transparent_button_style 薄委托等价")
	assert_eq(host_trans.corner_radius_top_left, trans.corner_radius_top_left)
	var host := Control.new()
	add_child_autofree(host)
	var node := Control.new()
	TitleScreen.new()._place(host, node, Vector2(7, 9), Vector2(11, 13))
	assert_eq(node.position, Vector2(7, 9), "TitleScreen._place 薄委托等价")
	assert_eq(node.size, Vector2(11, 13))
	assert_eq(node.get_parent(), host)


func test_title_screen_parts_can_build_plaque_and_secondary_standalone() -> void:
	## helper 可独立调用（不依赖 build 顺序），产物节点名 / 文案与宿主一致。
	var content := Control.new()
	add_child_autofree(content)
	TitleScreenParts.build_title_plaque(content)
	var plaque := content.find_child("TitlePlaque", true, false) as Control
	assert_not_null(plaque, "独立调用 build_title_plaque 建木牌")
	if plaque != null:
		assert_eq(plaque.position, Vector2(222, 120))
	assert_eq((content.find_child("TitleMain", true, false) as Label).text, I18n.t("title.main"))
	var btn := Button.new()
	TitleScreenParts.secondary_visual(btn, "flame", UiArt.COL_ACCENT, "标签")
	assert_eq(btn.get_child_count(), 1, "次按钮可见内容子行")
	var row := btn.get_child(0) as Control
	if row != null:
		assert_eq(row.get_child_count(), 2, "图标 + 文字")
		assert_eq((row.get_child(1) as Label).text, "标签")
		if row is HBoxContainer:
			assert_eq((row as HBoxContainer).get_theme_constant("separation"), 10, "行内间距")


func test_thin_delegates_and_source_contract() -> void:
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	assert_ne(view_src, "", "读 title_screen.gd")
	assert_ne(parts_src, "", "读 title_screen_parts.gd")
	var view_lines := view_src.split("\n").size()
	assert_lte(view_lines, 230, "title_screen.gd 行数 ≤ 230（实际 %d）" % view_lines)
	for line in [
		"TitleScreenParts.build_top_bar(self, content)",
		"TitleScreenParts.build_title_plaque(content)",
		"TitleScreenParts.build_boss(self, content)",
		"TitleScreenParts.build_bubble(self, content)",
		"TitleScreenParts.build_cta(self, content)",
		"TitleScreenParts.build_secondary(self, content)",
		"TitleScreenParts.build_stats(self, content)",
		"TitleScreenParts.layout_top_bar(self)",
		"TitleScreenParts.secondary_visual(btn, icon_name, icon_color, label_text)",
		"TitleScreenParts.place(parent, node, pos, node_size)",
		"TitleScreenParts.flat(fill, radius, shadow_color, shadow_size, shadow_offset)",
		"TitleScreenParts.transparent_button_style(radius)",
		"const DESIGN_SIZE := TitleScreenParts.DESIGN_SIZE",
		"const CTA_POS := TitleScreenParts.CTA_POS",
		"const CTA_SIZE := TitleScreenParts.CTA_SIZE",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托 / 常量别名存在：%s" % line)
	for moved in ["HomeStatCard_", "HomeCtaGradient", "BossNamePlate", "wood_frame_style(10, 1.0)"]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 title_screen.gd：%s" % moved)
	for fn in [
		"static func flat(",
		"static func transparent_button_style(",
		"static func place(",
		"static func build_top_bar(",
		"static func layout_top_bar(",
		"static func build_title_plaque(",
		"static func build_boss(",
		"static func build_bubble(",
		"static func build_cta(",
		"static func secondary_visual(",
		"static func build_secondary(",
		"static func build_stats(",
	]:
		assert_true(parts_src.find(fn) >= 0, "helper 提供 %s" % fn)
	var helper_body := parts_src.replace("TitleScreenParts", "")
	assert_true(helper_body.find("TitleScreen") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(parts_src.find("\nfunc ") < 0, "helper 全部为 static func")
