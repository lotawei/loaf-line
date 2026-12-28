class_name CodexSearch
extends RefCounted

## 图鉴搜索（设计稿 docs/design/ui-redesign/home-codex-redesign.md §3 Header 搜索钮真接；队列 `codex-search-all-tabs` 覆盖四个分段）。
## 点 Header 的 BtnCodexSearch 弹出/收起 `CodexSearchPanel`（纸卡弹层：LineEdit `CodexSearchInput`
## + 清除钮 `CodexSearchClear`）。输入即过滤：
## - 棋子分段：当前语言显示名（I18n.content_text units name）+ data/units 原始中文名 + unit_id +
##   拼音别名（data/ui/codex_search_aliases.json：全拼 / 首字母），与稀有度筛选（CodexFilter）AND 叠加；
##   无结果传显式空 unit_ids → CodexUnitsView 落 CodexEmpty 空态。
## - 饰品 / 羁绊 / 手记分段：`CodexSearchFilters.filter_item_ids / filter_habit_ids / filter_journal_entries`
##   （id + 当前语言 content_text 名字/效果/代价/说明/tier 文案），无命中 -> CollectionCards.search_empty_card 空态。
## query 跨分段共享（切 tab 收面板但保留搜索词，新分段继续按同一 query 过滤）。
## 全 static：host 为 CollectionScreen 实例，动态读写 host._content / host._current_tab /
## host._unit_search / host._search_panel 并调 host._rebuild_list；不反向引用 CollectionScreen。
## 只读表现层：不改 sim 规则、不写存档。

const PANEL_NAME := "CodexSearchPanel"
const INPUT_NAME := "CodexSearchInput"
const CLEAR_NAME := "CodexSearchClear"
const PANEL_POS := Vector2(28, 246)
const PANEL_SIZE := Vector2(664, 92)
const ROW_HEIGHT := 68.0
const CLEAR_WIDTH := 104.0
const FONT_SIZE := 22
const INPUT_RADIUS := 16
const CLEAR_RADIUS := 26
const PANEL_RADIUS := 18
const SCROLL_PUSH := 100.0
const ALIAS_PATH := "res://data/ui/codex_search_aliases.json"


static func normalize(query: Variant) -> String:
	return str(query).strip_edges().to_lower()


static func is_active(host) -> bool:
	return normalize(host._unit_search) != ""


static func is_panel_open(host) -> bool:
	var panel: Variant = host._search_panel
	return panel != null and is_instance_valid(panel)


static func close_panel(host) -> void:
	var panel: Variant = host._search_panel
	if panel != null and is_instance_valid(panel):
		## 先离树再 queue_free：立刻不可 find_child，也避免在输入框 text_changed 里释放其父节点。
		var parent: Node = panel.get_parent()
		if parent != null:
			parent.remove_child(panel)
		panel.queue_free()
	host._search_panel = null
	apply_scroll_push(host, false)


static func wire_button(host) -> void:
	## Header 搜索圆钮接线（BtnCodexSearch → toggle_panel）；按钮缺失安全跳过。
	var btn := host._content.find_child("BtnCodexSearch", true, false) as Button
	if btn != null:
		btn.pressed.connect(func() -> void: toggle_panel(host))


static func toggle_panel(host) -> void:
	## 任意分段点搜索钮都弹/收搜索条（query 跨分段共享，按当前分段过滤）。
	if is_panel_open(host):
		close_panel(host)
		return
	build_panel(host)


static func build_panel(host) -> void:
	close_panel(host)
	var panel := PanelContainer.new()
	panel.name = PANEL_NAME
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", UiArt.paper_style(PANEL_RADIUS, 0.98))
	host._content.add_child(panel)
	panel.position = PANEL_POS
	panel.size = PANEL_SIZE
	host._search_panel = panel
	## 弹层持久显示（边打边滤）：把滚动区下压 100px 避让，不遮轮播上沿；收起还原。
	apply_scroll_push(host, true)

	var margin := MarginContainer.new()
	margin.name = "CodexSearchMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 12)
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.name = "CodexSearchRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)

	row.add_child(make_input(host))
	row.add_child(make_clear_button(host))


static func apply_scroll_push(host, pushed: bool) -> void:
	var scroll: Variant = host._scroll
	if scroll == null or not is_instance_valid(scroll):
		return
	var push: float = SCROLL_PUSH if pushed else 0.0
	scroll.position = Vector2(scroll.position.x, CollectionChrome.SCROLL_TOP + push)
	scroll.size = Vector2(scroll.size.x, CollectionChrome.SCROLL_HEIGHT - push)


static func placeholder_for(tab: String) -> String:
	## 占位文案按分段：棋子分段含拼音 / 缩写（codex-pinyin-search）；其余分段用通用「搜索名字」。
	if tab == "units":
		return I18n.t("collection.search_placeholder")
	return I18n.t("collection.search_placeholder_plain")


static func make_input(host) -> LineEdit:
	var input := LineEdit.new()
	input.name = INPUT_NAME
	input.placeholder_text = placeholder_for(str(host._current_tab))
	input.text = str(host._unit_search)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	input.add_theme_font_size_override("font_size", FONT_SIZE)
	input.add_theme_color_override("font_color", UiArt.COL_INK)
	input.add_theme_color_override("font_placeholder_color", Color(UiArt.COL_INK, 0.45))
	input.add_theme_color_override("caret_color", UiArt.COL_ACCENT)
	input.add_theme_stylebox_override("normal", input_style(false))
	input.add_theme_stylebox_override("focus", input_style(true))
	input.add_theme_stylebox_override("read_only", input_style(false))
	input.text_changed.connect(func(text: String) -> void: on_text_changed(host, text))
	return input


static func input_style(focused: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_PAPER_HI if focused else Color(UiArt.COL_PAPER_MID, 0.55)
	sb.set_corner_radius_all(INPUT_RADIUS)
	sb.set_border_width_all(0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.anti_aliasing = true
	return sb


static func make_clear_button(host) -> Button:
	var btn := Button.new()
	btn.name = CLEAR_NAME
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = I18n.t("collection.search_clear")
	btn.custom_minimum_size = Vector2(CLEAR_WIDTH, ROW_HEIGHT)
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", UiArt.COL_INK)
	btn.add_theme_color_override("font_hover_color", UiArt.COL_INK)
	btn.add_theme_color_override("font_pressed_color", UiArt.COL_INK)
	btn.add_theme_color_override("font_focus_color", UiArt.COL_INK)
	var normal := chip_style()
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", chip_style(true))
	btn.add_theme_stylebox_override("pressed", chip_style(true))
	btn.add_theme_stylebox_override("focus", chip_style())
	btn.pressed.connect(func() -> void: clear_query(host))
	return btn


static func chip_style(selected: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_PAPER_HI if selected else Color(UiArt.COL_PAPER_MID, 0.55)
	sb.set_corner_radius_all(CLEAR_RADIUS)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	return sb


static func on_text_changed(host, text: String) -> void:
	## 输入即过滤（不关面板、不重建输入框）；同值不重建列表。
	set_query(host, text, false)


static func set_query(host, query: String, close_after: bool = false) -> void:
	var value := str(query)
	if close_after:
		close_panel(host)
	var changed := value != str(host._unit_search)
	host._unit_search = value
	if changed:
		refresh_button(host)
		host._rebuild_list()


static func clear_query(host) -> void:
	## 清除搜索：清 query、清输入框文本（保持面板开着）、恢复全部棋子。
	var input := find_input(host)
	if input != null:
		input.text = ""
	set_query(host, "", false)


static func find_input(host) -> LineEdit:
	var panel: Variant = host._search_panel
	if panel == null or not is_instance_valid(panel):
		return null
	return panel.find_child(INPUT_NAME, true, false) as LineEdit


static func aliases_in(table: Variant, unit_id: String) -> Array[String]:
	## 从别名表取某只棋子的别名（坏表 / 非数组 / 非字符串 / 空白项安全忽略，统一小写）。
	var out: Array[String] = []
	if typeof(table) != TYPE_DICTIONARY:
		return out
	var map: Variant = (table as Dictionary).get("aliases", {})
	if typeof(map) != TYPE_DICTIONARY:
		return out
	var raw: Variant = (map as Dictionary).get(unit_id, [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) != TYPE_STRING:
			continue
		var alias := str(entry).strip_edges().to_lower()
		if alias != "":
			out.append(alias)
	return out


static func aliases_for(unit_id: String) -> Array[String]:
	## 只读 data/ui/codex_search_aliases.json（经 GameAssets 缓存，缺文件返空不崩）。
	return aliases_in(GameAssets.json(ALIAS_PATH), unit_id)


static func matches(catalog: UnitCatalog, unit_id: String, query: String) -> bool:
	## 大小写不敏感子串：unit_id / data/units 原始中文名 / 当前语言显示名 / 拼音别名 任一命中即可。
	var q := normalize(query)
	if q == "":
		return true
	if unit_id.to_lower().contains(q):
		return true
	var def: Dictionary = catalog.get_unit(unit_id) if catalog != null else {}
	var raw_name := str(def.get("name", ""))
	if raw_name != "" and raw_name.to_lower().contains(q):
		return true
	var localized := I18n.content_text("units", unit_id, "name", raw_name)
	if localized.to_lower().contains(q):
		return true
	for alias in aliases_for(unit_id):
		if alias.contains(q):
			return true
	return false


static func filter_ids(ids: Array, catalog: UnitCatalog, query: String) -> Array[String]:
	## 按 query 过滤传入的棋子 id 列表（空 query 原样返回）；无命中返回空数组（由视图落空态）。
	var out: Array[String] = []
	var q := normalize(query)
	for raw_id in ids:
		var unit_id := str(raw_id)
		if q == "" or matches(catalog, unit_id, q):
			out.append(unit_id)
	return out


static func filter_item_ids(ids: Array, items: ItemCatalog, query: String) -> Array[String]:
	return CodexSearchFilters.filter_item_ids(ids, items, query)


static func filter_habit_ids(ids: Array, catalog: UnitCatalog, query: String) -> Array[String]:
	return CodexSearchFilters.filter_habit_ids(ids, catalog, query)


static func filter_journal_entries(entries: Array, query: String) -> Array:
	return CodexSearchFilters.filter_journal_entries(entries, query)


static func refresh_button(host) -> void:
	## 搜索生效：Header 搜索圆钮 meta search_active=true + 橙色图标；未生效恢复深木色。
	var btn := host._content.find_child("BtnCodexSearch", true, false) as Button
	if btn == null:
		return
	var active := is_active(host)
	btn.set_meta("search_active", active)
	btn.icon = UiIcons.texture("search", UiArt.COL_ACCENT if active else UiArt.COL_WOOD_DK)
