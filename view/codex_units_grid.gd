class_name CodexUnitsGrid
extends RefCounted

## 图鉴「棋子」分段页的下方 24 只网格构建块（从 view/codex_units_view.gd 原样迁出，行为 / 文案 / 节点名 /
## 尺寸 / 配色 / 样式逐字不变）。
## 全 static：host 为 view/codex_units_view.gd 的实例，动态读 host._catalog / host._ids / host._page 并调
## host._bold_font；本文件不反向引用宿主类（避免 class_name 双向引用）。

const GRID_MARGIN := 28


static func build_grid(host) -> void:
	var margin := MarginContainer.new()
	margin.name = "CodexGridSection"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", GRID_MARGIN)
	margin.add_theme_constant_override("margin_right", GRID_MARGIN)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 40)
	host._page.add_child(margin)

	var col := VBoxContainer.new()
	col.name = "CodexGridList"
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	margin.add_child(col)

	var title := Label.new()
	title.name = "CodexGridTitle"
	title.text = I18n.t("collection.grid_title")
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_font_override("font", host._bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(title)

	for uid in host._ids:
		col.add_child(make_unit_card(host, uid))


static func make_unit_card(host, unit_id: String) -> Control:
	## 完整棋子卡（沿用旧图鉴卡结构：UnitCard_<id> + 立绘/名字/稀有度价格/羁绊/台词/1★2★3★）。
	var def: Dictionary = host._catalog.get_unit(unit_id)
	var card := PanelContainer.new()
	card.name = "UnitCard_%s" % unit_id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))
	card.gui_input.connect(CodexUnitsGrid.on_card_gui_input.bind(host, unit_id))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	card.add_child(row)

	var sprite := TextureRect.new()
	sprite.name = "UnitSprite_%s" % unit_id
	sprite.custom_minimum_size = Vector2(92, 92)
	sprite.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := UnitSprites.load_idle_texture(unit_id)
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	if tex != null:
		sprite.texture = tex
	row.add_child(sprite)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	row.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	col.add_child(head)

	var name_l := Label.new()
	name_l.name = "UnitName_%s" % unit_id
	name_l.text = I18n.content_text("units", unit_id, "name", str(def.get("name", unit_id)))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	head.add_child(name_l)

	var rarity := str(def.get("rarity", "common"))
	var price := Balance.rarity_price(rarity, 1)
	var meta_l := Label.new()
	meta_l.name = "UnitMeta_%s" % unit_id
	meta_l.text = I18n.t(
		"collection.meta_price", {"kind": SkillInfoCopy.rarity_label(rarity), "price": price}
	)
	meta_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	meta_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	head.add_child(meta_l)

	var habit_names: PackedStringArray = PackedStringArray()
	for hid in def.get("habits", []):
		var habit_id := str(hid)
		var hdef: Dictionary = host._catalog.get_habit(habit_id)
		habit_names.append(
			I18n.content_text("habits", habit_id, "name", str(hdef.get("name", habit_id)))
		)
	var habit_l := Label.new()
	habit_l.name = "UnitHabit_%s" % unit_id
	habit_l.text = I18n.t("collection.habit_line", {"names": " · ".join(habit_names)})
	habit_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	habit_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	habit_l.add_theme_color_override("font_color", UiArt.COL_TEAL_DK)
	col.add_child(habit_l)

	var line_text := StoryCopy.roster_line(unit_id)
	if line_text != "":
		var line_l := Label.new()
		line_l.name = "UnitLine_%s" % unit_id
		line_l.text = line_text
		line_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		line_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.92))
		col.add_child(line_l)

	var model := SkillInfoCopy.build(host._catalog, unit_id, 1)
	var skill_name := str(model.get("skill_name", ""))
	var body := str(model.get("skill_body", ""))
	var skill1_text := I18n.t("collection.skill_plain", {"star": 1, "text": body})
	if skill_name != "":
		skill1_text = I18n.t(
			"collection.skill_named", {"star": 1, "name": skill_name, "body": body}
		)
	col.add_child(skill_label("UnitSkill_%s_1" % unit_id, skill1_text, Color(UiArt.COL_INK, 0.86)))
	var star2 := str(model.get("star2", ""))
	if star2 != "":
		col.add_child(
			skill_label(
				"UnitSkill_%s_2" % unit_id,
				I18n.t("collection.skill_plain", {"star": 2, "text": star2}),
				Color(UiArt.COL_INK, 0.72)
			)
		)
	var star3 := str(model.get("star3", ""))
	if star3 != "":
		col.add_child(
			skill_label(
				"UnitSkill_%s_3" % unit_id,
				I18n.t("collection.skill_plain", {"star": 3, "text": star3}),
				UiArt.COL_ACCENT_DK
			)
		)
	return card


static func skill_label(node_name: String, text: String, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", color)
	return label


static func on_card_gui_input(event: InputEvent, host, unit_id: String) -> void:
	## 网格卡点击回跳：左键 / 触摸松开才触发（按下不拦，滚动手势照常）。
	if not is_tap_release(event):
		return
	on_grid_card_pressed(host, unit_id)


static func is_tap_release(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed
	if event is InputEventScreenTouch:
		return not (event as InputEventScreenTouch).pressed
	return false


static func on_grid_card_pressed(host, unit_id: String) -> void:
	## hooks.on_grid_card_pressed(unit_id) 交外层（collection_screen 定位索引 + select_index + 滚回顶部）；
	## 未知 id / 无 hook / 非 Callable hook 安全 no-op。
	if unit_id == "" or not host._ids.has(unit_id):
		return
	var cb: Variant = host._hooks.get("on_grid_card_pressed", null)
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call(unit_id)
