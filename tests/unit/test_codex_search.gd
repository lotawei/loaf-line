extends GutTest

## 图鉴棋子搜索（队列 `codex-search`，设计稿 docs/design/ui-redesign/home-codex-redesign.md §3 Header 搜索钮真接）：
## 点 BtnCodexSearch 弹 `CodexSearchPanel`（LineEdit `CodexSearchInput` + `CodexSearchClear`），输入即过滤；
## 大小写不敏感子串匹配：当前语言显示名 / data/units 原始中文名 / unit_id；与稀有度筛选 AND 叠加；
## 无结果 → CodexEmpty 空态（不回落全部 24）；清除恢复全部；切 tab 收面板保留 query；非棋子分段也能弹（codex-search-all-tabs）；
## 搜索钮 meta search_active + 橙色图标；en_US 文案无 CJK 且能按英文名搜。

const RARE := "rare"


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
	var hooks := {
		"meta": meta,
		"on_back": func() -> void: pass,
	}
	var screen := CollectionScreen.new()
	var root := screen.build(host, hooks)
	root.set_meta("screen_ref", screen)
	root.visible = true
	return root


func _screen(page: Control) -> CollectionScreen:
	return page.get_meta("screen_ref") as CollectionScreen


func _search_btn(page: Control) -> Button:
	return page.find_child("BtnCodexSearch", true, false) as Button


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


func _count_named(root: Node, prefix: String) -> int:
	var n := 0
	for child in root.find_children("%s*" % prefix, "", true, false):
		if str(child.name).begins_with(prefix):
			n += 1
	return n


func _open_panel(page: Control) -> LineEdit:
	_search_btn(page).pressed.emit()
	return page.find_child("CodexSearchInput", true, false) as LineEdit


func _type(input: LineEdit, text: String) -> void:
	input.text = text
	input.text_changed.emit(text)


func test_filter_ids_matches_names_and_id_case_insensitive() -> void:
	var catalog := _catalog()
	assert_eq(CodexSearch.filter_ids(_pool_ids(), catalog, "").size(), 24, "空 query 原样返回 24")
	assert_eq(CodexSearch.filter_ids(_pool_ids(), catalog, "   ").size(), 24, "全空白 query 不生效")
	var zh_hits := CodexSearch.filter_ids(_pool_ids(), catalog, "水獭")
	assert_eq(zh_hits, ["otter_towel"] as Array[String], "中文名子串命中水獭毛巾")
	var id_hits := CodexSearch.filter_ids(_pool_ids(), catalog, "snail")
	assert_eq(id_hits, ["snail_wait"] as Array[String], "unit_id 子串命中")
	var snake_hits := CodexSearch.filter_ids(_pool_ids(), catalog, "snake")
	assert_eq(snake_hits.size(), 2, "snake 同时命中 snakehead_guard 与 snake_extra")
	var en_hits := CodexSearch.filter_ids(_pool_ids(), catalog, "OTTER")
	assert_eq(en_hits, ["otter_towel"] as Array[String], "大小写不敏感匹配英文显示名")
	assert_true(CodexSearch.matches(catalog, "corgi_wiggle", "柯基"), "当前语言中文名可搜")
	assert_true(CodexSearch.matches(catalog, "corgi_wiggle", "cor"), "英文名可搜（大小写不敏感）")
	assert_false(CodexSearch.matches(catalog, "corgi_wiggle", "zzzz"), "无关词不命中")
	assert_true(CodexSearch.matches(null, "corgi_wiggle", "corgi"), "缺 catalog 用 id 匹配不崩")


func test_search_button_toggles_panel_with_input_and_clear() -> void:
	var page := _build()
	var btn := _search_btn(page)
	assert_not_null(btn)
	assert_eq(btn.tooltip_text, "搜索", "搜索钮 tooltip 不再写「后续开放」")
	assert_eq(btn.get_meta("search_active", true), false, "初始未搜索")
	assert_null(page.find_child("CodexSearchPanel", true, false), "初始无搜索条")
	var input := _open_panel(page)
	var panel := page.find_child("CodexSearchPanel", true, false) as Control
	assert_not_null(panel, "点搜索钮弹出搜索条")
	if panel == null or input == null:
		return
	assert_eq(panel.position, CodexSearch.PANEL_POS, "弹层位置")
	assert_eq(panel.size, CodexSearch.PANEL_SIZE, "弹层尺寸")
	assert_eq(input.placeholder_text, "搜索名字 / 拼音 / 缩写", "占位文案")
	var scroll := page.find_child("CollectionScroll", true, false) as ScrollContainer
	assert_not_null(scroll)
	if scroll != null:
		assert_eq(
			scroll.position.y,
			CollectionChrome.SCROLL_TOP + CodexSearch.SCROLL_PUSH,
			"搜索条打开：滚动区下压避让"
		)
		assert_eq(
			scroll.size.y, CollectionChrome.SCROLL_HEIGHT - CodexSearch.SCROLL_PUSH, "滚动区高度同步收窄"
		)
	var clear_btn := panel.find_child("CodexSearchClear", true, false) as Button
	assert_not_null(clear_btn, "有清除钮")
	if clear_btn != null:
		assert_eq(clear_btn.text, "清除")
	var sb := input.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		assert_eq(sb.border_width_top + sb.border_width_left, 0, "输入框无描边")
	var ps := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if ps != null:
		assert_eq(ps.border_width_top + ps.border_width_left, 0, "纸卡弹层无描边")
	_search_btn(page).pressed.emit()
	assert_null(page.find_child("CodexSearchPanel", true, false), "再点一次收起搜索条")
	if scroll != null:
		assert_eq(scroll.position.y, CollectionChrome.SCROLL_TOP, "收起搜索条：滚动区还原")
		assert_eq(scroll.size.y, CollectionChrome.SCROLL_HEIGHT)


func test_typing_filters_carousel_dots_wall_and_grid() -> void:
	var page := _build()
	var input := _open_panel(page)
	assert_not_null(input)
	if input == null:
		return
	_type(input, "水獭")
	assert_eq(_screen(page).unit_search(), "水獭", "query 落到宿主状态")
	assert_eq(_count_named(page, "CarouselDot_"), 1, "圆点 1 个")
	assert_eq(_count_named(page, "WallCard_"), 1, "图鉴墙 1 卡")
	assert_eq(_count_named(page, "UnitCard_"), 1, "网格 1 只")
	assert_not_null(page.find_child("UnitCard_otter_towel", true, false), "网格是水獭毛巾")
	var center_name := page.find_child("CarouselCenterName", true, false) as Label
	assert_not_null(center_name, "轮播中卡仍在")
	if center_name != null:
		assert_eq(center_name.text, "水獭毛巾", "轮播落在命中棋子")
	assert_not_null(page.find_child("CodexSearchPanel", true, false), "输入过程面板不关")
	var btn := _search_btn(page)
	assert_eq(btn.get_meta("search_active", false), true, "搜索生效 meta search_active=true")
	assert_eq(btn.icon, UiIcons.texture("search", UiArt.COL_ACCENT), "搜索生效图标变橙")


func test_search_combines_with_rarity_filter() -> void:
	var page := _build()
	var input := _open_panel(page)
	if input == null:
		return
	_type(input, "水")
	assert_eq(_count_named(page, "UnitCard_"), 4, "「水」命中 水獭毛巾/水豚随波/浣熊端水/海豚渡水 4 只")
	_search_btn(page).pressed.emit()
	(page.find_child("BtnCodexFilter", true, false) as Button).pressed.emit()
	(page.find_child("FilterChip_rare", true, false) as Button).pressed.emit()
	assert_eq(_screen(page).unit_filter(), RARE)
	assert_eq(_count_named(page, "UnitCard_"), 2, "稀有 ∩ 「水」= 浣熊端水 + 海豚渡水")
	assert_not_null(page.find_child("UnitCard_dolphin_grace", true, false))
	assert_not_null(page.find_child("UnitCard_raccoon_balance", true, false))
	# 切回全部稀有度仍保留搜索词
	(page.find_child("BtnCodexFilter", true, false) as Button).pressed.emit()
	(page.find_child("FilterChip_all", true, false) as Button).pressed.emit()
	assert_eq(_screen(page).unit_search(), "水", "选稀有度胶囊不清搜索词")
	assert_eq(_count_named(page, "UnitCard_"), 4)


func test_no_result_shows_empty_state_instead_of_all() -> void:
	var page := _build()
	var input := _open_panel(page)
	if input == null:
		return
	_type(input, "zzzz")
	assert_eq(_count_named(page, "UnitCard_"), 0, "无结果不回落全部 24")
	assert_eq(_count_named(page, "CarouselDot_"), 0, "无轮播圆点")
	assert_null(page.find_child("CarouselCenter", true, false), "无轮播中卡")
	var box := page.find_child("CodexEmpty", true, false) as Control
	assert_not_null(box, "落 CodexEmpty 空态")
	var title := page.find_child("CodexEmptyTitle", true, false) as Label
	assert_not_null(title, "空态标题")
	if title != null:
		assert_eq(title.text, "没有找到匹配的棋子")
	var hint := page.find_child("CodexEmptyHint", true, false) as Label
	assert_not_null(hint, "空态提示")
	if hint != null:
		assert_eq(hint.text, "换个关键词，或清除搜索")
	var card := page.find_child("CodexEmptyCard", true, false) as PanelContainer
	assert_not_null(card)
	if card != null:
		var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(sb.border_width_top + sb.border_width_left, 0, "空态纸卡无描边")
	# 清掉 query 空态消失、恢复 24 只
	_type(input, "")
	assert_null(page.find_child("CodexEmpty", true, false), "清空 query 空态消失")
	assert_eq(_count_named(page, "UnitCard_"), 24, "恢复 24 只")


func test_clear_button_resets_query_and_keeps_panel_open() -> void:
	var page := _build()
	var input := _open_panel(page)
	if input == null:
		return
	_type(input, "水獭")
	assert_eq(_count_named(page, "UnitCard_"), 1)
	var clear_btn := page.find_child("CodexSearchClear", true, false) as Button
	assert_not_null(clear_btn)
	if clear_btn == null:
		return
	clear_btn.pressed.emit()
	assert_eq(_screen(page).unit_search(), "", "清除清 query")
	assert_eq(input.text, "", "清除清输入框文本")
	assert_not_null(page.find_child("CodexSearchPanel", true, false), "清除不关面板")
	assert_eq(_count_named(page, "UnitCard_"), 24, "恢复 24 只")
	assert_eq(_search_btn(page).get_meta("search_active", true), false, "清空后激活态复位")
	assert_eq(_search_btn(page).icon, UiIcons.texture("search", UiArt.COL_WOOD_DK), "图标恢复深木色")


func test_switch_tab_closes_panel_and_keeps_query() -> void:
	var page := _build()
	var input := _open_panel(page)
	if input != null:
		_type(input, "水獭")
	assert_not_null(page.find_child("CodexSearchPanel", true, false))
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	assert_null(page.find_child("CodexSearchPanel", true, false), "切 tab 收起搜索条")
	assert_eq(_screen(page).current_tab(), "items")
	_search_btn(page).pressed.emit()
	assert_not_null(
		page.find_child("CodexSearchPanel", true, false), "非棋子分段点搜索钮也能弹面板（codex-search-all-tabs）"
	)
	(page.find_child("BtnTab_units", true, false) as Button).pressed.emit()
	assert_eq(_screen(page).unit_search(), "水獭", "来回切 tab 保留搜索词")
	assert_eq(_count_named(page, "UnitCard_"), 1, "回棋子分段仍是搜索后结果")


func test_en_us_placeholder_and_empty_state_have_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	var page := _build()
	var input := _open_panel(page)
	assert_not_null(input)
	if input == null:
		return
	assert_false(_has_cjk(input.placeholder_text), "en_US 占位无中文")
	var clear_btn := page.find_child("CodexSearchClear", true, false) as Button
	if clear_btn != null:
		assert_false(_has_cjk(clear_btn.text), "en_US 清除钮无中文")
	_type(input, "OTTER")
	assert_eq(_count_named(page, "UnitCard_"), 1, "en_US 按英文名搜到 1 只")
	assert_not_null(page.find_child("UnitCard_otter_towel", true, false))
	_type(input, "水獭")
	assert_eq(_count_named(page, "UnitCard_"), 1, "en_US 仍可按原始中文名搜")
	_type(input, "zzzz")
	var title := page.find_child("CodexEmptyTitle", true, false) as Label
	var hint := page.find_child("CodexEmptyHint", true, false) as Label
	assert_not_null(title)
	assert_not_null(hint)
	if title != null:
		assert_false(_has_cjk(title.text), "en_US 空态标题无中文: %s" % title.text)
	if hint != null:
		assert_false(_has_cjk(hint.text), "en_US 空态提示无中文: %s" % hint.text)
