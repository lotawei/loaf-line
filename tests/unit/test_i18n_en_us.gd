extends GutTest

## 英文界面文案表 data/i18n/en_US.json + index.json 注册（队列 `i18n-en-us-ui`）。
## 盘上两份界面文案表（zh_CN / en_US）：key 集合与占位符一致、en_US 值无中文残留；
## 设置页语言行出现并可中英互切、已 key 化静态页在 en_US 下零 missing_keys；
## 数据内容 content.json 切片 1+2+3+4 已全量 403 字段覆盖（12 个 kind），未知字段逐字段回退英文/中文（不记 missing）；
## I18nCoverage 403（covered 403 / missing 0）。

const APP_SHELL := preload("res://view/app_shell.tscn")
const COLLECTION_SCENE := "res://view/collection.tscn"
const ZH_PATH := "res://data/i18n/zh_CN.json"
const EN_PATH := "res://data/i18n/en_US.json"
const INDEX_PATH := "res://data/i18n/index.json"
const CJK_RE := "[\\x{4e00}-\\x{9fff}]"
const PLACEHOLDER_RE := "\\{[a-zA-Z_]+\\}"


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


func _open_shell() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	return shell


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


func _placeholders(re: RegEx, text: String) -> Array:
	var out: Array = []
	for found in re.search_all(text):
		var m: RegExMatch = found
		var token := m.get_string(0)
		if not out.has(token):
			out.append(token)
	out.sort()
	return out


func test_en_us_table_schema_keys_and_placeholders_match_zh_cn() -> void:
	var zh := GameAssets.json(ZH_PATH)
	var en := GameAssets.json(EN_PATH)
	assert_eq(int(en.get("schema_version", 0)), 1, "en_US schema_version = 1")
	assert_eq(str(en.get("locale", "")), "en_US", "locale 字段 en_US")
	assert_eq(str(en.get("name", "")), "English", "英文自称 English")
	var zh_strings: Dictionary = zh.get("strings", {})
	var en_strings: Dictionary = en.get("strings", {})
	assert_true(en_strings.size() >= 290, "英文界面文案应覆盖全量 key：%d" % en_strings.size())
	var zh_keys: Array = zh_strings.keys()
	zh_keys.sort()
	var en_keys: Array = en_strings.keys()
	en_keys.sort()
	assert_eq(en_keys, zh_keys, "en_US key 集合与 zh_CN 完全一致")
	var ph := RegEx.new()
	assert_eq(ph.compile(PLACEHOLDER_RE), OK)
	var cjk := RegEx.new()
	assert_eq(cjk.compile(CJK_RE), OK)
	for raw_key in en_keys:
		var key := str(raw_key)
		assert_eq(typeof(en_strings[raw_key]), TYPE_STRING, "文案必须是字符串：%s" % key)
		var value := str(en_strings[raw_key])
		assert_true(value != "" and value != key, "英文文案非空且不等于 key：%s" % key)
		assert_true(key.find(".") > 0 and key == key.strip_edges(), "key 点分命名无空白：%s" % key)
		assert_null(cjk.search(value), "英文文案不残留中文：%s" % key)
		assert_eq(
			_placeholders(ph, value),
			_placeholders(ph, str(zh_strings[raw_key])),
			"占位符集合与 zh_CN 一致：%s" % key
		)


func test_index_registers_en_us_with_zh_cn_default() -> void:
	var index := GameAssets.json(INDEX_PATH)
	assert_eq(int(index.get("schema_version", 0)), 1)
	assert_eq(str(index.get("default", "")), "zh_CN", "默认语言仍中文")
	assert_eq(I18n.default_locale(), "zh_CN")
	assert_eq(I18n.available_locales(), ["zh_CN", "en_US"], "索引按顺序注册 zh_CN + en_US")
	assert_eq(I18n.locale_name("zh_CN"), "简体中文", "盘上中文表 name")
	assert_eq(I18n.locale_name("en_US"), "English", "盘上英文表 name")
	assert_eq(I18n.locale(), "zh_CN", "启动默认仍 zh_CN")
	assert_true(I18n.set_locale("en_US"), "盘上英文表可直接切换")
	assert_eq(I18n.locale(), "en_US")


func test_switch_to_en_us_translates_every_key_without_missing() -> void:
	var zh_strings: Dictionary = GameAssets.json(ZH_PATH).get("strings", {})
	assert_true(I18n.set_locale("en_US"))
	for raw_key in zh_strings.keys():
		var key := str(raw_key)
		var text := I18n.t(key)
		assert_ne(text, key, "en_US 缺 key（原样返回 key）：%s" % key)
		assert_true(text != "", "en_US 空文案：%s" % key)
	assert_eq(I18n.missing_keys(), [], "en_US 覆盖全部 key、无缺译")
	assert_eq(I18n.t("title.main"), "Loaf Line")
	assert_eq(I18n.t("hud.round", {"round": 3}), "Round 3")
	assert_eq(
		I18n.t("shop.phase_line", {"round": 2, "status": I18n.t("shop.event_pending")}),
		"Round 2 · Event pending"
	)
	assert_true(I18n.set_locale("zh_CN"))
	assert_eq(I18n.t("title.main"), "趴趴战线", "切回中文逐字不变")
	assert_eq(I18n.t("hud.round", {"round": 3}), "第 3 回合")


func test_settings_language_row_switches_between_chinese_and_english_on_disk() -> void:
	var shell := await _open_shell()
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_not_null(shell.find_child("LanguageRow", true, false), "注册两种语言后设置页出现语言行")
	assert_eq((shell.find_child("LanguageLabel", true, false) as Label).text, "语言")
	assert_eq((shell.find_child("BtnLocale_zh_CN", true, false) as Button).text, "简体中文")
	assert_eq((shell.find_child("BtnLocale_en_US", true, false) as Button).text, "English")
	(shell.find_child("BtnLocale_en_US", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(I18n.locale(), "en_US", "点英文选项切到 en_US")
	assert_eq(GameSave.new().locale(), "en_US", "语言偏好持久化")
	assert_true(shell.is_on_settings(), "重建后仍停在设置页")
	assert_eq((shell.find_child("SettingsTitle", true, false) as Label).text, "Settings")
	assert_eq((shell.find_child("LanguageLabel", true, false) as Label).text, "Language")
	assert_eq(
		(shell.find_child("BtnLocale_zh_CN", true, false) as Button).text, "简体中文", "选项名用各语言自称"
	)
	(shell.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_title())
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "Loaf Line")
	assert_eq(
		(shell.find_child("BtnStartAdventure", true, false) as Button).text, "Start Adventure"
	)
	assert_eq(I18n.missing_keys(), [], "标题/设置页全 key 化，英文零缺 key")
	## 切回中文
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("BtnLocale_zh_CN", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(GameSave.new().locale(), "zh_CN")
	assert_eq((shell.find_child("SettingsTitle", true, false) as Label).text, "设置")
	(shell.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "趴趴战线")


func test_saved_en_us_boots_english_and_keyed_screens_have_no_missing_keys() -> void:
	GameSave.new().set_locale("en_US")
	var shell := await _open_shell()
	assert_eq(I18n.locale(), "en_US", "启动应用存档 locale")
	assert_eq((shell.find_child("TitleMain", true, false) as Label).text, "Loaf Line")
	assert_eq(I18n.missing_keys(), [], "标题页英文零缺 key")
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_leader())
	assert_eq((shell.find_child("LeaderTitle", true, false) as Label).text, "Leader")
	(shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_stage_select())
	assert_eq((shell.find_child("StageSelectTitle", true, false) as Label).text, "Select Stage")
	assert_eq(I18n.missing_keys(), [], "带队人/选关页英文零缺 key（数据内容按约定回退原文）")


func test_collection_tabs_in_en_us_have_no_missing_keys() -> void:
	assert_true(I18n.set_locale("en_US"))
	var packed := load(COLLECTION_SCENE) as PackedScene
	assert_not_null(packed)
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await get_tree().process_frame
	assert_eq((page.find_child("CollectionTitle", true, false) as Label).text, "Collection")
	for tab in ["items", "habits", "journal", "units"]:
		var btn := page.find_child("BtnTab_%s" % tab, true, false) as Button
		assert_not_null(btn, "图鉴有 %s 标签" % tab)
		btn.pressed.emit()
		await get_tree().process_frame
		assert_eq(page._screen.current_tab(), tab)
	assert_eq(I18n.missing_keys(), [], "图鉴四标签英文零缺 key（数据内容按约定回退原文）")


func test_en_us_content_translates_units_items_habits_and_rest_falls_back() -> void:
	assert_true(I18n.set_locale("en_US"))
	assert_true(GameAssets.exists(I18n.content_path("en_US")), "切片 1+2+3 已补 en_US/content.json")
	assert_true(I18n.has_content("units", "capybara_drift", "name"))
	assert_eq(I18n.content_text("units", "capybara_drift", "name", "水豚随波"), "Capybara Drift")
	assert_true(I18n.has_content("skills", "blend_in", "body"))
	assert_true(
		I18n.content_text("skills", "blend_in", "body", "原始技能说明", {"atk": 5}).find("Blend In") >= 0,
		"技能正文（切片 2）已翻英文"
	)
	assert_eq(
		I18n.content_text("events", "nap_bell", "name", "集体午睡铃"),
		"Group Nap Bell",
		"events 已翻（切片 4）"
	)
	assert_eq(I18n.content_text("events", "nap_bell", "no_such_field", "原中文"), "原中文", "未知字段仍回退原文")
	assert_eq(I18n.missing_keys(), [], "内容文本回退不记界面缺 key")
	var expected := I18nCoverage.expected_fields()
	assert_eq(expected.size(), 403, "缺译扫描期望字段仍 403 条（只面向 content）")
	var summary := I18nCoverage.summary_for_current()
	assert_eq(str(summary.get("locale", "")), "en_US")
	assert_eq(int(summary.get("expected", 0)), 403)
	assert_eq(int(summary.get("covered", 0)), 403, "切片 4 收尾：403 全覆盖")
	assert_eq((summary.get("missing", []) as Array).size(), 0)
