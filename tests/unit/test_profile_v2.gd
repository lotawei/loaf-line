extends GutTest

## 我的页 v2（队列 `ux-profile-v2`；规格 docs/design/ui-redesign/ux-refresh.md §3）：
## 四张纸卡（战绩 392 / 每日挑战 300 / 手记 204 / 我的称号 248）填满 168→1372 消除下半屏空白；
## Header 72 圆头像 + 保留 ProfileTitleBadge；每日挑战连签条（0 天引导不编数字）；
## 手记进度条 + 余量提示；我的称号卡读真实 StallOffers + meta 三态（已佩戴/已拥有/未解锁）。
## 只读表现层：读真实 meta、无描边、en_US 无中文残留且不溢出。

const VIEW_SRC := "res://view/profile_screen.gd"
const PARTS_SRC := "res://view/profile_screen_parts.gd"

var _screen: ProfileScreen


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


func _build(meta: Dictionary = {}, size: Vector2 = Vector2.ZERO) -> Control:
	var host := Control.new()
	if size != Vector2.ZERO:
		host.size = size
	add_child_autofree(host)
	_screen = ProfileScreen.new()
	var root := _screen.build(host, {"meta": meta, "on_back": func() -> void: pass})
	root.visible = true
	if size != Vector2.ZERO:
		for _i in 3:
			await get_tree().process_frame
	_settle(root)
	return root


func _settle(root: Node) -> void:
	for node in root.find_children("CardRiseAnimator", "", true, false):
		var anim := node as UiMotionAnimator
		if anim != null:
			anim.set_process(false)
			anim._process(10.0)
	for node in root.find_children("ValueRoller", "", true, false):
		var roller := node as HomeValueRoller
		if roller != null:
			roller.set_process(false)
			roller._process(10.0)


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4E00 and code <= 0x9FFF:
			return true
	return false


func _worn_meta(
	title_id: String, owned: Array = ["title_nap_master", "title_floor_regular"]
) -> Dictionary:
	return {"coins": 20, "stall_owned": owned, "stall_equipped": title_id}


func _label(root: Node, node_name: String) -> Label:
	return root.find_child(node_name, true, false) as Label


func test_four_cards_fill_page_from_168_to_1372() -> void:
	var root := await _build({}, Vector2(720, 1560))
	var expected := {
		"ProfileCard_battle": [168.0, 392.0],
		"ProfileCard_daily": [580.0, 300.0],
		"ProfileCard_journal": [900.0, 204.0],
		"ProfileCard_titles": [1124.0, 248.0],
	}
	var prev_bottom := -1.0
	for card_name in expected.keys():
		var card := root.find_child(str(card_name), true, false) as Control
		assert_not_null(card, "四张主卡存在：%s" % card_name)
		if card == null:
			continue
		var cr: Rect2 = card.get_global_rect()
		assert_eq(cr.position.x, 28.0, "%s 左缘 28" % card_name)
		assert_eq(cr.size.x, 664.0, "%s 宽 664" % card_name)
		assert_almost_eq(cr.position.y, float(expected[card_name][0]), 0.5, "%s 设计 y" % card_name)
		assert_almost_eq(cr.size.y, float(expected[card_name][1]), 0.5, "%s 设计高" % card_name)
		if prev_bottom >= 0.0:
			assert_gte(cr.position.y, prev_bottom + 20.0 - 0.5, "%s 与上卡间距 ≥20" % card_name)
		prev_bottom = cr.end.y
	assert_almost_eq(prev_bottom, 1372.0, 1.0, "四卡下缘 1372（原 892→1396 的 500px 空白被填满）")
	var bar := root.find_child("HomeTabBar", true, false) as Control
	assert_not_null(bar, "底部 HomeTabBar 仍在")
	if bar != null:
		assert_gte(bar.get_global_rect().position.y - prev_bottom, 24.0 - 0.5, "末卡与 TabBar 留 ≥24px")


func test_header_avatar_72_circle_and_badge_does_not_cover_it() -> void:
	assert_true(I18n.set_locale("zh_CN"))
	var root := await _build(
		_worn_meta(
			"title_shop_legend", ["title_nap_master", "title_floor_regular", "title_shop_legend"]
		),
		Vector2(720, 1560)
	)
	var header := root.find_child("ProfileHeader", true, false) as Control
	var avatar := root.find_child("ProfileAvatar", true, false) as Panel
	assert_not_null(header, "ProfileHeader")
	assert_not_null(avatar, "72 圆头像 ProfileAvatar 存在")
	if avatar == null:
		return
	assert_eq(avatar.size, Vector2(72, 72), "头像 72×72")
	var sb := avatar.get_theme_stylebox("panel")
	assert_true(sb is StyleBoxFlat, "头像纸底是 StyleBoxFlat")
	if sb is StyleBoxFlat:
		var flat_sb := sb as StyleBoxFlat
		assert_eq(flat_sb.corner_radius_top_left, 36, "圆形（圆角 36）")
		assert_eq(flat_sb.border_width_top, 0, "头像无描边")
	assert_not_null(root.find_child("ProfileAvatarIcon", true, false), "头像 cat 图标")
	if header != null:
		assert_true(
			header.get_global_rect().grow(0.5).encloses(avatar.get_global_rect()), "头像在 Header 内"
		)
	var badge := root.find_child("ProfileTitleBadge", true, false) as Control
	assert_not_null(badge, "佩戴称号胶囊仍保留")
	if badge != null:
		var br: Rect2 = badge.get_global_rect()
		var ar: Rect2 = avatar.get_global_rect()
		assert_false(br.intersects(ar), "称号胶囊不压 72 头像")
		assert_lte(br.end.x, ar.position.x - 8.0, "胶囊与头像留 ≥8px 间距")
	var subtitle := _label(root, "ProfileSubtitle")
	assert_not_null(subtitle, "副标保留")
	if subtitle != null:
		assert_false(subtitle.get_global_rect().intersects(avatar.get_global_rect()), "副标不压头像")


func test_titles_card_three_states_from_real_meta() -> void:
	var root := await _build(_worn_meta("title_nap_master"))
	var owned := _label(root, "ProfileTitlesOwned")
	assert_not_null(owned, "已拥有 N / M 节点 ProfileTitlesOwned")
	if owned != null:
		assert_eq(owned.text, "已拥有 2 / 3", "已拥有 2 / 3 走真实 meta")
	for offer in StallOffers.offers():
		var oid := str(offer.get("id", ""))
		var tile := root.find_child("ProfileTitleTile_%s" % oid, true, false) as Panel
		assert_not_null(tile, "称号小卡存在：%s" % oid)
		if tile == null:
			continue
		var name_label := _label(root, "ProfileTitleTileName_%s" % oid)
		var state_label := _label(root, "ProfileTitleTileState_%s" % oid)
		assert_not_null(name_label, "小卡名字节点：%s" % oid)
		assert_not_null(state_label, "小卡状态节点：%s" % oid)
		if name_label != null:
			assert_eq(name_label.text, StallOffers.text_of(offer, "name"), "小卡名字读真实商品名")
		var sb := tile.get_theme_stylebox("panel")
		assert_true(sb is StyleBoxFlat, "称号小卡是 StyleBoxFlat")
		var fill := (sb as StyleBoxFlat).bg_color if sb is StyleBoxFlat else Color.BLACK
		var icon := root.find_child("ProfileTitleTileIcon_%s" % oid, true, false) as TextureRect
		assert_not_null(icon, "小卡图标：%s" % oid)
		if state_label == null:
			continue
		if oid == "title_nap_master":
			assert_eq(state_label.text, I18n.t("profile.title_equipped"), "已佩戴 → 佩戴中")
			assert_eq(fill, ProfileScreenParts.COL_WARM, "已佩戴暖橙纸底 #FFE3CC")
		elif oid == "title_floor_regular":
			assert_eq(state_label.text, I18n.t("profile.title_owned"), "已拥有但未佩戴 → 已拥有")
			assert_eq(fill, Color(UiArt.COL_PAPER_MID, 0.5), "已拥有纸中调底")
		else:
			assert_eq(state_label.text, I18n.t("profile.title_locked"), "未解锁 → 未解锁")
			assert_eq(fill, Color(UiArt.COL_PAPER_MID, 0.33), "未解锁淡纸底")
	var hint := _label(root, "ProfileTitlesHint")
	assert_not_null(hint, "说明 profile.titles_hint")
	if hint != null:
		assert_eq(hint.text, I18n.t("profile.titles_hint"))


func test_titles_card_empty_save_shows_zero_of_three_locked() -> void:
	var root := await _build({})
	var owned := _label(root, "ProfileTitlesOwned")
	assert_not_null(owned)
	if owned != null:
		assert_eq(owned.text, "已拥有 0 / 3", "空存档 0 / 3，不写死示例数字")
	for offer in StallOffers.offers():
		var oid := str(offer.get("id", ""))
		var state_label := _label(root, "ProfileTitleTileState_%s" % oid)
		assert_not_null(state_label)
		if state_label != null:
			assert_eq(state_label.text, I18n.t("profile.title_locked"), "空存档全部未解锁：%s" % oid)


func test_titles_card_en_us_has_no_cjk_and_uses_content_names() -> void:
	assert_true(I18n.set_locale("en_US"))
	var root := await _build(_worn_meta("title_nap_master"))
	var owned := _label(root, "ProfileTitlesOwned")
	assert_not_null(owned)
	if owned != null:
		assert_eq(owned.text, "Owned 2 / 3", "en_US 已拥有计数")
		assert_false(_has_cjk(owned.text))
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label == null or not label.is_visible_in_tree() or label.text == "":
			continue
		assert_false(_has_cjk(label.text), "en_US 无中文残留：%s" % label.text)
	var name_label := _label(root, "ProfileTitleTileName_title_nap_master")
	if name_label != null:
		assert_eq(name_label.text, "Nap Champion", "en_US 称号名走 content 覆写")
	assert_true(I18n.set_locale("zh_CN"))


func test_daily_streak_strip_reads_real_days_and_empty_prompt() -> void:
	DailyChallenge.override_today("2026-12-23")
	var meta := {
		"daily_best":
		{
			"2026-12-22": {"cleared": true, "rounds": 6},
			"2026-12-23": {"cleared": true, "rounds": 6},
		},
	}
	var root := await _build(meta)
	var strip := root.find_child("ProfileDailyStreakStrip", true, false) as Panel
	var label := _label(root, "ProfileDailyStreakLabel")
	assert_not_null(strip, "连签条 ProfileDailyStreakStrip 存在")
	assert_not_null(label, "连签条文案 ProfileDailyStreakLabel 存在")
	if label != null:
		assert_eq(label.text, I18n.t("profile.daily_streak_strip", {"days": 2}), "已连续打卡 2 天")
		assert_true(label.text.contains("2"), "连签天数来自真实 meta")
	var stat := _label(root, "ProfileStat_daily_streak")
	if stat != null:
		assert_eq(stat.text, I18n.t("profile.stat_days", {"days": 2}), "数值块连签带「天」单位")
	if strip != null:
		var sb := strip.get_theme_stylebox("panel")
		assert_true(sb is StyleBoxFlat)
		if sb is StyleBoxFlat:
			assert_eq((sb as StyleBoxFlat).bg_color, ProfileScreenParts.COL_WARM, "连签条暖橙底")
			assert_eq((sb as StyleBoxFlat).border_width_top, 0, "连签条无描边")
		assert_eq(strip.size.y, 48.0, "连签条高 48")
	# 0 连签：引导文案，不编数字
	DailyChallenge.override_today("")
	var empty_root := await _build({})
	var empty_label := _label(empty_root, "ProfileDailyStreakLabel")
	assert_not_null(empty_label)
	if empty_label != null:
		assert_eq(empty_label.text, I18n.t("profile.daily_streak_empty"), "0 连签显示引导文案")
		assert_false(empty_label.text.contains("0 天"), "0 连签不显示假数字")


func test_journal_progress_and_hint_from_real_meta() -> void:
	DailyChallenge.override_today("2026-12-22")
	var meta := {
		"runs_cleared": 3,
		"runs_lost": 1,
		"daily_best": {"2026-12-22": {"cleared": true}},
	}
	var root := await _build(meta)
	var unlocked := UnlockTable.unlocked_count(meta)
	var total := UnlockTable.entries().size()
	var value := _label(root, "ProfileJournalValue")
	assert_not_null(value, "手记数值 ProfileJournalValue")
	if value != null:
		assert_eq(
			value.text, I18n.t("profile.journal_fraction", {"unlocked": unlocked, "total": total})
		)
		assert_eq(value.get_theme_font_size("font_size"), 44, "手记分数 44 号")
		var icon_bg := root.find_child("ProfileSectionIconBg_journal", true, false) as Control
		assert_not_null(icon_bg, "手记分节图标 ProfileSectionIconBg_journal")
		if icon_bg != null:
			assert_false(
				value.get_global_rect().intersects(icon_bg.get_global_rect()), "44 号分数不压右侧分节图标"
			)
			assert_lte(
				value.get_global_rect().end.x,
				icon_bg.get_global_rect().position.x - 8.0,
				"分数与图标留 ≥8px"
			)
	var note := _label(root, "ProfileSectionNote_journal")
	assert_not_null(note, "手记说明 profile.journal_sub")
	if note != null and value != null:
		assert_false(
			note.get_global_rect().intersects(value.get_global_rect()), "说明文字（标题下方左对齐）不压右侧 44 号分数"
		)
	var track := root.find_child("ProfileJournalProgress", true, false) as Panel
	assert_not_null(track, "进度条 ProfileJournalProgress")
	if track != null:
		assert_eq(track.size, Vector2(616, 14), "进度条 616×14")
		var fill := track.find_child("ProfileJournalFill", true, false) as Control
		assert_not_null(fill, "进度填充 ProfileJournalFill")
		if fill != null and total > 0:
			assert_almost_eq(
				fill.size.x, 616.0 * float(unlocked) / float(total), 1.0, "填充宽 = 已解锁比例"
			)
	var hint := _label(root, "ProfileJournalHint")
	assert_not_null(hint, "余量提示 ProfileJournalHint")
	if hint != null:
		assert_eq(
			hint.text,
			I18n.t("profile.journal_hint", {"n": maxi(total - unlocked, 0)}),
			"余量提示读真实剩余篇数"
		)
	# 全部解锁：满进度 + 满收集文案
	var all_meta := {
		"runs_cleared": 5,
		"runs_lost": 3,
		"daily_best": {"2026-12-22": {"cleared": true}},
	}
	assert_eq(UnlockTable.unlocked_count(all_meta), total, "样例 meta 解锁全部手记")
	var full_root := await _build(all_meta)
	var full_hint := _label(full_root, "ProfileJournalHint")
	assert_not_null(full_hint)
	if full_hint != null:
		assert_eq(full_hint.text, I18n.t("profile.journal_all_done"), "全解锁文案")
	var full_track := full_root.find_child("ProfileJournalProgress", true, false) as Panel
	if full_track != null:
		var full_fill := full_track.find_child("ProfileJournalFill", true, false) as Control
		assert_not_null(full_fill)
		if full_fill != null:
			assert_almost_eq(full_fill.size.x, 616.0, 1.0, "全解锁进度条满格")


func test_v2_en_us_text_fits_own_rects_and_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	DailyChallenge.override_today("2026-12-22")
	var meta := {
		"runs_cleared": 4,
		"runs_lost": 2,
		"runs_started": 7,
		"best_round": 5,
		"daily_best": {"2026-12-22": {"cleared": true}},
		"stall_owned": ["title_nap_master"],
		"stall_equipped": "title_nap_master",
	}
	var root := await _build(meta, Vector2(720, 1560))
	var view := Rect2(Vector2.ZERO, Vector2(720, 1560))
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label == null or not label.is_visible_in_tree() or label.text == "":
			continue
		assert_false(_has_cjk(label.text), "en_US 无中文残留：%s" % label.text)
		assert_true(view.grow(1.0).encloses(label.get_global_rect()), "en_US 标签不出屏：%s" % label.name)
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.clip_text:
			continue
		var font := label.get_theme_font("font")
		var fs := label.get_theme_font_size("font_size")
		if font == null:
			continue
		var tw := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		assert_lte(
			tw,
			label.size.x + 1.5,
			"en_US 文本宽不超自身矩形：%s（%.1f > %.1f）" % [label.name, tw, label.size.x]
		)
	assert_true(I18n.set_locale("zh_CN"))


func test_v2_waits_for_skill_i18n_keys_and_view_is_data_driven() -> void:
	var zh: Dictionary = GameAssets.json("res://data/i18n/zh_CN.json").get("strings", {})
	for key in [
		"profile.battle_note",
		"profile.daily_note",
		"profile.stat_days",
		"profile.daily_streak_strip",
		"profile.daily_streak_empty",
		"profile.journal_sub",
		"profile.journal_hint",
		"profile.journal_all_done",
		"profile.section_titles",
		"profile.titles_owned",
		"profile.title_equipped",
		"profile.title_owned",
		"profile.title_locked",
		"profile.titles_hint",
	]:
		assert_true(zh.has(key), "双表有 profile v2 key：%s" % key)
		assert_true(str(zh.get(key, "")).length() > 0, "zh 文案非空：%s" % key)
	var parts_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(PARTS_SRC))
	assert_ne(parts_src, "", "读到 profile_screen_parts.gd")
	for hard in ["1,260", "已连续打卡 3 天", "午睡冠军", "货架传说"]:
		assert_false(parts_src.contains(hard), "view 不写死示例数据：%s" % hard)
	var view_src := FileAccess.get_file_as_string(ProjectSettings.globalize_path(VIEW_SRC))
	assert_true(view_src.contains("StallOffers.offers()"), "称号总数读真实 StallOffers.offers()")
	assert_true(view_src.contains("StallOffers.is_owned"), "已拥有计数读真实 meta.stall_owned")
	assert_true(parts_src.contains("StallOffers.offers()"), "称号卡读真实商品表")
	assert_true(parts_src.contains("profile.title_equipped"), "三态文案 key 走 i18n")
