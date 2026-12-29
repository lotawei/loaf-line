extends GutTest

## collection-list-extract：collection_screen.gd 的列表重建块（清 _list 子节点 + 棋子分段
## CodexUnitsView.build + 非棋子分段 CollectionCardsMargin/CollectionCards + populate_list）
## 原样迁到 view/collection_list.gd 后的行为契约。只验证原样搬迁：节点名 / hooks 接线 /
## 过滤搜索子集 / 薄委托同源 / 源码红线。

const HOST_SRC := "res://view/collection_screen.gd"
const HELPER_SRC := "res://view/collection_list.gd"

var _screen_ref: CollectionScreen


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
	_screen_ref = CollectionScreen.new()
	var root := _screen_ref.build(host, {"meta": meta})
	root.visible = true
	return root


func _bare_host(meta: Dictionary = {}) -> CollectionScreen:
	var host := CollectionScreen.new()
	host._catalog = UnitCatalog.new()
	host._catalog.load_all()
	host._items = ItemCatalog.new()
	host._items.load_all()
	host._meta = meta
	host._list = VBoxContainer.new()
	add_child_autofree(host._list)
	host._unit_filter = ""
	host._unit_search = ""
	return host


func test_rebuild_units_builds_codex_view_with_hooks() -> void:
	var pool := RosterCatalog.pool_ids("pool_24")
	var seen_raw := [str(pool[0]), str(pool[1])]
	var star3_raw := [str(pool[2])]
	var page := _build({"seen_units": seen_raw, "star3_units": star3_raw})
	var screen := _screen_ref
	assert_not_null(screen._units_view, "units 分段建 CodexUnitsView")
	assert_not_null(page.find_child("CodexUnitsPage", true, false), "CodexUnitsPage 在 _list 里")
	assert_eq(screen._units_view._ids.size(), 24, "无筛选搜索时传全部 24 只")
	assert_eq(screen._units_view._ids, pool)
	assert_eq(
		screen._units_view._seen,
		CodexCollection.seen_ids(screen._meta),
		"seen_units 走 CodexCollection"
	)
	assert_eq(
		screen._units_view._star3,
		CodexCollection.star3_ids(screen._meta),
		"star3_units 走 CodexCollection"
	)
	for key in ["on_skill_detail", "on_show_all", "on_grid_card_pressed"]:
		assert_true(screen._units_view._hooks.has(key), "hooks 含 %s" % key)
		assert_true(screen._units_view._hooks[key] is Callable, "hooks[%s] 是 Callable" % key)
	assert_true(screen._units_view._hooks.has("seen_units"), "hooks 含 seen_units")
	assert_true(screen._units_view._hooks.has("star3_units"), "hooks 含 star3_units")
	assert_true(screen._units_view._hooks.has("unit_ids"), "hooks 含 unit_ids")


func test_rebuild_units_respects_search_subset_and_empty_state() -> void:
	var page := _build()
	var screen := _screen_ref
	screen._unit_search = "水獭"
	screen._rebuild_list()
	var expected := CodexSearch.filter_ids(
		CodexFilter.filtered_ids(screen._catalog, screen._unit_filter),
		screen._catalog,
		screen._unit_search
	)
	assert_true(expected.size() > 0 and expected.size() < 24, "搜索命中是真子集")
	assert_eq(screen._units_view._ids, expected, "搜索子集原样传入 hooks.unit_ids")
	screen._unit_search = "zzz_no_such_unit_zzz"
	screen._rebuild_list()
	assert_eq(screen._units_view._ids.size(), 0, "无命中传空集不回落全部")
	assert_not_null(page.find_child("CodexEmpty", true, false), "空集走 CodexEmpty 空态")
	screen._unit_search = ""
	screen._unit_filter = "rare"
	screen._rebuild_list()
	var rare := CodexFilter.filtered_ids(screen._catalog, "rare")
	assert_eq(screen._units_view._ids, rare, "稀有度筛选子集传入 hooks.unit_ids")
	assert_eq(rare.size(), 4, "rare 4 只")


func test_non_units_tabs_build_cards_margin_and_cards() -> void:
	var page := _build({"runs_cleared": 2})
	var screen := _screen_ref
	for tab in ["items", "habits", "journal"]:
		screen.select_tab(tab)
		assert_true(screen._units_view == null, "%s 分段不建 CodexUnitsView" % tab)
		assert_eq(screen._list.get_child_count(), 1, "%s 分段 _list 只挂一个 margin" % tab)
		var margin := page.find_child("CollectionCardsMargin", true, false) as MarginContainer
		assert_not_null(margin, "%s 分段建 CollectionCardsMargin" % tab)
		for side in ["left", "right"]:
			assert_eq(margin.get_theme_constant("margin_%s" % side), 28, "margin_%s 28" % side)
		assert_eq(margin.get_theme_constant("margin_top"), 4, "margin_top 4")
		assert_eq(margin.get_theme_constant("margin_bottom"), 32, "margin_bottom 32")
		assert_eq(margin.size_flags_horizontal, Control.SIZE_EXPAND_FILL, "margin 横向填满")
		var cards := margin.find_child("CollectionCards", true, false) as VBoxContainer
		assert_not_null(cards, "%s 分段建 CollectionCards" % tab)
		assert_eq(
			cards.get_theme_constant("separation"),
			UiThemeConfig.spacing("md"),
			"cards 间距 spacing(md)"
		)
		assert_true(cards.get_child_count() > 0, "%s 分段 populate_list 有内容" % tab)


func test_rebuild_replaces_previous_children() -> void:
	var page := _build()
	var screen := _screen_ref
	screen.select_tab("items")
	var first_margin := page.find_child("CollectionCardsMargin", true, false)
	assert_not_null(first_margin)
	screen.select_tab("habits")
	assert_eq(screen._list.get_child_count(), 1, "重建前清掉旧子节点")
	var second_margin := page.find_child("CollectionCardsMargin", true, false)
	assert_not_null(second_margin)
	assert_true(second_margin != first_margin, "第二次建全新 margin 实例")
	screen.select_tab("units")
	assert_eq(screen._list.get_child_count(), 1, "切回棋子分段同样只剩一个 CodexUnitsView 页")
	assert_not_null(screen._units_view)
	assert_eq(page.find_child("CollectionCardsMargin", true, false), null, "旧 margin 已摘掉")
	screen.select_tab("items")
	screen.select_tab("units")
	assert_eq(screen._list.get_child_count(), 1, "反复切页不留残页")


func test_thin_delegate_same_as_helper() -> void:
	var a := _bare_host({})
	a._current_tab = "items"
	a._rebuild_list()
	var via_host := a._list.find_child("CollectionCardsMargin", true, false)
	assert_not_null(via_host, "_rebuild_list 薄委托建 margin")
	assert_not_null(a._list.find_child("CollectionCards", true, false), "薄委托建 cards")

	var b := _bare_host({})
	b._current_tab = "items"
	CollectionList.rebuild_list(b)
	var via_helper := b._list.find_child("CollectionCardsMargin", true, false)
	assert_not_null(via_helper, "helper 直调建 margin")
	assert_eq(via_helper.name, via_host.name)
	assert_eq(
		(via_helper.find_child("CollectionCards", true, false) as VBoxContainer).get_child_count(),
		(a._list.find_child("CollectionCards", true, false) as VBoxContainer).get_child_count(),
		"helper 直调与宿主薄委托产出一致"
	)

	var c := _bare_host({})
	c._current_tab = "units"
	CollectionList.rebuild_list(c)
	assert_not_null(c._units_view, "helper 直调 units 分段建视图")
	assert_eq(c._units_view._ids.size(), 24)

	var d := _bare_host({})
	d._current_tab = "items"
	CollectionList.margin_cards(d)
	assert_not_null(d._list.find_child("CollectionCards", true, false), "margin_cards 可单独调用")

	var e := _bare_host({})
	e._current_tab = "unknown_tab"
	CollectionList.rebuild_list(e)
	var margin := e._list.find_child("CollectionCardsMargin", true, false)
	assert_not_null(margin, "未知分段仍建空 margin（与原 match 无分支一致）")
	assert_eq(
		(margin.find_child("CollectionCards", true, false) as VBoxContainer).get_child_count(),
		0,
		"未知分段不 populate"
	)

	var f := _bare_host({})
	f._current_tab = "journal"
	f._units_view = null
	CollectionList.rebuild_list(f)
	assert_eq(f._list.get_child_count(), 1, "空手记表元数据降级不崩")


func test_source_contract_helper_static_and_line_budgets() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name CollectionList"), "helper 声明 class_name")
	assert_false(helper_src.contains("CollectionScreen"), "helper 不反向引用宿主 class_name")
	assert_false(helper_src.contains("extends CollectionScreen"))
	for fn in [
		"static func rebuild_list(host) -> void:",
		"static func margin_cards(host) -> void:",
	]:
		assert_true(helper_src.contains(fn), "helper 缺少：%s" % fn)
	for raw in helper_src.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("func "):
			assert_true(false, "helper 含非 static 函数：%s" % line)
		assert_false(line.begins_with("class "), "helper 不声明内部类")
	## 宿主薄委托一行委托 + 主实现已迁出
	assert_eq(host_src.count("CollectionList.rebuild_list(self)"), 1, "宿主薄委托只出现一次")
	for moved in [
		"CodexUnitsView.new()",
		"CollectionCardsMargin",
		"CollectionCards.populate_list(self, cards)",
		"CodexUnitsView.build",
	]:
		assert_false(host_src.contains(moved), "主实现已迁出宿主：%s" % moved)
	## 行数红线
	var host_lines := _count_lines(host_src)
	var helper_lines := _count_lines(helper_src)
	assert_true(host_lines <= 225, "collection_screen.gd ≤225 行（实际 %d）" % host_lines)
	assert_true(helper_lines <= 70, "collection_list.gd ≤70 行（实际 %d）" % helper_lines)


func _count_lines(src: String) -> int:
	var lines := src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	return lines.size()
