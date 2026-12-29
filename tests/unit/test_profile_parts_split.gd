extends GutTest

## profile-parts-split：view/profile_screen_parts.gd（751 行）按 样式/Header 块 与 纸卡块 二分——
## view/profile_screen_chrome.gd（ProfileScreenChrome：常量真值 + flat/paper_card/build_header/
## build_avatar/build_title_badge/text_width/icon_texture/icon_badge/stat_icon/section_header/
## stat_tile/_as_int/format_value/display_value/attach_roller）与
## view/profile_screen_cards.gd（ProfileScreenCards：build_battle_card/build_daily_card/
## build_streak_strip/build_journal_card/build_tab_bar）。
## ProfileScreenParts 保留同名 static 薄委托与常量别名 + 称号卡（build_titles_card/build_title_tile 读 StallOffers）。
## 只验证原样搬迁：薄委托同源、节点名/坐标/文案基线、无描边、源码红线与行数锁，画面零变化。

const PARTS_SRC := "res://view/profile_screen_parts.gd"
const CHROME_SRC := "res://view/profile_screen_chrome.gd"
const CARDS_SRC := "res://view/profile_screen_cards.gd"

var _screen: ProfileScreen


class FakeHost:
	var _content: Control
	var _meta: Dictionary = {}
	var _values: Dictionary = {}
	var _card_index: int = 0
	var _rollers: Dictionary = {}


func before_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	DailyChallenge.override_today("")
	StoryCopy.reset()


func after_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	GameRouter.reset_for_tests()
	DailyChallenge.override_today("")
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _worn_meta(title_id: String = "title_nap_master") -> Dictionary:
	return {
		"runs_cleared": 4,
		"runs_lost": 2,
		"runs_started": 7,
		"best_round": 5,
		"coins": 20,
		"stall_owned": ["title_nap_master", "title_floor_regular"],
		"stall_equipped": title_id,
	}


func _fake_host(meta: Dictionary = {}) -> FakeHost:
	var fake := FakeHost.new()
	var content := Control.new()
	content.name = "ProfileContent"
	add_child_autofree(content)
	fake._content = content
	fake._meta = meta
	fake._values = ProfileScreen.collect_values(meta)
	return fake


func _build_full(meta: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	_screen = ProfileScreen.new()
	return _screen.build(host, {"meta": meta})


func _has_border(panel: Panel) -> bool:
	var sb := panel.get_theme_stylebox("panel")
	if not sb is StyleBoxFlat:
		return true
	var flat := sb as StyleBoxFlat
	return (
		flat.border_width_left > 0
		or flat.border_width_top > 0
		or flat.border_width_right > 0
		or flat.border_width_bottom > 0
	)


func test_constant_aliases_and_thin_style_delegates_same_source() -> void:
	for pair in [
		["HEADER_POS", ProfileScreenParts.HEADER_POS, ProfileScreenChrome.HEADER_POS],
		["HEADER_SIZE", ProfileScreenParts.HEADER_SIZE, ProfileScreenChrome.HEADER_SIZE],
		["CARD_POS_X", ProfileScreenParts.CARD_POS_X, ProfileScreenChrome.CARD_POS_X],
		["CARD_WIDTH", ProfileScreenParts.CARD_WIDTH, ProfileScreenChrome.CARD_WIDTH],
		["CARDS_TOP", ProfileScreenParts.CARDS_TOP, ProfileScreenChrome.CARDS_TOP],
		["CARD_GAP", ProfileScreenParts.CARD_GAP, ProfileScreenChrome.CARD_GAP],
		["CARD_RADIUS", ProfileScreenParts.CARD_RADIUS, ProfileScreenChrome.CARD_RADIUS],
		["CARD_PAD", ProfileScreenParts.CARD_PAD, ProfileScreenChrome.CARD_PAD],
		["TILE_RADIUS", ProfileScreenParts.TILE_RADIUS, ProfileScreenChrome.TILE_RADIUS],
		["TILE_GAP", ProfileScreenParts.TILE_GAP, ProfileScreenChrome.TILE_GAP],
		["TILE_H", ProfileScreenParts.TILE_H, ProfileScreenChrome.TILE_H],
		[
			"TITLE_BADGE_GAP",
			ProfileScreenParts.TITLE_BADGE_GAP,
			ProfileScreenChrome.TITLE_BADGE_GAP,
		],
		[
			"TITLE_BADGE_FONT_SIZE",
			ProfileScreenParts.TITLE_BADGE_FONT_SIZE,
			ProfileScreenChrome.TITLE_BADGE_FONT_SIZE,
		],
		["BATTLE_CARD_H", ProfileScreenParts.BATTLE_CARD_H, ProfileScreenChrome.BATTLE_CARD_H],
		["DAILY_CARD_H", ProfileScreenParts.DAILY_CARD_H, ProfileScreenChrome.DAILY_CARD_H],
		["JOURNAL_CARD_H", ProfileScreenParts.JOURNAL_CARD_H, ProfileScreenChrome.JOURNAL_CARD_H],
		["TITLES_CARD_H", ProfileScreenParts.TITLES_CARD_H, ProfileScreenChrome.TITLES_CARD_H],
		["COL_WARM", ProfileScreenParts.COL_WARM, ProfileScreenChrome.COL_WARM],
		["COL_ROSE_TINT", ProfileScreenParts.COL_ROSE_TINT, ProfileScreenChrome.COL_ROSE_TINT],
		["COL_TEAL_TINT", ProfileScreenParts.COL_TEAL_TINT, ProfileScreenChrome.COL_TEAL_TINT],
		[
			"COL_ACCENT_DEEP",
			ProfileScreenParts.COL_ACCENT_DEEP,
			ProfileScreenChrome.COL_ACCENT_DEEP,
		],
		["STAT_KEYS", ProfileScreenParts.STAT_KEYS, ProfileScreenChrome.STAT_KEYS],
		["ROLL_KEYS", ProfileScreenParts.ROLL_KEYS, ProfileScreenChrome.ROLL_KEYS],
	]:
		assert_eq(pair[1], pair[2], "常量别名同源：%s" % pair[0])
	assert_eq(ProfileScreenChrome.TILE_H, 142.0)
	assert_eq(ProfileScreenChrome.TITLES_CARD_H, 248.0)
	assert_eq(ProfileScreenChrome.COL_WARM, Color("FFE3CC"))

	var fa := ProfileScreenParts.flat(
		UiArt.COL_PAPER_HI, 32, Color(UiArt.COL_SHADOW, 0.12), 18, Vector2(0, 8)
	)
	var fb := ProfileScreenChrome.flat(
		UiArt.COL_PAPER_HI, 32, Color(UiArt.COL_SHADOW, 0.12), 18, Vector2(0, 8)
	)
	assert_eq(fa.bg_color, fb.bg_color, "flat 薄委托同源")
	assert_eq(fa.corner_radius_top_left, fb.corner_radius_top_left)
	assert_eq(fa.shadow_size, fb.shadow_size)
	assert_eq(fa.shadow_offset, fb.shadow_offset)
	assert_eq(fa.border_width_top, 0)

	assert_eq(
		ProfileScreenParts.text_width(I18n.t("profile.title"), 56),
		ProfileScreenChrome.text_width(I18n.t("profile.title"), 56),
		"text_width 薄委托同源"
	)
	for raw in [3, 3.9, "1260", "bad", null]:
		assert_eq(ProfileScreenParts._as_int(raw), ProfileScreenChrome._as_int(raw), "_as_int 同源")
	assert_eq(
		ProfileScreenParts.format_value("daily_streak", 3),
		ProfileScreenChrome.format_value("daily_streak", 3),
		"format_value 薄委托同源"
	)
	var fake := _fake_host({"runs_cleared": 1260, "runs_started": 12345, "daily_streak": 3})
	assert_eq(
		ProfileScreenParts.display_value(fake, "runs_started"),
		ProfileScreenChrome.display_value(fake, "runs_started"),
		"display_value 薄委托同源"
	)
	assert_eq(ProfileScreenParts.display_value(fake, "runs_started"), "12,345")
	var spec_a := ProfileScreenParts.stat_icon("runs_lost")
	var spec_b := ProfileScreenChrome.stat_icon("runs_lost")
	assert_eq(spec_a, spec_b, "stat_icon 薄委托同源")

	## paper_card 薄委托与 chrome 直调产物一致（节点名 / 坐标 / 阴影样式）
	var f1 := _fake_host({})
	var f2 := _fake_host({})
	var c1 := ProfileScreenParts.paper_card(f1, "ProbeCardA", Vector2(28, 168), Vector2(664, 392))
	var c2 := ProfileScreenChrome.paper_card(f2, "ProbeCardA", Vector2(28, 168), Vector2(664, 392))
	assert_eq(c1.name, c2.name)
	assert_eq(c1.position, c2.position)
	assert_eq(c1.size, c2.size)
	assert_eq(
		c1.get_theme_stylebox("panel").shadow_size, c2.get_theme_stylebox("panel").shadow_size
	)
	assert_eq(f1._card_index, f2._card_index)


func test_chrome_header_stat_tile_and_avatar_baseline() -> void:
	assert_eq(ProfileScreenChrome.HEADER_SIZE, Vector2(664, 108))
	var fake := _fake_host(_worn_meta("title_nap_master"))
	ProfileScreenChrome.build_header(fake)
	var header := fake._content.find_child("ProfileHeader", true, false) as Control
	assert_not_null(header, "ProfileHeader")
	if header != null:
		assert_eq(header.position, Vector2(28, 44))
		assert_eq(header.size, Vector2(664, 108))
		var title := header.find_child("ProfileTitle", true, false) as Label
		assert_not_null(title)
		if title != null:
			assert_eq(title.text, I18n.t("profile.title"))
			assert_eq(title.get_theme_font_size("font_size"), 56)
		var badge_label := header.find_child("ProfileTitleBadgeLabel", true, false) as Label
		assert_not_null(badge_label, "佩戴称号胶囊")
		if badge_label != null:
			assert_eq(badge_label.text, "午睡冠军")
		var badge := header.find_child("ProfileTitleBadge", true, false) as Panel
		assert_not_null(badge)
		if badge != null:
			assert_eq(badge.size.y, 40.0)
			assert_false(_has_border(badge), "称号胶囊无描边")
		var avatar := header.find_child("ProfileAvatar", true, false) as Panel
		assert_not_null(avatar, "ProfileAvatar")
		if avatar != null:
			assert_eq(avatar.size, Vector2(72, 72))
			assert_eq(avatar.position, Vector2(664 - 72, (108 - 72) / 2.0))
			assert_false(_has_border(avatar), "头像圆底无描边")

	## stat_tile 直调：数据块 / 标签在上 / 42 号值 / 48 圆底图标
	ProfileScreenChrome.stat_tile(
		fake,
		fake._content,
		"runs_cleared",
		"profile.stat_runs_cleared",
		Vector2(52, 236),
		Vector2(300, 142)
	)
	var tile := fake._content.find_child("ProfileTile_runs_cleared", true, false) as Panel
	assert_not_null(tile, "数据块")
	if tile != null:
		assert_eq(tile.position, Vector2(52, 236))
		assert_eq(tile.size, Vector2(300, 142))
		assert_false(_has_border(tile), "数据块无描边")
		var caption := tile.find_child("ProfileStatLabel_runs_cleared", true, false) as Label
		assert_not_null(caption)
		if caption != null:
			assert_eq(caption.text, I18n.t("profile.stat_runs_cleared"))
			assert_eq(caption.get_theme_font_size("font_size"), 20)
		var value := tile.find_child("ProfileStat_runs_cleared", true, false) as Label
		assert_not_null(value)
		if value != null:
			assert_eq(value.text, "4")
			assert_eq(value.get_theme_font_size("font_size"), 42)
		var icon_bg := tile.find_child("ProfileStatIconBg_runs_cleared", true, false) as Panel
		assert_not_null(icon_bg)
		if icon_bg != null:
			assert_eq(icon_bg.size, Vector2(48, 48))
			assert_not_null(tile.find_child("ProfileStatIcon_runs_cleared", true, false))

	## section_header 直调：标题 28 + 说明 + 36 圆底图标
	var card := ProfileScreenChrome.paper_card(fake, "ProbeCard", Vector2(0, 0), Vector2(664, 392))
	ProfileScreenChrome.section_header(
		card,
		"battle",
		"profile.section_battle",
		"profile.battle_note",
		"ProfileSectionNote_battle",
		"swords",
		UiArt.COL_ACCENT,
		ProfileScreenChrome.COL_WARM
	)
	var section := card.find_child("ProfileSection_battle", true, false) as Label
	assert_not_null(section)
	if section != null:
		assert_eq(section.text, I18n.t("profile.section_battle"))
		assert_eq(section.get_theme_font_size("font_size"), 28)
	assert_not_null(card.find_child("ProfileSectionNote_battle", true, false))
	var icon_bg := card.find_child("ProfileSectionIconBg_battle", true, false) as Panel
	assert_not_null(icon_bg)
	if icon_bg != null:
		assert_eq(icon_bg.size, Vector2(36, 36))
		assert_false(_has_border(icon_bg))


func test_cards_blocks_nodes_positions_and_no_border() -> void:
	var fake := _fake_host(_worn_meta("title_nap_master"))
	ProfileScreenCards.build_battle_card(fake)
	ProfileScreenCards.build_daily_card(fake)
	ProfileScreenCards.build_journal_card(fake)
	ProfileScreenCards.build_tab_bar(fake)

	var battle := fake._content.find_child("ProfileCard_battle", true, false) as Panel
	assert_not_null(battle, "ProfileCard_battle")
	if battle != null:
		assert_eq(battle.position, Vector2(28, 168))
		assert_eq(battle.size, Vector2(664, 392))
		assert_false(_has_border(battle), "纸卡无描边")
		for key in ["runs_cleared", "runs_lost", "runs_started", "best_round"]:
			var tile := battle.find_child("ProfileTile_%s" % key, true, false) as Panel
			assert_not_null(tile, "战绩数据块：%s" % key)
			if tile != null:
				assert_eq(tile.size, Vector2(300, 142))
		var t1 := battle.find_child("ProfileTile_runs_lost", true, false) as Control
		if t1 != null:
			assert_eq(t1.position, Vector2(24 + 300 + 16, 68))

	var daily := fake._content.find_child("ProfileCard_daily", true, false) as Panel
	assert_not_null(daily, "ProfileCard_daily")
	if daily != null:
		assert_eq(daily.position, Vector2(28, 168 + 392 + 20))
		assert_eq(daily.size, Vector2(664, 300))
		var strip := daily.find_child("ProfileDailyStreakStrip", true, false) as Panel
		assert_not_null(strip, "连签条")
		if strip != null:
			assert_eq(strip.size, Vector2(664 - 48, 48))
			assert_eq(strip.position, Vector2(24, 300 - 24 - 48))
			assert_false(_has_border(strip), "连签条无描边")
			var label := strip.find_child("ProfileDailyStreakLabel", true, false) as Label
			assert_not_null(label)
			if label != null:
				assert_eq(label.text, I18n.t("profile.daily_streak_empty"), "0 天不编数字")
		assert_not_null(daily.find_child("ProfileTile_daily_streak", true, false))

	var journal := fake._content.find_child("ProfileCard_journal", true, false) as Panel
	assert_not_null(journal, "ProfileCard_journal")
	if journal != null:
		assert_eq(journal.position, Vector2(28, 168 + 392 + 20 + 300 + 20))
		assert_eq(journal.size, Vector2(664, 204))
		assert_not_null(journal.find_child("ProfileJournalValue", true, false))
		var track := journal.find_child("ProfileJournalProgress", true, false) as Panel
		assert_not_null(track, "手记进度条")
		if track != null:
			assert_eq(track.size, Vector2(664 - 48, 14))
			assert_false(_has_border(track), "进度条无描边")
			assert_not_null(track.find_child("ProfileJournalFill", true, false))
		assert_not_null(journal.find_child("ProfileJournalHint", true, false))

	assert_not_null(fake._content.find_child("HomeTabBar", true, false), "底部 HomeTabBar")

	## 连签 >0 走 daily_streak_strip 文案
	var fake2 := _fake_host({"daily_best": {"2026-12-22": {"cleared": true, "rounds": 6}}})
	DailyChallenge.override_today("2026-12-22")
	fake2._values = ProfileScreen.collect_values(fake2._meta)
	var card2 := ProfileScreenChrome.paper_card(
		fake2, "ProbeDaily", Vector2(0, 0), Vector2(664, 300)
	)
	ProfileScreenParts.build_streak_strip(fake2, card2, 228.0)
	var label2 := card2.find_child("ProfileDailyStreakLabel", true, false) as Label
	assert_not_null(label2)
	if label2 != null:
		assert_eq(label2.text, I18n.t("profile.daily_streak_strip", {"days": 1}), "薄委托走真实连签")


func test_thin_builder_delegates_match_helpers_and_full_screen_baseline() -> void:
	## 薄委托（ProfileScreenParts）与 cards helper 产物一致
	var f1 := _fake_host(_worn_meta(""))
	var f2 := _fake_host(_worn_meta(""))
	ProfileScreenParts.build_battle_card(f1)
	ProfileScreenCards.build_battle_card(f2)
	var c1 := f1._content.find_child("ProfileCard_battle", true, false) as Control
	var c2 := f2._content.find_child("ProfileCard_battle", true, false) as Control
	assert_not_null(c1, "薄委托 build_battle_card")
	assert_not_null(c2, "cards helper build_battle_card")
	if c1 != null and c2 != null:
		assert_eq(c1.position, c2.position)
		assert_eq(c1.size, c2.size)
		assert_eq(
			c1.find_children("ProfileTile_*", "Panel", true, false).size(),
			c2.find_children("ProfileTile_*", "Panel", true, false).size(),
			"数据块数一致"
		)
	var f3 := _fake_host(_worn_meta(""))
	var f4 := _fake_host(_worn_meta(""))
	ProfileScreenParts.build_daily_card(f3)
	ProfileScreenCards.build_daily_card(f4)
	assert_not_null(f3._content.find_child("ProfileDailyStreakStrip", true, false))
	assert_not_null(f4._content.find_child("ProfileDailyStreakStrip", true, false))
	var f5 := _fake_host(_worn_meta(""))
	var f6 := _fake_host(_worn_meta(""))
	ProfileScreenParts.build_journal_card(f5)
	ProfileScreenCards.build_journal_card(f6)
	assert_not_null(f5._content.find_child("ProfileJournalValue", true, false))
	assert_not_null(f6._content.find_child("ProfileJournalValue", true, false))

	## 整屏：四张纸卡位置与称号卡（仍在 parts，读真实 StallOffers）
	var root := _build_full(_worn_meta("title_nap_master"))
	var titles := root.find_child("ProfileCard_titles", true, false) as Panel
	assert_not_null(titles, "ProfileCard_titles")
	if titles != null:
		assert_eq(titles.position, Vector2(28, 1124))
		assert_eq(titles.size, Vector2(664, 248))
		assert_false(_has_border(titles), "称号卡无描边")
		var tile := titles.find_child("ProfileTitleTile_title_nap_master", true, false) as Panel
		assert_not_null(tile, "已佩戴称号小卡")
		if tile != null:
			assert_eq(tile.get_theme_stylebox("panel").bg_color, ProfileScreenChrome.COL_WARM)
			assert_false(_has_border(tile), "称号小卡无描边")
		var state := (
			titles.find_child("ProfileTitleTileState_title_nap_master", true, false) as Label
		)
		assert_not_null(state)
		if state != null:
			assert_eq(state.text, I18n.t("profile.title_equipped"))
		var locked := titles.find_child("ProfileTitleTile_title_shop_legend", true, false) as Panel
		assert_not_null(locked, "未拥有称号小卡也在")
	var tile_battle := root.find_child("ProfileTile_runs_cleared", true, false) as Control
	assert_not_null(tile_battle, "整屏数据块")
	if tile_battle != null:
		assert_eq(tile_battle.get_global_rect().position, Vector2(52, 236))


func test_source_contract_lines_and_boundaries() -> void:
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	var chrome_src := FileAccess.get_file_as_string(CHROME_SRC)
	var cards_src := FileAccess.get_file_as_string(CARDS_SRC)
	assert_ne(parts_src, "", "读 profile_screen_parts.gd")
	assert_ne(chrome_src, "", "读 profile_screen_chrome.gd")
	assert_ne(cards_src, "", "读 profile_screen_cards.gd")

	var parts_lines := parts_src.split("\n")
	while parts_lines.size() > 0 and parts_lines[parts_lines.size() - 1] == "":
		parts_lines.remove_at(parts_lines.size() - 1)
	var chrome_lines := chrome_src.split("\n")
	while chrome_lines.size() > 0 and chrome_lines[chrome_lines.size() - 1] == "":
		chrome_lines.remove_at(chrome_lines.size() - 1)
	var cards_lines := cards_src.split("\n")
	while cards_lines.size() > 0 and cards_lines[cards_lines.size() - 1] == "":
		cards_lines.remove_at(cards_lines.size() - 1)
	assert_lte(parts_lines.size(), 470, "profile_screen_parts.gd ≤470 行")
	assert_lte(chrome_lines.size(), 470, "profile_screen_chrome.gd ≤470 行")
	assert_lte(cards_lines.size(), 470, "profile_screen_cards.gd ≤470 行")
	assert_lte(cards_lines.size(), 280, "profile_screen_cards.gd ≤280 行（纸卡块）")

	for moved in ["ProfileTitleBadge", "ProfileTile_", "HomeTabBar.new()", "ProfileCard_battle"]:
		assert_true(parts_src.find(moved) < 0, "实现已迁出 parts：%s" % moved)
	for line in [
		'const CHROME := preload("res://view/profile_screen_chrome.gd")',
		'const CARDS := preload("res://view/profile_screen_cards.gd")',
		"CHROME.flat(fill, radius, shadow_color, shadow_size, shadow_offset)",
		"CHROME.paper_card(host, node_name, pos, card_size)",
		"CHROME.build_header(host)",
		"CHROME.build_title_badge(host, header, title)",
		"CHROME.text_width(text, font_size)",
		"CHROME.stat_tile(host, parent, key, label_key, pos, tile_size)",
		"CHROME.display_value(host, key)",
		"CHROME.attach_roller(host, key, label, final_text)",
		"CARDS.build_battle_card(host)",
		"CARDS.build_daily_card(host)",
		"CARDS.build_journal_card(host)",
		"CARDS.build_tab_bar(host)",
	]:
		assert_true(parts_src.find(line) >= 0, "薄委托 / 别名存在：%s" % line)
	assert_true(parts_src.contains("class_name ProfileScreenParts"), "parts class_name")
	var parts_body := parts_src.replace("ProfileScreenParts", "")
	assert_true(parts_body.find("ProfileScreen") < 0, "parts 不反向引用宿主类/helper 类名")

	for fn in [
		"static func flat(",
		"static func paper_card(",
		"static func build_header(",
		"static func build_avatar(",
		"static func build_title_badge(",
		"static func text_width(",
		"static func icon_texture(",
		"static func icon_badge(",
		"static func stat_icon(",
		"static func section_header(",
		"static func stat_tile(",
		"static func format_value(",
		"static func display_value(",
		"static func attach_roller(",
	]:
		assert_true(chrome_src.find(fn) >= 0, "chrome 提供 %s" % fn)
	assert_true(chrome_src.contains("class_name ProfileScreenChrome"), "chrome class_name")
	var chrome_body := chrome_src.replace("ProfileScreenChrome", "")
	assert_true(chrome_body.find("ProfileScreen") < 0, "chrome 不反向引用宿主类 / parts / cards")

	for fn in [
		"static func build_battle_card(",
		"static func build_daily_card(",
		"static func build_streak_strip(",
		"static func build_journal_card(",
		"static func build_tab_bar(",
	]:
		assert_true(cards_src.find(fn) >= 0, "cards 提供 %s" % fn)
	assert_true(cards_src.contains("class_name ProfileScreenCards"), "cards class_name")
	assert_true(cards_src.contains("ProfileScreenChrome."), "cards 单向复用 chrome")
	var cards_body := cards_src.replace("ProfileScreenCards", "").replace("ProfileScreenChrome", "")
	assert_true(cards_body.find("ProfileScreen") < 0, "cards 不反向引用宿主类 / parts")
	assert_true(chrome_src.find("ProfileScreenCards") < 0, "chrome 不引用 cards（单向依赖）")

	## 称号卡实现仍留在 parts（既有 test_profile_v2 源码契约要求 parts 含 StallOffers.offers / title_equipped）
	for fn in ["static func build_titles_card(", "static func build_title_tile("]:
		assert_true(parts_src.find(fn) >= 0, "parts 保留称号卡实现 %s" % fn)
	assert_true(parts_src.contains("StallOffers.offers()"), "称号卡读真实商品表")
	assert_true(parts_src.contains("profile.title_equipped"), "三态文案 key 走 i18n")
	assert_true(parts_src.contains("static func build_streak_strip("), "parts 有 streak 薄委托")
	assert_true(parts_src.contains("static func build_title_tile("), "parts 保留 build_title_tile")

	for src in [parts_src, chrome_src, cards_src]:
		assert_true(src.find("\nfunc ") < 0, "helper 全部为 static func")
