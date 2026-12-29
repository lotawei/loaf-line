class_name CollectionScreen
extends RefCounted

## 图鉴页组件（collection 路由页复用；设计稿 docs/design/ui-redesign/home-codex-redesign.md §3）：
## Header（图鉴 56 + 副标真实计数 + 搜索/筛选圆钮）+ 分段标签四页（棋子 / 饰品 / 羁绊 / 手记）
## + 滚动内容 + 底部 HomeTabBar（图鉴 active）。
## 棋子页：CodexUnitsView（2.5D 轮播 + 详情卡 + 图鉴墙 + 完整 24 只网格）；饰品：data/items/*.json 全量；
## 羁绊：data/habits/*.json 全量；手记：data/meta/unlocks.json 局外解锁彩蛋（判定读 hooks.meta 派生）。
## 只读数据 + 传入 hooks（on_back / meta），不读写存档；滚动条隐藏（无灰色条）。
## 「技能详情 ›」接已有 SkillInfoPanel（readonly）；文案全部走 i18n key。

## 外壳构建块已迁到 view/collection_chrome.gd（常量真值在 helper，宿主留别名）。
const TABS := CollectionChrome.TABS
const TAB_BUTTON_NAMES := CollectionChrome.TAB_BUTTON_NAMES
const HEADER_POS := CollectionChrome.HEADER_POS
const HEADER_SIZE := CollectionChrome.HEADER_SIZE
const HEADER_BUTTON_SIZE := CollectionChrome.HEADER_BUTTON_SIZE
const TABS_POS := CollectionChrome.TABS_POS
const TABS_SIZE := CollectionChrome.TABS_SIZE
const SCROLL_TOP := CollectionChrome.SCROLL_TOP
const SCROLL_HEIGHT := CollectionChrome.SCROLL_HEIGHT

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

	## 与选关 / 带队人页同一套安全区：逻辑画布 720×1560 整体缩进刘海 / 底部横条安全区内。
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
	## 切页入场：上浮 12px + 淡入 0.24s（参数读 motion.json → page_transition）。
	UiMotionAnimator.attach_rise(_content)
	return _root


func current_tab() -> String:
	return _current_tab


func unit_filter() -> String:
	## 当前棋子分段稀有度筛选（"" = 全部；取值见 CodexFilter.RARITIES）。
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
	if _canvas == null:
		return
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
	## 网格卡点击回跳：在当前筛选 / 搜索子集定位 index → 轮播选中 + 滚回顶部；未知 id 安全 no-op。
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
	for tab_id in TABS:
		var btn: Button = _tab_buttons.get(tab_id, null)
		if btn == null:
			continue
		var active := str(tab_id) == _current_tab
		btn.text = _tab_text(str(tab_id))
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
			var active_style := _flat(
				UiArt.COL_PAPER_HI, 34, Color(UiArt.COL_SHADOW, 0.12), 10, Vector2(0, 3)
			)
			btn.add_theme_stylebox_override("normal", active_style)
			btn.add_theme_stylebox_override("hover", active_style)
			btn.add_theme_stylebox_override("pressed", _flat(UiArt.COL_PAPER_HI, 34))
		else:
			btn.add_theme_stylebox_override("normal", _transparent_style(34))
			btn.add_theme_stylebox_override("hover", _flat(Color(UiArt.COL_PAPER_HI, 0.35), 34))
			btn.add_theme_stylebox_override("pressed", _transparent_style(34))
		btn.add_theme_stylebox_override("focus", _transparent_style(34))


static func tab_label(tab: String) -> String:
	## 标签文案走 i18n 表（collection.tab_units|items|habits|journal）。
	var key := "collection.tab_%s" % tab
	return I18n.t(key) if I18n.has(key) else tab


func _tab_text(tab: String) -> String:
	## 手记标签显示「已解锁/总数」；其余标签显示「条目/总数」（设计稿 fraction 格式）。
	if tab == "journal":
		return (
			I18n
			. t(
				"collection.tab_journal_count",
				{
					"label": tab_label(tab),
					"unlocked": UnlockTable.unlocked_count(_meta),
					"total": UnlockTable.entries().size(),
				}
			)
		)
	return (
		I18n
		. t(
			"collection.tab_fraction",
			{
				"label": tab_label(tab),
				"n": _tab_count(tab),
				"total": _tab_total(tab),
			}
		)
	)


func _tab_count(tab: String) -> int:
	match tab:
		"units":
			return RosterCatalog.pool_ids("pool_24").size()
		"items":
			return _items.all_ids().size()
		"habits":
			return _catalog.habit_ids().size()
		"journal":
			return UnlockTable.entries().size()
	return 0


func _tab_total(tab: String) -> int:
	return _tab_count(tab)


func _rebuild_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_units_view = null
	if _current_tab == "units":
		_units_view = CodexUnitsView.new()
		_units_view.build(
			_list,
			_catalog,
			{
				"on_skill_detail": func(unit_id: String) -> void: _open_skill_detail(unit_id),
				"on_show_all": func() -> void: _show_all_units(),
				"on_grid_card_pressed": func(unit_id: String) -> void: _jump_to_grid_unit(unit_id),
				"seen_units": CodexCollection.seen_ids(_meta),
				"star3_units": CodexCollection.star3_ids(_meta),
				"unit_ids":
				CodexSearch.filter_ids(
					CodexFilter.filtered_ids(_catalog, _unit_filter), _catalog, _unit_search
				),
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
