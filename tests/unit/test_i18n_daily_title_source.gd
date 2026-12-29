extends GutTest

## 今日挑战标题单一来源：`DailyChallenge.title()` 是唯一显示入口
## （当前语言 `content_text("daily", <id>, "title", 数据原文)`），
## 界面文案表里不再重复 `title.daily`（避免两处原文漂移）。
## zh「今日挑战」/ en `Daily Challenge` 逐字不变；模板 `title.daily_with_date|daily_best_*` 仍走 I18n.t。

const APP_SHELL_SCRIPT := preload("res://view/app_shell.gd")

const EN_CONTENT := {
	"daily": {"daily_challenge": {"title": "Daily Challenge"}},
}

const EN_TEMPLATES := {
	"title.daily_with_date": "{title} · {date}",
	"title.daily_best_cleared": "{title} · {date} · Today's Best: Cleared",
	"title.daily_best_round": "{title} · {date} · Today's Best: Round {round}",
}


func before_each() -> void:
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _install_en(content: Dictionary = EN_CONTENT) -> void:
	I18n.install_table("en_US", EN_TEMPLATES)
	I18n.install_content("en_US", content)
	assert_true(I18n.set_locale("en_US"), "注入空文案表后能切到 en_US")


func _title_hooks() -> Dictionary:
	return {
		"on_start": func() -> void: pass,
		"on_settings": func() -> void: pass,
		"on_continue": func() -> void: pass,
		"on_collection": func() -> void: pass,
		"on_daily": func() -> void: pass,
	}


func test_interface_tables_no_longer_duplicate_title_daily() -> void:
	var zh := GameAssets.json("res://data/i18n/zh_CN.json").get("strings", {}) as Dictionary
	var en := GameAssets.json("res://data/i18n/en_US.json").get("strings", {}) as Dictionary
	assert_false(zh.has("title.daily"), "zh_CN 不再重复 title.daily（唯一来源是 DailyChallenge.title()）")
	assert_false(en.has("title.daily"), "en_US 不再重复 title.daily")
	assert_eq(
		zh.size(),
		493,
		(
			"界面文案表 379 - 1（去重 title.daily）+ 首页 13 + 图鉴重设计 9 + 带队人阶段折叠 2"
			+ " + 气泡轮换 2 + 我的页 14 + 摊位 16 + 结算本局代价 1 + 关卡规则 5 + 每日分享 11 + 图鉴收集 2"
			+ " + 战斗双方羁绊 2 + 图鉴新遇见 3 + 设置动效 1 + 图鉴搜索 4 + 选关已通关 1"
			+ " + 图鉴羁绊携带者 1 + 图鉴全分段搜索 2 + 技能面板升星提示 2 + 图鉴 3★ 标记 1 + 摊位佩戴提示 1"
			+ " + 结算本局金币 2 + 摊位气泡轮换 2 + 结算已解锁新关卡 1 + 结算下一关入口 1"
			+ " + 图鉴饰品新遇见 3"
		)
	)
	assert_eq(en.size(), zh.size(), "zh/en key 数一致")


func test_daily_title_zh_matches_data_and_no_missing() -> void:
	assert_eq(DailyChallenge.title(), "今日挑战", "默认中文逐字不变")
	assert_eq(
		DailyChallenge.title(),
		str(DailyChallenge.rules().get("title", "")),
		"取 data/daily/daily.json 的 title"
	)
	assert_eq(DailyChallenge.rules().get("id", ""), "daily_challenge", "id 也来自数据表")
	assert_eq(I18n.missing_keys(), [], "单一来源不靠缺失 key 回退")


func test_daily_title_follows_content_override_and_falls_back() -> void:
	_install_en()
	assert_eq(DailyChallenge.title(), "Daily Challenge", "en_US 走 content_text 覆写")
	assert_eq(I18n.missing_keys(), [], "覆写不记 missing")
	## 缺译回退数据原文（英文界面只有部分 content 时也不吞字）
	I18n.install_content("en_US", {})
	assert_eq(DailyChallenge.title(), "今日挑战", "缺译回退 daily.json 原文")
	assert_true(I18n.set_locale("zh_CN"))
	assert_eq(DailyChallenge.title(), "今日挑战")


func test_title_screen_daily_button_uses_daily_title_single_source() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	var host := Control.new()
	add_child_autofree(host)
	var title := TitleScreen.new().build(host, _title_hooks())
	var btn := title.find_child("BtnDailyChallenge", true, false) as Button
	assert_not_null(btn)
	assert_eq(btn.text, "今日挑战", "zh 标题页每日挑战按钮初始文案")
	_install_en()
	var host2 := Control.new()
	add_child_autofree(host2)
	var title_en := TitleScreen.new().build(host2, _title_hooks())
	var btn_en := title_en.find_child("BtnDailyChallenge", true, false) as Button
	assert_not_null(btn_en)
	assert_eq(btn_en.text, "Daily Challenge", "en 标题页每日挑战按钮初始文案走同一来源")


func test_daily_button_text_keeps_templates_and_best_records() -> void:
	assert_eq(APP_SHELL_SCRIPT.daily_button_text("2026-12-21", {}), "今日挑战 · 12-21")
	assert_eq(
		APP_SHELL_SCRIPT.daily_button_text(
			"2026-12-21", {"cleared": true, "rounds": 6, "score": 9}
		),
		"今日挑战 · 12-21 · 今日最佳 通关"
	)
	assert_eq(
		APP_SHELL_SCRIPT.daily_button_text(
			"2026-12-21", {"cleared": false, "rounds": 3, "score": 9}
		),
		"今日挑战 · 12-21 · 今日最佳 第3回合"
	)
	_install_en()
	assert_eq(
		APP_SHELL_SCRIPT.daily_button_text("2026-12-21", {}),
		"Daily Challenge · 12-21",
		"英文标题走覆写 + 模板"
	)
	assert_eq(
		APP_SHELL_SCRIPT.daily_button_text(
			"2026-12-21", {"cleared": false, "rounds": 3, "score": 9}
		),
		"Daily Challenge · 12-21 · Today's Best: Round 3"
	)
	assert_eq(I18n.missing_keys(), [])
