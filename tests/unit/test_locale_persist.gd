extends GutTest

## 语言偏好持久化：GameSave settings.locale（默认 zh_CN、老存档缺字段按默认）
## + LocalePrefs 统一入口（切换 + 持久化 + GameEvents locale_changed）
## + 外壳启动时应用（注入 en_US 表 + 存档 en_US → 标题页英文；坏/缺表 locale 回退默认不崩）。

const APP_SHELL := preload("res://view/app_shell.tscn")

const EN_TITLE := {
	"title.main": "Loaf Line",
	"title.sub": "Nap Battle",
	"title.start": "Start Adventure",
	"title.daily": "Daily",
	"title.continue": "Continue",
	"title.collection": "Collection",
	"title.settings": "Settings",
	"title.continue_summary": "Continue · Round {round} · {hearts} hearts",
	"title.daily_with_date": "{title} · {date}",
	"title.daily_best_cleared": "{title} · {date} · Best Cleared",
	"title.daily_best_round": "{title} · {date} · Best Round {round}",
	"leader.title": "Leaders",
	"leader.starter": "Starter: {name}",
	"leader.back": "Back",
	"leader.go": "Go",
	"leader.continue": "Continue",
}


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	GameEvents.clear()


func after_each() -> void:
	I18n.reset()
	GameEvents.clear()


func test_settings_default_locale_is_zh_cn() -> void:
	var save := GameSave.new()
	var settings := save.load_settings()
	assert_eq(str(settings.get("locale", "")), "zh_CN", "全新存档默认语言 zh_CN")
	assert_eq(save.locale(), "zh_CN")


func test_old_save_without_locale_field_defaults_to_zh_cn() -> void:
	## 老版本 settings 槽没有 locale 字段（只有音效开关）：读取按默认，其它字段不受影响。
	GameSave.new().store.save("settings", {"sfx_muted": true})
	var save := GameSave.new()
	var settings := save.load_settings()
	assert_eq(str(settings.get("locale", "")), "zh_CN", "缺字段按默认 zh_CN")
	assert_true(bool(settings.get("sfx_muted", false)), "旧字段照旧读取")
	assert_eq(save.locale(), "zh_CN")


func test_garbage_locale_value_falls_back_to_default() -> void:
	for bad_value in ["", "   ", 123, null, [], {}]:
		GameSave.new().store.save("settings", {"locale": bad_value})
		assert_eq(GameSave.new().locale(), "zh_CN", "垃圾 locale 值归一化为 zh_CN：%s" % str(bad_value))


func test_game_save_locale_roundtrip_keeps_other_settings() -> void:
	var save := GameSave.new()
	save.set_bgm_enabled(false)
	save.set_locale("en_US")
	var loaded := save.load_settings()
	assert_eq(str(loaded.get("locale", "")), "en_US", "locale 落盘并读回")
	assert_eq(save.locale(), "en_US")
	assert_false(bool(loaded.get("bgm_enabled", true)), "改语言不动其它设置")
	assert_eq(str(GameSave.new().store.load("settings").get("locale", "")), "en_US")


func test_locale_prefs_set_locale_switches_persists_and_emits() -> void:
	I18n.install_table("en_US", {"title.main": "Loaf Line", "settings.title": "Settings"})
	var events: Array = []
	var handle := GameEvents.subscribe(
		LocalePrefs.EVENT_LOCALE_CHANGED, func(payload: Dictionary) -> void: events.append(payload)
	)
	assert_true(LocalePrefs.set_locale("en_US"), "已安装表的语言可切换")
	assert_eq(I18n.locale(), "en_US", "运行时语言切换生效")
	assert_eq(GameSave.new().locale(), "en_US", "切换即持久化到 settings.locale")
	assert_eq(events.size(), 1, "切换后发 locale_changed")
	if events.size() == 1:
		assert_eq(str((events[0] as Dictionary).get("locale", "")), "en_US")
		assert_eq(str((events[0] as Dictionary).get("previous", "")), "zh_CN")
	assert_true(LocalePrefs.set_locale("zh_CN"), "切回中文可用")
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(GameSave.new().locale(), "zh_CN")
	assert_eq(events.size(), 2)
	GameEvents.unsubscribe(handle)


func test_locale_prefs_rejects_unknown_locale_without_persisting() -> void:
	GameSave.new().set_locale("en_US")
	I18n.install_table("en_US", {"title.main": "Loaf Line"})
	var events: Array = []
	var handle := GameEvents.subscribe(
		LocalePrefs.EVENT_LOCALE_CHANGED, func(payload: Dictionary) -> void: events.append(payload)
	)
	assert_false(LocalePrefs.set_locale("xx_XX"), "没有文案表的语言不能切")
	assert_eq(I18n.locale(), "zh_CN", "当前语言不变")
	assert_eq(GameSave.new().locale(), "en_US", "存档里的偏好不被坏输入覆盖")
	assert_eq(events.size(), 0, "失败不发 locale_changed")
	GameEvents.unsubscribe(handle)


func test_locale_prefs_apply_saved_uses_saved_locale() -> void:
	GameSave.new().set_locale("en_US")
	I18n.reset()
	I18n.install_table("en_US", {"title.main": "Loaf Line"})
	assert_eq(LocalePrefs.apply_saved(), "en_US", "启动应用存档里的语言")
	assert_eq(I18n.locale(), "en_US")


func test_locale_prefs_apply_saved_bad_locale_falls_back_default() -> void:
	GameSave.new().set_locale("fr_FR")
	I18n.install_table("en_US", {"title.main": "Loaf Line"})
	assert_true(I18n.set_locale("en_US"), "先切到另一个已有语言，确认坏 locale 会回到默认")
	assert_eq(LocalePrefs.apply_saved(), "zh_CN", "缺表语言回退默认 zh_CN")
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(I18n.t("title.main"), "趴趴战线", "回退后中文文案正常，不崩")


func test_app_shell_title_uses_saved_en_us_locale() -> void:
	I18n.install_table("en_US", EN_TITLE)
	GameSave.new().set_locale("en_US")
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_eq(
		(shell.find_child("TitleMain", true, false) as Label).text,
		"Loaf Line",
		"外壳启动应用存档 locale，标题页显示英文"
	)
	assert_eq(
		(shell.find_child("BtnStartAdventure", true, false) as Button).text, "Start Adventure"
	)
	assert_eq((shell.find_child("BtnSettings", true, false) as Button).text, "Settings")
	assert_eq(I18n.locale(), "en_US")
	assert_eq(I18n.missing_keys(), [], "标题页不产生缺 key")


func test_app_shell_old_save_stays_chinese() -> void:
	## 老存档只有音效开关（无 locale）→ 启动仍中文（golden 6/6 同此路径）。
	GameSave.new().store.save("settings", {"sfx_muted": false})
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "趴趴战线")
	assert_eq((shell.find_child("BtnStartAdventure", true, false) as Button).text, "开始冒险")
	assert_eq(I18n.locale(), "zh_CN")


func test_app_shell_bad_saved_locale_boots_chinese() -> void:
	GameSave.new().set_locale("xx_XX")
	I18n.install_table("en_US", EN_TITLE)
	assert_true(I18n.set_locale("en_US"))
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "趴趴战线", "坏 locale 回退默认不崩")
	assert_eq(I18n.locale(), "zh_CN")
