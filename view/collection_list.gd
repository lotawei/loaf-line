class_name CollectionList
extends RefCounted

## 图鉴页列表重建块（从 collection_screen.gd 迁出）：清 `_list` 子节点 + 棋子分段
## `CodexUnitsView.build`（hooks on_skill_detail / on_show_all / on_grid_card_pressed /
## seen_units / star3_units / unit_ids）+ 非棋子分段 `CollectionCardsMargin` /
## `CollectionCards` + `CollectionCards.populate_list`。
## 全 static：host 为图鉴页实例，动态读写 _list / _current_tab / _catalog /
## _unit_filter / _unit_search / _meta / _units_view 并调 host 既有方法，不反向引用宿主类。


static func rebuild_list(host) -> void:
	for child in host._list.get_children():
		host._list.remove_child(child)
		child.queue_free()
	host._units_view = null
	if host._current_tab == "units":
		host._units_view = CodexUnitsView.new()
		var subset: Array = CodexSearch.filter_ids(
			CodexFilter.filtered_ids(host._catalog, host._unit_filter),
			host._catalog,
			host._unit_search
		)
		host._units_view.build(
			host._list,
			host._catalog,
			{
				"on_skill_detail": func(unit_id: String) -> void: host._open_skill_detail(unit_id),
				"on_show_all": func() -> void: host._show_all_units(),
				"on_grid_card_pressed":
				func(unit_id: String) -> void: host._jump_to_grid_unit(unit_id),
				"seen_units": CodexCollection.seen_ids(host._meta),
				"star3_units": CodexCollection.star3_ids(host._meta),
				"unit_ids": subset,
			}
		)
		return
	margin_cards(host)


static func margin_cards(host) -> void:
	var margin := MarginContainer.new()
	margin.name = "CollectionCardsMargin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 28)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 32)
	host._list.add_child(margin)
	var cards := VBoxContainer.new()
	cards.name = "CollectionCards"
	cards.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	margin.add_child(cards)
	if host._current_tab in ["items", "habits", "journal"]:
		var opts := {
			"seen_items": CodexCollection.item_seen_ids(host._meta),
			"is_item_seen": is_item_seen.bind(host._meta),
		}
		CollectionCards.populate_list(host, cards, opts)


static func is_item_seen(item_id: String, meta: Dictionary) -> bool:
	## populate_list 的 is_item_seen 回调（bind(meta) 后只吃 item_id）。
	return CodexCollection.item_is_seen(meta, item_id)
