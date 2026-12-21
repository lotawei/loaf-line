extends GutTest

## 语言切换 UI：设置页「语言」行（仅 available_locales() > 1 时出现，单语言画面不变）
## + 选中走 LocalePrefs.set_locale（校验→切 I18n→写盘→locale_changed）
## + 外壳订阅 locale_changed 重建静态页面（标题/设置/带队人/选关）并保持当前可见页；
## + 图鉴路由页重建保持标签；局内 run_demo 不重建、不崩。
## 老存档缺 locale → 仍 zh_CN、单语言下不显示语言行。

const APP_SHELL := preload("res://view/app_shell.tscn")
const COLLECTION_SCENE := "res://view/collection.tscn"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _install_en() -> void:
	(
		I18n
		. install_table(
			"en_US",
			{
				"locale.name": "English",
				"title.main": "Loaf Line",
				"title.sub": "Nap Battle",
				"title.start": "Start Adventure",
				"title.settings": "Settings",
				"title.collection": "Collection",
				"title.daily": "Daily",
				"title.continue": "Continue",
				"settings.title": "Settings",
				"settings.language": "Language",
				"settings.back": "Back",
				"settings.sfx": "SFX",
				"settings.bgm": "Music",
				"settings.haptic": "Haptics",
				"settings.on": "On",
				"settings.off": "Off",
				"settings.bgm_volume": "Music Volume",
				"leader.title": "Leaders",
				"leader.back": "Back",
				"leader.go": "Go",
				"leader.continue": "Continue",
				"leader.starter": "Starter: {name}",
				"stage.title": "Stages",
				"stage.back": "Back",
				"stage.go": "Go",
				"collection.title": "Collection",
				"collection.back": "Back",
				"collection.tab_units": "Units",
				"collection.tab_items": "Items",
				"collection.tab_habits": "Bonds",
				"collection.tab_journal": "Journal",
			}
		)
	)


func _open_shell() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	return shell


func test_i18n_locale_name_reads_table_name_and_falls_back() -> void:
	assert_eq(I18n.locale_name("zh_CN"), "简体中文", "盘上表读 name 字段")
	assert_eq(I18n.locale_name("zh_CN"), I18n.locale_name(I18n.default_locale()))
	assert_eq(I18n.locale_name("xx_XX"), "xx_XX", "没表回退 locale id 不吞字")
	I18n.install_table("en_US", {"locale.name": "English"})
	assert_eq(I18n.locale_name("en_US"), "English", "注入表用 locale.name")
	I18n.install_table("fr_FR", {})
	assert_eq(I18n.locale_name("fr_FR"), "fr_FR", "注入表缺 name 回退 id")


func test_settings_hides_language_row_when_only_one_locale() -> void:
	## 盘上已注册 zh_CN + en_US；用 override 模拟单语言索引，守住「>1 语言才显示」的条件。
	I18n.override_available_locales_for_tests(["zh_CN"])
	assert_eq(I18n.available_locales().size(), 1, "override 后只有 zh_CN 一种语言")
	var shell := await _open_shell()
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_settings())
	assert_null(shell.find_child("LanguageRow", true, false), "只有一种语言时不显示语言行")
	assert_eq((shell.find_child("SettingsTitle", true, false) as Label).text, "设置")
	assert_eq(I18n.locale(), "zh_CN")


func test_old_save_without_locale_boots_chinese_with_language_row() -> void:
	## 老存档缺 locale → 默认 zh_CN；盘上 zh_CN + en_US 注册后设置页出现语言行（两个选项）。
	GameSave.new().store.save("settings", {"sfx_muted": false})
	var shell := await _open_shell()
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "趴趴战线")
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(I18n.missing_keys(), [])
	assert_not_null(shell.find_child("LanguageRow", true, false), "多语言时显示语言行")
	assert_eq(
		(shell.find_child("BtnLocale_zh_CN", true, false) as Button).text, "简体中文", "选项名读语言表 name"
	)
	assert_eq((shell.find_child("BtnLocale_en_US", true, false) as Button).text, "English")


func test_language_row_switches_persists_and_rebuilds_settings_and_title() -> void:
	_install_en()
	var shell := await _open_shell()
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_not_null(shell.find_child("LanguageRow", true, false), "多语言时显示语言行")
	var zh_btn := shell.find_child("BtnLocale_zh_CN", true, false) as Button
	var en_btn := shell.find_child("BtnLocale_en_US", true, false) as Button
	assert_not_null(zh_btn, "有中文选项")
	assert_not_null(en_btn, "有英文选项")
	assert_eq(zh_btn.text, "简体中文", "选项名读语言表 name")
	assert_eq(en_btn.text, "English")
	assert_eq((shell.find_child("LanguageLabel", true, false) as Label).text, "语言")
	## 切英文：同步重建设置页
	en_btn.pressed.emit()
	assert_eq(I18n.locale(), "en_US", "I18n 切到 en_US")
	assert_eq(GameSave.new().locale(), "en_US", "偏好持久化到 settings.locale")
	assert_true(shell.is_on_settings(), "重建后仍停在设置页")
	assert_eq((shell.find_child("SettingsTitle", true, false) as Label).text, "Settings", "设置页即时英文")
	assert_eq((shell.find_child("LanguageLabel", true, false) as Label).text, "Language")
	assert_eq((shell.find_child("BtnSettingsBack", true, false) as Button).text, "Back")
	assert_eq(GameEvents.subscriber_count(LocalePrefs.EVENT_LOCALE_CHANGED), 1, "重建不重复订阅事件")
	## 返回标题：标题页英文
	(shell.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_title())
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "Loaf Line")
	assert_eq(
		(shell.find_child("BtnStartAdventure", true, false) as Button).text, "Start Adventure"
	)
	assert_eq(I18n.missing_keys(), [], "英文路径不产生缺 key")
	## 再进设置切回中文
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("BtnLocale_zh_CN", true, false) as Button).pressed.emit()
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(GameSave.new().locale(), "zh_CN")
	assert_eq((shell.find_child("SettingsTitle", true, false) as Label).text, "设置")
	(shell.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "趴趴战线")


func test_switch_locale_rebuilds_leader_and_stage_select_visible_page() -> void:
	_install_en()
	var shell := await _open_shell()
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_leader())
	assert_true(LocalePrefs.set_locale("en_US"), "直接切换语言（等价设置页选中）")
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "重建后仍停在带队人页")
	assert_false(shell.is_on_title())
	assert_eq((shell.find_child("LeaderTitle", true, false) as Label).text, "Leaders")
	## 继续走到选关页，再切回中文
	(shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_stage_select())
	assert_true(LocalePrefs.set_locale("zh_CN"))
	await get_tree().process_frame
	assert_true(shell.is_on_stage_select(), "重建后仍停在选关页")
	assert_eq((shell.find_child("StageSelectTitle", true, false) as Label).text, "选择关卡")
	assert_not_null(shell.find_child("StageCard_stage_1", true, false), "关卡卡重建仍在")


func test_collection_page_refreshes_on_locale_change_and_keeps_tab() -> void:
	_install_en()
	var packed := load(COLLECTION_SCENE) as PackedScene
	assert_not_null(packed)
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	assert_eq((page.find_child("CollectionTitle", true, false) as Label).text, "图鉴")
	var tab_btn := page.find_child("BtnTab_items", true, false) as Button
	tab_btn.pressed.emit()
	await get_tree().process_frame
	assert_eq(page._screen.current_tab(), "items")
	assert_true(LocalePrefs.set_locale("en_US"))
	await get_tree().process_frame
	var title := page.find_child("CollectionTitle", true, false) as Label
	assert_not_null(title, "语言切换后图鉴重建")
	assert_eq(title.text, "Collection", "图鉴标题即时英文")
	assert_eq((page.find_child("BtnCollectionBack", true, false) as Button).text, "Back")
	var items_tab := page.find_child("BtnTab_items", true, false) as Button
	assert_true(items_tab.text.find("Items") >= 0, "标签文案即时英文：%s" % items_tab.text)
	assert_eq(page._screen.current_tab(), "items", "重建保持当前标签")
	assert_true(page.find_child("CollectionList", true, false).get_child_count() > 0, "标签内容重建非空")
	assert_true(LocalePrefs.set_locale("zh_CN"))
	await get_tree().process_frame
	assert_eq((page.find_child("CollectionTitle", true, false) as Label).text, "图鉴")


func test_switch_locale_during_run_keeps_run_and_does_not_break() -> void:
	_install_en()
	var shell := await _open_shell()
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("StageCard_stage_1", true, false) as Control).gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnStageGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "已进入局内")
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	## 局内切语言：run_demo 不重建（不丢当前局/战斗中状态），静态页重建不影响局内
	assert_true(LocalePrefs.set_locale("en_US"))
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "局内切语言后仍在局内不崩")
	assert_true(is_instance_valid(demo), "run_demo 实例保持")
	assert_eq(shell.find_child("RunDemo", true, false), demo, "同一趟 run 没被重建替换")
	assert_true(demo._run.snapshot().size() > 0, "局内规则状态仍在")
	assert_eq(I18n.locale(), "en_US")
	## 回标题：静态页已是切换后语言
	shell._on_exit_to_title()
	await get_tree().process_frame
	assert_true(shell.is_on_title())
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "Loaf Line")


func test_shell_unsubscribes_locale_events_on_exit() -> void:
	_install_en()
	var shell: Node = APP_SHELL.instantiate()
	add_child(shell)
	await get_tree().process_frame
	assert_eq(GameEvents.subscriber_count(LocalePrefs.EVENT_LOCALE_CHANGED), 1)
	remove_child(shell)
	shell.free()
	assert_eq(GameEvents.subscriber_count(LocalePrefs.EVENT_LOCALE_CHANGED), 0, "离开场景树退订事件")


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev
