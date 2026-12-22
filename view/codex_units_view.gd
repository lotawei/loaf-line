class_name CodexUnitsView
extends RefCounted

## 图鉴「棋子」分段页（设计稿 docs/design/ui-redesign/home-codex-redesign.md §3）：
## 2.5D 轮播（中卡 400×520 + 左右侧卡 220×300 + 圆形箭头 + 圆点）+ 详情卡 + 图鉴墙
## + 下方完整 24 只网格（沿用旧 UnitCard_<id> 结构，首屏切片不是唯一入口）。
## 交互：点箭头 / 点侧卡 / 点圆点 / 点图鉴墙小卡切换当前棋子；首尾循环（取模），24 只全员可达。
## 只读数据（UnitCatalog / StoryCopy / SkillInfoCopy / i18n）；技能详情经 hooks.on_skill_detail
## 交给外层已有 SkillInfoPanel。「全部 N ›」经 hooks.on_show_all 滚到网格。
## 拖动（`CodexCarouselDrag`，每 120px 一格 + 松手 snap 0.32s cubic-bezier + 侧卡 2.5D rotate/scale/opacity）
## 在队列 ui-motion-pass 落地；参数读 data/ui/motion.json → UiMotion。
## 首尾循环（取模），24 只全员可达。
## 只读表现层：不改 sim 规则。

const PAGE_W := 720.0
const HERO_H := 1168.0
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
const DETAIL_POS := Vector2(28, 638)
const DETAIL_SIZE := Vector2(664, 214)
const WALL_TITLE_POS := Vector2(28, 862)
const WALL_TITLE_SIZE := Vector2(300, 42)
const WALL_ALL_POS := Vector2(536, 864)
const WALL_ALL_SIZE := Vector2(156, 40)
const WALL_SHELF_POS := Vector2(28, 912)
const WALL_SHELF_SIZE := Vector2(664, 228)
const WALL_SLICE := 4
const DOTS_Y := 560.0
const GRID_MARGIN := 28

var _catalog: UnitCatalog
var _ids: Array[String] = []
var _index: int = 0
var _hooks: Dictionary = {}
var _page: VBoxContainer
var _carousel_layer: Control
var _drag: CodexCarouselDrag
var _dots_row: HBoxContainer
var _detail_name: Label
var _detail_stats: Label
var _detail_body: Label
var _detail_chips: HBoxContainer
var _detail_btn: Button


func build(parent: Control, catalog: UnitCatalog, hooks: Dictionary = {}) -> Control:
	_catalog = catalog
	_hooks = hooks
	_ids.clear()
	for raw_id in RosterCatalog.pool_ids("pool_24"):
		_ids.append(str(raw_id))
	_index = 0

	_page = VBoxContainer.new()
	_page.name = "CodexUnitsPage"
	_page.custom_minimum_size = Vector2(PAGE_W, 0.0)
	_page.add_theme_constant_override("separation", 0)
	parent.add_child(_page)

	var hero := Control.new()
	hero.name = "CodexHero"
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.custom_minimum_size = Vector2(PAGE_W, HERO_H)
	_page.add_child(hero)

	_build_carousel(hero)
	_build_arrows(hero)
	_build_detail(hero)
	_build_wall(hero)
	_build_grid()
	_refresh()
	return _page


func unit_count() -> int:
	return _ids.size()


func current_index() -> int:
	return _index


func current_unit_id() -> String:
	if _ids.is_empty():
		return ""
	return _ids[clampi(_index, 0, _ids.size() - 1)]


func select_index(index: int) -> void:
	if _ids.is_empty():
		return
	_index = posmod(index, _ids.size())
	_refresh()


func grid_scroll_target() -> int:
	## 网格区在页内的纵向起点（首屏 hero 高度），供「全部 N ›」滚动定位。
	return int(HERO_H)


static func _flat(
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


static func _transparent_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


func _place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	node.position = pos
	node.size = node_size
	parent.add_child(node)


func _bold_font() -> Font:
	return HomeTabBar.bold_font()


func _build_carousel(hero: Control) -> void:
	_drag = CodexCarouselDrag.new()
	_drag.name = "CarouselDragSurface"
	_drag.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(hero, _drag, Vector2(0, CAROUSEL_TOP), Vector2(PAGE_W, 600.0))

	_carousel_layer = Control.new()
	_carousel_layer.name = "CodexCarousel"
	_carousel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carousel_layer.position = Vector2(0, CAROUSEL_TOP)
	_carousel_layer.size = Vector2(PAGE_W, 600.0)
	hero.add_child(_carousel_layer)
	_drag.setup(_carousel_layer)
	_drag.step_requested.connect(_step)

	_dots_row = HBoxContainer.new()
	_dots_row.name = "CarouselDots"
	_dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots_row.add_theme_constant_override("separation", 6)
	_dots_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(hero, _dots_row, Vector2(0, DOTS_Y), Vector2(PAGE_W, 20.0))


func _build_arrows(hero: Control) -> void:
	var prev := Button.new()
	prev.name = "BtnCarouselPrev"
	prev.focus_mode = Control.FOCUS_NONE
	prev.tooltip_text = ""
	prev.add_theme_stylebox_override(
		"normal",
		_flat(
			UiArt.COL_PAPER_HI,
			int(ARROW_SIZE / 2.0),
			Color(UiArt.COL_SHADOW, 0.14),
			14,
			Vector2(0, 4)
		)
	)
	prev.add_theme_stylebox_override("hover", _flat(UiArt.COL_PAPER_HI, int(ARROW_SIZE / 2.0)))
	prev.add_theme_stylebox_override(
		"pressed", _flat(Color(UiArt.COL_PAPER, 0.95), int(ARROW_SIZE / 2.0))
	)
	prev.add_theme_stylebox_override("focus", _transparent_style(int(ARROW_SIZE / 2.0)))
	prev.icon = UiIcons.texture("chevron_left", UiArt.COL_WOOD_DK)
	prev.expand_icon = true
	prev.add_theme_constant_override("icon_max_width", 34)
	prev.pressed.connect(_step.bind(-1))
	_place(hero, prev, Vector2(12, ARROW_Y), Vector2(ARROW_SIZE, ARROW_SIZE))

	var next := Button.new()
	next.name = "BtnCarouselNext"
	next.focus_mode = Control.FOCUS_NONE
	next.add_theme_stylebox_override(
		"normal",
		_flat(
			UiArt.COL_PAPER_HI,
			int(ARROW_SIZE / 2.0),
			Color(UiArt.COL_SHADOW, 0.14),
			14,
			Vector2(0, 4)
		)
	)
	next.add_theme_stylebox_override("hover", _flat(UiArt.COL_PAPER_HI, int(ARROW_SIZE / 2.0)))
	next.add_theme_stylebox_override(
		"pressed", _flat(Color(UiArt.COL_PAPER, 0.95), int(ARROW_SIZE / 2.0))
	)
	next.add_theme_stylebox_override("focus", _transparent_style(int(ARROW_SIZE / 2.0)))
	next.icon = UiIcons.texture("chevron_right", UiArt.COL_WOOD_DK)
	next.expand_icon = true
	next.add_theme_constant_override("icon_max_width", 34)
	next.pressed.connect(_step.bind(1))
	_place(
		hero, next, Vector2(PAGE_W - ARROW_SIZE - 12.0, ARROW_Y), Vector2(ARROW_SIZE, ARROW_SIZE)
	)


func _step(delta: int) -> void:
	select_index(_index + delta)


func _build_detail(hero: Control) -> void:
	var card := Panel.new()
	card.name = "CodexDetailCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel", _flat(UiArt.COL_PAPER_HI, 36, Color(UiArt.COL_SHADOW, 0.12), 18, Vector2(0, 8))
	)
	_place(hero, card, DETAIL_POS, DETAIL_SIZE)

	var icon := TextureRect.new()
	icon.name = "CodexDetailIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = UiIcons.texture("swords", UiArt.COL_ACCENT)
	_place(card, icon, Vector2(24, 24), Vector2(34, 34))

	_detail_name = Label.new()
	_detail_name.name = "CodexDetailSkillName"
	_detail_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_name.clip_text = true
	_detail_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail_name.add_theme_font_size_override("font_size", 34)
	_detail_name.add_theme_font_override("font", _bold_font())
	_detail_name.add_theme_color_override("font_color", UiArt.COL_INK)
	_place(card, _detail_name, Vector2(66, 16), Vector2(300, 46))

	_detail_stats = Label.new()
	_detail_stats.name = "CodexDetailStats"
	_detail_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_stats.add_theme_font_size_override("font_size", 22)
	_detail_stats.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.8))
	_place(card, _detail_stats, Vector2(360, 22), Vector2(280, 36))

	_detail_body = Label.new()
	_detail_body.name = "CodexDetailBody"
	_detail_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.max_lines_visible = 3
	_detail_body.add_theme_font_size_override("font_size", 21)
	_detail_body.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	_place(card, _detail_body, Vector2(24, 70), Vector2(616, 84))

	_detail_chips = HBoxContainer.new()
	_detail_chips.name = "CodexDetailChips"
	_detail_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_chips.add_theme_constant_override("separation", 8)
	_place(card, _detail_chips, Vector2(24, 166), Vector2(420, 34))

	_detail_btn = Button.new()
	_detail_btn.name = "BtnCodexSkillDetail"
	_detail_btn.focus_mode = Control.FOCUS_NONE
	_detail_btn.text = I18n.t("collection.skill_detail")
	_detail_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail_btn.add_theme_font_size_override("font_size", 22)
	_detail_btn.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	_detail_btn.add_theme_color_override("font_hover_color", UiArt.COL_ACCENT_DK)
	_detail_btn.add_theme_color_override("font_pressed_color", UiArt.COL_ACCENT_DK)
	for state in ["normal", "hover", "pressed", "focus"]:
		_detail_btn.add_theme_stylebox_override(state, _transparent_style(16))
	_detail_btn.pressed.connect(_on_skill_detail_pressed)
	_place(card, _detail_btn, Vector2(508, 158), Vector2(140, 44))


func _build_wall(hero: Control) -> void:
	var wall_title := Label.new()
	wall_title.name = "CodexWallTitle"
	wall_title.text = I18n.t("collection.wall_title")
	wall_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall_title.add_theme_font_size_override("font_size", 30)
	wall_title.add_theme_font_override("font", _bold_font())
	wall_title.add_theme_color_override("font_color", UiArt.COL_INK)
	_place(hero, wall_title, WALL_TITLE_POS, WALL_TITLE_SIZE)

	var all_btn := Button.new()
	all_btn.name = "BtnCodexWallAll"
	all_btn.focus_mode = Control.FOCUS_NONE
	all_btn.text = I18n.t("collection.wall_all", {"count": _ids.size()})
	all_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	all_btn.add_theme_font_size_override("font_size", 22)
	all_btn.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.8))
	all_btn.add_theme_color_override("font_hover_color", UiArt.COL_ACCENT_DK)
	for state in ["normal", "hover", "pressed", "focus"]:
		all_btn.add_theme_stylebox_override(state, _transparent_style(16))
	all_btn.pressed.connect(_on_show_all_pressed)
	_place(hero, all_btn, WALL_ALL_POS, WALL_ALL_SIZE)

	var shelf := Panel.new()
	shelf.name = "CodexWallShelf"
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_PAPER_MID, 0.4), 32, 0)
	)
	_place(hero, shelf, WALL_SHELF_POS, WALL_SHELF_SIZE)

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

	for i in mini(WALL_SLICE, _ids.size()):
		var uid := _ids[i]
		row.add_child(_make_wall_card(uid))


func _make_wall_card(unit_id: String) -> Control:
	var btn := Button.new()
	btn.name = "WallCard_%s" % unit_id
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", _flat(UiArt.COL_PAPER_HI, 24))
	btn.add_theme_stylebox_override("hover", _flat(Color(UiArt.COL_PAPER_HI, 0.92), 24))
	btn.add_theme_stylebox_override("pressed", _flat(UiArt.COL_PAPER, 0.95, Color(0, 0, 0, 0), 0))
	btn.add_theme_stylebox_override("focus", _transparent_style(24))
	btn.pressed.connect(_on_wall_card_pressed.bind(unit_id))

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
	var def: Dictionary = _catalog.get_unit(unit_id)
	name_l.text = I18n.content_text("units", unit_id, "name", str(def.get("name", unit_id)))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = name_l.text
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.add_theme_font_size_override("font_size", 19)
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(name_l)
	return btn


func _on_wall_card_pressed(unit_id: String) -> void:
	var idx := _ids.find(unit_id)
	if idx >= 0:
		select_index(idx)


func _on_show_all_pressed() -> void:
	var cb: Variant = _hooks.get("on_show_all", null)
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call()


func _on_skill_detail_pressed() -> void:
	var uid := current_unit_id()
	if uid == "":
		return
	var cb: Variant = _hooks.get("on_skill_detail", null)
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call(uid)


func _refresh() -> void:
	_refresh_carousel()
	_refresh_dots()
	_refresh_detail()


func _refresh_carousel() -> void:
	for child in _carousel_layer.get_children():
		_carousel_layer.remove_child(child)
		child.queue_free()
	if _ids.is_empty():
		return
	var n := _ids.size()
	var prev_id := _ids[posmod(_index - 1, n)]
	var next_id := _ids[posmod(_index + 1, n)]
	var center_id := _ids[_index]
	_make_side_card(prev_id, "CarouselSidePrev", SIDE_LEFT_X, -1)
	_make_side_card(next_id, "CarouselSideNext", SIDE_RIGHT_X, 1)
	_make_center_card(center_id)


func _make_side_card(unit_id: String, node_name: String, x: float, delta: int) -> Control:
	var btn := Button.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override(
		"normal",
		_flat(
			Color(UiArt.COL_PAPER_HI, SIDE_ALPHA),
			SIDE_RADIUS,
			Color(UiArt.COL_SHADOW, 0.10),
			14,
			Vector2(0, 6)
		)
	)
	btn.add_theme_stylebox_override(
		"hover",
		_flat(UiArt.COL_PAPER_HI, SIDE_RADIUS, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6))
	)
	btn.add_theme_stylebox_override("pressed", _flat(Color(UiArt.COL_PAPER_HI, 0.95), SIDE_RADIUS))
	btn.add_theme_stylebox_override("focus", _transparent_style(SIDE_RADIUS))
	btn.pressed.connect(_on_side_card_pressed.bind(delta))
	_place(_carousel_layer, btn, Vector2(x, SIDE_TOP), SIDE_SIZE)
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
	_place(btn, sprite, Vector2(20, 22), Vector2(180, 180))

	var def: Dictionary = _catalog.get_unit(unit_id)
	var name_l := Label.new()
	name_l.name = "SideName"
	name_l.text = I18n.content_text("units", unit_id, "name", str(def.get("name", unit_id)))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.add_theme_font_size_override("font_size", 24)
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	_place(btn, name_l, Vector2(0, 200), Vector2(220, 34))

	var rarity := str(def.get("rarity", "common"))
	var rarity_l := Label.new()
	rarity_l.name = "SideRarity"
	rarity_l.text = SkillInfoCopy.rarity_label(rarity)
	rarity_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rarity_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rarity_l.add_theme_font_size_override("font_size", 18)
	rarity_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.62))
	_place(btn, rarity_l, Vector2(0, 238), Vector2(220, 26))
	return btn


func _on_side_card_pressed(delta: int) -> void:
	_step(delta)


func _make_center_card(unit_id: String) -> Control:
	var card := Panel.new()
	card.name = "CarouselCenter"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel",
		_flat(UiArt.COL_PAPER_HI, CENTER_RADIUS, Color(UiArt.COL_SHADOW, 0.14), 22, Vector2(0, 10))
	)
	_place(_carousel_layer, card, CENTER_POS, CENTER_SIZE)

	var halo := Panel.new()
	halo.name = "CarouselCenterHalo"
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_ACCENT_LT, 0.38), 999, 0)
	)
	_place(card, halo, Vector2(80, 96), Vector2(240, 84))

	var sprite := TextureRect.new()
	sprite.name = "CarouselCenterSprite"
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex := UnitSprites.load_idle_texture(unit_id)
	sprite.texture_filter = UnitArtFlat.filter_for(tex)
	if tex != null:
		sprite.texture = tex
	_place(card, sprite, Vector2(46, 58), Vector2(308, 308))

	var base := Panel.new()
	base.name = "CarouselCenterBase"
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_PAPER_MID, 0.72), 999, 0)
	)
	_place(card, base, Vector2(70, 350), Vector2(260, 46))

	var model := SkillInfoCopy.build(_catalog, unit_id, 1, {})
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
	name_l.add_theme_font_override("font", _bold_font())
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	_place(card, name_l, Vector2(12, 398), Vector2(376, 58))

	var chips := HBoxContainer.new()
	chips.name = "CarouselCenterChips"
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 8)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(card, chips, Vector2(12, 462), Vector2(376, 38))
	chips.add_child(_make_chip(str(model.get("rarity_label", "")), Color(UiArt.COL_PAPER_MID, 0.8)))
	chips.add_child(_make_chip(str(model.get("row_label", "")), Color(UiArt.COL_ACCENT_LT, 0.55)))
	for raw_habit in model.get("habits", []):
		if typeof(raw_habit) != TYPE_DICTIONARY:
			continue
		var hname := str((raw_habit as Dictionary).get("name", ""))
		if hname != "":
			chips.add_child(_make_chip(hname, Color(UiArt.COL_TEAL, 0.16)))
	return card


func _make_chip(text: String, fill: Color) -> PanelContainer:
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


func _refresh_dots() -> void:
	for child in _dots_row.get_children():
		_dots_row.remove_child(child)
		child.queue_free()
	for i in _ids.size():
		var dot := Panel.new()
		dot.name = "CarouselDot_%d" % i
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.set_meta("active", i == _index)
		var active := i == _index
		dot.custom_minimum_size = Vector2(26 if active else 10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override(
			"panel", _flat(UiArt.COL_ACCENT if active else Color("D9C4A6"), 5)
		)
		_dots_row.add_child(dot)


func _refresh_detail() -> void:
	var uid := current_unit_id()
	if uid == "":
		return
	var model := SkillInfoCopy.build(_catalog, uid, 1, {})
	_detail_name.text = str(model.get("skill_name", ""))
	_detail_name.tooltip_text = _detail_name.text
	_detail_stats.text = (
		I18n
		. t(
			"collection.detail_stats",
			{
				"row": str(model.get("row_label", "")),
				"atk": int(model.get("atk", 0)),
				"hp": int(model.get("hp", 0)),
			}
		)
	)
	_detail_body.text = str(model.get("skill_body", ""))
	_detail_body.tooltip_text = _detail_body.text
	for child in _detail_chips.get_children():
		_detail_chips.remove_child(child)
		child.queue_free()
	_detail_chips.add_child(
		_make_chip(str(model.get("row_label", "")), Color(UiArt.COL_ACCENT_LT, 0.55))
	)
	for raw_habit in model.get("habits", []):
		if typeof(raw_habit) != TYPE_DICTIONARY:
			continue
		var hname := str((raw_habit as Dictionary).get("name", ""))
		if hname != "":
			_detail_chips.add_child(_make_chip(hname, Color(UiArt.COL_TEAL, 0.16)))


func _build_grid() -> void:
	var margin := MarginContainer.new()
	margin.name = "CodexGridSection"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", GRID_MARGIN)
	margin.add_theme_constant_override("margin_right", GRID_MARGIN)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 40)
	_page.add_child(margin)

	var col := VBoxContainer.new()
	col.name = "CodexGridList"
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	margin.add_child(col)

	var title := Label.new()
	title.name = "CodexGridTitle"
	title.text = I18n.t("collection.grid_title")
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_font_override("font", _bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(title)

	for uid in _ids:
		col.add_child(_make_unit_card(uid))


func _make_unit_card(unit_id: String) -> Control:
	## 完整棋子卡（沿用旧图鉴卡结构：UnitCard_<id> + 立绘/名字/稀有度价格/羁绊/台词/1★2★3★）。
	var def: Dictionary = _catalog.get_unit(unit_id)
	var card := PanelContainer.new()
	card.name = "UnitCard_%s" % unit_id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))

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
		var hdef: Dictionary = _catalog.get_habit(habit_id)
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

	var model := SkillInfoCopy.build(_catalog, unit_id, 1)
	var skill_name := str(model.get("skill_name", ""))
	var body := str(model.get("skill_body", ""))
	var skill1_text := I18n.t("collection.skill_plain", {"star": 1, "text": body})
	if skill_name != "":
		skill1_text = I18n.t(
			"collection.skill_named", {"star": 1, "name": skill_name, "body": body}
		)
	col.add_child(_skill_label("UnitSkill_%s_1" % unit_id, skill1_text, Color(UiArt.COL_INK, 0.86)))
	var star2 := str(model.get("star2", ""))
	if star2 != "":
		col.add_child(
			_skill_label(
				"UnitSkill_%s_2" % unit_id,
				I18n.t("collection.skill_plain", {"star": 2, "text": star2}),
				Color(UiArt.COL_INK, 0.72)
			)
		)
	var star3 := str(model.get("star3", ""))
	if star3 != "":
		col.add_child(
			_skill_label(
				"UnitSkill_%s_3" % unit_id,
				I18n.t("collection.skill_plain", {"star": 3, "text": star3}),
				UiArt.COL_ACCENT_DK
			)
		)
	return card


func _skill_label(node_name: String, text: String, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", color)
	return label
