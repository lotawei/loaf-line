extends GutTest

## 图鉴网格卡点击回跳（队列 `codex-grid-tap-jump`）：
## 下方 24 只网格卡左键 / 触摸松开 → CodexUnitsView hooks `on_grid_card_pressed(unit_id)`
## → collection_screen 在当前筛选 / 搜索子集定位 index → select_index + 滚回顶部。
## 按下 / 右键 / 未知 id / 无 hook 安全 no-op；卡节点名 / 样式 / 无描边不变（零静帧画面变化）。

const GRID_SRC := "res://view/codex_units_grid.gd"
const VIEW_SRC := "res://view/codex_units_view.gd"
const SCREEN_SRC := "res://view/collection_screen.gd"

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


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _pool() -> Array[String]:
	var ids: Array[String] = []
	for raw_id in RosterCatalog.pool_ids("pool_24"):
		ids.append(str(raw_id))
	return ids


func _fresh_host(catalog: UnitCatalog, hooks: Dictionary = {}) -> CodexUnitsView:
	var host := CodexUnitsView.new()
	host._catalog = catalog
	host._ids = _pool()
	host._index = 0
	host._hooks = hooks
	host._page = VBoxContainer.new()
	host._page.name = "CodexUnitsPage"
	add_child_autofree(host._page)
	return host


func _mouse(button: int, pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(8, 8)
	return ev


func _touch(pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.pressed = pressed
	ev.position = Vector2(8, 8)
	return ev


func _build_screen(meta: Dictionary = {}) -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	_screen_ref = CollectionScreen.new()
	var root := _screen_ref.build(host, {"meta": meta, "on_back": func() -> void: pass})
	root.visible = true
	return root


func test_grid_card_release_calls_hook_only_on_left_or_touch_release() -> void:
	var catalog := _catalog()
	var uid := _pool()[5]
	var host := _fresh_host(
		catalog, {"on_grid_card_pressed": func(unit_id: String) -> void: _rec["id"] = unit_id}
	)
	CodexUnitsGrid.build_grid(host)
	var card := host._page.find_child("UnitCard_%s" % uid, true, false) as Control
	assert_not_null(card, "网格卡节点 UnitCard_<id>")
	if card == null:
		return
	assert_eq(card.get_class(), "PanelContainer", "卡仍是 PanelContainer")
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_PASS, "mouse_filter 不变")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true))
	assert_false(_rec.has("id"), "按下不触发")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_RIGHT, false))
	assert_false(_rec.has("id"), "右键松开不触发")
	card.gui_input.emit(_touch(true))
	assert_false(_rec.has("id"), "触摸按下不触发")
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(str(_rec.get("id", "")), uid, "左键松开 → hooks.on_grid_card_pressed(unit_id)")
	_rec.erase("id")
	card.gui_input.emit(_touch(false))
	assert_eq(str(_rec.get("id", "")), uid, "触摸松开同样触发")


func test_tap_selects_grid_card_and_clears_scroll() -> void:
	var pool := _pool()
	var page := _build_screen()
	await get_tree().process_frame
	var screen := _screen_ref
	var units_view := screen._units_view
	assert_not_null(units_view, "图鉴棋子页已建")
	if units_view == null:
		return
	var same_view := screen._units_view
	var scroll := page.find_child("CollectionScroll", true, false) as ScrollContainer
	assert_not_null(scroll, "滚动容器")
	var uid := pool[6]
	var card := page.find_child("UnitCard_%s" % uid, true, false) as Control
	assert_not_null(card, "网格卡存在")
	if card == null or scroll == null:
		return
	units_view.select_index(0)
	scroll.scroll_vertical = 320
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(units_view.current_unit_id(), uid, "轮播选中被点的棋子")
	assert_eq(units_view.current_index(), 6, "索引对应当前子集顺序")
	assert_eq(scroll.scroll_vertical, 0, "点网格卡滚回顶部")
	assert_true(screen._units_view == same_view, "回跳不重建页面（同一实例）")


func test_tap_respects_filter_and_search_subset() -> void:
	var page := _build_screen()
	await get_tree().process_frame
	var screen := _screen_ref
	var catalog := screen._catalog
	CodexFilter.set_filter(screen, "rare")
	var rare_ids := CodexFilter.filtered_ids(catalog, "rare")
	assert_eq(rare_ids.size(), 4, "rare 子集 4 只")
	var target := rare_ids[2]
	var units_view := screen._units_view
	assert_not_null(units_view, "筛选后棋子页已建")
	if units_view == null:
		return
	units_view.select_index(0)
	var card := page.find_child("UnitCard_%s" % target, true, false) as Control
	assert_not_null(card, "筛选后网格有该稀有度卡")
	if card == null:
		return
	card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(units_view.current_unit_id(), target, "筛选子集内定位")
	assert_eq(units_view.current_index(), 2, "索引按筛选子集算")

	## 搜索子集：输入「水獭」只剩 otter_towel（索引 0）
	CodexFilter.set_filter(screen, "")
	CodexSearch.toggle_panel(screen)
	var input := page.find_child("CodexSearchInput", true, false) as LineEdit
	assert_not_null(input, "搜索输入框")
	if input == null:
		return
	input.text = "水獭"
	input.text_changed.emit(input.text)
	units_view = screen._units_view
	units_view.select_index(0)
	var hit_card := page.find_child("UnitCard_otter_towel", true, false) as Control
	assert_not_null(hit_card, "搜索命中网格卡")
	if hit_card == null:
		return
	hit_card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(units_view.current_unit_id(), "otter_towel", "搜索子集内定位")
	assert_eq(units_view.current_index(), 0)


func test_unknown_id_or_missing_hook_is_safe_noop() -> void:
	var catalog := _catalog()
	var host := _fresh_host(catalog)
	CodexUnitsGrid.build_grid(host)
	var card := host._page.find_child("UnitCard_%s" % _pool()[0], true, false) as Control
	assert_not_null(card)
	if card != null:
		card.gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, false))
	assert_eq(host.current_index(), 0, "无 hook 点击安全 no-op")

	var hooked := _fresh_host(
		catalog, {"on_grid_card_pressed": func(unit_id: String) -> void: _rec["id"] = unit_id}
	)
	CodexUnitsGrid.on_grid_card_pressed(hooked, "not_a_unit")
	assert_false(_rec.has("id"), "未知 id 不触发 hook")
	CodexUnitsGrid.on_grid_card_pressed(hooked, "")
	assert_false(_rec.has("id"), "空 id 不触发 hook")
	var bad_hook := _fresh_host(catalog, {"on_grid_card_pressed": "nope"})
	CodexUnitsGrid.on_grid_card_pressed(bad_hook, _pool()[0])
	assert_false(_rec.has("id"), "非 Callable hook 安全 no-op")

	var page := _build_screen()
	await get_tree().process_frame
	var screen := _screen_ref
	screen._jump_to_grid_unit("not_a_unit")
	assert_eq(screen._units_view.current_index(), 0, "collection 未知 id no-op")


func test_source_contract_and_card_style_unchanged() -> void:
	var grid_src := FileAccess.get_file_as_string(GRID_SRC)
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var screen_src := FileAccess.get_file_as_string(SCREEN_SRC)
	assert_ne(grid_src, "")
	assert_ne(view_src, "")
	assert_ne(screen_src, "")
	assert_lte(grid_src.split("\n").size(), 200, "codex_units_grid.gd ≤200 行")
	assert_lte(view_src.split("\n").size(), 340, "codex_units_view.gd ≤340 行")
	assert_lte(screen_src.split("\n").size(), 340, "collection_screen.gd ≤340 行")
	for needle in ["gui_input.connect", "on_grid_card_pressed", "InputEventScreenTouch"]:
		assert_true(grid_src.find(needle) >= 0, "grid helper 含 %s" % needle)
	assert_true(grid_src.find("CodexUnitsView") < 0, "helper 不反向引用宿主类")
	assert_true(grid_src.find("\nfunc ") < 0, "helper 全部为 static func")
	for needle in ["_jump_to_grid_unit", "select_index", "scroll_vertical = 0"]:
		assert_true(screen_src.find(needle) >= 0, "collection_screen 含 %s" % needle)
	var list_src := FileAccess.get_file_as_string("res://view/collection_list.gd")
	assert_true(
		list_src.find("on_grid_card_pressed") >= 0, "列表重建块 collection_list 含 on_grid_card_pressed"
	)
	assert_true(view_src.find("on_grid_card_pressed") < 0, "hook 分发在 grid helper，view 行数不变")

	## 卡样式零变化：仍是 wood_frame_style(14, 1.0)、0 描边
	var host := _fresh_host(_catalog())
	CodexUnitsGrid.build_grid(host)
	var card := host._page.find_child("UnitCard_%s" % _pool()[0], true, false) as PanelContainer
	assert_not_null(card)
	if card == null:
		return
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		assert_eq(sb.bg_color, UiArt.wood_frame_style(14, 1.0).bg_color)
		assert_eq(
			(
				sb.border_width_left
				+ sb.border_width_right
				+ sb.border_width_top
				+ sb.border_width_bottom
			),
			0,
			"卡无描边"
		)
