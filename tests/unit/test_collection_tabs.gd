extends GutTest

## collection-tabs-extract：collection_screen.gd 的分段 tab 块（刷新 / 文案 / 计数）拆到
## view/collection_tabs.gd 后的行为契约。只验证原样搬迁：文案四分段与 journal 计数 /
## fraction 计数 / tab_active meta 与选中纸底样式 / 薄委托同源 / 源码红线。

const HOST_SRC := "res://view/collection_screen.gd"
const HELPER_SRC := "res://view/collection_tabs.gd"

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
	return host


func test_tab_label_four_tabs_and_fallback() -> void:
	assert_eq(CollectionTabs.tab_label("units"), "棋子")
	assert_eq(CollectionTabs.tab_label("items"), "饰品")
	assert_eq(CollectionTabs.tab_label("habits"), "羁绊")
	assert_eq(CollectionTabs.tab_label("journal"), "手记")
	for tab in ["units", "items", "habits", "journal"]:
		assert_eq(CollectionTabs.tab_label(tab), I18n.t("collection.tab_%s" % tab))
		assert_eq(CollectionScreen.tab_label(tab), CollectionTabs.tab_label(tab), "宿主 static 委托同源")
	assert_eq(CollectionTabs.tab_label("unknown_xyz"), "unknown_xyz", "缺 key 回退原样 tab")


func test_tab_count_and_total_for_each_tab() -> void:
	var host := _bare_host()
	assert_eq(CollectionTabs.tab_count(host, "units"), RosterCatalog.pool_ids("pool_24").size())
	assert_eq(CollectionTabs.tab_count(host, "units"), 24)
	assert_eq(CollectionTabs.tab_total(host, "units"), 24)
	## 饰品分段：count = 真实已收集（seen_items ∩ data/items 池），total = 池内 12 件
	assert_eq(CollectionTabs.tab_count(host, "items"), 0, "空 meta 饰品已收集 0")
	assert_eq(CollectionTabs.tab_total(host, "items"), 12, "饰品总数 12")
	host._meta = {"seen_items": ["bow", "not_an_item"]}
	assert_eq(CollectionTabs.tab_count(host, "items"), 1, "只计池内已遇见")
	assert_eq(CollectionTabs.tab_total(host, "items"), 12)
	assert_eq(CollectionTabs.tab_count(host, "habits"), host._catalog.habit_ids().size())
	assert_eq(CollectionTabs.tab_count(host, "habits"), 9)
	assert_eq(CollectionTabs.tab_count(host, "journal"), UnlockTable.entries().size())
	assert_eq(CollectionTabs.tab_count(host, "journal"), 5)
	assert_eq(CollectionTabs.tab_count(host, "nope"), 0, "未知分段计 0")
	for tab in ["units", "habits", "journal", "nope"]:
		assert_eq(
			CollectionTabs.tab_total(host, tab),
			CollectionTabs.tab_count(host, tab),
			"tab_total 与 tab_count 同源：%s" % tab
		)


func test_tab_text_fraction_and_journal_count() -> void:
	var host := _bare_host({"runs_cleared": 3})
	assert_eq(
		CollectionTabs.tab_text(host, "units"),
		I18n.t("collection.tab_fraction", {"label": "棋子", "n": 24, "total": 24})
	)
	assert_eq(
		CollectionTabs.tab_text(host, "items"),
		I18n.t("collection.tab_fraction", {"label": "饰品", "n": 0, "total": 12}),
		"饰品分段按真实已收集显示（空 meta 0/12）"
	)
	assert_eq(
		CollectionTabs.tab_text(host, "habits"),
		I18n.t("collection.tab_fraction", {"label": "羁绊", "n": 9, "total": 9})
	)
	var unlocked := UnlockTable.unlocked_count(host._meta)
	assert_true(unlocked > 0, "meta 有通关记录时手记解锁数 > 0")
	assert_eq(
		CollectionTabs.tab_text(host, "journal"),
		I18n.t(
			"collection.tab_journal_count",
			{"label": "手记", "unlocked": unlocked, "total": UnlockTable.entries().size()}
		)
	)
	var empty := _bare_host({})
	assert_eq(UnlockTable.unlocked_count(empty._meta), 0)
	assert_eq(
		CollectionTabs.tab_text(empty, "journal"),
		I18n.t(
			"collection.tab_journal_count",
			{"label": "手记", "unlocked": 0, "total": UnlockTable.entries().size()}
		),
		"空 meta 手记显示 0/5"
	)


func test_refresh_tabs_sets_text_active_meta_and_styles() -> void:
	var page := _build()
	var screen := _screen_ref
	var tabs_bg := page.find_child("CollectionTabs", true, false) as Panel
	assert_not_null(tabs_bg)
	var units_btn := tabs_bg.find_child("BtnTab_units", true, false) as Button
	var items_btn := tabs_bg.find_child("BtnTab_items", true, false) as Button
	assert_not_null(units_btn)
	assert_not_null(items_btn)
	assert_eq(units_btn.text, CollectionTabs.tab_text(screen, "units"), "active 文案分数格式")
	assert_true(bool(units_btn.get_meta("tab_active", false)), "起始棋子 tab active")
	for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		assert_eq(units_btn.get_theme_color(color_key), UiArt.COL_INK, "active 墨色：%s" % color_key)
	assert_eq(units_btn.get_theme_font("font"), HomeTabBar.bold_font(), "active 粗体")
	var on_style := units_btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(on_style)
	assert_eq(on_style.bg_color, UiArt.COL_PAPER_HI, "active 亮纸底")
	assert_eq(on_style.corner_radius_top_left, CollectionTabs.TAB_RADIUS, "圆角 34")
	assert_eq(on_style.shadow_size, 10, "选中纸底柔影 10")
	assert_eq(on_style.shadow_offset, Vector2(0, 3), "柔影偏移 (0,3)")
	assert_almost_eq(on_style.shadow_color.a, 0.12, 0.001, "柔影 alpha 0.12")
	assert_eq(on_style.border_width_left, 0, "选中纸底无描边")
	assert_eq(units_btn.get_theme_stylebox("hover"), on_style, "hover 同选中样式")
	var on_pressed := units_btn.get_theme_stylebox("pressed") as StyleBoxFlat
	assert_true(on_pressed != null)
	assert_eq(on_pressed.bg_color, UiArt.COL_PAPER_HI)
	assert_eq(on_pressed.shadow_size, 0, "pressed 无柔影")
	var on_focus := units_btn.get_theme_stylebox("focus") as StyleBoxFlat
	assert_eq(on_focus.bg_color.a, 0.0, "focus 透明")

	assert_false(bool(items_btn.get_meta("tab_active", true)), "起始饰品 tab 非 active")
	assert_eq(items_btn.text, CollectionTabs.tab_text(screen, "items"))
	assert_eq(items_btn.get_theme_color("font_color"), UiArt.COL_WOOD_DK, "inactive 木色")
	assert_eq(items_btn.get_theme_font("font"), HomeTabBar.regular_font(), "inactive 常规体")
	var off_style := items_btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(off_style.bg_color.a, 0.0, "inactive 透明底")
	assert_eq(off_style.corner_radius_top_left, CollectionTabs.TAB_RADIUS)
	var off_hover := items_btn.get_theme_stylebox("hover") as StyleBoxFlat
	assert_eq(off_hover.bg_color, Color(UiArt.COL_PAPER_HI, 0.35), "inactive hover 淡纸底")
	assert_eq(off_hover.border_width_left, 0, "inactive hover 无描边")
	var off_focus := items_btn.get_theme_stylebox("focus") as StyleBoxFlat
	assert_eq(off_focus.bg_color.a, 0.0)

	## 切页后 tab_active / 文案 / 样式翻转
	items_btn.pressed.emit()
	assert_true(bool(items_btn.get_meta("tab_active", false)))
	assert_false(bool(units_btn.get_meta("tab_active", true)))
	assert_eq(items_btn.get_theme_font("font"), HomeTabBar.bold_font())
	assert_eq(items_btn.get_theme_color("font_color"), UiArt.COL_INK)
	assert_eq((items_btn.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, UiArt.COL_PAPER_HI)
	assert_eq((units_btn.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.a, 0.0)

	## helper 直调（不经过 select_tab）：改 _current_tab 后重刷
	screen._current_tab = "journal"
	CollectionTabs.refresh_tabs(screen)
	var journal_btn := tabs_bg.find_child("BtnTab_journal", true, false) as Button
	assert_true(bool(journal_btn.get_meta("tab_active", false)), "helper 直调切 journal active")
	assert_false(bool(items_btn.get_meta("tab_active", true)), "原 active 被置灰")
	assert_eq(journal_btn.text, CollectionTabs.tab_text(screen, "journal"))
	assert_eq(
		(journal_btn.get_theme_stylebox("normal") as StyleBoxFlat).bg_color, UiArt.COL_PAPER_HI
	)


func test_thin_delegates_and_const_aliases() -> void:
	var page := _build({"runs_cleared": 3})
	var screen := _screen_ref
	assert_eq(screen._tab_text("units"), CollectionTabs.tab_text(screen, "units"))
	assert_eq(screen._tab_text("journal"), CollectionTabs.tab_text(screen, "journal"))
	assert_eq(screen._tab_count("items"), CollectionTabs.tab_count(screen, "items"))
	assert_eq(screen._tab_total("habits"), CollectionTabs.tab_total(screen, "habits"))
	assert_eq(CollectionScreen.tab_label("journal"), CollectionTabs.tab_label("journal"))
	## _refresh_tabs 薄委托直调
	screen._current_tab = "habits"
	screen._refresh_tabs()
	var habits_btn := page.find_child("BtnTab_habits", true, false) as Button
	assert_true(bool(habits_btn.get_meta("tab_active", false)), "_refresh_tabs 委托重刷 active")
	assert_eq(habits_btn.text, CollectionTabs.tab_text(screen, "habits"))
	## 常量别名同源
	assert_eq(CollectionScreen.TAB_RADIUS, CollectionTabs.TAB_RADIUS)
	assert_eq(CollectionScreen.TAB_RADIUS, 34)
	assert_eq(CollectionScreen.TAB_FRACTION_KEY, CollectionTabs.TAB_FRACTION_KEY)
	assert_eq(CollectionScreen.TAB_FRACTION_KEY, "collection.tab_fraction")
	assert_eq(CollectionScreen.TAB_JOURNAL_COUNT_KEY, CollectionTabs.TAB_JOURNAL_COUNT_KEY)
	assert_eq(CollectionScreen.TAB_JOURNAL_COUNT_KEY, "collection.tab_journal_count")
	## 既有外壳常量别名仍在
	assert_eq(CollectionScreen.TABS, CollectionChrome.TABS)
	assert_eq(CollectionScreen.TAB_BUTTON_NAMES, CollectionChrome.TAB_BUTTON_NAMES)
	assert_eq(CollectionScreen.SCROLL_TOP, CollectionChrome.SCROLL_TOP)


func test_source_contract_helper_static_and_line_budgets() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name CollectionTabs"), "helper 声明 class_name")
	assert_false(helper_src.contains("CollectionScreen"), "helper 不反向引用宿主 class_name")
	assert_false(helper_src.contains("extends CollectionScreen"))
	for fn in [
		"static func refresh_tabs(host) -> void:",
		"static func tab_label(tab: String) -> String:",
		"static func tab_text(host, tab: String) -> String:",
		"static func tab_count(host, tab: String) -> int:",
		"static func tab_total(host, tab: String) -> int:",
	]:
		assert_true(helper_src.contains(fn), "helper 缺少：%s" % fn)
	for raw in helper_src.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("func "):
			assert_true(false, "helper 含非 static 函数：%s" % line)
		assert_false(line.begins_with("class "), "helper 不声明内部类")
	## 宿主薄委托逐条同源（各出现一次）
	for call in [
		"CollectionTabs.refresh_tabs(self)",
		"return CollectionTabs.tab_label(tab)",
		"return CollectionTabs.tab_text(self, tab)",
		"return CollectionTabs.tab_count(self, tab)",
		"return CollectionTabs.tab_total(self, tab)",
	]:
		assert_eq(host_src.count(call), 1, "宿主薄委托出现一次：%s" % call)
	## 主实现已迁出宿主：宿主不再含 tab 文案 / 计数实现
	assert_false(host_src.contains("collection.tab_fraction"), "fraction key 实现已在 helper")
	assert_false(host_src.contains("collection.tab_journal_count"), "journal key 实现已在 helper")
	assert_false(host_src.contains("RosterCatalog.pool_ids"), "units 计数实现已在 helper")
	assert_false(host_src.contains("UnlockTable.unlocked_count"), "journal 解锁数已在 helper")
	## 行数红线
	var host_lines := _count_lines(host_src)
	var helper_lines := _count_lines(helper_src)
	assert_true(host_lines <= 260, "collection_screen.gd ≤260 行（实际 %d）" % host_lines)
	assert_true(helper_lines <= 140, "collection_tabs.gd ≤140 行（实际 %d）" % helper_lines)


func _count_lines(src: String) -> int:
	var lines := src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	return lines.size()
