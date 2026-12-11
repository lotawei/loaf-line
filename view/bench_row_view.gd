class_name BenchRowView
extends RefCounted

## 备战席一排格子的绘制：商店屏与上阵屏共用。
## 备战席上限仍是 8；创可贴回席、三合一多余饰品等可让它暂时软溢出，
## 溢出的格子排到下一行（每行 8 格），保证玩家看得见、点得到。只画，不改规则。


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
	var cap := RunLoop.BENCH_SLOT_COUNT
	var n := maxi(cap, run.bench_count())
	if row is GridContainer:
		(row as GridContainer).columns = cap
	var slot_w := clampf(floorf((628.0 - 8.0 * float(cap - 1)) / float(cap)), 56.0, 100.0)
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
	btn.tooltip_text = "纯饰品：先点它，再点一只没带饰品的棋装上"
