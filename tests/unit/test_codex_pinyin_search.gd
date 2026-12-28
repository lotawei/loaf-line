extends GutTest

## 图鉴棋子搜索支持拼音（队列 `codex-pinyin-search`）：`data/ui/codex_search_aliases.json`
## 给 pool_24 全部 24 只配 [全拼, 首字母] 小写 ASCII 别名，`CodexSearch.matches` 在原名 / unit_id 之外
## 再按别名子串匹配（大小写不敏感）；placeholder 提示拼音；缺表/坏表/未知 id 安全回落。

const ALIAS_PATH := "res://data/ui/codex_search_aliases.json"


func before_each() -> void:
	I18n.reset()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	GameAssets.clear_cache()
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _pool_ids() -> Array[String]:
	var ids: Array[String] = []
	for raw_id in RosterCatalog.pool_ids("pool_24"):
		ids.append(str(raw_id))
	return ids


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func _is_ascii_lower(text: String) -> bool:
	if text == "":
		return false
	for i in text.length():
		var code := text.unicode_at(i)
		if code < 97 or code > 122:
			return false
	return true


func _build() -> Control:
	var host := Control.new()
	add_child_autofree(host)
	var hooks := {
		"meta": {},
		"on_back": func() -> void: pass,
	}
	var screen := CollectionScreen.new()
	var root := screen.build(host, hooks)
	root.set_meta("screen_ref", screen)
	root.visible = true
	return root


func _open_panel(page: Control) -> LineEdit:
	(page.find_child("BtnCodexSearch", true, false) as Button).pressed.emit()
	return page.find_child("CodexSearchInput", true, false) as LineEdit


func _type(input: LineEdit, text: String) -> void:
	input.text = text
	input.text_changed.emit(text)


func _count_named(root: Node, prefix: String) -> int:
	var n := 0
	for child in root.find_children("%s*" % prefix, "", true, false):
		if str(child.name).begins_with(prefix):
			n += 1
	return n


func test_alias_table_covers_pool_24_with_lowercase_ascii() -> void:
	var table := GameAssets.json(ALIAS_PATH)
	assert_eq(int(table.get("schema_version", 0)), 1, "别名表 schema_version=1")
	var aliases: Variant = table.get("aliases", {})
	assert_eq(typeof(aliases), TYPE_DICTIONARY, "aliases 是字典")
	if typeof(aliases) != TYPE_DICTIONARY:
		return
	var map: Dictionary = aliases
	var pool := _pool_ids()
	assert_eq(pool.size(), 24, "池子 24 只")
	for unit_id in pool:
		assert_true(map.has(unit_id), "别名表覆盖 %s" % unit_id)
		var raw: Variant = map.get(unit_id, [])
		assert_eq(typeof(raw), TYPE_ARRAY, "%s 别名是数组" % unit_id)
		if typeof(raw) != TYPE_ARRAY:
			continue
		var list: Array = raw
		assert_gt(list.size(), 1, "%s 至少全拼 + 首字母两条" % unit_id)
		for entry in list:
			assert_eq(typeof(entry), TYPE_STRING, "%s 别名是字符串" % unit_id)
			var text := str(entry)
			assert_true(_is_ascii_lower(text), "%s 别名小写 ASCII: %s" % [unit_id, text])
	assert_eq(map.size(), 24, "别名表不夹带池外杂项")


func test_pinyin_initials_and_full_pinyin_match_baseline() -> void:
	var catalog := _catalog()
	assert_true(CodexSearch.matches(catalog, "otter_towel", "stmj"), "水獭毛巾 首字母 stmj")
	assert_true(CodexSearch.matches(catalog, "snore_cotton", "hlmm"), "呼噜棉棉 首字母 hlmm")
	assert_true(CodexSearch.matches(catalog, "capybara_drift", "shuitun"), "水豚 全拼 shuitun")
	assert_true(CodexSearch.matches(catalog, "snore_cotton", "hulumianmian"), "呼噜棉棉 全拼")
	assert_true(CodexSearch.matches(catalog, "otter_towel", "ST"), "首字母大写同样命中")
	assert_true(CodexSearch.matches(catalog, "raccoon_balance", "huanxiong"), "浣熊 全拼")
	assert_false(CodexSearch.matches(catalog, "corgi_wiggle", "hulumianmian"), "别名不串到别的棋子")
	assert_eq(
		CodexSearch.filter_ids(_pool_ids(), catalog, "hlmm"),
		["snore_cotton"] as Array[String],
		"hlmm 唯一命中"
	)
	assert_eq(
		CodexSearch.filter_ids(_pool_ids(), catalog, "fsfc"),
		["possum_flop"] as Array[String],
		"负鼠翻车 fsfc"
	)
	assert_true(CodexSearch.matches(catalog, "corgi_wiggle", "柯基"), "原有中文名匹配不回退")


func test_missing_table_or_unknown_id_is_safe() -> void:
	var catalog := _catalog()
	assert_eq(CodexSearch.aliases_for("no_such_unit"), [], "未知 id 返回空别名")
	assert_true(CodexSearch.matches(catalog, "corgi_wiggle", "corgi"), "无别名 id 仍按英文名匹配")
	assert_false(CodexSearch.matches(catalog, "corgi_wiggle", "zzzz"), "无关词不命中")
	# 坏表 / 坏条目：不崩且忽略非法项
	var bad: Dictionary = {"aliases": {"corgi_wiggle": [123, "  ", "KJYY"]}}
	var aliases := CodexSearch.aliases_in(bad, "corgi_wiggle")
	assert_eq(aliases, ["kjyy"] as Array[String], "非字符串/空白忽略、别名统一小写")
	assert_eq(CodexSearch.aliases_in({"aliases": []}, "corgi_wiggle"), [], "aliases 非字典回落空")
	assert_eq(CodexSearch.aliases_in(null, "corgi_wiggle"), [], "null 表回落空")
	assert_true(CodexSearch.matches(catalog, "corgi_wiggle", "kjyy"), "坏表形态用别名仍命中")
	assert_true(CodexSearch.matches(catalog, "corgi_wiggle", "   "), "全空白 query 按空 query 处理（匹配全部）")


func test_panel_typing_pinyin_initials_filters_ui() -> void:
	var page := _build()
	var input := _open_panel(page)
	assert_not_null(input)
	if input == null:
		return
	_type(input, "stmj")
	assert_eq(_count_named(page, "UnitCard_"), 1, "stmj 筛到 1 只")
	assert_not_null(page.find_child("UnitCard_otter_towel", true, false), "命中水獭毛巾")
	var center_name := page.find_child("CarouselCenterName", true, false) as Label
	assert_not_null(center_name)
	if center_name != null:
		assert_eq(center_name.text, "水獭毛巾", "轮播落在水獭毛巾")
	assert_eq(
		(page.find_child("BtnCodexSearch", true, false) as Button).get_meta("search_active", false),
		true,
		"搜索生效 meta 置位"
	)
	_type(input, "shuitun")
	assert_eq(_count_named(page, "UnitCard_"), 1, "全拼 shuitun 筛到 1 只")
	assert_not_null(page.find_child("UnitCard_capybara_drift", true, false), "命中水豚随波")
	_type(input, "HXDS")
	assert_eq(_count_named(page, "UnitCard_"), 1, "大写首字母 HXDS 也能搜")
	assert_not_null(page.find_child("UnitCard_raccoon_balance", true, false), "命中浣熊端水")


func test_placeholder_hints_pinyin_in_both_locales() -> void:
	assert_eq(I18n.t("collection.search_placeholder"), "搜索名字 / 拼音 / 缩写", "zh 占位提示拼音")
	assert_true(I18n.set_locale("en_US"))
	var en := I18n.t("collection.search_placeholder")
	assert_false(_has_cjk(en), "en_US 占位无中文: %s" % en)
	assert_true(en.to_lower().contains("pinyin"), "en 占位提示 pinyin: %s" % en)
	var page := _build()
	var input := _open_panel(page)
	assert_not_null(input)
	if input != null:
		assert_eq(input.placeholder_text, en, "弹层占位走当前语言")
