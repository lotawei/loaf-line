extends GutTest

## 首页重设计（队列 `ui-home-redesign`）：底部 HomeTabBar 四 tab / 老板娘 BossLady 自绘 /
## TopBar + 气泡 + 名牌 + 主 CTA + 次按钮 + 三格真实数据条；老流程节点名与行为 0 回归。
## 只读表现层与存档 meta；不改 sim 规则。

const APP_SHELL := preload("res://view/app_shell.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	DailyChallenge.override_today("")


func after_each() -> void:
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	DailyChallenge.override_today("")
	SaveStore.set_shared(MemorySaveStore.new())


func _settle_home_rollers(shell: Node) -> void:
	## 首页数值滚动（ui-motion-coin）首帧从 0 起滚 0.4s：测试直接推到终帧，断言真实值终态。
	for label_name in [
		"HomeCoinsLabel", "HomeStatValue_wins", "HomeStatValue_codex", "HomeStatValue_deepest"
	]:
		var label := shell.find_child(label_name, true, false) as Label
		if label == null:
			continue
		var roller := label.find_child("ValueRoller", true, false) as HomeValueRoller
		if roller != null:
			roller.set_process(false)
			roller._process(1.0)


func _hooks(rec: Dictionary) -> Dictionary:
	return {
		"on_start": func() -> void: rec["start"] = int(rec.get("start", 0)) + 1,
		"on_settings": func() -> void: rec["settings"] = int(rec.get("settings", 0)) + 1,
		"on_continue": func() -> void: rec["continue"] = int(rec.get("continue", 0)) + 1,
		"on_collection": func() -> void: rec["collection"] = int(rec.get("collection", 0)) + 1,
		"on_profile": func() -> void: rec["profile"] = int(rec.get("profile", 0)) + 1,
		"on_stall": func() -> void: rec["stall"] = int(rec.get("stall", 0)) + 1,
		"on_daily": func() -> void: rec["daily"] = int(rec.get("daily", 0)) + 1,
	}


func _title(rec: Dictionary, data: Dictionary = {}) -> Control:
	var host := Control.new()
	add_child_autofree(host)
	return TitleScreen.new().build(host, _hooks(rec), data)


func test_home_tab_bar_has_four_tabs_with_single_selected_pill() -> void:
	var rec := {}
	var title := _title(rec)
	var bar := title.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar, "首页须有底部 HomeTabBar")
	if bar == null:
		return
	for node_name in ["Tab_house", "BtnCollection", "Tab_store", "Tab_me"]:
		assert_not_null(bar.find_child(node_name, true, false), "tab 按钮存在：%s" % node_name)
	for id in ["house", "collection", "store", "me"]:
		var icon := bar.find_child("TabIcon_%s" % id, true, false) as TextureRect
		assert_not_null(icon, "tab 图标存在：%s" % id)
		if icon != null:
			assert_not_null(icon.texture, "tab 用矢量 SDF 贴图而非位图：%s" % id)
		var label := bar.find_child("TabLabel_%s" % id, true, false) as Label
		assert_not_null(label, "tab 文字存在：%s" % id)
	var house_pill := bar.find_child("TabPill_house", true, false) as Control
	var col_pill := bar.find_child("TabPill_collection", true, false) as Control
	assert_true(house_pill.visible, "当前页 tab 显示橙色胶囊")
	assert_false(col_pill.visible, "未选 tab 不显示胶囊")
	bar.set_active("collection")
	assert_true(col_pill.visible, "set_active 切换选中胶囊")
	assert_false(house_pill.visible)
	assert_eq(bar.active_tab_id(), "collection")


func test_home_tab_bar_collection_tab_routes_and_stall_hook_wired() -> void:
	var rec := {}
	var title := _title(rec)
	var collection := title.find_child("BtnCollection", true, false) as Button
	assert_not_null(collection, "图鉴 tab 沿用 BtnCollection 节点名供老流程与测试定位")
	assert_eq(collection.text, "图鉴", "图鉴 tab 文案保持旧契约")
	collection.pressed.emit()
	assert_eq(int(rec.get("collection", 0)), 1, "点图鉴 tab 走已有 on_collection")
	var store := title.find_child("Tab_store", true, false) as Button
	var me := title.find_child("Tab_me", true, false) as Button
	assert_not_null(store)
	assert_not_null(me)
	store.pressed.emit()
	me.pressed.emit()
	assert_eq(int(rec.get("profile", 0)), 1, "我的 tab 走 on_profile hook")
	assert_eq(int(rec.get("stall", 0)), 1, "摊位 tab 走 on_stall hook（队列 stall-page 接线）")
	assert_eq(int(rec.get("collection", 0)), 1, "摊位 tab 不误触图鉴回调")
	assert_eq(GameRouter.current_route, "", "有 hook 时不切路由、不崩溃")


func test_home_tab_bar_collection_without_hook_falls_back_to_router() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var bar := HomeTabBar.new().build(host, {}, "house", "BtnCollection")
	var collection := bar.find_child("BtnCollection", true, false) as Button
	collection.pressed.emit()
	assert_eq(GameRouter.current_route, "collection", "无 hook 时图鉴 tab 直走 collection 路由")


func test_home_tab_bar_me_without_hook_falls_back_to_profile_route() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var bar := HomeTabBar.new().build(host, {}, "house", "BtnCollection")
	var me := bar.find_child("Tab_me", true, false) as Button
	me.pressed.emit()
	assert_eq(GameRouter.current_route, "profile", "无 on_profile hook 时我的 tab 直走 profile 路由")


func test_home_tab_bar_store_without_hook_falls_back_to_stall_route() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var bar := HomeTabBar.new().build(host, {}, "house", "BtnCollection")
	var store := bar.find_child("Tab_store", true, false) as Button
	store.pressed.emit()
	assert_eq(GameRouter.current_route, "stall", "无 on_stall hook 时摊位 tab 直走 stall 路由")


func test_title_screen_home_layout_nodes_and_boss_is_vector_drawn() -> void:
	var rec := {}
	var title := _title(
		rec,
		{
			"level": 3,
			"coins": 1260,
			"stage_no": 2,
			"wins": 7,
			"codex_done": 24,
			"codex_total": 24,
			"deepest": 5,
			"daily_streak": 3
		}
	)
	for node_name in [
		"HomeTopBar",
		"TitlePlaque",
		"TitleMain",
		"TitleSub",
		"BossLady",
		"BossBubble",
		"BossNamePlate",
		"HomeCta",
		"BtnStartAdventure",
		"BtnContinueRun",
		"BtnDailyChallenge",
		"HomeStreakBadge",
		"HomeStatCard_wins",
		"HomeStatCard_codex",
		"HomeStatCard_deepest",
		"HomeTabBar",
	]:
		assert_not_null(title.find_child(node_name, true, false), "首页节点：%s" % node_name)
	var boss := title.find_child("BossLady", true, false) as BossLady
	assert_not_null(boss, "老板娘用 BossLady 自绘组件")
	if boss != null:
		assert_eq(
			boss.get_child_count(),
			6,
			"看板娘 = 本体 + BossTail/BossLyre/BossHead/BossHand/BossNotes/BossAnim"
		)
		for layer_name in ["BossTail", "BossLyre", "BossHead", "BossHand", "BossNotes", "BossEyes"]:
			assert_not_null(boss.find_child(layer_name, true, false), "看板娘分层：%s" % layer_name)
		for child in boss.get_children():
			assert_false(child is TextureRect, "看板娘分层是 Control 自绘贴图层（非 TextureRect）")
		assert_eq(boss.size, BossLady.DESIGN_SIZE, "老板娘按设计稿 300×440 落位")
	var bubble := title.find_child("BossBubbleLabel", true, false) as Label
	assert_eq(bubble.text, I18n.t("home.bubble"), "气泡走 i18n key")
	assert_true(bubble.autowrap_mode != TextServer.AUTOWRAP_OFF, "气泡可换行（英文不溢出）")
	assert_true(
		(
			(title.find_child("BtnStartAdventure", true, false) as Button).text
			== I18n.t("title.start")
		),
		"主 CTA 文案仍为 title.start"
	)
	assert_true(
		(title.find_child("BtnSettings", true, false) as Button).text == I18n.t("title.settings"),
		"设置按钮沿用 BtnSettings"
	)
	assert_false(
		(title.find_child("BtnContinueRun", true, false) as Button).visible, "无断点存档时继续按钮隐藏"
	)


func test_title_screen_refresh_home_uses_real_values() -> void:
	var rec := {}
	var title := _title(rec)
	var level := title.find_child("HomeLevelLabel", true, false) as Label
	var coins := title.find_child("HomeCoinsLabel", true, false) as Label
	var stage := title.find_child("HomeStageTagLabel", true, false) as Label
	var wins := title.find_child("HomeStatValue_wins", true, false) as Label
	var codex := title.find_child("HomeStatValue_codex", true, false) as Label
	var deepest := title.find_child("HomeStatValue_deepest", true, false) as Label
	var badge := title.find_child("HomeStreakBadge", true, false) as Control
	var streak := title.find_child("HomeStreakLabel", true, false) as Label
	assert_eq(level.text, "Lv.1 小老板", "默认等级 1")
	assert_eq(coins.text, "0", "默认金币 0（真实存档无局外金币）")
	assert_eq(stage.text, "第 1 关")
	assert_eq(wins.text, "0")
	assert_eq(codex.text, "0 / 0")
	assert_eq(deepest.text, "—", "无最深记录显示破折号")
	assert_false(badge.visible, "无连签不显示小签")

	var screen := TitleScreen.new()
	var host := Control.new()
	add_child_autofree(host)
	screen.build(
		host,
		_hooks(rec),
		{
			"level": 3,
			"coins": 1260,
			"stage_no": 2,
			"wins": 7,
			"codex_done": 24,
			"codex_total": 24,
			"deepest": 5,
			"daily_streak": 3
		}
	)
	var root := host.get_node("TitleScreen") as Control
	assert_eq((root.find_child("HomeLevelLabel", true, false) as Label).text, "Lv.3 小老板")
	assert_eq((root.find_child("HomeCoinsLabel", true, false) as Label).text, "1,260", "金币千分位")
	assert_eq((root.find_child("HomeStageTagLabel", true, false) as Label).text, "第 2 关")
	assert_eq((root.find_child("HomeStatValue_wins", true, false) as Label).text, "7")
	assert_eq((root.find_child("HomeStatValue_codex", true, false) as Label).text, "24 / 24")
	assert_eq((root.find_child("HomeStatValue_deepest", true, false) as Label).text, "5 回合")
	var b := root.find_child("HomeStreakBadge", true, false) as Control
	assert_true(b.visible, "有连签显示小签")
	assert_eq((root.find_child("HomeStreakLabel", true, false) as Label).text, "3 天")


func test_title_secondary_and_settings_hooks_still_wired() -> void:
	var rec := {}
	var title := _title(rec)
	(title.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	(title.find_child("BtnSettings", true, false) as Button).pressed.emit()
	(title.find_child("BtnDailyChallenge", true, false) as Button).pressed.emit()
	(title.find_child("BtnContinueRun", true, false) as Button).pressed.emit()
	assert_eq(int(rec.get("start", 0)), 1, "主 CTA 仍触发开始冒险")
	assert_eq(int(rec.get("settings", 0)), 1)
	assert_eq(int(rec.get("daily", 0)), 1)
	assert_eq(int(rec.get("continue", 0)), 1)


func test_app_shell_home_stats_reflect_save_meta_and_daily_streak() -> void:
	DailyChallenge.override_today("2026-12-22")
	var save := GameSave.new()
	(
		save
		. save_meta(
			{
				"runs_cleared": 4,
				"best_round": 5,
				"unlocked_stages": ["stage_2"],
				"daily_best":
				{
					"2026-12-22":
					{"cleared": false, "rounds": 2, "stars": 0, "leader": "warm_pad_keeper"},
					"2026-12-21":
					{"cleared": true, "rounds": 6, "stars": 2, "leader": "warm_pad_keeper"},
				},
			}
		)
	)
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	_settle_home_rollers(shell)
	assert_eq(
		(shell.find_child("HomeStatValue_wins", true, false) as Label).text, "4", "胜场读 runs_cleared"
	)
	assert_eq(
		(shell.find_child("HomeStatValue_codex", true, false) as Label).text, "0 / 24", "图鉴读真实已收集数"
	)
	assert_eq(
		(shell.find_child("HomeStatValue_deepest", true, false) as Label).text,
		"5 回合",
		"最深读 best_round"
	)
	assert_eq(
		(shell.find_child("HomeLevelLabel", true, false) as Label).text, "Lv.5 小老板", "等级随通关数成长"
	)
	assert_eq(
		(shell.find_child("HomeStageTagLabel", true, false) as Label).text,
		"第 2 关",
		"解锁 1 个关卡后是第 2 关"
	)
	var badge := shell.find_child("HomeStreakBadge", true, false) as Control
	assert_true(badge.visible, "连续两天有每日成绩 → 连签小签出现")
	assert_eq((shell.find_child("HomeStreakLabel", true, false) as Label).text, "2 天")
	save.save_meta({})
	shell._refresh_continue_entries()
	assert_false(badge.visible, "清空每日成绩后连签小签隐藏")
	assert_eq((shell.find_child("HomeStatValue_deepest", true, false) as Label).text, "—")


func test_daily_streak_helper_handles_boundaries() -> void:
	assert_eq(DailyChallenge.streak_days({}, "2026-12-22"), 0)
	assert_eq(
		DailyChallenge.streak_days(
			{"2026-12-22": {"cleared": false}, "2026-12-21": {"cleared": false}}, "2026-12-22"
		),
		2,
		"今天有记录算连续 2 天"
	)
	assert_eq(
		DailyChallenge.streak_days(
			{"2026-12-21": {"cleared": true}, "2026-12-20": {"cleared": true}}, "2026-12-22"
		),
		2,
		"今天还没打从昨天往前数"
	)
	assert_eq(
		DailyChallenge.streak_days(
			{"2026-01-01": {"cleared": false}, "2025-12-31": {"cleared": false}}, "2026-01-01"
		),
		2,
		"跨年日期回退正确"
	)
	assert_eq(
		DailyChallenge.streak_days(
			{"2026-12-22": {"cleared": false}, "2026-12-20": {"cleared": false}}, "2026-12-22"
		),
		1,
		"中间断一天即停止"
	)
	assert_eq(DailyChallenge.previous_date_key("2026-03-01"), "2026-02-28", "跨月回退")
	assert_eq(DailyChallenge.previous_date_key("bad"), "")


func test_format_count_thousands() -> void:
	assert_eq(TitleScreen.format_count(0), "0")
	assert_eq(TitleScreen.format_count(999), "999")
	assert_eq(TitleScreen.format_count(1260), "1,260")
	assert_eq(TitleScreen.format_count(1234567), "1,234,567")
	assert_eq(TitleScreen.format_count(-1260), "-1,260")


func test_home_copy_follows_en_us() -> void:
	I18n.install_table("en_US", {"home.bubble": "Bubble", "home.tab.home": "Home"})
	assert_true(I18n.set_locale("en_US"))
	var rec := {}
	var title := _title(rec)
	assert_eq((title.find_child("BossBubbleLabel", true, false) as Label).text, "Bubble")
	var bar := title.find_child("HomeTabBar", true, false)
	assert_eq((bar.find_child("TabLabel_house", true, false) as Label).text, "Home")
