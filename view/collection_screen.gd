class_name CollectionScreen
extends RefCounted

## 图鉴页组件（collection 路由；设计稿 docs/design/ui-redesign/home-codex-redesign.md §3）：Header 56 + 搜索/筛选圆钮
## + 分段四页（CodexUnitsView 轮播/详情/图鉴墙/网格；饰品/羁绊/手记读 data 与 hooks.meta）+ HomeTabBar；块在 collection_chrome/tabs/cards，只读不写存档。
const TABS := CollectionChrome.TABS
const TAB_BUTTON_NAMES := CollectionChrome.TAB_BUTTON_NAMES
const HEADER_POS := CollectionChrome.HEADER_POS
const HEADER_SIZE := CollectionChrome.HEADER_SIZE
const HEADER_BUTTON_SIZE := CollectionChrome.HEADER_BUTTON_SIZE
const TABS_POS := CollectionChrome.TABS_POS
const TABS_SIZE := CollectionChrome.TABS_SIZE
const SCROLL_TOP := CollectionChrome.SCROLL_TOP
const SCROLL_HEIGHT := CollectionChrome.SCROLL_HEIGHT
const TAB_RADIUS := CollectionTabs.TAB_RADIUS
const TAB_FRACTION_KEY := CollectionTabs.TAB_FRACTION_KEY
const TAB_JOURNAL_COUNT_KEY := CollectionTabs.TAB_JOURNAL_COUNT_KEY

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
var _scroll: ScrollContainer
var _list: VBoxContainer
var _tab_buttons: Dictionary = {}
var _current_tab: String = "units"
var _hooks: Dictionary = {}
var _meta: Dictionary = {}
var _catalog: UnitCatalog
var _items: ItemCatalog
var _units_view: CodexUnitsView
var _skill_panel: SkillInfoPanel
var _unit_filter: String = ""
var _filter_panel: Control
var _unit_search: String = ""
var _search_panel: Control


func build(parent: Control, hooks: Dictionary = {}) -> Control:
	_hooks = hooks
	_current_tab = "units"
	var raw_meta: Variant = hooks.get("meta", {})
	_meta = raw_meta if typeof(raw_meta) == TYPE_DICTIONARY else {}
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_items = ItemCatalog.new()
	_items.load_all()
	_root = Control.new()
	_root.name = "CollectionScreen"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	parent.add_child(_root)
	_root.add_child(UiArt.make_background())
	_canvas = LogicalCanvas.new()
	_canvas.name = "CollectionCanvas"
	_root.add_child(_canvas)
	_canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := _root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_insets):
		vp.size_changed.connect(_apply_safe_insets)
	_content = Control.new()
	_content.name = "CollectionContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_content)
	_build_header()
	CodexFilter.wire_button(self)
	CodexSearch.wire_button(self)
	CodexFilter.refresh_button(self)
	CodexSearch.refresh_button(self)
	_build_tabs()
	_build_scroll()
	_build_tab_bar()
	_build_legacy_back()
	_skill_panel = SkillInfoPanel.new()
	_skill_panel.name = "CodexSkillInfo"
	_content.add_child(_skill_panel)
	_refresh_tabs()
	_rebuild_list()
	UiMotionAnimator.attach_rise(_content)
	return _root


func current_tab() -> String:
	return _current_tab


func unit_filter() -> String:
	return _unit_filter


func unit_search() -> String:
	return _unit_search


func select_tab(tab: String) -> void:
	if not TABS.has(tab):
		return
	if tab == _current_tab and not _list.get_children().is_empty():
		return
	_current_tab = tab
	CodexFilter.close_panel(self)
	CodexSearch.close_panel(self)
	_scroll.scroll_vertical = 0
	_refresh_tabs()
	_rebuild_list()


func apply_safe_insets(insets: Dictionary) -> void:
	if _canvas != null:
		_canvas.set_safe_insets(insets)


func _apply_safe_insets() -> void:
	apply_safe_insets(DisplayLayout.current_insets())


static func _flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	return CollectionChrome.flat(fill, radius, shadow_color, shadow_size, shadow_offset)


static func _transparent_style(radius: int) -> StyleBoxFlat:
	return CollectionChrome.transparent_style(radius)


func _build_header() -> void:
	CollectionChrome.build_header(self)


func _build_header_round_button(
	header: Control, node_name: String, icon_name: String, tooltip_key: String, x: float
) -> void:
	CollectionChrome.build_header_round_button(header, node_name, icon_name, tooltip_key, x)


func _build_tabs() -> void:
	CollectionChrome.build_tabs(self)


func _build_scroll() -> void:
	CollectionChrome.build_scroll(self)


func _build_tab_bar() -> void:
	CollectionChrome.build_tab_bar(self)


func _build_legacy_back() -> void:
	CollectionChrome.build_legacy_back(self)


func _on_back_hook() -> void:
	if _hooks.has("on_back"):
		_hooks["on_back"].call()


func _show_all_units() -> void:
	if _units_view != null:
		_scroll.scroll_vertical = _units_view.grid_scroll_target()


func _jump_to_grid_unit(unit_id: String) -> void:
	var subset := CodexSearch.filter_ids(
		CodexFilter.filtered_ids(_catalog, _unit_filter), _catalog, _unit_search
	)
	var idx := subset.find(unit_id)
	if idx < 0 or _units_view == null:
		return
	_units_view.select_index(idx)
	_scroll.scroll_vertical = 0


func _open_skill_detail(unit_id: String) -> void:
	if _skill_panel == null or _skill_panel.get_card() == null:
		return
	var model := SkillInfoCopy.build(_catalog, unit_id, 1, {})
	if model.is_empty():
		return
	_skill_panel.show_model(model, "readonly", UnitSprites.load_idle_texture(unit_id))


func _refresh_tabs() -> void:
	CollectionTabs.refresh_tabs(self)


static func tab_label(tab: String) -> String:
	return CollectionTabs.tab_label(tab)


func _tab_text(tab: String) -> String:
	return CollectionTabs.tab_text(self, tab)


func _tab_count(tab: String) -> int:
	return CollectionTabs.tab_count(self, tab)


func _tab_total(tab: String) -> int:
	return CollectionTabs.tab_total(self, tab)


func _rebuild_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_units_view = null
	if _current_tab == "units":
		_units_view = CodexUnitsView.new()
		var subset := CodexSearch.filter_ids(
			CodexFilter.filtered_ids(_catalog, _unit_filter), _catalog, _unit_search
		)
		_units_view.build(
			_list,
			_catalog,
			{
				"on_skill_detail": func(unit_id: String) -> void: _open_skill_detail(unit_id),
				"on_show_all": func() -> void: _show_all_units(),
				"on_grid_card_pressed": func(unit_id: String) -> void: _jump_to_grid_unit(unit_id),
				"seen_units": CodexCollection.seen_ids(_meta),
				"star3_units": CodexCollection.star3_ids(_meta),
				"unit_ids": subset,
			}
		)
		return
	var margin := MarginContainer.new()
	margin.name = "CollectionCardsMargin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 28)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 32)
	_list.add_child(margin)
	var cards := VBoxContainer.new()
	cards.name = "CollectionCards"
	cards.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	margin.add_child(cards)
	match _current_tab:
		"items", "habits", "journal":
			CollectionCards.populate_list(self, cards)


func _make_journal_card(entry: Dictionary) -> Control:
	return CollectionCards.make_journal_card(self, entry)


func _make_item_card(item_id: String) -> Control:
	return CollectionCards.make_item_card(self, item_id)


func _body_label(node_name: String) -> Label:
	return CollectionCards.body_label(node_name)


func _make_habit_card(habit_id: String) -> Control:
	return CollectionCards.make_habit_card(self, habit_id)
