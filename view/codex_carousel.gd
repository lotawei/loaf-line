class_name CodexCarousel
extends RefCounted

## 图鉴棋子页 2.5D 轮播块（从 view/codex_units_view.gd 迁出，队列 `codex-carousel-extract`）：
## 拖动层 `CodexCarouselDrag` + 中卡 400×520 + 左右侧卡 220×300（rotate ±8°/scale .86/opacity .55）
## + 圆形箭头（chevron_left/right）+ 24 个圆点。
## 全 static、host 为宿主视图实例，动态读 host._catalog/_ids/_index/_carousel_layer/_drag/_dots_row
## 并调 host._place/_bold_font；不反向引用宿主类（避免 class_name 循环）。
## 不新增 public 入口、不改节点名/尺寸/配色/透明度/信号接线；轮播与详情卡刷新（_refresh_detail）仍由宿主做。

const PAGE_W := 720.0
const CAROUSEL_TOP := 4.0
const CENTER_SIZE := Vector2(400, 520)
const CENTER_POS := Vector2(160, 26)
const SIDE_SIZE := Vector2(220, 300)
const SIDE_TOP := 122.0
const SIDE_LEFT_X := 4.0
const SIDE_RIGHT_X := 496.0
const SIDE_ALPHA := 0.86
const ARROW_SIZE := 64.0
const ARROW_Y := 254.0
const CENTER_RADIUS := 48
const SIDE_RADIUS := 36
const DOTS_Y := 560.0


static func build_carousel(host: RefCounted, hero: Control) -> void:
	host._drag = CodexCarouselDrag.new()
	host._drag.name = "CarouselDragSurface"
	host._drag.mouse_filter = Control.MOUSE_FILTER_STOP
	host._place(hero, host._drag, Vector2(0, CAROUSEL_TOP), Vector2(PAGE_W, 600.0))

	host._carousel_layer = Control.new()
	host._carousel_layer.name = "CodexCarousel"
	host._carousel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._carousel_layer.position = Vector2(0, CAROUSEL_TOP)
	host._carousel_layer.size = Vector2(PAGE_W, 600.0)
	hero.add_child(host._carousel_layer)
	host._drag.setup(host._carousel_layer)
	host._drag.step_requested.connect(host._step)

	host._dots_row = HBoxContainer.new()
	host._dots_row.name = "CarouselDots"
	host._dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	host._dots_row.add_theme_constant_override("separation", 6)
	host._dots_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._place(hero, host._dots_row, Vector2(0, DOTS_Y), Vector2(PAGE_W, 20.0))


static func build_arrows(host: RefCounted, hero: Control) -> void:
	var prev := Button.new()
	prev.name = "BtnCarouselPrev"
	prev.focus_mode = Control.FOCUS_NONE
	prev.tooltip_text = ""
	prev.add_theme_stylebox_override(
		"normal",
		CodexUnitsParts.flat(
			UiArt.COL_PAPER_HI,
			int(ARROW_SIZE / 2.0),
			Color(UiArt.COL_SHADOW, 0.14),
			14,
			Vector2(0, 4)
		)
	)
	prev.add_theme_stylebox_override(
		"hover", CodexUnitsParts.flat(UiArt.COL_PAPER_HI, int(ARROW_SIZE / 2.0))
	)
	prev.add_theme_stylebox_override(
		"pressed", CodexUnitsParts.flat(Color(UiArt.COL_PAPER, 0.95), int(ARROW_SIZE / 2.0))
	)
	prev.add_theme_stylebox_override(
		"focus", CodexUnitsParts.transparent_style(int(ARROW_SIZE / 2.0))
	)
	prev.icon = UiIcons.texture("chevron_left", UiArt.COL_WOOD_DK)
	prev.expand_icon = true
	prev.add_theme_constant_override("icon_max_width", 34)
	prev.pressed.connect(host._step.bind(-1))
	host._place(hero, prev, Vector2(12, ARROW_Y), Vector2(ARROW_SIZE, ARROW_SIZE))

	var next := Button.new()
	next.name = "BtnCarouselNext"
	next.focus_mode = Control.FOCUS_NONE
	next.add_theme_stylebox_override(
		"normal",
		CodexUnitsParts.flat(
			UiArt.COL_PAPER_HI,
			int(ARROW_SIZE / 2.0),
			Color(UiArt.COL_SHADOW, 0.14),
			14,
			Vector2(0, 4)
		)
	)
	next.add_theme_stylebox_override(
		"hover", CodexUnitsParts.flat(UiArt.COL_PAPER_HI, int(ARROW_SIZE / 2.0))
	)
	next.add_theme_stylebox_override(
		"pressed", CodexUnitsParts.flat(Color(UiArt.COL_PAPER, 0.95), int(ARROW_SIZE / 2.0))
	)
	next.add_theme_stylebox_override(
		"focus", CodexUnitsParts.transparent_style(int(ARROW_SIZE / 2.0))
	)
	next.icon = UiIcons.texture("chevron_right", UiArt.COL_WOOD_DK)
	next.expand_icon = true
	next.add_theme_constant_override("icon_max_width", 34)
	next.pressed.connect(host._step.bind(1))
	host._place(
		hero, next, Vector2(PAGE_W - ARROW_SIZE - 12.0, ARROW_Y), Vector2(ARROW_SIZE, ARROW_SIZE)
	)


static func step(host: RefCounted, delta: int) -> void:
	host.select_index(host._index + delta)


static func refresh_carousel(host: RefCounted) -> void:
	for child in host._carousel_layer.get_children():
		host._carousel_layer.remove_child(child)
		child.queue_free()
	if host._ids.is_empty():
		return
	var n: int = host._ids.size()
	var prev_id: String = host._ids[posmod(host._index - 1, n)]
	var next_id: String = host._ids[posmod(host._index + 1, n)]
	var center_id: String = host._ids[host._index]
	make_side_card(host, prev_id, "CarouselSidePrev", SIDE_LEFT_X, -1)
	make_side_card(host, next_id, "CarouselSideNext", SIDE_RIGHT_X, 1)
	make_center_card(host, center_id)


static func make_side_card(
	host: RefCounted, unit_id: String, node_name: String, x: float, delta: int
) -> Control:
	var btn := Button.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override(
		"normal",
		CodexUnitsParts.flat(
			Color(UiArt.COL_PAPER_HI, SIDE_ALPHA),
			SIDE_RADIUS,
			Color(UiArt.COL_SHADOW, 0.10),
			14,
			Vector2(0, 6)
		)
	)
	btn.add_theme_stylebox_override(
		"hover",
		CodexUnitsParts.flat(
			UiArt.COL_PAPER_HI, SIDE_RADIUS, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6)
		)
	)
	btn.add_theme_stylebox_override(
		"pressed", CodexUnitsParts.flat(Color(UiArt.COL_PAPER_HI, 0.95), SIDE_RADIUS)
	)
	btn.add_theme_stylebox_override("focus", CodexUnitsParts.transparent_style(SIDE_RADIUS))
	btn.pressed.connect(host._on_side_card_pressed.bind(delta))
	host._place(host._carousel_layer, btn, Vector2(x, SIDE_TOP), SIDE_SIZE)
	## 2.5D 侧卡：rotate ±8° / scale 0.86 / opacity 0.55（参数读 motion.json；只改 transform/opacity）。
	var side := UiMotion.carousel_side_transform(float(delta))
	btn.pivot_offset = SIDE_SIZE * 0.5
	btn.rotation_degrees = float(side.get("rotate_deg", 0.0))
	var side_scale := float(side.get("scale", 1.0))
	btn.scale = Vector2(side_scale, side_scale)
	btn.modulate.a = float(side.get("opacity", 1.0))

	var sprite := TextureRect.new()
	sprite.name = "SideSprite"
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex := UnitSprites.load_idle_texture(unit_id)
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	if tex != null:
		sprite.texture = tex
	host._place(btn, sprite, Vector2(20, 22), Vector2(180, 180))

	var def: Dictionary = host._catalog.get_unit(unit_id)
	var name_l := Label.new()
	name_l.name = "SideName"
	name_l.text = I18n.content_text("units", unit_id, "name", str(def.get("name", unit_id)))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.add_theme_font_size_override("font_size", 24)
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	host._place(btn, name_l, Vector2(0, 200), Vector2(220, 34))
	if not host.is_seen(unit_id):
		## 「未遇见」角标：底部居中纸胶囊（无描边、不压暗立绘）。
		var unseen: PanelContainer = CodexUnitsParts.make_unseen_chip(
			I18n.t("collection.unseen"), "%sUnseen" % node_name
		)
		host._place(btn, unseen, Vector2(66, 264), Vector2(88, 28))

	var rarity := str(def.get("rarity", "common"))
	var rarity_l := Label.new()
	rarity_l.name = "SideRarity"
	rarity_l.text = SkillInfoCopy.rarity_label(rarity)
	rarity_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rarity_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rarity_l.add_theme_font_size_override("font_size", 18)
	rarity_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.62))
	host._place(btn, rarity_l, Vector2(0, 238), Vector2(220, 26))
	return btn


static func on_side_card_pressed(host: RefCounted, delta: int) -> void:
	step(host, delta)


static func make_center_card(host: RefCounted, unit_id: String) -> Control:
	var card := Panel.new()
	card.name = "CarouselCenter"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel",
		CodexUnitsParts.flat(
			UiArt.COL_PAPER_HI, CENTER_RADIUS, Color(UiArt.COL_SHADOW, 0.14), 22, Vector2(0, 10)
		)
	)
	host._place(host._carousel_layer, card, CENTER_POS, CENTER_SIZE)

	var halo := Panel.new()
	halo.name = "CarouselCenterHalo"
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_ACCENT_LT, 0.38), 999, 0)
	)
	host._place(card, halo, Vector2(80, 96), Vector2(240, 84))

	var sprite := TextureRect.new()
	sprite.name = "CarouselCenterSprite"
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex := UnitSprites.load_idle_texture(unit_id)
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	if tex != null:
		sprite.texture = tex
	host._place(card, sprite, Vector2(46, 58), Vector2(308, 308))

	var base := Panel.new()
	base.name = "CarouselCenterBase"
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_PAPER_MID, 0.72), 999, 0)
	)
	host._place(card, base, Vector2(70, 350), Vector2(260, 46))

	var model := SkillInfoCopy.build(host._catalog, unit_id, 1, {})
	var name_l := Label.new()
	name_l.name = "CarouselCenterName"
	name_l.text = str(model.get("name", unit_id))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = name_l.text
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.add_theme_font_size_override("font_size", 42)
	name_l.add_theme_font_override("font", host._bold_font())
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	host._place(card, name_l, Vector2(12, 398), Vector2(376, 58))
	if host.is_star3(unit_id):
		## 3★ 达成角标：卡左上角橙金胶囊（与未遇见角标左右分置、不遮名字/立绘、无描边）。
		var star3: PanelContainer = CodexUnitsParts.make_star3_chip(
			I18n.t("collection.star3_short"), "CarouselCenterStar3"
		)
		host._place(card, star3, Vector2(14, 14), Vector2(52, 28))
	if not host.is_seen(unit_id):
		## 「未遇见」角标：卡右上角（不遮名字/立绘、不压暗、不描边）。
		var unseen: PanelContainer = CodexUnitsParts.make_unseen_chip(
			I18n.t("collection.unseen"), "CarouselCenterUnseen"
		)
		host._place(card, unseen, Vector2(300, 14), Vector2(84, 30))

	var chips := HBoxContainer.new()
	chips.name = "CarouselCenterChips"
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 8)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._place(card, chips, Vector2(12, 462), Vector2(376, 38))
	chips.add_child(make_chip(str(model.get("rarity_label", "")), Color(UiArt.COL_PAPER_MID, 0.8)))
	chips.add_child(make_chip(str(model.get("row_label", "")), Color(UiArt.COL_ACCENT_LT, 0.55)))
	for raw_habit in model.get("habits", []):
		if typeof(raw_habit) != TYPE_DICTIONARY:
			continue
		var hname := str((raw_habit as Dictionary).get("name", ""))
		if hname != "":
			chips.add_child(make_chip(hname, Color(UiArt.COL_TEAL, 0.16)))
	return card


static func make_chip(text: String, fill: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	chip.add_theme_stylebox_override("panel", sb)
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	chip.add_child(label)
	return chip


static func refresh_dots(host: RefCounted) -> void:
	for child in host._dots_row.get_children():
		host._dots_row.remove_child(child)
		child.queue_free()
	for i in host._ids.size():
		var dot := Panel.new()
		dot.name = "CarouselDot_%d" % i
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.set_meta("active", i == host._index)
		var active: bool = i == host._index
		dot.custom_minimum_size = Vector2(26 if active else 10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override(
			"panel", CodexUnitsParts.flat(UiArt.COL_ACCENT if active else Color("D9C4A6"), 5)
		)
		host._dots_row.add_child(dot)
