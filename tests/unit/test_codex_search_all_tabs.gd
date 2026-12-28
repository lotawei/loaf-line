extends GutTest

## codex-search-all-tabs：图鉴搜索扩展到饰品 / 羁绊 / 手记三个分段（只读表现层，不改 sim / 存档）。
## 任意分段点 BtnCodexSearch 都弹搜索条；输入即按当前分段过滤（id + 当前语言 content_text 名字/效果/代价/说明/tier 文案）；
## 无命中落 CodexSearchEmpty 纸卡空态（无描边）；切 tab 收面板保留 query（新分段继续按 query 过滤）。


func before_each() -> void:
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _build(meta: Dictionary = {}) -> Control:
	var host := Control.new()
	add_child_autofree(host)
	var hooks := {"meta": meta, "on_back": func() -> void: pass}
	var screen := CollectionScreen.new()
	var root := screen.build(host, hooks)
	root.set_meta("screen_ref", screen)
	root.visible = true
	return root


func _screen(page: Control) -> CollectionScreen:
	return page.get_meta("screen_ref") as CollectionScreen


func _items() -> ItemCatalog:
	var items := ItemCatalog.new()
	items.load_all()
	return items


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _search_btn(page: Control) -> Button:
	return page.find_child("BtnCodexSearch", true, false) as Button


func _open_panel(page: Control) -> LineEdit:
	_search_btn(page).pressed.emit()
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


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func test_filter_item_ids_matches_name_benefit_cost_and_id() -> void:
	var items := _items()
	var ids := items.all_ids()
	assert_eq(ids.size(), 12, "12 件饰品")
	assert_eq(CodexSearch.filter_item_ids(ids, items, "").size(), 12, "空 query 原样返回 12 件")
	assert_eq(CodexSearch.filter_item_ids(ids, items, "   ").size(), 12, "全空白 query 不生效")
	assert_eq(
		CodexSearch.filter_item_ids(ids, items, "小鱼干"), ["dried_fish"] as Array[String], "名字子串命中小鱼干"
	)
	assert_eq(
		CodexSearch.filter_item_ids(ids, items, "护盾"), ["warm_pad"] as Array[String], "效果文案「护盾」命中暖垫"
	)
	assert_eq(
		CodexSearch.filter_item_ids(ids, items, "水洼"),
		["mini_boots"] as Array[String],
		"代价文案「水洼」命中迷你雨靴"
	)
	assert_eq(
		CodexSearch.filter_item_ids(ids, items, "BOW"), ["bow"] as Array[String], "id 大小写不敏感命中蝴蝶结"
	)
	assert_true(CodexSearch.filter_item_ids(ids, items, "zzzz").is_empty(), "无关词无命中")
	assert_true(CodexSearch.filter_item_ids(ids, null, "小鱼干").is_empty(), "缺 catalog 不崩")


func test_filter_habit_ids_matches_name_blurb_and_tier_text() -> void:
	var catalog := _catalog()
	var ids := catalog.habit_ids()
	assert_eq(ids.size(), 9, "9 条羁绊")
	assert_eq(CodexSearch.filter_habit_ids(ids, catalog, "").size(), 9, "空 query 原样返回 9 条")
	assert_eq(
		CodexSearch.filter_habit_ids(ids, catalog, "水洼"),
		["soggy"] as Array[String],
		"tier 文案「水洼」命中湿漉漉"
	)
	assert_eq(
		CodexSearch.filter_habit_ids(ids, catalog, "哈欠"),
		["nap"] as Array[String],
		"blurb / tier 文案「哈欠」命中午睡俱乐部"
	)
	assert_eq(
		CodexSearch.filter_habit_ids(ids, catalog, "GLUTTON"),
		["glutton"] as Array[String],
		"id 大小写不敏感命中贪吃鬼"
	)
	assert_true(CodexSearch.filter_habit_ids(ids, catalog, "zzzz").is_empty(), "无关词无命中")
	assert_true(CodexSearch.filter_habit_ids(ids, null, "水洼").is_empty(), "缺 catalog 不崩")


func test_filter_journal_entries_matches_title_body_and_id() -> void:
	var entries := UnlockTable.entries()
	assert_eq(entries.size(), 5, "5 条手记")
	assert_eq(CodexSearch.filter_journal_entries(entries, "").size(), 5, "空 query 原样返回 5 条")
	var body_hits := CodexSearch.filter_journal_entries(entries, "翻车")
	assert_eq(body_hits.size(), 1, "正文「翻车」命中 1 条")
	if body_hits.size() == 1 and typeof(body_hits[0]) == TYPE_DICTIONARY:
		assert_eq(str((body_hits[0] as Dictionary).get("id")), "lost_3", "命中 lost_3")
	var title_hits := CodexSearch.filter_journal_entries(entries, "第一篇")
	assert_eq(title_hits.size(), 1, "标题「第一篇」命中 1 条")
	assert_eq(CodexSearch.filter_journal_entries(entries, "clear_5").size(), 1, "id 子串命中")
	assert_true(CodexSearch.filter_journal_entries(entries, "zzzz").is_empty(), "无关词无命中")
	assert_true(CodexSearch.filter_journal_entries([], "翻车").is_empty(), "空表安全")


func test_items_tab_search_panel_opens_with_plain_placeholder_and_filters() -> void:
	var page := _build()
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	assert_eq(_screen(page).current_tab(), "items")
	assert_eq(_count_named(page, "ItemCard_"), 12, "未搜索 12 件饰品")
	var input := _open_panel(page)
	assert_not_null(input, "饰品分段点搜索钮也弹搜索条")
	if input == null:
		return
	assert_eq(input.placeholder_text, "搜索名字", "非棋子分段占位文案")
	assert_eq(input.text, "", "初始输入框空")
	_type(input, "鱼")
	assert_eq(_count_named(page, "ItemCard_"), 1, "「鱼」命中 1 件饰品")
	assert_not_null(page.find_child("ItemCard_dried_fish", true, false), "命中 dried_fish")
	assert_eq(_search_btn(page).get_meta("search_active", false), true, "搜索生效 meta")
	assert_eq(_search_btn(page).icon, UiIcons.texture("search", UiArt.COL_ACCENT), "搜索生效图标变橙")
	_type(input, "zzzz")
	assert_eq(_count_named(page, "ItemCard_"), 0, "无命中不回落全量")
	var empty := page.find_child("CodexSearchEmpty", true, false) as Control
	assert_not_null(empty, "无命中落 CodexSearchEmpty 空态")
	var title := page.find_child("CodexSearchEmptyTitle", true, false) as Label
	assert_not_null(title, "空态标题")
	if title != null:
		assert_eq(title.text, "没有找到匹配的条目")
	var hint := page.find_child("CodexSearchEmptyHint", true, false) as Label
	assert_not_null(hint, "空态提示")
	if hint != null:
		assert_eq(hint.text, "换个关键词，或清除搜索")
	var clear_btn := page.find_child("CodexSearchClear", true, false) as Button
	assert_not_null(clear_btn, "有清除钮")
	if clear_btn == null:
		return
	clear_btn.pressed.emit()
	assert_eq(_count_named(page, "ItemCard_"), 12, "清除恢复 12 件饰品")
	assert_null(page.find_child("CodexSearchEmpty", true, false), "清除后空态消失")


func test_habits_tab_search_filters_and_empty_state() -> void:
	var page := _build()
	(page.find_child("BtnTab_habits", true, false) as Button).pressed.emit()
	assert_eq(_screen(page).current_tab(), "habits")
	assert_eq(_count_named(page, "HabitCard_"), 9, "未搜索 9 条羁绊")
	var input := _open_panel(page)
	assert_not_null(input, "羁绊分段点搜索钮弹搜索条")
	if input == null:
		return
	assert_eq(input.placeholder_text, "搜索名字", "羁绊分段占位文案")
	_type(input, "哈欠")
	assert_eq(_count_named(page, "HabitCard_"), 1, "「哈欠」命中 1 条羁绊")
	assert_not_null(page.find_child("HabitCard_nap", true, false), "命中午睡俱乐部")
	_type(input, "zzzz")
	assert_eq(_count_named(page, "HabitCard_"), 0, "无命中不回落全量")
	assert_not_null(page.find_child("CodexSearchEmpty", true, false), "无命中落空态")
	_type(input, "")
	assert_eq(_count_named(page, "HabitCard_"), 9, "清空恢复 9 条")


func test_journal_tab_search_filters_and_empty_state() -> void:
	var page := _build()
	(page.find_child("BtnTab_journal", true, false) as Button).pressed.emit()
	assert_eq(_screen(page).current_tab(), "journal")
	assert_eq(_count_named(page, "JournalCard_"), 5, "未搜索 5 条手记")
	var input := _open_panel(page)
	assert_not_null(input, "手记分段点搜索钮弹搜索条")
	if input == null:
		return
	_type(input, "翻车")
	assert_eq(_count_named(page, "JournalCard_"), 1, "「翻车」命中 1 条手记")
	assert_not_null(page.find_child("JournalCard_lost_3", true, false), "命中 lost_3")
	_type(input, "zzzz")
	assert_eq(_count_named(page, "JournalCard_"), 0, "无命中不回落全量")
	assert_not_null(page.find_child("CodexSearchEmpty", true, false), "无命中落空态")
	_type(input, "")
	assert_eq(_count_named(page, "JournalCard_"), 5, "清空恢复 5 条")


func test_query_persists_across_tabs_and_panel_opens_on_each_tab() -> void:
	var page := _build()
	var input := _open_panel(page)
	assert_not_null(input)
	if input == null:
		return
	assert_eq(input.placeholder_text, "搜索名字 / 拼音 / 缩写", "棋子分段仍用原占位")
	_type(input, "水獭")
	assert_eq(_count_named(page, "UnitCard_"), 1, "棋子分段命中 1 只")
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	assert_null(page.find_child("CodexSearchPanel", true, false), "切 tab 收面板")
	assert_eq(_screen(page).unit_search(), "水獭", "query 跨分段保留")
	assert_not_null(page.find_child("CodexSearchEmpty", true, false), "饰品分段按保留 query 过滤无命中 → 空态")
	var items_input := _open_panel(page)
	assert_not_null(items_input, "饰品分段可重新弹搜索条")
	if items_input != null:
		assert_eq(items_input.text, "水獭", "输入框回填保留的 query")
	(page.find_child("BtnTab_units", true, false) as Button).pressed.emit()
	assert_eq(_count_named(page, "UnitCard_"), 1, "回棋子分段仍是搜索后结果")


func test_en_us_items_search_and_empty_state_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	var page := _build()
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	var input := _open_panel(page)
	assert_not_null(input)
	if input == null:
		return
	assert_false(_has_cjk(input.placeholder_text), "en_US 占位无中文：%s" % input.placeholder_text)
	_type(input, "fish")
	assert_not_null(page.find_child("ItemCard_dried_fish", true, false), "en_US 按英文名搜到小鱼干")
	_type(input, "zzzz")
	var title := page.find_child("CodexSearchEmptyTitle", true, false) as Label
	var hint := page.find_child("CodexSearchEmptyHint", true, false) as Label
	assert_not_null(title, "en_US 空态标题")
	assert_not_null(hint, "en_US 空态提示")
	if title != null:
		assert_false(_has_cjk(title.text), "en_US 空态标题无中文：%s" % title.text)
	if hint != null:
		assert_false(_has_cjk(hint.text), "en_US 空态提示无中文：%s" % hint.text)


func test_search_empty_card_fits_720_canvas_and_has_no_border() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var screen := CollectionScreen.new()
	var page := screen.build(host, {"meta": {}, "on_back": func() -> void: pass})
	page.visible = true
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var input := _open_panel(page)
	if input == null:
		return
	_type(input, "zzzz")
	await get_tree().process_frame
	var card := page.find_child("CodexSearchEmpty", true, false) as PanelContainer
	assert_not_null(card, "空态纸卡存在")
	if card == null:
		return
	var rect := card.get_global_rect()
	assert_true(rect.position.x >= -0.5 and rect.end.x <= 720.5, "空态卡不越出 720 画布: %s" % str(rect))
	assert_true(rect.size.y > 0.0, "空态卡有高度: %s" % str(rect))
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		assert_eq(sb.border_width_top + sb.border_width_left, 0, "空态纸卡无描边")
