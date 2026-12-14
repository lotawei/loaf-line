class_name BenchRowView
extends RefCounted

## 备战席一排格子的绘制：商店屏与上阵屏共用。
## 备战席上限仍是 8；创可贴回席、三合一多余饰品等可让它暂时软溢出，
## 溢出的格子留在同一排水平滚动里，保证玩家看得见、点得到。只画，不改规则。

const SLOT_WIDTH := 72.0
const SLOT_SEP := 8


static func make_scroll_row(name: String = "BenchRow") -> Dictionary:
	var scroll := ScrollContainer.new()
	scroll.name = "%sScroll" % name
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 92)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var row := HBoxContainer.new()
	row.name = name
	row.add_theme_constant_override("separation", SLOT_SEP)
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(row)
	return {"scroll": scroll, "row": row}


static func fill(
	row: Container,
	run: RunLoop,
	catalog: UnitCatalog,
	selected: int,
	textures: Dictionary,
	empty_enabled: bool
) -> Array:
	for child in row.get_children():
		child.queue_free()
	var cap := RunEconomy.bench_slot_count()
	var n := maxi(cap, run.bench_count())
	var slot_w := SLOT_WIDTH
	var buttons: Array = []
	for i in n:
		var btn: Button
		if i < run.bench_count():
			var piece: Dictionary = run.bench_piece(i)
			var unit_id := str(piece.get("unit_id", ""))
			var selected_here := i == selected
			if unit_id == "":
				var item_id := str(piece.get("item_id", ""))
				btn = UnitCard.bench_slot_button(
					item_label(item_id), ItemArt.texture_for(item_id), false, slot_w
				)
				_mark_loose_item(btn, selected_here)
				_attach_waiting_badge(btn)
			else:
				var label := "%s★%d" % [RunNames.unit(catalog, unit_id), int(piece.get("star", 1))]
				if str(piece.get("item_id", "")) != "":
					label += "·%s" % item_label(str(piece.get("item_id", "")))
				btn = UnitCard.bench_slot_button(
					label, textures.get(unit_id, null), selected_here, slot_w
				)
			btn.set_meta("bench_index", i)
		else:
			btn = UnitCard.bench_slot_button("+", null, false, slot_w)
			btn.disabled = not empty_enabled
			btn.set_meta("bench_empty", true)
		row.add_child(btn)
		buttons.append(btn)
	return buttons


static func item_label(item_id: String) -> String:
	if item_id == "":
		return "饰品"
	var items := ItemCatalog.new()
	items.load_all()
	return str(items.get_item(item_id).get("name", item_id))


static func _mark_loose_item(btn: Button, selected: bool) -> void:
	## 纯饰品格没有棋子立绘，用暖色底与名字区分于空格。
	var alpha := 0.55 if selected else 0.36
	btn.add_theme_stylebox_override("normal", UnitCard._bench_style(selected, alpha))
	btn.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	btn.add_theme_font_size_override("font_size", 12)
	btn.tooltip_text = "待装散件：先点它，再点一只没带饰品的棋装上"


static func _attach_waiting_badge(btn: Button) -> void:
	## 「待装」角标：这件饰品还没穿上。只加右上角一小块无描边小牌，
	## 不下压名字那一行（名字在立绘下方）。
	var badge := Label.new()
	badge.name = "WaitingBadge"
	badge.text = "待装"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_size_override("font_size", 9)
	badge.add_theme_color_override("font_color", Color(UiArt.COL_CARD, 0.96))
	badge.add_theme_stylebox_override("normal", UiArt.chip_style(Color(UiArt.COL_ACCENT, 0.92)))
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -48
	badge.offset_right = -4
	badge.offset_top = 4
	badge.offset_bottom = 22
	btn.add_child(badge)
