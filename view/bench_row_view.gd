class_name BenchRowView
extends RefCounted

## 备战席一排格子的绘制：商店屏与上阵屏共用。
## 备战席上限仍是 8；创可贴回席、2 合 1多余饰品等可让它暂时软溢出，
## 溢出的格子留在同一排水平滚动里，保证玩家看得见、点得到。只画，不改规则。

const SLOT_WIDTH := 76.0
## 与 theme.json spacing.sm 对齐
const SLOT_SEP := 8


static func make_scroll_row(name: String = "BenchRow") -> Dictionary:
	var scroll := ScrollContainer.new()
	scroll.name = "%sScroll" % name
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 120)
	UiArt.style_scroll(scroll)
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
					item_label(item_id),
					ItemArt.texture_for(item_id),
					selected_here,
					slot_w,
					i,
					false
				)
				_mark_loose_item(btn, selected_here, item_id)
				_attach_waiting_badge(btn)
			else:
				var label := "%s★%d" % [RunNames.unit(catalog, unit_id), int(piece.get("star", 1))]
				if str(piece.get("item_id", "")) != "":
					label += "·%s" % item_label(str(piece.get("item_id", "")))
				btn = UnitCard.bench_slot_button(
					label, textures.get(unit_id, null), selected_here, slot_w, i
				)
			btn.set_meta("bench_index", i)
			_attach_habit_badges(btn, catalog.get_unit(unit_id).get("habits", []))
		else:
			btn = UnitCard.bench_slot_button("+", null, false, slot_w, i)
			btn.disabled = not empty_enabled
			btn.set_meta("bench_empty", true)
		row.add_child(btn)
		buttons.append(btn)
	return buttons


static func _attach_habit_badges(btn: Button, habits: Array) -> void:
	## 备战席格右上角 1~2 枚小圆标（无描边、鼠标穿透，不抢「?」/名字的点击与可读性）。
	if habits.is_empty():
		return
	var diameter := 16.0
	var row := HabitBadge.make_row(habits, diameter)
	btn.add_child(row)
	HabitBadge.pin_top_right(row, HabitBadge.row_width(habits.size(), diameter), diameter, 4.0, 4.0)


static func item_label(item_id: String) -> String:
	if item_id == "":
		return I18n.t("item.kind_trinket")
	var items := ItemCatalog.new()
	items.load_all()
	var raw := str(items.get_item(item_id).get("name", item_id))
	return I18n.content_text("items", item_id, "name", raw)


static func _mark_loose_item(btn: Button, _selected: bool, item_id: String) -> void:
	## 纯饰品格没有棋子立绘，用暖色底与名字区分于空格；底由草窝承担，这里只排字。
	btn.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	btn.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	btn.tooltip_text = I18n.t("bench.loose_tooltip")
	var cost_text := SkillInfoCopy.item_cost_line(item_id)
	if cost_text == "":
		return
	## 名字下面一行小字代价：把 Button 自带名字藏成透明，改用两行独立 Label 排版，
	## 这样代价能用更小字号和玫瑰色，不影响 btn.text 仍保留饰品名。
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 0))
	btn.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 0))
	btn.add_theme_color_override("font_focus_color", Color(1, 1, 1, 0))
	btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0))
	btn.add_theme_constant_override("icon_max_width", 32)
	var name_l := Label.new()
	name_l.name = "ItemName"
	name_l.text = item_label(item_id)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	name_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	name_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_l.offset_left = 2
	name_l.offset_right = -2
	name_l.offset_top = -102
	name_l.offset_bottom = -79
	btn.add_child(name_l)
	var cost_l := Label.new()
	cost_l.name = "CostLine"
	cost_l.text = cost_text
	cost_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	cost_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cost_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	cost_l.add_theme_color_override("font_color", UiArt.COL_PINK)
	cost_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cost_l.offset_left = 2
	cost_l.offset_right = -2
	cost_l.offset_top = -79
	cost_l.offset_bottom = 0
	btn.add_child(cost_l)


static func _attach_waiting_badge(btn: Button) -> void:
	## 「待装」角标：这件饰品还没穿上。只加右上角一小块无描边小牌，
	## 不下压名字那一行（名字在立绘下方）。
	var badge := Label.new()
	badge.name = "WaitingBadge"
	badge.text = I18n.t("bench.waiting_badge")
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	badge.add_theme_color_override("font_color", Color(UiArt.COL_CARD, 0.96))
	badge.add_theme_stylebox_override("normal", UiArt.chip_style(Color(UiArt.COL_ACCENT, 0.92)))
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -48
	badge.offset_right = -4
	badge.offset_top = 4
	badge.offset_bottom = 22
	btn.add_child(badge)
