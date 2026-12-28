class_name RunItemCosts
extends RefCounted

## 结算弹窗「本局代价」回顾区：把本局获得/装备过的饰品逐条列 name + 代价（最多 MAX_ROWS 条）。
## 只读 run.snapshot()["run_items"] 与场上/备战席棋子的 item_id；不改规则/数值/随机，
## 无代价饰品（cost 为空）与无饰品时整块隐藏、不占位；扁平 chip（无描边），压在叙事层之后、不挡主按钮。

const BOX_NAME := "RunItemCosts"
const ROWS_NAME := "RunItemCostsRows"
const MAX_ROWS := 4

static var _items_cache: ItemCatalog


static func build(settle_panel: VBoxContainer) -> Control:
	if settle_panel.get_node_or_null(BOX_NAME) != null:
		return settle_panel.get_node_or_null(BOX_NAME) as Control
	var box := VBoxContainer.new()
	box.name = BOX_NAME
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	var title := Label.new()
	title.name = "RunItemCostsTitle"
	title.text = I18n.t("settle.item_costs_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	title.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	box.add_child(title)
	var rows := VBoxContainer.new()
	rows.name = ROWS_NAME
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	box.add_child(rows)
	settle_panel.add_child(box)
	return box


static func refresh(settle_panel: VBoxContainer, run, items: ItemCatalog = null) -> void:
	var box := settle_panel.get_node_or_null(BOX_NAME) as Control
	if box == null:
		return
	var rows := box.get_node_or_null(ROWS_NAME) as VBoxContainer
	if rows == null:
		return
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var title := box.get_node_or_null("RunItemCostsTitle") as Label
	if title != null:
		title.text = I18n.t("settle.item_costs_title")
	var catalog: ItemCatalog = items if items != null else default_items()
	var entries := rows_for(run, catalog)
	box.visible = not entries.is_empty()
	for entry in entries:
		rows.add_child(_row(entry))


static func collect_ids(run) -> Array:
	## 本局获得过的饰品 id（按获得顺序去重）：快照 run_items 打底，再补场上/备战席当前穿戴（老存档/调试补装备也认）。
	var out: Array = []
	if run == null:
		return out
	var snap: Dictionary = run.snapshot()
	var raw: Variant = snap.get("run_items", [])
	if typeof(raw) == TYPE_ARRAY:
		for id in raw as Array:
			var s := str(id)
			if s != "" and not out.has(s):
				out.append(s)
	for slot in Board.SLOT_COUNT:
		_add_piece_item(out, run.field_piece(slot))
	for i in run.bench_count():
		_add_piece_item(out, run.bench_piece(i))
	return out


static func rows_for(run, items: ItemCatalog) -> Array:
	## 只列有代价的饰品（cost 非空），最多 MAX_ROWS 条：[{id, name, cost}]（name/cost 已按当前语言取）。
	var out: Array = []
	if run == null or items == null:
		return out
	for id in collect_ids(run):
		if out.size() >= MAX_ROWS:
			break
		var key := str(id)
		var def: Dictionary = items.get_item(key)
		if def.is_empty():
			continue
		var cost := I18n.content_text("items", key, "cost", str(def.get("cost", "")))
		if cost.strip_edges() == "":
			continue
		var item_name := I18n.content_text("items", key, "name", str(def.get("name", key)))
		out.append({"id": key, "name": item_name, "cost": cost})
	return out


static func default_items() -> ItemCatalog:
	if _items_cache == null:
		_items_cache = ItemCatalog.new()
		_items_cache.load_all()
	return _items_cache


static func _add_piece_item(out: Array, piece: Dictionary) -> void:
	if piece.is_empty():
		return
	var item_id := str(piece.get("item_id", ""))
	if item_id != "" and not out.has(item_id):
		out.append(item_id)


static func _row(entry: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.name = "ItemCostRow_%s" % str(entry.get("id", ""))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiArt.flat_style("chip_paper", 10, 3, 10, 4))
	var row := HBoxContainer.new()
	row.name = "ItemCostRowLine"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("xs") + 2)
	panel.add_child(row)
	var name_l := Label.new()
	name_l.name = "ItemCostName"
	name_l.text = str(entry.get("name", ""))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = name_l.text
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_l)
	var cost_l := Label.new()
	cost_l.name = "ItemCostDetail"
	cost_l.text = SkillInfoCopy.cost_line(str(entry.get("cost", "")))
	cost_l.tooltip_text = cost_l.text
	cost_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	cost_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ItemCostTag.apply(cost_l)
	row.add_child(cost_l)
	return panel
