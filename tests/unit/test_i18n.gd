extends GutTest

## 国际化底座（core/i18n.gd）：文案表 schema、读取/回退、占位符、运行时切语言与标题/领队试点。
## 中文默认（zh_CN）必须与现有显示逐字一致（golden 6/6 由 visual_check 另守）。

const I18N_INDEX := "res://data/i18n/index.json"
const ZH_CN_PATH := "res://data/i18n/zh_CN.json"
const PILOT_KEYS := [
	"title.main",
	"title.sub",
	"title.start",
	"title.daily",
	"title.continue",
	"title.collection",
	"title.settings",
	"title.continue_summary",
	"title.daily_with_date",
	"title.daily_best_cleared",
	"title.daily_best_round",
	"leader.title",
	"leader.starter",
	"leader.back",
	"leader.go",
	"leader.continue",
	"settle.caption",
	"settle.quote",
	"settle.habit_card",
	"settle.bond_bonus",
	"run_end.back_title",
]

const SETTLE_EN := {
	"settle.title.win": "Battle Won",
	"settle.title.lose": "Battle Lost",
	"settle.title.run_clear": "Run Cleared",
	"settle.title.run_over": "Run Failed",
	"settle.action.back_to_shop": "Back to Shop",
	"settle.action.replay": "Play Again",
	"settle.bandage_copy": "Fainted units come back with a bandage.",
}


func before_each() -> void:
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func test_zh_cn_table_schema_valid() -> void:
	var doc := GameAssets.json(ZH_CN_PATH)
	assert_false(doc.is_empty(), "data/i18n/zh_CN.json 必须存在且是字典")
	assert_eq(int(doc.get("schema_version", 0)), 1, "schema_version = 1")
	assert_eq(str(doc.get("locale", "")), "zh_CN", "locale 字段与文件名一致")
	assert_true(str(doc.get("name", "")) != "", "name 给语言切换 UI 用")
	var strings: Variant = doc.get("strings", null)
	assert_eq(typeof(strings), TYPE_DICTIONARY, "strings 必须是字典")
	if typeof(strings) != TYPE_DICTIONARY:
		return
	var table: Dictionary = strings
	assert_true(table.size() >= PILOT_KEYS.size(), "至少覆盖试点 key")
	for key in PILOT_KEYS:
		assert_true(table.has(key), "缺试点 key：%s" % key)
	for raw_key in table.keys():
		var key := str(raw_key)
		assert_true(key.find(".") > 0 and key == key.strip_edges(), "key 用点分命名且无空白：%s" % key)
		var value: Variant = table[raw_key]
		assert_eq(typeof(value), TYPE_STRING, "文案必须是字符串：%s" % key)
		assert_true(str(value) != "", "文案不能为空：%s" % key)


func test_index_lists_default_and_available_locales() -> void:
	var index := GameAssets.json(I18N_INDEX)
	assert_eq(int(index.get("schema_version", 0)), 1, "index schema_version = 1")
	assert_eq(I18n.default_locale(), "zh_CN", "默认语言中文")
	var locales := I18n.available_locales()
	assert_true(locales.has("zh_CN"), "可用语言至少含 zh_CN")
	assert_true(locales.has(I18n.default_locale()), "默认语言必在列表里")
	assert_eq(I18n.locale(), "zh_CN", "未显式切换时用默认语言")


func test_t_returns_chinese_and_replaces_placeholders() -> void:
	assert_eq(I18n.t("title.main"), "趴趴战线")
	assert_eq(I18n.t("title.sub"), "Loaf Line")
	assert_eq(I18n.t("title.start"), "开始冒险")
	assert_eq(I18n.t("title.settings"), "设置")
	assert_eq(I18n.t("leader.title"), "带队人")
	assert_eq(I18n.t("leader.starter", {"name": "柯基摇摇"}), "起始：柯基摇摇")
	assert_eq(I18n.t("title.continue_summary", {"round": 3, "hearts": 5}), "继续上一局 · 第 3 回合 · 5 心")
	assert_eq(
		I18n.t("title.daily_best_round", {"title": "今日挑战", "date": "12-21", "round": 3}),
		"今日挑战 · 12-21 · 今日最佳 第3回合"
	)
	assert_eq(I18n.t("settle.quote", {"text": "睡饱了"}), "「睡饱了」")
	assert_eq(I18n.t("settle.bond_bonus", {"name": "午睡", "text": "一起打盹"}), "羁绊彩蛋 · 午睡：一起打盹")
	## 未提供的占位符原样保留，不吞字。
	assert_eq(I18n.t("settle.quote"), "「{text}」")


func test_missing_key_returns_key_and_is_recorded() -> void:
	assert_false(I18n.has("nope.not_here"), "has 对缺 key 返回 false")
	assert_true(I18n.has("title.main"), "has 对存在的 key 返回 true")
	assert_eq(I18n.t("nope.not_here"), "nope.not_here", "缺 key 原样返回 key，界面可见缺口")
	assert_eq(I18n.missing_keys(), ["nope.not_here"], "missing_keys 记录缺口供测试/巡检")
	I18n.reset()
	assert_eq(I18n.missing_keys(), [], "reset 清空缺失记录")


func test_set_locale_rejects_unknown_locale() -> void:
	assert_false(I18n.set_locale("xx_XX"), "没有文案表的语言不能切")
	assert_eq(I18n.locale(), "zh_CN", "当前语言保持不变")
	assert_true(I18n.set_locale("zh_CN"), "切回已有语言成功")


func test_runtime_locale_switch_falls_back_to_default() -> void:
	## 预留语言切换：安装一份测试语言包（缺 title.settings），缺 key 回退到默认中文。
	I18n.install_table("en_US", {"title.main": "Loaf Line", "title.start": "Start Adventure"})
	assert_true(I18n.set_locale("en_US"), "已安装的语言可切换")
	assert_eq(I18n.locale(), "en_US")
	assert_eq(I18n.t("title.main"), "Loaf Line", "用当前语言表")
	assert_eq(I18n.t("title.settings"), "设置", "当前语言缺 key 回退默认语言 zh_CN")
	assert_eq(I18n.missing_keys(), [], "回退命中不算缺失")
	assert_true(I18n.has("title.settings"), "has 也认可回退")
	assert_true(I18n.set_locale("zh_CN"))
	assert_eq(I18n.t("title.main"), "趴趴战线")


func test_title_and_leader_screen_follow_locale() -> void:
	(
		I18n
		. install_table(
			"en_US",
			{
				"title.main": "Loaf Line",
				"title.sub": "Nap Battle",
				"title.start": "Start Adventure",
				"title.daily": "Daily",
				"title.continue": "Continue",
				"title.collection": "Collection",
				"title.settings": "Settings",
				"leader.title": "Leaders",
				"leader.starter": "Starter: {name}",
				"leader.back": "Back",
				"leader.go": "Go",
				"leader.continue": "Continue",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	var host := Control.new()
	add_child_autofree(host)
	var hooks := {
		"on_start": func() -> void: pass,
		"on_settings": func() -> void: pass,
		"on_continue": func() -> void: pass,
		"on_collection": func() -> void: pass,
		"on_daily": func() -> void: pass,
		"on_back": func() -> void: pass,
		"on_depart": func(_id: String) -> void: pass,
	}
	var title := TitleScreen.new().build(host, hooks)
	assert_eq((title.find_child("TitleMain", true, false) as Label).text, "Loaf Line")
	assert_eq((title.find_child("TitleSub", true, false) as Label).text, "Nap Battle")
	assert_eq(
		(title.find_child("BtnStartAdventure", true, false) as Button).text, "Start Adventure"
	)
	assert_eq((title.find_child("BtnSettings", true, false) as Button).text, "Settings")
	var leader := LeaderScreen.new().build(host, hooks)
	assert_eq((leader.find_child("LeaderTitle", true, false) as Label).text, "Leaders")
	assert_eq((leader.find_child("BtnLeaderBack", true, false) as Button).text, "Back")
	assert_eq((leader.find_child("BtnLeaderGo", true, false) as Button).text, "Go")
	var starter := leader.find_child("LeaderStarter_warm_pad_keeper", true, false) as Label
	assert_not_null(starter)
	assert_true(starter.text.begins_with("Starter: "), "带队人起始行走占位符模板")


func _collect_label_texts(root: Node) -> Array:
	var out: Array = []
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and label.text != "":
			out.append(label.text)
	return out


func test_settings_screen_follows_locale() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	(
		I18n
		. install_table(
			"en_US",
			{
				"settings.title": "Settings",
				"settings.sfx": "Sound",
				"settings.bgm": "Music",
				"settings.haptic": "Vibration",
				"settings.bgm_volume": "Music Volume",
				"settings.back": "Back",
				"settings.on": "On",
				"settings.off": "Off",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	var host := Control.new()
	add_child_autofree(host)
	var root := SettingsScreen.new().build(host, {"on_back": func() -> void: pass})
	assert_eq((root.find_child("BtnSettingsBack", true, false) as Button).text, "Back")
	assert_eq((root.find_child("BtnSfxOn", true, false) as Button).text, "On")
	assert_eq((root.find_child("BtnSfxOff", true, false) as Button).text, "Off")
	var texts := _collect_label_texts(root)
	assert_true(texts.has("Settings"), "设置页标题随语言切换")
	assert_true(texts.has("Sound"), "音效行标签随语言切换")
	assert_true(texts.has("Music Volume"), "音乐音量行标签随语言切换")
	assert_eq(I18n.missing_keys(), [], "设置页不产生缺 key")
	SaveStore.set_shared(MemorySaveStore.new())


func test_collection_screen_follows_locale() -> void:
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()
	(
		I18n
		. install_table(
			"en_US",
			{
				"collection.title": "Collection",
				"collection.back": "Back",
				"collection.tab_units": "Units",
				"collection.tab_items": "Items",
				"collection.tab_habits": "Bonds",
				"collection.tab_journal": "Journal",
				"collection.unlocked": "Unlocked",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	var host := Control.new()
	add_child_autofree(host)
	var root := CollectionScreen.new().build(host, {"meta": {}, "on_back": func() -> void: pass})
	assert_eq((root.find_child("CollectionTitle", true, false) as Label).text, "Collection")
	assert_eq((root.find_child("BtnCollectionBack", true, false) as Button).text, "Back")
	assert_true(
		(root.find_child("BtnTab_units", true, false) as Button).text.begins_with("Units "),
		"棋子标签随语言切换且保留数量"
	)
	assert_true(
		(root.find_child("BtnTab_journal", true, false) as Button).text.begins_with("Journal "),
		"手记标签随语言切换且保留计数"
	)
	assert_eq(I18n.missing_keys(), [], "图鉴不缺 key（未翻译内容回退 zh_CN 不算缺失）")
	assert_eq(CollectionScreen.tab_label("habits"), "Bonds")
	GameRouter.reset_for_tests()
	StoryCopy.reset()


func test_shop_sheet_and_copy_strings_follow_locale() -> void:
	assert_eq(ShopSheet.cta_auto(), "一键上阵")
	assert_eq(ShopSheet.cta_start(), "开始本回合")
	assert_eq(RunDemoCopy.sell_label(false, 0), "出售")
	(
		I18n
		. install_table(
			"en_US",
			{
				"shop.cta_auto": "Deploy",
				"shop.cta_start": "Start Round",
				"shop.sell": "Sell",
				"shop.event_line": "Event · {name}: {summary}",
				"shop.phase_line": "Round {round} · {status}",
				"shop.event_pending": "Pending",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	assert_eq(ShopSheet.cta_auto(), "Deploy")
	assert_eq(ShopSheet.cta_start(), "Start Round")
	assert_eq(RunDemoCopy.sell_label(false, 0), "Sell")
	assert_eq(RunDemoCopy.event_line("pending", "Nap", "zz"), "Event · Nap: zz")
	assert_eq(RunDemoCopy.shop_phase_line(2, false), "Round 2 · Pending")
	assert_eq(I18n.missing_keys(), [])


func test_stage_select_screen_follows_locale() -> void:
	StageService.reset_for_tests()
	(
		I18n
		. install_table(
			"en_US",
			{
				"stage.title": "Choose Stage",
				"stage.back": "Back",
				"stage.go": "Go",
				"stage.summary_normal":
				"Stop {order} · {rounds} rounds · {hearts} hearts · {events}",
				"stage.summary_event": "{count} events",
				"stage.summary_no_events": "No shop events",
				"stage.locked_named": "Locked · clear {name} to unlock",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	var host := Control.new()
	add_child_autofree(host)
	var screen := StageSelectScreen.new()
	var root := screen.build(
		host, {"on_back": func() -> void: pass, "on_depart": func(_id: String) -> void: pass}
	)
	screen.refresh({})
	assert_eq((root.find_child("StageSelectTitle", true, false) as Label).text, "Choose Stage")
	assert_eq((root.find_child("BtnStageBack", true, false) as Button).text, "Back")
	assert_eq((root.find_child("BtnStageGo", true, false) as Button).text, "Go")
	var meta1 := root.find_child("StageMeta_stage_1", true, false) as Label
	assert_true(meta1.text.begins_with("Stop 1 · 6 rounds"), "关卡摘要随语言切换：%s" % meta1.text)
	var lock2 := root.find_child("StageLock_stage_2", true, false) as Label
	assert_true(lock2.text.begins_with("Locked · clear "), "锁定提示随语言切换：%s" % lock2.text)
	assert_eq(I18n.missing_keys(), [])
	StageService.reset_for_tests()


func test_top_menu_follows_locale() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	(
		I18n
		. install_table(
			"en_US",
			{
				"settings.title": "Settings",
				"settings.sfx": "Sound",
				"settings.on": "On",
				"settings.off": "Off",
				"top_menu.home": "Home",
				"top_menu.quit": "Quit",
				"top_menu.reserved": "Reserved",
				"top_menu.menu_tip": "Menu",
				"top_menu.toggle": "{label}: {state}",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	var host := Control.new()
	add_child_autofree(host)
	var menu := TopMenu.new()
	menu.build(host)
	var home := host.find_child("TopMenuItem_home", true, false) as Button
	assert_not_null(home)
	assert_eq((home.find_child("Label", true, false) as Label).text, "Home", "环形菜单圆钮文案随语言切换")
	var main_btn := host.find_child("BtnTopMenu", true, false) as Button
	assert_eq(main_btn.tooltip_text, "Menu")
	menu.open()
	assert_true(menu.is_open())
	assert_eq(I18n.missing_keys(), [])
	SaveStore.set_shared(MemorySaveStore.new())


func test_battle_log_templates_and_names_follow_locale() -> void:
	## 战斗日志模板（battle.feed.*）、状态/原因/习性名（battle.status/reason/habit.*）
	## 都走 I18n：切语言后整行跟着变；没有条目的 id 仍原样回显（不吞字）。
	assert_eq(
		RunDemoBattleFeed.format_event(
			{"type": "hit", "unit_id": "otter_towel", "amount": 3}, {"otter_towel": "水獭毛巾"}
		),
		"[color=#B3465C]命中[/color] 水獭毛巾 -3",
		"zh_CN 命中行逐字不变"
	)
	(
		I18n
		. install_table(
			"en_US",
			{
				"battle.feed.hit": "Hit {name} -{amount}",
				"battle.feed.status_applied": "Status {name} · {status}",
				"battle.feed.skip": "Skip {name} ({reason})",
				"battle.feed.habit": "Habit {effect}",
				"battle.status.wet": "Wet",
				"battle.reason.drowsy": "Sleepy",
				"battle.habit.hoard_charge": "Hoard",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	assert_eq(
		RunDemoBattleFeed.format_event(
			{"type": "hit", "unit_id": "otter_towel", "amount": 3}, {"otter_towel": "水獭毛巾"}
		),
		"Hit 水獭毛巾 -3",
		"命中模板随语言切换"
	)
	assert_eq(
		(
			RunDemoBattleFeed
			. format_event(
				{
					"type": "status_applied",
					"unit_id": "otter_towel",
					"status": "wet",
					"side": 0,
					"slot": 0,
					"beats": 1,
				},
				{"otter_towel": "水獭毛巾"}
			)
		),
		"Status 水獭毛巾 · Wet",
		"状态名走 battle.status.*"
	)
	assert_eq(
		RunDemoBattleFeed.format_event(
			{"type": "skip", "unit_id": "otter_towel", "reason": "drowsy"}, {"otter_towel": "水獭毛巾"}
		),
		"Skip 水獭毛巾 (Sleepy)",
		"歇一拍原因名走 battle.reason.*"
	)
	assert_eq(
		RunDemoBattleFeed.format_event(
			{"type": "habit", "unit_id": "otter_towel", "effect": "hoard_charge"},
			{"otter_towel": "水獭毛巾"}
		),
		"Habit Hoard",
		"习性名走 battle.habit.*"
	)
	assert_eq(
		RunDemoBattleFeed.format_event(
			{"type": "habit", "unit_id": "otter_towel", "effect": "unknown_effect"},
			{"otter_towel": "水獭毛巾"}
		),
		"Habit unknown_effect",
		"表里没有的 effect 仍原样回显"
	)
	assert_eq(I18n.missing_keys(), [], "已装表的 key 不计缺失")


func test_feedback_scheduler_labels_and_bubbles_follow_locale() -> void:
	## 状态签（battle.status.*）与卡片气泡（battle.bubble.* / battle.skip_bubble.*）随语言切换。
	var sched := FeedbackScheduler.new()
	assert_eq(FeedbackScheduler.status_label("wet"), "湿", "zh_CN 状态签不变")
	(
		I18n
		. install_table(
			"en_US",
			{
				"battle.status.wet": "Wet",
				"battle.bubble.miss": "Miss",
				"battle.bubble.immune": "Immune",
				"battle.skip_bubble.drowsy": "Sleepy · skip",
				"battle.skip_bubble.default": "Skip",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	assert_eq(FeedbackScheduler.status_label("wet"), "Wet")
	var status_cmds := sched.schedule(
		[{"type": "status_applied", "status": "wet", "side": 0, "slot": 0, "beats": 1}]
	)
	var icon_label := ""
	var skip_text := ""
	var miss_text := ""
	var immune_text := ""
	for cmd in status_cmds:
		if str(cmd.get("kind", "")) == "status_icon":
			icon_label = str(cmd.get("label", ""))
	for cmd in sched.schedule([{"type": "skip", "reason": "drowsy", "side": 0, "slot": 0}]):
		if str(cmd.get("kind", "")) == "bubble":
			skip_text = str(cmd.get("text", ""))
	for cmd in sched.schedule([{"type": "miss", "side": 0, "slot": 0}]):
		if str(cmd.get("kind", "")) == "bubble":
			miss_text = str(cmd.get("text", ""))
	for cmd in sched.schedule(
		[{"type": "status_immune", "status": "drowsy", "side": 0, "slot": 0}]
	):
		if str(cmd.get("kind", "")) == "bubble":
			immune_text = str(cmd.get("text", ""))
	assert_eq(icon_label, "Wet", "状态签随语言切换")
	assert_eq(skip_text, "Sleepy · skip", "歇一拍气泡随语言切换")
	assert_eq(miss_text, "Miss", "扑空气泡随语言切换")
	assert_eq(immune_text, "Immune", "免疫气泡随语言切换")
	assert_eq(I18n.missing_keys(), [])


func test_battle_awards_title_and_line_follow_locale() -> void:
	## 结算称号与理由（sim/battle_awards.gd）走 award.title.* / award.line.*，数值由调用方传。
	var report := {
		"combatants":
		[
			{
				"uid": 1,
				"unit_id": "otter_towel",
				"name": "水獭毛巾",
				"star": 1,
				"slot": 0,
				"damage_dealt": 7,
				"damage_taken": 0,
				"healed": 0,
				"shielded": 0,
				"skips": 0,
			},
			{
				"uid": 2,
				"unit_id": "snore_cotton",
				"name": "呼噜棉棉",
				"star": 1,
				"slot": 1,
				"damage_dealt": 0,
				"damage_taken": 5,
				"healed": 1,
				"shielded": 0,
				"skips": 2,
			},
		]
	}
	var zh: Array = BattleAwards.select(report)
	assert_eq(str(zh[0].get("title", "")), "输出王")
	assert_eq(str(zh[0].get("line", "")), "造成 7 伤害")
	assert_eq(str(zh[1].get("title", "")), "铁壁")
	assert_eq(str(zh[1].get("line", "")), "承受 5 伤害")
	(
		I18n
		. install_table(
			"en_US",
			{
				"award.title.top_damage": "Top Damage",
				"award.line.top_damage": "Dealt {value} damage",
				"award.title.iron_wall": "Iron Wall",
				"award.line.iron_wall": "Took {value} damage",
				"award.title.slacker": "Slacker",
				"award.line.slacker": "Skipped {value} beats",
				"award.title.healer": "Healer",
				"award.line.healer": "Healed {healed} shield {shielded}",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	var en: Array = BattleAwards.select(report)
	assert_eq(str(en[0].get("title", "")), "Top Damage")
	assert_eq(str(en[0].get("line", "")), "Dealt 7 damage")
	assert_eq(str(en[1].get("title", "")), "Iron Wall")
	assert_eq(str(en[1].get("line", "")), "Took 5 damage")
	assert_eq(I18n.missing_keys(), [])


func test_operation_log_lines_follow_locale() -> void:
	## 操作流水日志（battle.oplog.*）：结算流水行随语言切换，中文默认逐字不变。
	assert_eq(
		RunDemoCopy.settle_log_line("本场胜利", 5, 5, 1, 6),
		"[color=#7A4E3E]本场胜利 · ❤5/5 · 胜1/6[/color]",
		"zh_CN 结算流水行逐字不变"
	)
	(
		I18n
		. install_table(
			"en_US",
			{
				"battle.oplog.settle_stats":
				"LOG {title} · {hearts}/{max_hearts} · {wins}/{wins_to_clear}",
				"battle.oplog.sold": "Sold +{price} gold",
				"battle.oplog.buy_fail": "Cannot buy",
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	assert_eq(
		RunDemoCopy.settle_log_line("Win", 5, 5, 1, 6),
		"LOG Win · 5/5 · 1/6",
		"结算流水模板走 battle.oplog.settle_stats"
	)
	assert_eq(I18n.t("battle.oplog.sold", {"price": 2}), "Sold +2 gold")
	assert_eq(I18n.t("battle.oplog.buy_fail"), "Cannot buy")
	assert_eq(I18n.missing_keys(), [])


func _new_settle_run(seed_value: int = 3) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	return run


func _settle_enter_battle(run: RunLoop, unit_id: String = "otter_towel") -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
		run.debug("add_bench", {"unit_id": unit_id, "star": 1})
		assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())


func _drive_settle_run_to(run: RunLoop, target_phase: int, won: bool) -> void:
	## 有界推进整趟流程到 RUN_CLEAR / RUN_OVER（失败也不无限循环）。
	var guard := 0
	while int(run.snapshot()["phase"]) != target_phase and guard < 48:
		guard += 1
		match int(run.snapshot()["phase"]):
			RunLoop.Phase.SHOP:
				_settle_enter_battle(run, "hamster_cheek")
			RunLoop.Phase.BATTLE:
				run.debug("finish_battle", {"won": won})
			RunLoop.Phase.SETTLE:
				assert_true(run.return_to_shop())
			_:
				assert_true(false, "意外相位 %d" % int(run.snapshot()["phase"]))
				return
	assert_eq(int(run.snapshot()["phase"]), target_phase, "应能推进到目标相位")


func test_settle_titles_actions_follow_locale() -> void:
	## sim 结算标题/动作（settle.title.* / settle.action.*）随语言切换，中文默认逐字不变。
	var zh := _new_settle_run()
	_settle_enter_battle(zh)
	zh.debug("finish_battle", {"won": true})
	assert_eq(str(zh.settle_info()["title"]), "本场胜利", "zh_CN 胜利标题逐字不变")
	assert_eq(zh.settle_actions(), ["回商店"], "zh_CN 中途结算动作逐字不变")
	(
		I18n
		. install_table(
			"en_US",
			{
				"settle.title.win": SETTLE_EN["settle.title.win"],
				"settle.title.lose": SETTLE_EN["settle.title.lose"],
				"settle.title.run_clear": SETTLE_EN["settle.title.run_clear"],
				"settle.title.run_over": SETTLE_EN["settle.title.run_over"],
				"settle.action.back_to_shop": SETTLE_EN["settle.action.back_to_shop"],
				"settle.action.replay": SETTLE_EN["settle.action.replay"],
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	var win := _new_settle_run()
	_settle_enter_battle(win)
	win.debug("finish_battle", {"won": true})
	assert_eq(str(win.settle_info()["title"]), "Battle Won")
	assert_eq(win.settle_actions(), ["Back to Shop"])
	var lose := _new_settle_run()
	_settle_enter_battle(lose)
	lose.debug("finish_battle", {"won": false})
	assert_eq(str(lose.settle_info()["title"]), "Battle Lost")
	assert_eq(lose.settle_actions(), ["Back to Shop"])
	var clear := _new_settle_run()
	_drive_settle_run_to(clear, RunLoop.Phase.RUN_CLEAR, true)
	assert_eq(str(clear.settle_info()["title"]), "Run Cleared")
	assert_eq(clear.settle_actions(), ["Play Again"])
	var over := _new_settle_run()
	_drive_settle_run_to(over, RunLoop.Phase.RUN_OVER, false)
	assert_eq(str(over.settle_info()["title"]), "Run Failed")
	assert_eq(over.settle_actions(), ["Play Again"])
	assert_eq(I18n.missing_keys(), [])


func test_bandage_copy_follows_locale() -> void:
	## 创可贴提示（settle.bandage_copy）：默认中文逐字取自 I18n，可随语言切换。
	assert_eq(
		I18n.t(RunLoop.BANDAGE_COPY_KEY),
		"阵亡的棋子带着创可贴回备战席：下次上场开场少 1 血，但第一次出手直接放技能（跳过普攻）。",
		"zh_CN 创可贴提示逐字不变"
	)
	var run := _new_settle_run(42)
	_settle_enter_battle(run, "hamster_cheek")
	var front := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	front.mark_fainted()
	run.debug("finish_battle", {"won": false})
	assert_eq(str(run.settle_info()["consequence"]), I18n.t(RunLoop.BANDAGE_COPY_KEY))
	(
		I18n
		. install_table(
			"en_US",
			{
				"settle.title.lose": SETTLE_EN["settle.title.lose"],
				"settle.action.back_to_shop": SETTLE_EN["settle.action.back_to_shop"],
				"settle.bandage_copy": SETTLE_EN["settle.bandage_copy"],
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	## 结算备注在战斗结束时落定（run_memory.compose_settle_note 取当时的 I18n），
	## 所以用新的一局在 en_US 下走同一段创可贴流程验证。
	var en_run := _new_settle_run(42)
	_settle_enter_battle(en_run, "hamster_cheek")
	var en_front := en_run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	en_front.mark_fainted()
	en_run.debug("finish_battle", {"won": false})
	assert_eq(
		str(en_run.settle_info()["consequence"]),
		"Fainted units come back with a bandage.",
		"创可贴提示走 settle.bandage_copy"
	)
	assert_eq(str(en_run.settle_info()["title"]), "Battle Lost")
	assert_eq(en_run.settle_actions(), ["Back to Shop"])
	assert_eq(I18n.missing_keys(), [])


func test_settle_action_icon_follows_phase_not_button_text() -> void:
	## 结算主按钮图标按相位取，不再靠按钮文案里有没有「再」字猜。
	assert_eq(RunDemoPhase.settle_action_icon(RunLoop.Phase.SETTLE), "back")
	assert_eq(RunDemoPhase.settle_action_icon(RunLoop.Phase.RUN_CLEAR), "refresh")
	assert_eq(RunDemoPhase.settle_action_icon(RunLoop.Phase.RUN_OVER), "refresh")
	(
		I18n
		. install_table(
			"en_US",
			{
				"settle.action.replay": SETTLE_EN["settle.action.replay"],
				"settle.action.back_to_shop": SETTLE_EN["settle.action.back_to_shop"],
			}
		)
	)
	assert_true(I18n.set_locale("en_US"))
	assert_eq(
		RunDemoPhase.settle_action_icon(RunLoop.Phase.RUN_CLEAR),
		"refresh",
		"英文「Play Again」不含「再」也须用重玩图标"
	)
	assert_eq(I18n.missing_keys(), [])
