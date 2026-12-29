class_name ProfileScreenCards
extends RefCounted

## 我的页 v2 三张纸卡 + 底部 tab 块（队列 `profile-parts-split`，从 view/profile_screen_parts.gd 拆出）：
## build_battle_card（战绩 4 数据块）/ build_daily_card（每日挑战 2 数据块 + 连签条 build_streak_strip）/
## build_journal_card（手记分数 + 进度条 + 余量提示）/ build_tab_bar（HomeTabBar 我的 active）。
## 全 static，`host` 为宿主实例：动态读写 `_content` / `_meta` / `_values` / `_card_index` / `_rollers`
## 并单向复用 ProfileScreenChrome（单向依赖，不反向引用宿主类 / parts）。


static func build_battle_card(host) -> void:
	var card := ProfileScreenChrome.paper_card(
		host,
		"ProfileCard_battle",
		Vector2(ProfileScreenChrome.CARD_POS_X, ProfileScreenChrome.CARDS_TOP),
		Vector2(ProfileScreenChrome.CARD_WIDTH, ProfileScreenChrome.BATTLE_CARD_H)
	)
	## 战绩卡可点 → 选关页（队列 `profile-battle-tap`）：STOP + 统一 on_card_tap 判定。
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(ProfileScreenChrome.on_card_tap.bind(host, "_on_battle_pressed"))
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
	var keys_by_col := [
		["runs_cleared", "runs_lost"],
		["runs_started", "best_round"],
	]
	var top := 68.0
	var tile_w := (
		(
			ProfileScreenChrome.CARD_WIDTH
			- ProfileScreenChrome.CARD_PAD * 2.0
			- ProfileScreenChrome.TILE_GAP
		)
		/ 2.0
	)
	for row in keys_by_col.size():
		for col in 2:
			var key := str(keys_by_col[row][col])
			ProfileScreenChrome.stat_tile(
				host,
				card,
				key,
				"profile.stat_%s" % key,
				Vector2(
					(
						ProfileScreenChrome.CARD_PAD
						+ float(col) * (tile_w + ProfileScreenChrome.TILE_GAP)
					),
					top + float(row) * (ProfileScreenChrome.TILE_H + ProfileScreenChrome.TILE_GAP)
				),
				Vector2(tile_w, ProfileScreenChrome.TILE_H)
			)


static func build_daily_card(host) -> void:
	var pos := Vector2(
		ProfileScreenChrome.CARD_POS_X,
		(
			ProfileScreenChrome.CARDS_TOP
			+ ProfileScreenChrome.BATTLE_CARD_H
			+ ProfileScreenChrome.CARD_GAP
		)
	)
	var card := ProfileScreenChrome.paper_card(
		host,
		"ProfileCard_daily",
		pos,
		Vector2(ProfileScreenChrome.CARD_WIDTH, ProfileScreenChrome.DAILY_CARD_H)
	)
	## 每日挑战卡可点 → 首页今日挑战入口（队列 `profile-daily-tap`）：STOP + 统一 on_card_tap 判定。
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(ProfileScreenChrome.on_card_tap.bind(host, "_on_daily_pressed"))
	ProfileScreenChrome.section_header(
		card,
		"daily",
		"profile.section_daily",
		"profile.daily_note",
		"ProfileSectionNote_daily",
		"flame",
		UiArt.COL_ACCENT,
		ProfileScreenChrome.COL_WARM
	)
	var keys := ["daily_cleared", "daily_streak"]
	var tile_w := (
		(
			ProfileScreenChrome.CARD_WIDTH
			- ProfileScreenChrome.CARD_PAD * 2.0
			- ProfileScreenChrome.TILE_GAP
		)
		/ 2.0
	)
	for col in keys.size():
		var key := str(keys[col])
		ProfileScreenChrome.stat_tile(
			host,
			card,
			key,
			"profile.stat_%s" % key,
			Vector2(
				ProfileScreenChrome.CARD_PAD + float(col) * (tile_w + ProfileScreenChrome.TILE_GAP),
				68.0
			),
			Vector2(tile_w, ProfileScreenChrome.TILE_H)
		)
	build_streak_strip(
		host,
		card,
		(
			ProfileScreenChrome.DAILY_CARD_H
			- ProfileScreenChrome.CARD_PAD
			- ProfileScreenChrome.STREAK_STRIP_H
		)
	)


## 每日挑战底部连签条 `ProfileDailyStreakStrip`（48 高暖橙纸胶囊 + flame 22 + 19 号 600）。
## 连签 0 天显示引导文案 `profile.daily_streak_empty`，不编造数字。
static func build_streak_strip(host, card: Panel, y: float) -> void:
	var strip := Panel.new()
	strip.name = "ProfileDailyStreakStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override(
		"panel",
		ProfileScreenChrome.flat(
			ProfileScreenChrome.COL_WARM, ProfileScreenChrome.STREAK_STRIP_RADIUS
		)
	)
	strip.position = Vector2(ProfileScreenChrome.CARD_PAD, y)
	strip.size = Vector2(
		ProfileScreenChrome.CARD_WIDTH - ProfileScreenChrome.CARD_PAD * 2.0,
		ProfileScreenChrome.STREAK_STRIP_H
	)
	card.add_child(strip)
	ProfileScreenChrome.icon_texture(
		strip, "ProfileDailyStreakIcon", Vector2(16, 13), 22.0, "flame", UiArt.COL_ACCENT
	)

	var days := maxi(
		ProfileScreenChrome._as_int(str(host._values.get("daily_streak_days", "0"))), 0
	)
	var label := Label.new()
	label.name = "ProfileDailyStreakLabel"
	if days > 0:
		label.text = I18n.t("profile.daily_streak_strip", {"days": days})
	else:
		label.text = I18n.t("profile.daily_streak_empty")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", ProfileScreenChrome.COL_ACCENT_DEEP)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.position = Vector2(48.0, 0.0)
	label.size = Vector2(
		ProfileScreenChrome.CARD_WIDTH - ProfileScreenChrome.CARD_PAD * 2.0 - 64.0,
		ProfileScreenChrome.STREAK_STRIP_H
	)
	strip.add_child(label)


static func build_journal_card(host) -> void:
	var offset := (
		ProfileScreenChrome.BATTLE_CARD_H
		+ ProfileScreenChrome.CARD_GAP
		+ ProfileScreenChrome.DAILY_CARD_H
		+ ProfileScreenChrome.CARD_GAP
	)
	var card := ProfileScreenChrome.paper_card(
		host,
		"ProfileCard_journal",
		Vector2(ProfileScreenChrome.CARD_POS_X, ProfileScreenChrome.CARDS_TOP + offset),
		Vector2(ProfileScreenChrome.CARD_WIDTH, ProfileScreenChrome.JOURNAL_CARD_H)
	)
	## 手记卡可点 → 图鉴手记标签（队列 `profile-journal-tap`）：STOP + 统一 on_card_tap 判定。
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(ProfileScreenChrome.on_card_tap.bind(host, "_on_journal_pressed"))
	ProfileScreenChrome.section_header(
		card,
		"journal",
		"profile.section_journal",
		"profile.journal_sub",
		"ProfileSectionNote_journal",
		"book_open",
		UiArt.COL_TEAL_DK,
		ProfileScreenChrome.COL_TEAL_TINT,
		true
	)
	var unlocked := maxi(
		ProfileScreenChrome._as_int(str(host._values.get("journal_unlocked", "0"))), 0
	)
	var total := maxi(ProfileScreenChrome._as_int(str(host._values.get("journal_total", "0"))), 0)

	var value := Label.new()
	value.name = "ProfileJournalValue"
	value.text = str(host._values.get("journal", ""))
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.add_theme_font_size_override("font_size", ProfileScreenChrome.JOURNAL_VALUE_FONT_SIZE)
	value.add_theme_font_override("font", HomeTabBar.bold_font())
	value.add_theme_color_override("font_color", UiArt.COL_INK)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	## 右侧让出 36 圆底图标位（图标贴右缘），44 号分数右对齐到图标左侧。
	value.position = Vector2(
		(
			ProfileScreenChrome.CARD_WIDTH
			- ProfileScreenChrome.CARD_PAD
			- ProfileScreenChrome.SECTION_ICON_SIZE
			- 12.0
			- 220.0
		),
		14.0
	)
	value.size = Vector2(220.0, 56.0)
	card.add_child(value)

	var bar_w := ProfileScreenChrome.CARD_WIDTH - ProfileScreenChrome.CARD_PAD * 2.0
	var track := Panel.new()
	track.name = "ProfileJournalProgress"
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override(
		"panel",
		ProfileScreenChrome.flat(
			Color(UiArt.COL_PAPER_MID, 0.6), ProfileScreenChrome.JOURNAL_PROGRESS_RADIUS
		)
	)
	track.position = Vector2(ProfileScreenChrome.CARD_PAD, 104.0)
	track.size = Vector2(bar_w, ProfileScreenChrome.JOURNAL_PROGRESS_H)
	card.add_child(track)
	var ratio := 0.0
	if total > 0:
		ratio = clampf(float(unlocked) / float(total), 0.0, 1.0)
	var fill := Panel.new()
	fill.name = "ProfileJournalFill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override(
		"panel",
		ProfileScreenChrome.flat(UiArt.COL_ACCENT, ProfileScreenChrome.JOURNAL_PROGRESS_RADIUS)
	)
	fill.position = Vector2.ZERO
	fill.size = Vector2(bar_w * ratio, ProfileScreenChrome.JOURNAL_PROGRESS_H)
	fill.visible = ratio > 0.0
	track.add_child(fill)

	var hint := Label.new()
	hint.name = "ProfileJournalHint"
	if total > 0 and unlocked >= total:
		hint.text = I18n.t("profile.journal_all_done")
	else:
		hint.text = I18n.t("profile.journal_hint", {"n": maxi(total - unlocked, 0)})
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.85))
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.position = Vector2(ProfileScreenChrome.CARD_PAD, 132.0)
	hint.size = Vector2(bar_w, 26.0)
	card.add_child(hint)


static func build_tab_bar(host) -> void:
	var tab_bar := HomeTabBar.new()
	tab_bar.build(
		host._content,
		{
			"on_home": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_MAIN),
			"on_collection": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION),
			"on_profile": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_PROFILE),
			"on_stall": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_STALL),
		},
		"me"
	)
