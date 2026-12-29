class_name CodexUnitsParts
extends RefCounted

## 图鉴「棋子」分段页的详情卡 + 图鉴墙构建块（从 view/codex_units_view.gd 原样迁出，行为 / 文案 / 节点名 /
## 尺寸 / 配色 / 信号接线逐字不变）。
## 全 static：host 为 view/codex_units_view.gd 的实例，动态读 host._catalog / host._ids / host._hooks 与 host 常量
## （host.DETAIL_* / host.WALL_*），写回 host._detail_* 字段并调 host._place / host._bold_font / host.select_index；
## 本文件不反向引用宿主类（避免 class_name 双向引用）。


static func flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	if shadow_size > 0 and shadow_color.a > 0.001:
		sb.shadow_color = shadow_color
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_offset
	return sb


static func transparent_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


static func make_unseen_chip(text: String, node_name: String) -> PanelContainer:
	## 图鉴「未遇见」小角标（收集目标）：扁平纸底胶囊、无描边、不压暗立绘；24 只仍全员可看。
	var chip := PanelContainer.new()
	chip.name = node_name
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.set_meta("unseen_badge", true)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER_MID, 0.92)
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	chip.add_theme_stylebox_override("panel", sb)
	var label := Label.new()
	label.name = "UnseenLabel"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.95))
	chip.add_child(label)
	return chip


static func make_star3_chip(text: String, node_name: String) -> PanelContainer:
	## 图鉴「曾升到 3★」星标胶囊（收集目标第二维）：橙金扁平胶囊、无描边；不压暗立绘。
	var chip := PanelContainer.new()
	chip.name = node_name
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.set_meta("star3_badge", true)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_YELLOW, 0.92)
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	chip.add_theme_stylebox_override("panel", sb)
	var label := Label.new()
	label.name = "Star3Label"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	chip.add_child(label)
	return chip


static func build_empty(host) -> void:
	## 搜索 / 筛选无命中：不建轮播，只给空态纸卡（CodexEmptyTitle + CodexEmptyHint）。
	var box := Control.new()
	box.name = "CodexEmpty"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(host.PAGE_W, 360.0)
	host._page.add_child(box)

	var card := PanelContainer.new()
	card.name = "CodexEmptyCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiArt.paper_style(18, 0.98))
	host._place(box, card, Vector2(28, 120), Vector2(664, 200))

	var margin := MarginContainer.new()
	margin.name = "CodexEmptyMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 24)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	card.add_child(margin)

	var col := VBoxContainer.new()
	col.name = "CodexEmptyCol"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var title := Label.new()
	title.name = "CodexEmptyTitle"
	title.text = I18n.t("collection.search_empty")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_font_override("font", host._bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(title)

	var hint := Label.new()
	hint.name = "CodexEmptyHint"
	hint.text = I18n.t("collection.search_empty_hint")
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	col.add_child(hint)


static func build_detail(host, hero: Control) -> void:
	var card := Panel.new()
	card.name = "CodexDetailCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel",
		CodexUnitsParts.flat(
			UiArt.COL_PAPER_HI, 36, Color(UiArt.COL_SHADOW, 0.12), 18, Vector2(0, 8)
		)
	)
	host._place(hero, card, host.DETAIL_POS, host.DETAIL_SIZE)

	var icon := TextureRect.new()
	icon.name = "CodexDetailIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = UiIcons.texture("swords", UiArt.COL_ACCENT)
	host._place(card, icon, Vector2(24, 24), Vector2(34, 34))

	host._detail_name = Label.new()
	host._detail_name.name = "CodexDetailSkillName"
	host._detail_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._detail_name.clip_text = true
	host._detail_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	host._detail_name.add_theme_font_size_override("font_size", 34)
	host._detail_name.add_theme_font_override("font", host._bold_font())
	host._detail_name.add_theme_color_override("font_color", UiArt.COL_INK)
	host._place(card, host._detail_name, Vector2(66, 16), Vector2(300, 46))

	host._detail_stats = Label.new()
	host._detail_stats.name = "CodexDetailStats"
	host._detail_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._detail_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	host._detail_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._detail_stats.add_theme_font_size_override("font_size", 22)
	host._detail_stats.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.8))
	host._place(card, host._detail_stats, Vector2(360, 22), Vector2(280, 36))

	host._detail_body = Label.new()
	host._detail_body.name = "CodexDetailBody"
	host._detail_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host._detail_body.max_lines_visible = 3
	host._detail_body.add_theme_font_size_override("font_size", 21)
	host._detail_body.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	host._place(card, host._detail_body, Vector2(24, 70), Vector2(616, 84))

	host._detail_chips = HBoxContainer.new()
	host._detail_chips.name = "CodexDetailChips"
	host._detail_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._detail_chips.add_theme_constant_override("separation", 8)
	host._place(card, host._detail_chips, Vector2(24, 166), Vector2(420, 34))

	host._detail_btn = Button.new()
	host._detail_btn.name = "BtnCodexSkillDetail"
	host._detail_btn.focus_mode = Control.FOCUS_NONE
	host._detail_btn.text = I18n.t("collection.skill_detail")
	host._detail_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	host._detail_btn.add_theme_font_size_override("font_size", 22)
	host._detail_btn.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	host._detail_btn.add_theme_color_override("font_hover_color", UiArt.COL_ACCENT_DK)
	host._detail_btn.add_theme_color_override("font_pressed_color", UiArt.COL_ACCENT_DK)
	for state in ["normal", "hover", "pressed", "focus"]:
		host._detail_btn.add_theme_stylebox_override(state, CodexUnitsParts.transparent_style(16))
	host._detail_btn.pressed.connect(host._on_skill_detail_pressed)
	host._place(card, host._detail_btn, Vector2(508, 158), Vector2(140, 44))


static func build_wall(host, hero: Control) -> void:
	var wall_title := Label.new()
	wall_title.name = "CodexWallTitle"
	wall_title.text = I18n.t("collection.wall_title")
	wall_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall_title.add_theme_font_size_override("font_size", 30)
	wall_title.add_theme_font_override("font", host._bold_font())
	wall_title.add_theme_color_override("font_color", UiArt.COL_INK)
	host._place(hero, wall_title, host.WALL_TITLE_POS, host.WALL_TITLE_SIZE)

	var all_btn := Button.new()
	all_btn.name = "BtnCodexWallAll"
	all_btn.focus_mode = Control.FOCUS_NONE
	all_btn.text = I18n.t("collection.wall_all", {"count": host._ids.size()})
	all_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	all_btn.add_theme_font_size_override("font_size", 22)
	all_btn.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.8))
	all_btn.add_theme_color_override("font_hover_color", UiArt.COL_ACCENT_DK)
	for state in ["normal", "hover", "pressed", "focus"]:
		all_btn.add_theme_stylebox_override(state, CodexUnitsParts.transparent_style(16))
	all_btn.pressed.connect(host._on_show_all_pressed)
	host._place(hero, all_btn, host.WALL_ALL_POS, host.WALL_ALL_SIZE)

	var shelf := Panel.new()
	shelf.name = "CodexWallShelf"
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_PAPER_MID, 0.4), 32, 0)
	)
	host._place(hero, shelf, host.WALL_SHELF_POS, host.WALL_SHELF_SIZE)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 12)
	shelf.add_child(margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)

	for i in mini(host.WALL_SLICE, host._ids.size()):
		var uid: String = str(host._ids[i])
		row.add_child(CodexUnitsParts.make_wall_card(host, uid))


static func make_wall_card(host, unit_id: String) -> Control:
	var btn := Button.new()
	btn.name = "WallCard_%s" % unit_id
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", CodexUnitsParts.flat(UiArt.COL_PAPER_HI, 24))
	btn.add_theme_stylebox_override(
		"hover", CodexUnitsParts.flat(Color(UiArt.COL_PAPER_HI, 0.92), 24)
	)
	btn.add_theme_stylebox_override(
		"pressed", CodexUnitsParts.flat(UiArt.COL_PAPER, 0.95, Color(0, 0, 0, 0), 0)
	)
	btn.add_theme_stylebox_override("focus", CodexUnitsParts.transparent_style(24))
	btn.pressed.connect(host._on_wall_card_pressed.bind(unit_id))

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(col)

	var sprite := TextureRect.new()
	sprite.name = "WallSprite_%s" % unit_id
	sprite.custom_minimum_size = Vector2(112, 112)
	sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := UnitSprites.load_idle_texture(unit_id)
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	if tex != null:
		sprite.texture = tex
	col.add_child(sprite)

	var name_l := Label.new()
	name_l.name = "WallName_%s" % unit_id
	var def: Dictionary = host._catalog.get_unit(unit_id)
	name_l.text = I18n.content_text("units", unit_id, "name", str(def.get("name", unit_id)))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = name_l.text
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.add_theme_font_size_override("font_size", 19)
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(name_l)
	var badges := HBoxContainer.new()
	badges.name = "WallBadges_%s" % unit_id
	badges.alignment = BoxContainer.ALIGNMENT_CENTER
	badges.add_theme_constant_override("separation", 4)
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if host.is_star3(unit_id):
		badges.add_child(
			CodexUnitsParts.make_star3_chip(
				I18n.t("collection.star3_short"), "WallStar3_%s" % unit_id
			)
		)
	if not host.is_seen(unit_id):
		badges.add_child(
			CodexUnitsParts.make_unseen_chip(I18n.t("collection.unseen"), "WallUnseen_%s" % unit_id)
		)
	if badges.get_child_count() > 0:
		col.add_child(badges)
	return btn


static func on_wall_card_pressed(host, unit_id: String) -> void:
	var idx: int = host._ids.find(unit_id)
	if idx >= 0:
		host.select_index(idx)


static func on_show_all_pressed(host) -> void:
	var cb: Variant = host._hooks.get("on_show_all", null)
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call()


static func on_skill_detail_pressed(host) -> void:
	var uid: String = str(host.current_unit_id())
	if uid == "":
		return
	var cb: Variant = host._hooks.get("on_skill_detail", null)
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call(uid)
