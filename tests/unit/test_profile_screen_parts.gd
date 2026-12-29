extends GutTest

## profile-screen-parts-extract：view/profile_screen.gd 的卡片/数值块构建与静态样式块
## 拆出到 view/profile_screen_parts.gd（ProfileScreenParts）后的行为契约。
## 只验证原样搬迁（节点名 / 文案 / 无描边样式 / 布局 / 薄委托同源 / 源码红线），画面零变化。

const VIEW_SRC := "res://view/profile_screen.gd"
const PARTS_SRC := "res://view/profile_screen_parts.gd"

var _rec: Dictionary = {}
var _screen: ProfileScreen


func before_each() -> void:
	_rec = {}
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


func _build(host_size: Vector2 = Vector2.ZERO, meta: Dictionary = {}) -> Control:
	var host := Control.new()
	if host_size != Vector2.ZERO:
		host.name = "ProfilePartsHost"
		host.size = host_size
	add_child_autofree(host)
	_screen = ProfileScreen.new()
	var root := _screen.build(
		host,
		{
			"meta": meta,
			"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1,
		}
	)
	root.visible = true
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


func _worn_meta(title_id: String) -> Dictionary:
	return {
		"coins": 20,
		"stall_owned": ["title_nap_master", "title_floor_regular", "title_shop_legend"],
		"stall_equipped": title_id,
	}


func test_constants_alias_and_header_cards_baseline() -> void:
	assert_eq(ProfileScreen.HEADER_POS, ProfileScreenParts.HEADER_POS)
	assert_eq(ProfileScreen.HEADER_SIZE, ProfileScreenParts.HEADER_SIZE)
	assert_eq(ProfileScreen.CARD_POS_X, ProfileScreenParts.CARD_POS_X)
	assert_eq(ProfileScreen.CARD_WIDTH, ProfileScreenParts.CARD_WIDTH)
	assert_eq(ProfileScreen.CARDS_TOP, ProfileScreenParts.CARDS_TOP)
	assert_eq(ProfileScreen.CARD_GAP, ProfileScreenParts.CARD_GAP)
	assert_eq(ProfileScreen.CARD_RADIUS, ProfileScreenParts.CARD_RADIUS)
	assert_eq(ProfileScreen.TILE_RADIUS, ProfileScreenParts.TILE_RADIUS)
	assert_eq(ProfileScreen.TILE_GAP, ProfileScreenParts.TILE_GAP)
	assert_eq(ProfileScreen.TILE_H, ProfileScreenParts.TILE_H)
	assert_eq(ProfileScreen.TITLE_BADGE_GAP, ProfileScreenParts.TITLE_BADGE_GAP)
	assert_eq(ProfileScreen.TITLE_BADGE_H, ProfileScreenParts.TITLE_BADGE_H)
	assert_eq(ProfileScreen.TITLE_BADGE_FONT_SIZE, ProfileScreenParts.TITLE_BADGE_FONT_SIZE)
	assert_eq(ProfileScreen.TITLE_BADGE_PAD, ProfileScreenParts.TITLE_BADGE_PAD)
	assert_eq(ProfileScreen.TITLE_BADGE_MIN_W, ProfileScreenParts.TITLE_BADGE_MIN_W)
	assert_eq(ProfileScreen.BATTLE_CARD_H, ProfileScreenParts.BATTLE_CARD_H)
	assert_eq(ProfileScreen.DAILY_CARD_H, ProfileScreenParts.DAILY_CARD_H)
	assert_eq(ProfileScreen.JOURNAL_CARD_H, ProfileScreenParts.JOURNAL_CARD_H)
	assert_eq(ProfileScreen.TITLES_CARD_H, ProfileScreenParts.TITLES_CARD_H)
	assert_eq(ProfileScreen.STAT_KEYS, ProfileScreenParts.STAT_KEYS)
	assert_eq(ProfileScreen.ROLL_KEYS, ProfileScreenParts.ROLL_KEYS)
	assert_eq(ProfileScreenParts.BATTLE_CARD_H, 392.0)
	assert_eq(ProfileScreenParts.DAILY_CARD_H, 300.0)
	assert_eq(ProfileScreenParts.JOURNAL_CARD_H, 204.0)
	assert_eq(ProfileScreenParts.TITLES_CARD_H, 248.0)
	assert_eq(ProfileScreenParts.TILE_H, 142.0)
	assert_eq(ProfileScreenParts.HEADER_SIZE, Vector2(664, 108))
	assert_eq(ProfileScreenParts.CARDS_TOP, 168.0)
	assert_eq(ProfileScreenParts.CARD_GAP, 20.0)
	assert_eq(ProfileScreenParts.STAT_KEYS.size(), 7)

	var root := _build(Vector2.ZERO, _worn_meta("title_nap_master"))
	var header := root.find_child("ProfileHeader", true, false) as Control
	assert_not_null(header, "Header 节点名")
	if header != null:
		assert_eq(header.position, ProfileScreenParts.HEADER_POS)
		assert_eq(header.size, ProfileScreenParts.HEADER_SIZE)
	var title := root.find_child("ProfileTitle", true, false) as Label
	assert_not_null(title, "标题节点名")
	if title != null:
		assert_eq(title.text, I18n.t("profile.title"))
		assert_eq(title.get_theme_font_size("font_size"), 56)
	var subtitle := root.find_child("ProfileSubtitle", true, false) as Label
	assert_not_null(subtitle, "副标节点名")
	if subtitle != null:
		assert_eq(subtitle.text, I18n.t("profile.subtitle"))
		assert_eq(subtitle.position, Vector2(0, 68))
	assert_not_null(root.find_child("ProfileTitleBadge", true, false), "称号胶囊节点名")
	var badge_label := root.find_child("ProfileTitleBadgeLabel", true, false) as Label
	assert_not_null(badge_label, "称号文字节点名")
	if badge_label != null:
		assert_eq(badge_label.text, "午睡冠军")
	for pair in [
		["ProfileCard_battle", "ProfileSection_battle", "profile.section_battle"],
		["ProfileCard_daily", "ProfileSection_daily", "profile.section_daily"],
		["ProfileCard_journal", "ProfileSection_journal", "profile.section_journal"],
		["ProfileCard_titles", "ProfileSection_titles", "profile.section_titles"],
	]:
		var card := root.find_child(pair[0], true, false) as Panel
		assert_not_null(card, "纸卡节点名：%s" % pair[0])
		if card != null:
			assert_eq(card.size.x, ProfileScreenParts.CARD_WIDTH)
		var section := root.find_child(pair[1], true, false) as Label
		assert_not_null(section, "分节标题节点名：%s" % pair[1])
		if section != null:
			assert_eq(section.text, I18n.t(pair[2]))
			assert_eq(section.get_theme_font_size("font_size"), 28)
	for key in ProfileScreenParts.STAT_KEYS:
		if key == "journal":
			assert_null(root.find_child("ProfileTile_journal", true, false), "手记不再用数据块")
			assert_not_null(root.find_child("ProfileJournalValue", true, false), "手记卡数值")
			continue
		assert_not_null(root.find_child("ProfileTile_%s" % key, true, false), "数据块：%s" % key)
		var stat := root.find_child("ProfileStat_%s" % key, true, false) as Label
		var caption := root.find_child("ProfileStatLabel_%s" % key, true, false) as Label
		assert_not_null(stat, "数值：%s" % key)
		assert_not_null(caption, "标签：%s" % key)
		if caption != null:
			assert_eq(caption.text, I18n.t("profile.stat_%s" % key))
	assert_not_null(root.find_child("HomeTabBar", true, false), "底部复用 HomeTabBar")


func test_cards_tiles_fit_720x1560_and_en_us_text_fits_own_rect() -> void:
	DailyChallenge.override_today("2026-12-22")
	var meta := {
		"runs_cleared": 4,
		"runs_lost": 2,
		"runs_started": 7,
		"best_round": 5,
		"daily_best": {"2026-12-22": {"cleared": true, "rounds": 6}},
	}
	var view := Rect2(Vector2.ZERO, Vector2(720, 1560))
	for locale in ["zh_CN", "en_US"]:
		assert_true(I18n.set_locale(locale))
		var root := _build(Vector2(720, 1560), meta)
		for _i in 3:
			await get_tree().process_frame
		_settle(root)
		var prev_bottom := -1.0
		for card_name in [
			"ProfileCard_battle", "ProfileCard_daily", "ProfileCard_journal", "ProfileCard_titles"
		]:
			var card := root.find_child(card_name, true, false) as Control
			assert_not_null(card, "%s %s 存在" % [locale, card_name])
			if card == null:
				continue
			var cr: Rect2 = card.get_global_rect()
			assert_true(view.grow(1.0).encloses(cr), "%s %s 不出屏" % [locale, card_name])
			assert_gte(cr.position.y, prev_bottom + 16.0, "%s %s 与上卡间距 ≥16px" % [locale, card_name])
			prev_bottom = cr.end.y
			for node in card.find_children("ProfileTile_*", "Panel", true, false):
				var tile := node as Control
				if tile == null or not tile.is_visible_in_tree():
					continue
				var tr: Rect2 = tile.get_global_rect()
				assert_true(cr.grow(0.5).encloses(tr), "%s %s 数据块不出卡" % [locale, tile.name])
				var value := tile.find_child("ProfileStat_*", true, false) as Label
				var caption := tile.find_child("ProfileStatLabel_*", true, false) as Label
				assert_not_null(value)
				assert_not_null(caption)
				if value != null and caption != null:
					var vr: Rect2 = value.get_global_rect()
					var lr: Rect2 = caption.get_global_rect()
					assert_lte(
						lr.end.y, vr.position.y + 0.5, "%s %s 标签在数值上方不重叠" % [locale, tile.name]
					)
					assert_true(tr.grow(0.5).encloses(vr), "%s %s 数值在块内" % [locale, tile.name])
					assert_true(tr.grow(0.5).encloses(lr), "%s %s 标签在块内" % [locale, tile.name])
		var bar := root.find_child("HomeTabBar", true, false) as Control
		assert_not_null(bar)
		if bar != null:
			assert_true(view.encloses(bar.get_global_rect().grow(1.0)), "%s tab 栏不出屏" % locale)
			assert_gte(bar.get_global_rect().position.y, prev_bottom, "%s tab 栏不压末卡" % locale)
		if locale == "en_US":
			for node in root.find_children("*", "Label", true, false):
				var label := node as Label
				if label == null or not label.is_visible_in_tree() or label.text == "":
					continue
				assert_false(_has_cjk(label.text), "en_US 无中文残留：%s" % label.text)
				if label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.clip_text:
					continue
				var font := label.get_theme_font("font")
				var fs := label.get_theme_font_size("font_size")
				assert_not_null(font, "label 有字体：%s" % label.name)
				if font != null:
					var tw := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
					assert_lte(
						tw,
						label.size.x + 1.5,
						"en_US 文本宽不超自身矩形：%s（%.1f > %.1f）" % [label.name, tw, label.size.x]
					)
	assert_true(I18n.set_locale("zh_CN"))


func test_cards_tiles_and_badge_have_no_border() -> void:
	var root := _build(Vector2.ZERO, _worn_meta("title_nap_master"))
	var targets: Array = []
	for card_name in [
		"ProfileCard_battle", "ProfileCard_daily", "ProfileCard_journal", "ProfileCard_titles"
	]:
		targets.append(root.find_child(card_name, true, false))
	for node in root.find_children("ProfileTile_*", "Panel", true, false):
		if (node as Control).is_visible_in_tree():
			targets.append(node)
	for node in root.find_children("ProfileTitleTile_*", "Panel", true, false):
		if (node as Control).is_visible_in_tree():
			targets.append(node)
	for node in root.find_children("ProfileStatIconBg_*", "Panel", true, false):
		targets.append(node)
	targets.append(root.find_child("ProfileTitleBadge", true, false))
	targets.append(root.find_child("ProfileAvatar", true, false))
	targets.append(root.find_child("ProfileDailyStreakStrip", true, false))
	targets.append(root.find_child("ProfileJournalProgress", true, false))
	assert_gte(targets.size(), 20, "四卡 + 数据块 + 称号小卡 + 圆底图标 + 胶囊/头像/连签条/进度条")
	for node in targets:
		var panel := node as Panel
		assert_not_null(panel, "面板存在")
		if panel == null:
			continue
		var sb := panel.get_theme_stylebox("panel")
		assert_true(sb is StyleBoxFlat, "%s 是 StyleBoxFlat" % panel.name)
		if sb is StyleBoxFlat:
			var flat := sb as StyleBoxFlat
			assert_eq(
				[
					flat.border_width_left,
					flat.border_width_top,
					flat.border_width_right,
					flat.border_width_bottom
				],
				[0, 0, 0, 0],
				"%s 无描边（视觉红线）" % panel.name
			)


func test_display_value_and_empty_save_and_thin_delegates() -> void:
	## 空存档：0 与「—」；千分位；薄委托与 helper 同源。
	assert_eq(ProfileScreen.collect_values({})["best_round"], "—")
	assert_eq(ProfileScreen.collect_values({})["runs_cleared"], "0")
	var empty_root := _build(Vector2.ZERO, {})
	var dash := empty_root.find_child("ProfileStat_best_round", true, false) as Label
	assert_not_null(dash)
	if dash != null:
		assert_eq(dash.text, "—", "空存档最深回合「—」")
	## 大数走千分位（_display_value 委托）
	var root := _build(Vector2.ZERO, {"runs_cleared": 1260, "runs_started": 12345})
	_settle(root)
	assert_eq(_screen._display_value("runs_cleared"), "1,260", "薄委托 _display_value 走格式化")
	assert_eq(
		_screen._display_value("journal"), ProfileScreenParts.display_value(_screen, "journal")
	)
	assert_eq(ProfileScreenParts.display_value(_screen, "runs_started"), "12,345")
	var stat := root.find_child("ProfileStat_runs_cleared", true, false) as Label
	if stat != null:
		assert_eq(stat.text, "1,260")
	## 纯函数薄委托同源
	var flat_a := ProfileScreen._flat(
		UiArt.COL_PAPER_HI, 32, Color(UiArt.COL_SHADOW, 0.12), 18, Vector2(0, 8)
	)
	var flat_b := ProfileScreenParts.flat(
		UiArt.COL_PAPER_HI, 32, Color(UiArt.COL_SHADOW, 0.12), 18, Vector2(0, 8)
	)
	assert_eq(flat_a.bg_color, flat_b.bg_color)
	assert_eq(flat_a.corner_radius_top_left, flat_b.corner_radius_top_left)
	assert_eq(flat_a.shadow_size, flat_b.shadow_size)
	assert_eq(flat_a.shadow_offset, flat_b.shadow_offset)
	assert_eq(flat_a.border_width_top, 0)
	assert_eq(
		_screen._text_width(I18n.t("profile.title"), 56),
		ProfileScreenParts.text_width(I18n.t("profile.title"), 56),
		"薄委托 _text_width 同源"
	)
	assert_gt(_screen._text_width(I18n.t("profile.title"), 56), 0.0)
	## 实例薄委托：_paper_card 仍把节点挂到 _content 并递增 _card_index
	var before_index := _screen._card_index
	var probe := _screen._paper_card("ProfileProbeCard", Vector2(0, 0), Vector2(100, 100))
	assert_not_null(probe)
	assert_eq(probe.get_parent(), _screen._content)
	assert_eq(_screen._card_index, before_index + 1)
	assert_eq(probe.get_theme_stylebox("panel").shadow_size, 18)
	probe.queue_free()


func test_source_contract_lines_and_helper_boundaries() -> void:
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	assert_ne(view_src, "", "读 profile_screen.gd")
	assert_ne(parts_src, "", "读 profile_screen_parts.gd")
	var lines := view_src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	assert_true(lines.size() <= 260, "profile_screen.gd ≤260 行（实际 %d）" % lines.size())
	for line in [
		"const HEADER_POS := ProfileScreenParts.HEADER_POS",
		"const HEADER_SIZE := ProfileScreenParts.HEADER_SIZE",
		"const CARD_POS_X := ProfileScreenParts.CARD_POS_X",
		"const CARD_WIDTH := ProfileScreenParts.CARD_WIDTH",
		"const CARDS_TOP := ProfileScreenParts.CARDS_TOP",
		"const CARD_GAP := ProfileScreenParts.CARD_GAP",
		"const CARD_RADIUS := ProfileScreenParts.CARD_RADIUS",
		"const TILE_RADIUS := ProfileScreenParts.TILE_RADIUS",
		"const TILE_GAP := ProfileScreenParts.TILE_GAP",
		"const TILE_H := ProfileScreenParts.TILE_H",
		"const TITLES_CARD_H := ProfileScreenParts.TITLES_CARD_H",
		"const TITLE_BADGE_GAP := ProfileScreenParts.TITLE_BADGE_GAP",
		"const TITLE_BADGE_H := ProfileScreenParts.TITLE_BADGE_H",
		"const TITLE_BADGE_FONT_SIZE := ProfileScreenParts.TITLE_BADGE_FONT_SIZE",
		"const TITLE_BADGE_PAD := ProfileScreenParts.TITLE_BADGE_PAD",
		"const TITLE_BADGE_MIN_W := ProfileScreenParts.TITLE_BADGE_MIN_W",
		"const BATTLE_CARD_H := ProfileScreenParts.BATTLE_CARD_H",
		"const DAILY_CARD_H := ProfileScreenParts.DAILY_CARD_H",
		"const JOURNAL_CARD_H := ProfileScreenParts.JOURNAL_CARD_H",
		"const STAT_KEYS := ProfileScreenParts.STAT_KEYS",
		"const ROLL_KEYS := ProfileScreenParts.ROLL_KEYS",
		"ProfileScreenParts.flat(fill, radius, shadow_color, shadow_size, shadow_offset)",
		"ProfileScreenParts.paper_card(self, node_name, pos, card_size)",
		"ProfileScreenParts.build_header(self)",
		"ProfileScreenParts.build_title_badge(self, header, title)",
		"ProfileScreenParts.text_width(text, font_size)",
		"ProfileScreenParts.stat_tile(self, parent, key, label_key, pos, tile_size)",
		"ProfileScreenParts.display_value(self, key)",
		"ProfileScreenParts.attach_roller(self, key, label, final_text)",
		"ProfileScreenParts.build_battle_card(self)",
		"ProfileScreenParts.build_daily_card(self)",
		"ProfileScreenParts.build_journal_card(self)",
		"ProfileScreenParts.build_titles_card(self)",
		"ProfileScreenParts.build_tab_bar(self)",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托 / 常量别名存在：%s" % line)
	for moved in ["ProfileTitleBadge", "ProfileCard_battle", "ProfileTile_", "HomeTabBar.new()"]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 profile_screen.gd：%s" % moved)
	for fn in [
		"static func flat(",
		"static func paper_card(",
		"static func build_header(",
		"static func build_title_badge(",
		"static func text_width(",
		"static func section_header(",
		"static func stat_tile(",
		"static func display_value(",
		"static func attach_roller(",
		"static func build_battle_card(",
		"static func build_daily_card(",
		"static func build_journal_card(",
		"static func build_titles_card(",
		"static func build_streak_strip(",
		"static func build_title_tile(",
		"static func build_tab_bar(",
	]:
		assert_true(parts_src.find(fn) >= 0, "helper 提供 %s" % fn)
	assert_true(parts_src.contains("class_name ProfileScreenParts"), "helper 声明 class_name")
	var helper_body := parts_src.replace("ProfileScreenParts", "")
	assert_true(helper_body.find("ProfileScreen") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(parts_src.find("\nfunc ") < 0, "helper 全部为 static func")
