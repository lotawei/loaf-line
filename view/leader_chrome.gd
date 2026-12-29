class_name LeaderChrome
extends RefCounted

## 带队人选择页 v2 外壳块（队列 `leader-parts-split`；设计 docs/design/ui-redesign/ux-refresh.md §2）。
## 常量真值（LEADER_ORDER / 布局坐标 / 配色）+ 样式 helper（flat / transparent_style / pill_label_style /
## place / text_width）+ 页面外壳构建（build_chrome / build_header / build_card_list / build_continue /
## build_bottom_bar）。卡片构建块在 view/leader_cards.gd（单向复用本文件；本文件不引用它，卡片经
## host._make_card 回调解耦）。
## 全 static：host 为 view/leader_screen.gd 的实例，动态读写 host._root / host._canvas /
## host._content / host._cards / host._btn_go / host._btn_go_gradient / host._btn_continue / host._hooks
## 并调 host._select / host._on_go / host._apply_safe_insets / host._make_card；不反向引用宿主类。

## 固定展示顺序：暖垫店长、公园巡查员、浴场救生员（真值在此，宿主与 parts 留同名常量别名）。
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
		list.add_child(host._make_card(str(item[0]), item[1] as Dictionary))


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
