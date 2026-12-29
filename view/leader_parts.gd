class_name LeaderParts
extends RefCounted

## 带队人选择页 v2（队列 `ux-leader-v2`；设计 docs/design/ui-redesign/ux-refresh.md §2）。
## 三张 664×356 纸卡（y=166/538/910 间距 16 圆角 36）+ 左列 196×216 精灵纸底 / 184 精灵 /
## 起始·推荐胶囊 + 右列名字 40 / 定位短句 / 被动框 / 成长阶段框（3 回合小格，展开在框内滚动看完整
## 阶段文案）+ Header `LeaderCountPill` + 底部悬浮栏（返回 112×96 + 出发渐变 CTA）+ `BtnLeaderContinue`。
## 全 static：host 为 view/leader_screen.gd 的实例，动态读写 host._root / host._canvas /
## host._content / host._cards / host._btn_go / host._btn_go_gradient / host._btn_continue / host._hooks
## 并调 host._select / host._on_go / host._apply_safe_insets；不反向引用宿主类。

## 固定展示顺序：暖垫店长、公园巡查员、浴场救生员（真值在此，宿主留同名常量别名）。
const LEADER_ORDER := ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]

const HEADER_POS := Vector2(28, 44)
const HEADER_SIZE := Vector2(664, 108)
const COUNT_PILL_POS := Vector2(496, 20)
const COUNT_PILL_SIZE := Vector2(168, 44)
const CARD_X := 28.0
const CARD_TOP := 166.0
const CARD_W := 664.0
const CARD_H := 356.0
const CARD_GAP := 16.0
const CARD_RADIUS := 36
const PLATE_POS := Vector2(24, 28)
const PLATE_SIZE := Vector2(196, 216)
const SPRITE_POS := Vector2(30, 44)
const SPRITE_SIZE := Vector2(184, 184)
const STARTER_POS := Vector2(24, 252)
const STARTER_SIZE := Vector2(196, 34)
const HABIT_POS := Vector2(24, 292)
const HABIT_SIZE := Vector2(196, 30)
const NAME_POS := Vector2(236, 4)
const BLURB_POS := Vector2(236, 68)
const PASSIVE_BOX_POS := Vector2(236, 104)
const PASSIVE_BOX_SIZE := Vector2(404, 108)
const STAGES_BOX_POS := Vector2(236, 216)
const STAGES_BOX_SIZE := Vector2(404, 126)
const STAGES_INNER_POS := Vector2(14, 42)
const STAGES_INNER_SIZE := Vector2(376, 80)
const SELECTED_BADGE_Y := 18.0
const SELECTED_BADGE_H := 36.0
const CONTINUE_POS := Vector2(32, 1280)
const CONTINUE_SIZE := Vector2(656, 72)
const BOTTOM_BAR_POS := Vector2(32, 1396)
const BOTTOM_BAR_SIZE := Vector2(656, 124)
const BACK_POS := Vector2(12, 14)
const BACK_SIZE := Vector2(112, 96)
const GO_POS := Vector2(136, 14)
const GO_SIZE := Vector2(508, 96)
const COL_SELECTED := Color("FFEAD9")
const COL_DISABLED := Color("EAD3AE")
const COL_DISABLED_TEXT := Color("9A8470")
const COL_WARM_SHADOW := Color(0.705882, 0.337255, 0.121569, 0.34)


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


static func pill_label_style(
	fill: Color, radius: int, pad_left: float, pad_right: float
) -> StyleBoxFlat:
	var sb := flat(fill, radius)
	sb.content_margin_left = pad_left
	sb.content_margin_right = pad_right
	return sb


static func place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	node.position = pos
	node.size = node_size
	parent.add_child(node)


static func text_width(text: String, font_size: int) -> float:
	var font := HomeTabBar.bold_font()
	if font == null:
		return 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func build_chrome(host, parent: Control) -> Control:
	var root := Control.new()
	root.name = "LeaderScreen"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	parent.add_child(root)
	host._root = root

	root.add_child(UiArt.make_background())
	var scrim := ColorRect.new()
	scrim.name = "LeaderScrim"
	scrim.color = Color(UiArt.COL_PAPER, 0.62)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(scrim)

	## 与 run_demo 同一套安全区：逻辑画布 720×1560 整体缩进刘海 / 底部横条安全区内。
	var canvas := LogicalCanvas.new()
	canvas.name = "LogicalCanvas"
	root.add_child(canvas)
	canvas.set_safe_insets(DisplayLayout.current_insets())
	host._canvas = canvas
	var vp := root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(host._apply_safe_insets):
		vp.size_changed.connect(host._apply_safe_insets)

	var content := Control.new()
	content.name = "LeaderContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(content)
	host._content = content

	var leaders := LeaderCatalog.new()
	leaders.load_all()
	var ordered: Array = []
	for leader_id in LEADER_ORDER:
		var def: Dictionary = leaders.get_leader(leader_id)
		if not def.is_empty():
			ordered.append([leader_id, def])
	build_header(content, ordered.size())
	build_card_list(host, content, ordered)
	build_continue(host, content)
	build_bottom_bar(host, content)
	## 切页入场：整屏上浮 12px + 淡入 0.24s（首帧才应用起始态，golden 暂停态保持稳态）。
	UiMotionAnimator.attach_rise(content)
	return root


static func build_header(content: Control, count: int) -> void:
	var header := Control.new()
	header.name = "LeaderHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(content, header, HEADER_POS, HEADER_SIZE)

	var title := Label.new()
	title.name = "LeaderTitle"
	title.text = I18n.t("leader.title")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", HomeTabBar.bold_font())
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	place(header, title, Vector2(0, 0), Vector2(text_width(title.text, 56) + 2.0, 74))

	var subtitle := Label.new()
	subtitle.name = "LeaderSubtitle"
	subtitle.text = I18n.t("leader.subtitle")
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.clip_text = true
	subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	var sub_w := HEADER_SIZE.x - COUNT_PILL_SIZE.x - 16.0
	place(header, subtitle, Vector2(0, 68), Vector2(sub_w, 30))

	## 可选数量纸胶囊（3 位可选）：cat 图标 22 橙 + 20 号粗体。
	var pill := Panel.new()
	pill.name = "LeaderCountPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override(
		"panel",
		flat(Color(UiArt.COL_PAPER_HI, 0.9), 22, Color(UiArt.COL_SHADOW, 0.10), 12, Vector2(0, 4))
	)
	place(header, pill, COUNT_PILL_POS, COUNT_PILL_SIZE)
	var cat := TextureRect.new()
	cat.name = "LeaderCountIcon"
	cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cat.texture = UiIcons.texture("cat", UiArt.COL_ACCENT)
	place(pill, cat, Vector2(14, 11), Vector2(22, 22))
	var count_l := Label.new()
	count_l.name = "LeaderCountLabel"
	count_l.text = I18n.t("leader.count_pill", {"count": count})
	count_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_l.add_theme_font_override("font", HomeTabBar.bold_font())
	count_l.add_theme_font_size_override("font_size", 20)
	count_l.add_theme_color_override("font_color", UiArt.COL_INK)
	count_l.clip_text = true
	count_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place(pill, count_l, Vector2(44, 6), Vector2(COUNT_PILL_SIZE.x - 54.0, 32))


static func build_card_list(host, content: Control, ordered: Array) -> void:
	## 绝对区 (28,166) 664×1100：三张卡各 356 高 + 16 隙 = 1100，正好铺满。
	var list := VBoxContainer.new()
	list.name = "LeaderCardList"
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_theme_constant_override("separation", int(CARD_GAP))
	var list_h := CARD_H * float(ordered.size()) + CARD_GAP * float(maxi(ordered.size() - 1, 0))
	place(content, list, Vector2(CARD_X, CARD_TOP), Vector2(CARD_W, list_h))
	for entry in ordered:
		var item: Array = entry
		list.add_child(make_card(host, str(item[0]), item[1] as Dictionary))


static func build_continue(host, content: Control) -> void:
	## 有断点存档时才显示（app_shell 刷新显隐与摘要文本）；无存档时不显示。
	var btn_continue := Button.new()
	btn_continue.name = "BtnLeaderContinue"
	btn_continue.text = I18n.t("leader.continue")
	btn_continue.visible = false
	btn_continue.focus_mode = Control.FOCUS_NONE
	btn_continue.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_continue.clip_text = true
	btn_continue.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn_continue.add_theme_font_override("font", HomeTabBar.bold_font())
	btn_continue.add_theme_font_size_override("font_size", 24)
	btn_continue.add_theme_color_override("font_color", UiArt.COL_INK)
	btn_continue.add_theme_color_override("font_hover_color", UiArt.COL_INK)
	btn_continue.add_theme_color_override("font_pressed_color", UiArt.COL_INK)
	btn_continue.add_theme_color_override("font_focus_color", UiArt.COL_INK)
	var normal := pill_label_style(Color(UiArt.COL_PAPER_HI, 0.9), 28, 24.0, 56.0)
	normal.shadow_color = Color(UiArt.COL_SHADOW, 0.10)
	normal.shadow_size = 12
	normal.shadow_offset = Vector2(0, 4)
	btn_continue.add_theme_stylebox_override("normal", normal)
	btn_continue.add_theme_stylebox_override(
		"hover", pill_label_style(UiArt.COL_PAPER_HI, 28, 24.0, 56.0)
	)
	btn_continue.add_theme_stylebox_override(
		"pressed", pill_label_style(UiArt.COL_PAPER, 28, 24.0, 56.0)
	)
	btn_continue.add_theme_stylebox_override("focus", transparent_style(28))
	btn_continue.icon = UiIcons.texture("rotate_ccw", UiArt.COL_WOOD_DK)
	btn_continue.add_theme_constant_override("icon_max_width", 26)
	btn_continue.add_theme_constant_override("h_separation", 12)
	btn_continue.pressed.connect(
		func() -> void:
			if host._hooks.has("on_continue"):
				host._hooks["on_continue"].call()
	)
	place(content, btn_continue, CONTINUE_POS, CONTINUE_SIZE)
	var chevron := TextureRect.new()
	chevron.name = "LeaderContinueChevron"
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chevron.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	chevron.texture = UiIcons.texture("chevron_right", UiArt.COL_WOOD_DK)
	place(btn_continue, chevron, Vector2(CONTINUE_SIZE.x - 48.0, 24.0), Vector2(24, 24))
	host._btn_continue = btn_continue


static func build_bottom_bar(host, content: Control) -> void:
	var bar := Panel.new()
	bar.name = "LeaderBottomBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override(
		"panel",
		flat(Color(UiArt.COL_PAPER_HI, 0.97), 44, Color(UiArt.COL_SHADOW, 0.13), 18, Vector2(0, 6))
	)
	place(content, bar, BOTTOM_BAR_POS, BOTTOM_BAR_SIZE)

	var back := Button.new()
	back.name = "BtnLeaderBack"
	back.text = I18n.t("leader.back")
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_override("font", HomeTabBar.bold_font())
	back.add_theme_font_size_override("font_size", 24)
	back.add_theme_color_override("font_color", UiArt.COL_INK)
	back.add_theme_color_override("font_hover_color", UiArt.COL_INK)
	back.add_theme_color_override("font_pressed_color", UiArt.COL_INK)
	back.add_theme_color_override("font_focus_color", UiArt.COL_INK)
	back.add_theme_stylebox_override("normal", flat(UiArt.COL_PAPER, 30))
	back.add_theme_stylebox_override("hover", flat(UiArt.COL_PAPER_HI, 30))
	back.add_theme_stylebox_override("pressed", flat(UiArt.COL_PAPER_MID, 30))
	back.add_theme_stylebox_override("focus", transparent_style(30))
	back.icon = UiIcons.texture("back", UiArt.COL_INK)
	back.add_theme_constant_override("icon_max_width", 26)
	back.add_theme_constant_override("h_separation", 4)
	back.pressed.connect(
		func() -> void:
			if host._hooks.has("on_back"):
				host._hooks["on_back"].call()
	)
	place(bar, back, BACK_POS, BACK_SIZE)

	## 出发 CTA：渐变底（UiGradientRect）+ 透明按钮叠层；未选禁用换纸灰底、隐藏渐变。
	var gradient := UiGradientRect.new()
	gradient.name = "LeaderGoGradient"
	gradient.setup(
		UiArt.COL_ACCENT_LT,
		UiArt.COL_ACCENT,
		32,
		Color(UiArt.COL_ACCENT_DK, 0.34),
		Vector2(0, 8),
		20
	)
	place(bar, gradient, GO_POS, GO_SIZE)
	gradient.visible = false
	host._btn_go_gradient = gradient

	var btn_go := Button.new()
	btn_go.name = "BtnLeaderGo"
	btn_go.text = I18n.t("leader.go")
	btn_go.focus_mode = Control.FOCUS_NONE
	btn_go.disabled = true
	btn_go.add_theme_font_override("font", HomeTabBar.bold_font())
	btn_go.add_theme_font_size_override("font_size", 42)
	for state in ["normal", "hover", "pressed", "focus"]:
		btn_go.add_theme_stylebox_override(state, transparent_style(32))
	btn_go.add_theme_stylebox_override("disabled", flat(COL_DISABLED, 32))
	btn_go.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	btn_go.add_theme_color_override("font_hover_color", UiArt.COL_PAPER_HI)
	btn_go.add_theme_color_override("font_pressed_color", Color(UiArt.COL_PAPER_HI, 0.86))
	btn_go.add_theme_color_override("font_focus_color", UiArt.COL_PAPER_HI)
	btn_go.add_theme_color_override("font_disabled_color", COL_DISABLED_TEXT)
	btn_go.icon = UiIcons.texture("swords", Color.WHITE)
	btn_go.add_theme_color_override("icon_normal_color", UiArt.COL_PAPER_HI)
	btn_go.add_theme_color_override("icon_hover_color", UiArt.COL_PAPER_HI)
	btn_go.add_theme_color_override("icon_pressed_color", Color(UiArt.COL_PAPER_HI, 0.86))
	btn_go.add_theme_color_override("icon_focus_color", UiArt.COL_PAPER_HI)
	btn_go.add_theme_color_override("icon_disabled_color", COL_DISABLED_TEXT)
	btn_go.add_theme_constant_override("icon_max_width", 36)
	btn_go.add_theme_constant_override("h_separation", 12)
	btn_go.pressed.connect(host._on_go)
	place(bar, btn_go, GO_POS, GO_SIZE)
	host._btn_go = btn_go


static func make_card(host, leader_id: String, def: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.name = "LeaderCard_%s" % leader_id
	card.add_theme_stylebox_override("panel", card_style(false))
	card.custom_minimum_size = Vector2(0, CARD_H)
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
	place(body, plate, PLATE_POS, PLATE_SIZE)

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
	place(body, sprite, SPRITE_POS, SPRITE_SIZE)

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
		"normal", pill_label_style(Color(UiArt.COL_PAPER_HI, 0.86), 17, 28.0, 8.0)
	)
	place(body, starter_l, STARTER_POS, STARTER_SIZE)
	var starter_icon := TextureRect.new()
	starter_icon.name = "LeaderStarterIcon_%s" % leader_id
	starter_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	starter_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	starter_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	starter_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	starter_icon.texture = UiIcons.texture("cat", UiArt.COL_WOOD)
	place(body, starter_icon, STARTER_POS + Vector2(8, 8.5), Vector2(17, 17))

	build_habit_row(body, leader_id, def)


static func build_habit_row(body: Control, leader_id: String, def: Dictionary) -> void:
	var habit_id := leader_affinity_habit(def)
	if habit_id == "":
		return
	var row := Control.new()
	row.name = "LeaderHabit_%s" % leader_id
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(body, row, HABIT_POS, HABIT_SIZE)
	var dot := HabitBadge.make_dot(habit_id, 22.0, false)
	place(row, dot, Vector2(2, 3), Vector2(22, 22))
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
	place(row, label, Vector2(30, 2), Vector2(HABIT_SIZE.x - 30.0, 26))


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
	place(body, name_l, NAME_POS, Vector2(404, 50))

	var blurb := Label.new()
	blurb.name = "LeaderBlurb_%s" % leader_id
	blurb.text = I18n.t("leader.blurb.%s" % leader_id)
	blurb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blurb.clip_text = true
	blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	blurb.add_theme_font_override("font", HomeTabBar.bold_font())
	blurb.add_theme_font_size_override("font_size", 20)
	blurb.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.92))
	place(body, blurb, BLURB_POS, Vector2(404, 32))

	build_passive_box(body, leader_id, def)
	build_stage_box(body, leader_id, def)


static func build_passive_box(body: Control, leader_id: String, def: Dictionary) -> void:
	var box := Panel.new()
	box.name = "LeaderPassiveBox_%s" % leader_id
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", flat(Color(UiArt.COL_PAPER_HI, 0.62), 20))
	place(body, box, PASSIVE_BOX_POS, PASSIVE_BOX_SIZE)

	var prefix := Label.new()
	prefix.name = "LeaderPassivePrefix_%s" % leader_id
	prefix.text = I18n.t("leader.passive_prefix")
	prefix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prefix.add_theme_font_override("font", HomeTabBar.bold_font())
	prefix.add_theme_font_size_override("font_size", 15)
	prefix.add_theme_color_override("font_color", UiArt.COL_ACCENT_DK)
	place(box, prefix, Vector2(14, 4), Vector2(180, 24))

	var passive_l := Label.new()
	passive_l.name = "LeaderPassive_%s" % leader_id
	passive_l.text = I18n.content_text("leaders", leader_id, "passive", str(def.get("passive", "")))
	passive_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passive_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	passive_l.add_theme_font_size_override("font_size", 16)
	passive_l.add_theme_constant_override("line_spacing", -8)
	passive_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	place(box, passive_l, Vector2(14, 26), Vector2(376, 74))


static func build_stage_box(body: Control, leader_id: String, def: Dictionary) -> void:
	## 成长阶段框：标题 + 阶段详情切换钮 + 折叠时 3 个回合小格 / 展开时框内滚动显示完整三行阶段文案。
	var box := Panel.new()
	box.name = "LeaderStagesBox_%s" % leader_id
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", flat(Color(UiArt.COL_PAPER_MID, 0.4), 22))
	place(body, box, STAGES_BOX_POS, STAGES_BOX_SIZE)

	var label := Label.new()
	label.name = "LeaderStagesLabel_%s" % leader_id
	label.text = I18n.t("leader.stages_label")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	place(box, label, Vector2(14, 4), Vector2(180, 28))

	var scroll := ScrollContainer.new()
	scroll.name = "LeaderStagesScroll_%s" % leader_id
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.focus_mode = Control.FOCUS_NONE
	scroll.visible = false
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	place(box, scroll, STAGES_INNER_POS, STAGES_INNER_SIZE)

	var detail := Label.new()
	detail.name = "LeaderStagesDetail_%s" % leader_id
	detail.text = "\n".join(SkillInfoCopy.leader_stage_rows(def))
	detail.visible = false
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.custom_minimum_size = Vector2(STAGES_INNER_SIZE.x - 6.0, 0.0)
	detail.add_theme_font_size_override("font_size", 13)
	detail.add_theme_constant_override("line_spacing", -6)
	detail.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(detail)

	var steps := HBoxContainer.new()
	steps.name = "LeaderStageSteps_%s" % leader_id
	steps.add_theme_constant_override("separation", 8)
	steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(box, steps, STAGES_INNER_POS, STAGES_INNER_SIZE)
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
		"normal", pill_label_style(Color(UiArt.COL_PAPER_HI, 0.9), 16, 8.0, 8.0)
	)
	toggle.add_theme_stylebox_override("hover", pill_label_style(UiArt.COL_PAPER_HI, 16, 8.0, 8.0))
	toggle.add_theme_stylebox_override("pressed", pill_label_style(UiArt.COL_PAPER, 16, 8.0, 8.0))
	toggle.add_theme_stylebox_override("focus", transparent_style(16))
	toggle.pressed.connect(
		func() -> void:
			var expanded := not scroll.visible
			scroll.visible = expanded
			detail.visible = expanded
			scroll.scroll_vertical = 0
			steps.visible = not expanded
			toggle.text = (I18n.t("leader.stages_collapse" if expanded else "leader.stages_toggle"))
	)
	place(box, toggle, Vector2(STAGES_BOX_SIZE.x - 14.0 - 100.0, 4.0), Vector2(100, 32))


static func make_stage_step(leader_id: String, pos: int, stage: Dictionary) -> Control:
	var tile := PanelContainer.new()
	tile.name = "LeaderStageStep_%s_%d" % [leader_id, pos]
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(0, STAGES_INNER_SIZE.y)
	## 阶段名固定 2 行高（中英一致），三格基线不随文案长短跳动。
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override(
		"panel", pill_label_style(Color(UiArt.COL_PAPER_HI, 0.8), 16, 4.0, 4.0)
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
	var w := ceilf(12.0 + 18.0 + 4.0 + text_width(text, 18) + 12.0)
	var badge := Panel.new()
	badge.name = "LeaderSelectedBadge_%s" % leader_id
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	badge.add_theme_stylebox_override("panel", flat(UiArt.COL_ACCENT, int(SELECTED_BADGE_H / 2.0)))
	place(body, badge, Vector2(CARD_W - 20.0 - w, SELECTED_BADGE_Y), Vector2(w, SELECTED_BADGE_H))
	var icon := TextureRect.new()
	icon.name = "LeaderSelectedIcon_%s" % leader_id
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = UiIcons.texture("accept", UiArt.COL_PAPER_HI)
	place(badge, icon, Vector2(12, 9), Vector2(18, 18))
	var label := Label.new()
	label.name = "LeaderSelectedLabel_%s" % leader_id
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", HomeTabBar.bold_font())
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	place(badge, label, Vector2(34, 3), Vector2(w - 46.0, 30))


static func plate_style(selected: bool) -> StyleBoxFlat:
	if selected:
		return flat(Color(UiArt.COL_PAPER_HI, 0.85), 32)
	return flat(Color(UiArt.COL_PAPER_MID, 0.5), 32)


static func card_style(selected: bool) -> StyleBoxFlat:
	## 纸卡：未选纸底 + 柔影；选中暖橙纸底 + 橙棕柔影；两者均无描边。
	if selected:
		return flat(COL_SELECTED, CARD_RADIUS, COL_WARM_SHADOW, 26, Vector2(0, 10))
	return flat(
		Color(UiArt.COL_PAPER_HI, 0.95),
		CARD_RADIUS,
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
