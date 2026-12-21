class_name StorySettlePanel
extends RefCounted

## 结算屏叙事层（只读展示，不改规则、不挡主按钮）：
##   SETTLE           —— 本场代表棋子的一句赛后吐槽（avatar + 名字 + 「…」）
##   RUN_CLEAR/RUN_OVER —— 胜败结局主副句 + 「这一站学会了」+ 1 张感悟卡 + 1 条羁绊彩蛋
## 文案全部来自 data/story（StoryCopy），无数据整块隐藏；样式沿用 UiArt 扁平卡片（无描边）。

const BOX_NAME := "StorySettleBox"
const DOT_SIZE := 30
const AVATAR_SIZE := 34


static func build(settle_panel: VBoxContainer) -> Control:
	if settle_panel.get_node_or_null(BOX_NAME) != null:
		return settle_panel.get_node_or_null(BOX_NAME) as Control
	var box := VBoxContainer.new()
	box.name = BOX_NAME
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	settle_panel.add_child(box)
	return box


static func refresh(
	settle_panel: VBoxContainer, run: RunLoop, catalog: UnitCatalog, phase: int, report: Dictionary
) -> void:
	var box := settle_panel.get_node_or_null(BOX_NAME) as VBoxContainer
	if box == null:
		return
	_clear(box)
	box.visible = false
	if phase == RunLoop.Phase.SETTLE:
		_refresh_settle(box, run, catalog, report)
	elif phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		_refresh_ending(box, run, catalog, phase == RunLoop.Phase.RUN_CLEAR, report)


static func _refresh_settle(
	box: VBoxContainer, run: RunLoop, catalog: UnitCatalog, report: Dictionary
) -> void:
	var line := StoryCopy.settle_line(catalog, run, report)
	if line.is_empty():
		return
	var caption := _label(I18n.t("settle.caption"), "caption", UiArt.COL_WOOD_DK)
	caption.name = "StorySettleCaption"
	box.add_child(caption)
	var card := PanelContainer.new()
	card.name = "StorySettleLine"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiArt.flat_style("chip_paper", 10, 4, 12, 4))
	var row := HBoxContainer.new()
	row.name = "StorySettleRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	card.add_child(row)
	row.add_child(_avatar(str(line.get("unit_id", ""))))
	var col := VBoxContainer.new()
	col.name = "StorySettleColumn"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var name_label := _label(str(line.get("name", "")), "caption", UiArt.COL_WOOD_DK)
	name_label.name = "StorySettleName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(name_label)
	var quote := _label(
		I18n.t("settle.quote", {"text": str(line.get("text", ""))}), "body", UiArt.COL_INK
	)
	quote.name = "StorySettleQuote"
	quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(quote)
	box.add_child(card)
	box.visible = true


static func _refresh_ending(
	box: VBoxContainer, run: RunLoop, catalog: UnitCatalog, won: bool, report: Dictionary
) -> void:
	var leader_id := ""
	if run != null:
		leader_id = str(run.snapshot().get("leader_id", ""))
	var ending := StoryCopy.ending(leader_id, won)
	if ending.is_empty():
		return
	var main_label := _label(str(ending.get("main", "")), "h2", UiArt.COL_INK)
	main_label.name = "StoryEndingMain"
	main_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(main_label)
	var sub_text := str(ending.get("sub", ""))
	if sub_text != "":
		var sub_label := _label(sub_text, "body", UiArt.COL_WOOD_DK)
		sub_label.name = "StoryEndingSub"
		sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(sub_label)
	var lesson_text := StoryCopy.lesson(won)
	if lesson_text != "":
		var lesson_label := _label(lesson_text, "caption", UiArt.COL_TEAL_DK)
		lesson_label.name = "StoryEndingLesson"
		lesson_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(lesson_label)
	var card := StoryCopy.pick_habit_card(catalog, run, report)
	if not card.is_empty():
		box.add_child(_habit_card(card))
	var bond := StoryCopy.pick_bond_bonus(catalog, run, report)
	if not bond.is_empty():
		var bond_text := I18n.t(
			"settle.bond_bonus",
			{"name": str(bond.get("name", "")), "text": str(bond.get("text", ""))}
		)
		var bond_label := _label(bond_text, "caption", UiArt.COL_ACCENT_DK)
		bond_label.name = "StoryBondBonus"
		bond_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(bond_label)
	box.visible = true


static func _habit_card(card: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.name = "StoryHabitCard"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiArt.flat_style("chip_paper", 10, 5, 12, 5))
	var row := HBoxContainer.new()
	row.name = "StoryHabitCardRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	panel.add_child(row)
	row.add_child(_habit_dot(str(card.get("habit_id", "")), str(card.get("color", ""))))
	var col := VBoxContainer.new()
	col.name = "StoryHabitCardColumn"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var title := _label(
		I18n.t("settle.habit_card", {"title": str(card.get("title", ""))}), "body", UiArt.COL_INK
	)
	title.name = "StoryHabitCardTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(title)
	var line := _label(str(card.get("line", "")), "caption", UiArt.COL_WOOD_DK)
	line.name = "StoryHabitCardLine"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(line)
	return panel


static func _habit_dot(habit_id: String, color_hex: String) -> Label:
	## 习性小圆标：字形取现有 HabitBadge 配置，底色读 habit_cards 的 color（现有色板）。
	var dot := Label.new()
	dot.name = "StoryHabitDot"
	dot.text = str(HabitBadge.spec(habit_id)["glyph"])
	dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dot.custom_minimum_size = Vector2(DOT_SIZE, DOT_SIZE)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	dot.add_theme_color_override("font_color", UiArt.COL_INK)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.from_string(color_hex, HabitBadge.badge_color(habit_id))
	sb.set_corner_radius_all(int(ceil(DOT_SIZE * 0.5)))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	dot.add_theme_stylebox_override("normal", sb)
	return dot


static func _avatar(unit_id: String) -> TextureRect:
	var tex := UnitSprites.load_idle_texture(unit_id)
	var sprite := TextureRect.new()
	sprite.name = "StorySettleAvatar"
	sprite.custom_minimum_size = Vector2(AVATAR_SIZE, AVATAR_SIZE)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex != null:
		sprite.texture = tex
	return sprite


static func _label(text: String, font_token: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size(font_token))
	label.add_theme_color_override("font_color", color)
	return label


static func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
