class_name LeaderCards
extends RefCounted

## 带队人选择页 v2 卡片块（队列 `leader-parts-split`；设计 docs/design/ui-redesign/ux-refresh.md §2）。
## 三张 664×356 纸卡：左列 196×216 精灵纸底 / 184 精灵 / 起始·推荐胶囊，右列名字 40 / 定位短句 /
## 被动框 / 成长阶段框（3 回合小格 + 框内滚动展开）+ 已选徽标 + 卡片/纸底样式与选中态切换。
## 全 static，单向复用 view/leader_chrome.gd 的常量与 flat / transparent_style / pill_label_style / place /
## text_width；host 为 view/leader_screen.gd 的实例，动态写 host._cards 并调 host._select；
## 不反向引用宿主类。

const CHROME := preload("res://view/leader_chrome.gd")


static func make_card(host, leader_id: String, def: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.name = "LeaderCard_%s" % leader_id
	card.add_theme_stylebox_override("panel", card_style(false))
	card.custom_minimum_size = Vector2(0, CHROME.CARD_H)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(
		func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				host._select(leader_id)
	)

	var body := Control.new()
	body.name = "LeaderCardBody_%s" % leader_id
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)
	build_sprite_column(body, leader_id, def)
	build_info_column(body, leader_id, def)
	build_selected_badge(body, leader_id)
	host._cards[leader_id] = card
	return card


static func build_sprite_column(body: Control, leader_id: String, def: Dictionary) -> void:
	## 左列：196×216 纸底 + 184×184 精灵（原图不透明不压暗不描边）+ 起始 / 推荐胶囊。
	var plate := Panel.new()
	plate.name = "LeaderSpritePlate_%s" % leader_id
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", plate_style(false))
	CHROME.place(body, plate, CHROME.PLATE_POS, CHROME.PLATE_SIZE)

	var starter := str(def.get("starter_unit_id", ""))
	var sprite := TextureRect.new()
	sprite.name = "LeaderSprite_%s" % leader_id
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.modulate = Color(1, 1, 1, 1)
	sprite.self_modulate = Color(1, 1, 1, 1)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := UnitSprites.load_idle_texture(starter)
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	if tex != null:
		sprite.texture = tex
	CHROME.place(body, sprite, CHROME.SPRITE_POS, CHROME.SPRITE_SIZE)

	var starter_name := I18n.content_text(
		"units", starter, "name", str(def.get("starter_name", starter))
	)
	var starter_l := Label.new()
	starter_l.name = "LeaderStarter_%s" % leader_id
	starter_l.text = I18n.t("leader.starter", {"name": starter_name})
	starter_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	starter_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	starter_l.clip_text = true
	starter_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	starter_l.add_theme_font_override("font", HomeTabBar.bold_font())
	starter_l.add_theme_font_size_override("font_size", 15)
	starter_l.add_theme_color_override("font_color", UiArt.COL_INK)
	starter_l.add_theme_stylebox_override(
		"normal", CHROME.pill_label_style(Color(UiArt.COL_PAPER_HI, 0.86), 17, 28.0, 8.0)
	)
	CHROME.place(body, starter_l, CHROME.STARTER_POS, CHROME.STARTER_SIZE)
	var starter_icon := TextureRect.new()
	starter_icon.name = "LeaderStarterIcon_%s" % leader_id
	starter_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	starter_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	starter_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	starter_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	starter_icon.texture = UiIcons.texture("cat", UiArt.COL_WOOD)
	CHROME.place(body, starter_icon, CHROME.STARTER_POS + Vector2(8, 8.5), Vector2(17, 17))

	build_habit_row(body, leader_id, def)


static func build_habit_row(body: Control, leader_id: String, def: Dictionary) -> void:
	var habit_id := leader_affinity_habit(def)
	if habit_id == "":
		return
	var row := Control.new()
	row.name = "LeaderHabit_%s" % leader_id
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CHROME.place(body, row, CHROME.HABIT_POS, CHROME.HABIT_SIZE)
	var dot := HabitBadge.make_dot(habit_id, 22.0, false)
	CHROME.place(row, dot, Vector2(2, 3), Vector2(22, 22))
	var label := Label.new()
	label.name = "LeaderHabitLabel_%s" % leader_id
	label.text = I18n.t("leader.recommend_habit", {"habit": habit_display_name(habit_id)})
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.82))
	CHROME.place(row, label, Vector2(30, 2), Vector2(CHROME.HABIT_SIZE.x - 30.0, 26))


static func leader_affinity_habit(def: Dictionary) -> String:
	var raw: Variant = def.get("affinity", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return ""
	var habits: Variant = (raw as Dictionary).get("habits", [])
	if typeof(habits) != TYPE_ARRAY or (habits as Array).is_empty():
		return ""
	return str((habits as Array)[0])


static func habit_display_name(habit_id: String) -> String:
	var fallback := habit_id
	var path := "res://data/habits/%s.json" % habit_id
	if GameAssets.exists(path):
		var raw: Variant = GameAssets.json(path)
		if typeof(raw) == TYPE_DICTIONARY:
			fallback = str((raw as Dictionary).get("name", habit_id))
	return I18n.content_text("habits", habit_id, "name", fallback)


static func build_info_column(body: Control, leader_id: String, def: Dictionary) -> void:
	## 右列：名字 40 → 定位短句 → 被动框 → 成长阶段框。
	var name_l := Label.new()
	name_l.name = "LeaderName_%s" % leader_id
	name_l.text = I18n.content_text("leaders", leader_id, "name", str(def.get("name", leader_id)))
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.add_theme_font_override("font", HomeTabBar.bold_font())
	name_l.add_theme_font_size_override("font_size", 40)
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	CHROME.place(body, name_l, CHROME.NAME_POS, Vector2(404, 50))

	var blurb := Label.new()
	blurb.name = "LeaderBlurb_%s" % leader_id
	blurb.text = I18n.t("leader.blurb.%s" % leader_id)
	blurb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blurb.clip_text = true
	blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	blurb.add_theme_font_override("font", HomeTabBar.bold_font())
	blurb.add_theme_font_size_override("font_size", 20)
	blurb.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.92))
	CHROME.place(body, blurb, CHROME.BLURB_POS, Vector2(404, 32))

	build_passive_box(body, leader_id, def)
	build_stage_box(body, leader_id, def)


static func build_passive_box(body: Control, leader_id: String, def: Dictionary) -> void:
	var box := Panel.new()
	box.name = "LeaderPassiveBox_%s" % leader_id
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", CHROME.flat(Color(UiArt.COL_PAPER_HI, 0.62), 20))
	CHROME.place(body, box, CHROME.PASSIVE_BOX_POS, CHROME.PASSIVE_BOX_SIZE)

	var prefix := Label.new()
	prefix.name = "LeaderPassivePrefix_%s" % leader_id
	prefix.text = I18n.t("leader.passive_prefix")
	prefix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prefix.add_theme_font_override("font", HomeTabBar.bold_font())
	prefix.add_theme_font_size_override("font_size", 15)
	prefix.add_theme_color_override("font_color", UiArt.COL_ACCENT_DK)
	CHROME.place(box, prefix, Vector2(14, 4), Vector2(180, 24))

	var passive_l := Label.new()
	passive_l.name = "LeaderPassive_%s" % leader_id
	passive_l.text = I18n.content_text("leaders", leader_id, "passive", str(def.get("passive", "")))
	passive_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passive_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	passive_l.add_theme_font_size_override("font_size", 16)
	passive_l.add_theme_constant_override("line_spacing", -8)
	passive_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	CHROME.place(box, passive_l, Vector2(14, 26), Vector2(376, 74))


static func build_stage_box(body: Control, leader_id: String, def: Dictionary) -> void:
	## 成长阶段框：标题 + 阶段详情切换钮 + 折叠时 3 个回合小格 / 展开时框内滚动显示完整三行阶段文案。
	var box := Panel.new()
	box.name = "LeaderStagesBox_%s" % leader_id
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", CHROME.flat(Color(UiArt.COL_PAPER_MID, 0.4), 22))
	CHROME.place(body, box, CHROME.STAGES_BOX_POS, CHROME.STAGES_BOX_SIZE)

	var label := Label.new()
	label.name = "LeaderStagesLabel_%s" % leader_id
	label.text = I18n.t("leader.stages_label")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	CHROME.place(box, label, Vector2(14, 4), Vector2(180, 28))

	var scroll := ScrollContainer.new()
	scroll.name = "LeaderStagesScroll_%s" % leader_id
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.focus_mode = Control.FOCUS_NONE
	scroll.visible = false
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	CHROME.place(box, scroll, CHROME.STAGES_INNER_POS, CHROME.STAGES_INNER_SIZE)

	var detail := Label.new()
	detail.name = "LeaderStagesDetail_%s" % leader_id
	detail.text = "\n".join(SkillInfoCopy.leader_stage_rows(def))
	detail.visible = false
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.custom_minimum_size = Vector2(CHROME.STAGES_INNER_SIZE.x - 6.0, 0.0)
	detail.add_theme_font_size_override("font_size", 13)
	detail.add_theme_constant_override("line_spacing", -6)
	detail.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(detail)

	var steps := HBoxContainer.new()
	steps.name = "LeaderStageSteps_%s" % leader_id
	steps.add_theme_constant_override("separation", 8)
	steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CHROME.place(box, steps, CHROME.STAGES_INNER_POS, CHROME.STAGES_INNER_SIZE)
	var stages: Variant = def.get("stages", [])
	if typeof(stages) == TYPE_ARRAY:
		for pos in (stages as Array).size():
			var entry: Variant = (stages as Array)[pos]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			steps.add_child(make_stage_step(leader_id, pos, entry as Dictionary))

	## 旧摘要行保留节点与文案/tooltip 契约，但折叠态改由 3 小格呈现 → 默认隐藏。
	var summary := Label.new()
	summary.name = "LeaderStages_%s" % leader_id
	summary.text = SkillInfoCopy.leader_stage_line(def)
	summary.tooltip_text = SkillInfoCopy.leader_stage_tooltip(def)
	summary.visible = false
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(summary)

	var toggle := Button.new()
	toggle.name = "LeaderStagesToggle_%s" % leader_id
	toggle.text = I18n.t("leader.stages_toggle")
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.mouse_filter = Control.MOUSE_FILTER_STOP
	toggle.add_theme_font_override("font", HomeTabBar.bold_font())
	toggle.add_theme_font_size_override("font_size", 15)
	toggle.add_theme_color_override("font_color", UiArt.COL_INK)
	toggle.add_theme_color_override("font_hover_color", UiArt.COL_INK)
	toggle.add_theme_color_override("font_pressed_color", UiArt.COL_INK)
	toggle.add_theme_color_override("font_focus_color", UiArt.COL_INK)
	toggle.add_theme_stylebox_override(
		"normal", CHROME.pill_label_style(Color(UiArt.COL_PAPER_HI, 0.9), 16, 8.0, 8.0)
	)
	toggle.add_theme_stylebox_override(
		"hover", CHROME.pill_label_style(UiArt.COL_PAPER_HI, 16, 8.0, 8.0)
	)
	toggle.add_theme_stylebox_override(
		"pressed", CHROME.pill_label_style(UiArt.COL_PAPER, 16, 8.0, 8.0)
	)
	toggle.add_theme_stylebox_override("focus", CHROME.transparent_style(16))
	toggle.pressed.connect(
		func() -> void:
			var expanded := not scroll.visible
			scroll.visible = expanded
			detail.visible = expanded
			scroll.scroll_vertical = 0
			steps.visible = not expanded
			toggle.text = (I18n.t("leader.stages_collapse" if expanded else "leader.stages_toggle"))
	)
	CHROME.place(
		box, toggle, Vector2(CHROME.STAGES_BOX_SIZE.x - 14.0 - 100.0, 4.0), Vector2(100, 32)
	)


static func make_stage_step(leader_id: String, pos: int, stage: Dictionary) -> Control:
	var tile := PanelContainer.new()
	tile.name = "LeaderStageStep_%s_%d" % [leader_id, pos]
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(0, CHROME.STAGES_INNER_SIZE.y)
	## 阶段名固定 2 行高（中英一致），三格基线不随文案长短跳动。
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override(
		"panel", CHROME.pill_label_style(Color(UiArt.COL_PAPER_HI, 0.8), 16, 4.0, 4.0)
	)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	tile.add_child(col)

	var round_l := Label.new()
	round_l.name = "LeaderStageRound_%s_%d" % [leader_id, pos]
	round_l.text = I18n.t("leader.stage_round", {"round": int(stage.get("at_round", 0))})
	round_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	round_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	round_l.add_theme_font_size_override("font_size", 13)
	round_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.9))
	col.add_child(round_l)

	var idx := int(stage.get("index", pos + 1))
	var stage_name := I18n.content_text(
		"leaders", leader_id, "stage%d_name" % idx, str(stage.get("name", ""))
	)
	var name_l := Label.new()
	name_l.name = "LeaderStageName_%s_%d" % [leader_id, pos]
	name_l.text = stage_name
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.custom_minimum_size = Vector2(0, 46)
	name_l.add_theme_font_override("font", HomeTabBar.bold_font())
	name_l.add_theme_font_size_override("font_size", 15)
	name_l.add_theme_constant_override("line_spacing", -8)
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(name_l)
	return tile


static func build_selected_badge(body: Control, leader_id: String) -> void:
	var text := I18n.t("leader.selected")
	var w := ceilf(12.0 + 18.0 + 4.0 + CHROME.text_width(text, 18) + 12.0)
	var badge := Panel.new()
	badge.name = "LeaderSelectedBadge_%s" % leader_id
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	badge.add_theme_stylebox_override(
		"panel", CHROME.flat(UiArt.COL_ACCENT, int(CHROME.SELECTED_BADGE_H / 2.0))
	)
	CHROME.place(
		body,
		badge,
		Vector2(CHROME.CARD_W - 20.0 - w, CHROME.SELECTED_BADGE_Y),
		Vector2(w, CHROME.SELECTED_BADGE_H)
	)
	var icon := TextureRect.new()
	icon.name = "LeaderSelectedIcon_%s" % leader_id
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = UiIcons.texture("accept", UiArt.COL_PAPER_HI)
	CHROME.place(badge, icon, Vector2(12, 9), Vector2(18, 18))
	var label := Label.new()
	label.name = "LeaderSelectedLabel_%s" % leader_id
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	CHROME.place(badge, label, Vector2(34, 3), Vector2(w - 46.0, 30))


static func plate_style(selected: bool) -> StyleBoxFlat:
	if selected:
		return CHROME.flat(Color(UiArt.COL_PAPER_HI, 0.85), 32)
	return CHROME.flat(Color(UiArt.COL_PAPER_MID, 0.5), 32)


static func card_style(selected: bool) -> StyleBoxFlat:
	## 纸卡：未选纸底 + 柔影；选中暖橙纸底 + 橙棕柔影；两者均无描边。
	if selected:
		return CHROME.flat(
			CHROME.COL_SELECTED, CHROME.CARD_RADIUS, CHROME.COL_WARM_SHADOW, 26, Vector2(0, 10)
		)
	return CHROME.flat(
		Color(UiArt.COL_PAPER_HI, 0.95),
		CHROME.CARD_RADIUS,
		Color(UiArt.COL_SHADOW, 0.13),
		16,
		Vector2(0, 6)
	)


static func set_card_selected(card: Control, leader_id: String, selected: bool) -> void:
	## 选中态：换卡片纸底 / 精灵纸底并切换右上「已选」橙胶囊显隐（纯换色块，不加描边）。
	if card == null:
		return
	card.add_theme_stylebox_override("panel", card_style(selected))
	var badge := card.find_child("LeaderSelectedBadge_%s" % leader_id, true, false) as Control
	if badge != null:
		badge.visible = selected
	var plate := card.find_child("LeaderSpritePlate_%s" % leader_id, true, false) as Panel
	if plate != null:
		plate.add_theme_stylebox_override("panel", plate_style(selected))
