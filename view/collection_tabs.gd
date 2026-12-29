class_name CollectionTabs
extends RefCounted

## 图鉴页分段 tab 块（刷新 / 文案 / 计数），从 view/collection_screen.gd 原样迁出，
## 节点名 / tab_active meta / 文案 key / 配色粗体选中纸底样式逐字不变。
## 全 static：host 为 view/collection_screen.gd 的实例，动态读 host._tab_buttons /
## host._current_tab / host._meta / host._items / host._catalog；不反向引用宿主类。

const TAB_RADIUS := 34
const TAB_FRACTION_KEY := "collection.tab_fraction"
const TAB_JOURNAL_COUNT_KEY := "collection.tab_journal_count"


static func refresh_tabs(host) -> void:
	for tab_id in CollectionChrome.TABS:
		var btn: Button = host._tab_buttons.get(tab_id, null)
		if btn == null:
			continue
		var active: bool = str(tab_id) == str(host._current_tab)
		btn.text = tab_text(host, str(tab_id))
		btn.set_meta("tab_active", active)
		var color := UiArt.COL_INK if active else UiArt.COL_WOOD_DK
		for color_key in [
			"font_color", "font_hover_color", "font_pressed_color", "font_focus_color"
		]:
			btn.add_theme_color_override(color_key, color)
		btn.add_theme_font_override(
			"font", HomeTabBar.bold_font() if active else HomeTabBar.regular_font()
		)
		if active:
			var active_style := CollectionChrome.flat(
				UiArt.COL_PAPER_HI, TAB_RADIUS, Color(UiArt.COL_SHADOW, 0.12), 10, Vector2(0, 3)
			)
			btn.add_theme_stylebox_override("normal", active_style)
			btn.add_theme_stylebox_override("hover", active_style)
			btn.add_theme_stylebox_override(
				"pressed", CollectionChrome.flat(UiArt.COL_PAPER_HI, TAB_RADIUS)
			)
		else:
			btn.add_theme_stylebox_override(
				"normal", CollectionChrome.transparent_style(TAB_RADIUS)
			)
			btn.add_theme_stylebox_override(
				"hover", CollectionChrome.flat(Color(UiArt.COL_PAPER_HI, 0.35), TAB_RADIUS)
			)
			btn.add_theme_stylebox_override(
				"pressed", CollectionChrome.transparent_style(TAB_RADIUS)
			)
		btn.add_theme_stylebox_override("focus", CollectionChrome.transparent_style(TAB_RADIUS))


static func tab_label(tab: String) -> String:
	## 标签文案走 i18n 表（collection.tab_units|items|habits|journal）。
	var key := "collection.tab_%s" % tab
	return I18n.t(key) if I18n.has(key) else tab


static func tab_text(host, tab: String) -> String:
	## 手记标签显示「已解锁/总数」；其余标签显示「条目/总数」（设计稿 fraction 格式）。
	if tab == "journal":
		return (
			I18n
			. t(
				TAB_JOURNAL_COUNT_KEY,
				{
					"label": tab_label(tab),
					"unlocked": UnlockTable.unlocked_count(host._meta),
					"total": UnlockTable.entries().size(),
				}
			)
		)
	return (
		I18n
		. t(
			TAB_FRACTION_KEY,
			{
				"label": tab_label(tab),
				"n": tab_count(host, tab),
				"total": tab_total(host, tab),
			}
		)
	)


static func tab_count(host, tab: String) -> int:
	match tab:
		"units":
			return RosterCatalog.pool_ids("pool_24").size()
		"items":
			return CodexCollection.item_collected_count(host._meta)
		"habits":
			return host._catalog.habit_ids().size()
		"journal":
			return UnlockTable.entries().size()
	return 0


static func tab_total(host, tab: String) -> int:
	if tab == "items":
		return CodexCollection.item_total()
	return tab_count(host, tab)
