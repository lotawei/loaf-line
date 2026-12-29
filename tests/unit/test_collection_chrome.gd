extends GutTest

## collection-chrome-extract：collection_screen.gd 的头部 / 分段标签 / 滚动 / 底部 tab / 旧返回键
## 构建块拆到 view/collection_chrome.gd 后的行为契约。
## 只验证原样搬迁（节点名 / 坐标 / 文案 / 配色 / 信号接线 / 薄委托同源 / 源码红线）。

const HOST_SRC := "res://view/collection_screen.gd"
const HELPER_SRC := "res://view/collection_chrome.gd"
const CARDS_SRC := "res://view/collection_cards.gd"

var _rec: Dictionary = {}
var _screen_ref: CollectionScreen


func before_each() -> void:
	_rec = {}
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
		"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1,
	}
	_screen_ref = CollectionScreen.new()
	var root := _screen_ref.build(host, hooks)
	root.visible = true
	return root


func test_header_tabs_scroll_and_legacy_back_baseline() -> void:
	var page := _build()
	var header := page.find_child("CollectionHeader", true, false) as Control
	assert_not_null(header, "Header 节点存在")
	assert_eq(header.position, CollectionChrome.HEADER_POS, "Header 位置同源")
	assert_eq(header.size, CollectionChrome.HEADER_SIZE, "Header 尺寸同源")
	assert_eq(header.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var title := header.find_child("CollectionTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, I18n.t("collection.title"))
	assert_eq(title.position, Vector2(0, 0))
	assert_eq(title.size.x, 440.0)
	assert_eq(title.get_theme_font_size("font_size"), 56)
	assert_eq(title.get_theme_color("font_color"), UiArt.COL_INK)
	var subtitle := header.find_child("CollectionSubtitle", true, false) as Label
	assert_not_null(subtitle)
	assert_eq(
		subtitle.text, I18n.t("collection.subtitle", {"total": 24, "collected": 0, "star3": 0})
	)
	assert_eq(subtitle.position, Vector2(0, 68))
	assert_eq(subtitle.size.x, 500.0)
	var search := header.find_child("BtnCodexSearch", true, false) as Button
	var filter_btn := header.find_child("BtnCodexFilter", true, false) as Button
	assert_not_null(search)
	assert_not_null(filter_btn)
	assert_eq(search.tooltip_text, I18n.t("collection.search_tooltip"))
	assert_eq(filter_btn.tooltip_text, I18n.t("collection.filter_tooltip"))
	assert_eq(search.position, Vector2(536, 16), "搜索圆钮位置")
	assert_eq(filter_btn.position, Vector2(600, 16), "筛选圆钮位置")
	assert_eq(search.size, Vector2(64, 64), "圆钮 64×64")
	assert_eq(search.icon, UiIcons.texture("search", UiArt.COL_WOOD_DK), "搜索图标")
	assert_eq(filter_btn.icon, UiIcons.texture("filter", UiArt.COL_WOOD_DK), "筛选图标")
	var search_style := search.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(search_style)
	assert_eq(search_style.bg_color, UiArt.COL_PAPER_HI, "圆钮亮纸底")
	assert_eq(search_style.corner_radius_top_left, 32, "圆角 = 半径")
	assert_eq(search_style.border_width_left, 0, "圆钮无描边")
	assert_eq(scan_focus_bg(search), Color(0, 0, 0, 0), "focus 透明样式")

	## 分段标签条
	var tabs_bg := page.find_child("CollectionTabs", true, false) as Panel
	assert_not_null(tabs_bg)
	assert_eq(tabs_bg.position, CollectionChrome.TABS_POS)
	assert_eq(tabs_bg.size, CollectionChrome.TABS_SIZE)
	var tabs_style := tabs_bg.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(tabs_style)
	assert_eq(tabs_style.bg_color, Color(UiArt.COL_PAPER_MID, 0.6))
	assert_eq(tabs_style.corner_radius_top_left, 38)
	assert_eq(tabs_style.border_width_left, 0, "分段底无描边")
	var slot_w := (CollectionChrome.TABS_SIZE.x - 8.0) / 4.0
	for i in CollectionChrome.TABS.size():
		var tab_id := str(CollectionChrome.TABS[i])
		var btn := (
			tabs_bg.find_child(str(CollectionChrome.TAB_BUTTON_NAMES[tab_id]), true, false)
			as Button
		)
		assert_not_null(btn, "分段按钮 %s 存在" % tab_id)
		assert_eq(btn.position, Vector2(4.0 + slot_w * float(i), 4.0), "%s 位置" % tab_id)
		assert_eq(btn.size, Vector2(slot_w, CollectionChrome.TABS_SIZE.y - 8.0), "%s 尺寸" % tab_id)
		assert_eq(btn.get_theme_font_size("font_size"), 24)

	## 滚动区
	var scroll := page.find_child("CollectionScroll", true, false) as ScrollContainer
	assert_not_null(scroll)
	assert_eq(scroll.position, Vector2(0, CollectionChrome.SCROLL_TOP))
	assert_eq(scroll.size, Vector2(720, CollectionChrome.SCROLL_HEIGHT))
	var list := scroll.find_child("CollectionList", true, false) as VBoxContainer
	assert_not_null(list)
	assert_eq(list.name, "CollectionList")
	assert_eq(list.get_theme_constant("separation"), 0)

	## 底部 HomeTabBar 图鉴 active
	var bar := page.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar, "底部 tab bar 存在")
	assert_eq(bar.active_tab_id(), "collection", "图鉴 tab active")
	assert_not_null(bar.find_child("Tab_house", true, false), "四个 tab 齐")

	## 旧返回键：隐藏节点保留文案与 on_back 行为
	var back := page.find_child("BtnCollectionBack", true, false) as Button
	assert_not_null(back, "隐藏返回键仍存在")
	assert_false(back.visible)
	assert_eq(back.text, I18n.t("collection.back"))
	assert_eq(back.position, Vector2(0, 0))
	back.pressed.emit()
	assert_eq(int(_rec.get("back", 0)), 1, "点隐藏返回键走 hooks.on_back")


func scan_focus_bg(btn: Button) -> Color:
	var sb := btn.get_theme_stylebox("focus") as StyleBoxFlat
	return sb.bg_color if sb != null else Color(1, 0, 0, 1)


func test_tab_buttons_switch_select_tab_and_tab_active_meta() -> void:
	var page := _build({})
	var screen := _screen_ref
	assert_eq(screen.current_tab(), "units", "默认棋子页")
	var tabs_bg := page.find_child("CollectionTabs", true, false) as Panel
	assert_not_null(tabs_bg)
	var units_btn := tabs_bg.find_child("BtnTab_units", true, false) as Button
	var items_btn := tabs_bg.find_child("BtnTab_items", true, false) as Button
	assert_true(bool(units_btn.get_meta("tab_active", false)), "起始棋子 tab active")
	assert_false(bool(items_btn.get_meta("tab_active", true)), "起始饰品 tab 非 active")
	assert_eq(
		units_btn.text, I18n.t("collection.tab_fraction", {"label": "棋子", "n": 24, "total": 24})
	)
	## 每个分段按钮都接了 select_tab
	var scroll := page.find_child("CollectionScroll", true, false) as ScrollContainer
	assert_not_null(scroll)
	scroll.scroll_vertical = 320
	items_btn.pressed.emit()
	assert_eq(screen.current_tab(), "items", "点分段按钮切页")
	assert_eq(scroll.scroll_vertical, 0, "切页滚动归零")
	assert_true(bool(items_btn.get_meta("tab_active", false)), "饰品 tab active")
	assert_false(bool(units_btn.get_meta("tab_active", true)), "棋子 tab 置灰")
	var list := page.find_child("CollectionList", true, false) as VBoxContainer
	var cards := list.find_child("CollectionCards", true, false)
	assert_not_null(cards, "饰品页卡片列表重建")
	assert_true(cards.get_child_count() > 0, "饰品卡由 collection_cards.gd 构建")
	var habits_btn := tabs_bg.find_child("BtnTab_habits", true, false) as Button
	habits_btn.pressed.emit()
	assert_eq(screen.current_tab(), "habits")
	assert_true(bool(habits_btn.get_meta("tab_active", false)))
	var journal_btn := tabs_bg.find_child("BtnTab_journal", true, false) as Button
	journal_btn.pressed.emit()
	assert_eq(screen.current_tab(), "journal")
	assert_true(bool(journal_btn.get_meta("tab_active", false)))
	var journal_list := page.find_child("CollectionList", true, false) as VBoxContainer
	var journal_cards := journal_list.find_child("CollectionCards", true, false)
	assert_not_null(journal_cards, "手记页卡片列表重建")
	assert_eq(journal_cards.get_child_count(), UnlockTable.entries().size(), "空 meta 手记页 5 张卡全建")
	units_btn.pressed.emit()
	assert_eq(screen.current_tab(), "units")
	assert_not_null(list.find_child("CodexUnitsPage", true, false), "回到棋子页走 CodexUnitsView")


func test_helper_direct_build_matches_host_layout_and_no_borders() -> void:
	## helper 可直接对裸宿主调用（不依赖 build() 的其它步骤），布局与宿主页面同源；卡片/圆钮全无描边。
	var direct := CollectionScreen.new()
	direct._content = Control.new()
	direct._content.name = "DirectContent"
	add_child_autofree(direct._content)
	CollectionChrome.build_header(direct)
	CollectionChrome.build_tabs(direct)
	CollectionChrome.build_scroll(direct)
	CollectionChrome.build_legacy_back(direct)
	var header := direct._content.find_child("CollectionHeader", true, false) as Control
	assert_not_null(header, "helper 直调建 Header")
	assert_eq(header.position, CollectionChrome.HEADER_POS)
	assert_eq(header.size, CollectionChrome.HEADER_SIZE)
	assert_not_null(direct._content.find_child("BtnCodexSearch", true, false))
	assert_not_null(direct._content.find_child("BtnCodexFilter", true, false))
	assert_eq(direct._tab_buttons.size(), 4, "helper 直调填满 _tab_buttons")
	for tab_id in CollectionChrome.TABS:
		assert_true(direct._tab_buttons.has(tab_id), "%s 按钮入表" % tab_id)
		assert_eq(direct._tab_buttons[tab_id].name, str(CollectionChrome.TAB_BUTTON_NAMES[tab_id]))
	assert_eq(direct._scroll.position, Vector2(0, CollectionChrome.SCROLL_TOP))
	assert_eq(direct._scroll.size, Vector2(720, CollectionChrome.SCROLL_HEIGHT))
	assert_eq(direct._list.get_parent(), direct._scroll, "列表挂在滚动区")
	var page := _build()
	var host_header := page.find_child("CollectionHeader", true, false) as Control
	assert_eq(header.position, host_header.position, "helper 直调与宿主页面 Header 同位置")
	assert_eq(header.size, host_header.size, "helper 直调与宿主页面 Header 同尺寸")
	var tabs_bg := direct._content.find_child("CollectionTabs", true, false) as Control
	var host_tabs_bg := page.find_child("CollectionTabs", true, false) as Control
	assert_eq(tabs_bg.position, host_tabs_bg.position, "分段条位置同源")
	assert_eq(tabs_bg.size, host_tabs_bg.size, "分段条尺寸同源")
	## 无描边：Header 圆钮与分段按钮全部 StyleBox 边框宽 0
	for node in [direct._content.find_child("BtnCodexSearch", true, false)]:
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := (node as Button).get_theme_stylebox(state) as StyleBoxFlat
			if sb != null:
				assert_eq(sb.border_width_left, 0, "圆钮 %s 无描边" % state)
				assert_eq(sb.border_width_top, 0)
				assert_eq(sb.border_width_bottom, 0)
	## 每个分段按钮都只接一个 pressed 回调（切页走 select_tab）
	var btn_before := direct._tab_buttons["items"] as Button
	var before_connections := btn_before.pressed.get_connections().size()
	assert_eq(before_connections, 1, "分段按钮接一个 select_tab 回调")


func test_constants_alias_and_style_helpers_same_source() -> void:
	assert_eq(CollectionScreen.TABS, CollectionChrome.TABS)
	assert_eq(CollectionScreen.TABS, ["units", "items", "habits", "journal"])
	assert_eq(CollectionScreen.TAB_BUTTON_NAMES, CollectionChrome.TAB_BUTTON_NAMES)
	assert_eq(CollectionScreen.HEADER_POS, CollectionChrome.HEADER_POS)
	assert_eq(CollectionScreen.HEADER_POS, Vector2(28, 44))
	assert_eq(CollectionScreen.HEADER_SIZE, CollectionChrome.HEADER_SIZE)
	assert_eq(CollectionScreen.HEADER_SIZE, Vector2(664, 96))
	assert_eq(CollectionScreen.HEADER_BUTTON_SIZE, CollectionChrome.HEADER_BUTTON_SIZE)
	assert_eq(CollectionScreen.HEADER_BUTTON_SIZE, 64.0)
	assert_eq(CollectionScreen.TABS_POS, CollectionChrome.TABS_POS)
	assert_eq(CollectionScreen.TABS_POS, Vector2(28, 158))
	assert_eq(CollectionScreen.TABS_SIZE, CollectionChrome.TABS_SIZE)
	assert_eq(CollectionScreen.TABS_SIZE, Vector2(664, 76))
	assert_eq(CollectionScreen.SCROLL_TOP, CollectionChrome.SCROLL_TOP)
	assert_eq(CollectionScreen.SCROLL_TOP, 246.0)
	assert_eq(CollectionScreen.SCROLL_HEIGHT, CollectionChrome.SCROLL_HEIGHT)
	assert_eq(CollectionScreen.SCROLL_HEIGHT, 1132.0)
	## 样式薄委托同源
	for radius in [0, 12, 34]:
		var a: StyleBoxFlat = CollectionScreen._flat(UiArt.COL_PAPER_HI, radius)
		var b: StyleBoxFlat = CollectionChrome.flat(UiArt.COL_PAPER_HI, radius)
		assert_eq(a.bg_color, b.bg_color)
		assert_eq(a.corner_radius_top_left, b.corner_radius_top_left, "圆角同源")
		assert_eq(a.border_width_left, 0, "无描边")
		var ta: StyleBoxFlat = CollectionScreen._transparent_style(radius)
		var tb: StyleBoxFlat = CollectionChrome.transparent_style(radius)
		assert_eq(ta.bg_color, tb.bg_color, "透明样式底色同源")
		assert_eq(ta.bg_color.a, 0.0)
		assert_eq(ta.corner_radius_top_right, tb.corner_radius_top_right)
	var shadowed: StyleBoxFlat = CollectionChrome.flat(
		UiArt.COL_PAPER_HI, 32, Color(UiArt.COL_SHADOW, 0.12), 12, Vector2(0, 4)
	)
	assert_eq(shadowed.shadow_size, 12, "阴影尺寸透传")
	assert_eq(shadowed.shadow_offset, Vector2(0, 4), "阴影偏移透传")
	assert_almost_eq(shadowed.shadow_color.a, 0.12, 0.001, "阴影颜色透传")
	var plain: StyleBoxFlat = CollectionChrome.flat(UiArt.COL_PAPER, 8)
	assert_eq(plain.shadow_size, 0, "无阴影参数不加阴影")
	assert_true(plain.anti_aliasing)


func test_thin_delegates_match_helper_and_source_contract() -> void:
	var page := _build()
	var screen := _screen_ref
	## 宿主 8 个同名薄委托全部在场（static 两个 + 实例六个）
	var host_header := page.find_child("CollectionHeader", true, false) as Control
	assert_not_null(host_header)
	## 再调一次薄委托不崩（重建子节点会重复挂，不崩即可；用 fresh host 测）
	var probe := CollectionScreen.new()
	probe._content = Control.new()
	probe._content.name = "ProbeContent"
	add_child_autofree(probe._content)
	probe._build_header()
	var probe_header := probe._content.find_child("CollectionHeader", true, false) as Control
	assert_not_null(probe_header, "_build_header 委托直出 Header")
	probe._build_tabs()
	assert_eq(
		probe._tab_buttons.size(), CollectionChrome.TABS.size(), "_build_tabs 委托填 _tab_buttons"
	)
	probe._build_scroll()
	assert_not_null(probe._scroll, "_build_scroll 委托写 _scroll")
	assert_not_null(probe._list, "_build_scroll 委托写 _list")
	probe._build_tab_bar()
	probe._build_legacy_back()
	assert_not_null(
		probe._content.find_child("BtnCollectionBack", true, false), "_build_legacy_back 委托"
	)
	var probe_box := Control.new()
	add_child_autofree(probe_box)
	probe._build_header_round_button(
		probe_box, "ProbeRound", "search", "collection.search_tooltip", 10.0
	)
	assert_not_null(probe_box.find_child("ProbeRound", true, false), "round button 委托直出")
	assert_eq(screen.current_tab(), "units")

	## 源码契约：薄委托逐条 + helper 全 static + 不反向引用 + 行数上限 + 卡片仍在 collection_cards.gd
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	for call in [
		"return CollectionChrome.flat(fill, radius, shadow_color, shadow_size, shadow_offset)",
		"return CollectionChrome.transparent_style(radius)",
		"CollectionChrome.build_header(self)",
		"CollectionChrome.build_header_round_button(header, node_name, icon_name, tooltip_key, x)",
		"CollectionChrome.build_tabs(self)",
		"CollectionChrome.build_scroll(self)",
		"CollectionChrome.build_tab_bar(self)",
		"CollectionChrome.build_legacy_back(self)",
	]:
		assert_true(host_src.contains(call), "宿主薄委托缺失：%s" % call)
	for call in [
		"CollectionChrome.build_header(self)",
		"CollectionChrome.build_tabs(self)",
		"CollectionChrome.build_scroll(self)",
		"CollectionChrome.build_tab_bar(self)",
		"CollectionChrome.build_legacy_back(self)",
	]:
		assert_eq(host_src.count(call), 1, "薄委托只出现一次：%s" % call)
	assert_true(
		host_src.contains("CollectionCards.make_item_card(self, item_id)"), "卡片构建仍走 CollectionCards"
	)
	assert_true(host_src.contains("CollectionCards.make_habit_card(self, habit_id)"))
	assert_true(host_src.contains("CollectionCards.make_journal_card(self, entry)"))
	assert_true(FileAccess.get_file_as_string(CARDS_SRC).contains("class_name CollectionCards"))
	assert_true(helper_src.contains("class_name CollectionChrome"), "helper 声明 class_name")
	assert_false(helper_src.contains("CollectionScreen"), "helper 不反向引用宿主 class_name")
	assert_false(helper_src.contains("extends CollectionScreen"))
	for raw in helper_src.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("func "):
			assert_true(false, "helper 含非 static 函数：%s" % line)
		assert_false(line.begins_with("class "), "helper 不声明内部类")
	var host_lines := _count_lines(host_src)
	var helper_lines := _count_lines(helper_src)
	assert_true(host_lines <= 340, "collection_screen.gd ≤340 行（实际 %d）" % host_lines)
	assert_true(helper_lines <= 200, "collection_chrome.gd ≤200 行（实际 %d）" % helper_lines)


func _count_lines(src: String) -> int:
	var lines := src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	return lines.size()
