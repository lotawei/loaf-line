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

const PAGE_W := CodexCarousel.PAGE_W
const HERO_H := 1168.0
const CAROUSEL_TOP := CodexCarousel.CAROUSEL_TOP
const CENTER_SIZE := CodexCarousel.CENTER_SIZE
const CENTER_POS := CodexCarousel.CENTER_POS
const SIDE_SIZE := CodexCarousel.SIDE_SIZE
const SIDE_TOP := CodexCarousel.SIDE_TOP
const SIDE_LEFT_X := CodexCarousel.SIDE_LEFT_X
const SIDE_RIGHT_X := CodexCarousel.SIDE_RIGHT_X
const SIDE_ALPHA := CodexCarousel.SIDE_ALPHA
const ARROW_SIZE := CodexCarousel.ARROW_SIZE
const ARROW_Y := CodexCarousel.ARROW_Y
const CENTER_RADIUS := CodexCarousel.CENTER_RADIUS
const SIDE_RADIUS := CodexCarousel.SIDE_RADIUS
const DETAIL_POS := Vector2(28, 638)
const DETAIL_SIZE := Vector2(664, 214)
const WALL_TITLE_POS := Vector2(28, 862)
const WALL_TITLE_SIZE := Vector2(300, 42)
const WALL_ALL_POS := Vector2(536, 864)
const WALL_ALL_SIZE := Vector2(156, 40)
const WALL_SHELF_POS := Vector2(28, 912)
const WALL_SHELF_SIZE := Vector2(664, 228)
const WALL_SLICE := 4
const DOTS_Y := CodexCarousel.DOTS_Y
const GRID_MARGIN := 28

var _catalog: UnitCatalog
var _ids: Array[String] = []
var _seen: Array = []
var _star3: Array = []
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
	var raw_ids: Variant = hooks.get("unit_ids", null)
	if typeof(raw_ids) == TYPE_ARRAY:
		## 稀有度筛选 / 搜索（CodexFilter + CodexSearch 的显式数组，含空集）：只用传入子集，
		## 轮播 / 圆点 / 图鉴墙 / 网格同源；空集 → CodexEmpty 空态（不回落全部 24）。
		for raw_uid in raw_ids as Array:
			_ids.append(str(raw_uid))
	else:
		for raw_id in RosterCatalog.pool_ids("pool_24"):
			_ids.append(str(raw_id))
	_seen.clear()
	var raw_seen: Variant = hooks.get("seen_units", [])
	if typeof(raw_seen) == TYPE_ARRAY:
		for raw_uid in raw_seen as Array:
			_seen.append(str(raw_uid))
	_star3.clear()
	var raw_star3: Variant = hooks.get("star3_units", [])
	if typeof(raw_star3) == TYPE_ARRAY:
		for raw_suid in raw_star3 as Array:
			_star3.append(str(raw_suid))
	_index = 0

	_page = VBoxContainer.new()
	_page.name = "CodexUnitsPage"
	_page.custom_minimum_size = Vector2(PAGE_W, 0.0)
	_page.add_theme_constant_override("separation", 0)
	parent.add_child(_page)
	if _ids.is_empty():
		_build_empty()
		return _page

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


func _build_empty() -> void:
	## 搜索 / 筛选无命中：不建轮播，只给空态纸卡（CodexEmptyTitle + CodexEmptyHint）。
	var box := Control.new()
	box.name = "CodexEmpty"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(PAGE_W, 360.0)
	_page.add_child(box)

	var card := PanelContainer.new()
	card.name = "CodexEmptyCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiArt.paper_style(18, 0.98))
	_place(box, card, Vector2(28, 120), Vector2(664, 200))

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
	title.add_theme_font_override("font", _bold_font())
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


func unit_count() -> int:
	return _ids.size()


func current_index() -> int:
	return _index


func current_unit_id() -> String:
	if _ids.is_empty():
		return ""
	return _ids[clampi(_index, 0, _ids.size() - 1)]


func is_seen(unit_id: String) -> bool:
	## 图鉴收集目标：该棋子是否已遇见（hooks.seen_units，缺省全未遇见）。
	return _seen.has(unit_id)


func is_star3(unit_id: String) -> bool:
	## 图鉴 3★ 达成收集：该棋子是否曾升到 3★（hooks.star3_units，缺省全未达成）。
	return _star3.has(unit_id)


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
	## 薄委托：真值在 CodexUnitsParts.flat（视图内仍有多处调用）。
	return CodexUnitsParts.flat(fill, radius, shadow_color, shadow_size, shadow_offset)


static func _transparent_style(radius: int) -> StyleBoxFlat:
	return CodexUnitsParts.transparent_style(radius)


func _place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	node.position = pos
	node.size = node_size
	parent.add_child(node)


func _bold_font() -> Font:
	return HomeTabBar.bold_font()


func _build_carousel(hero: Control) -> void:
	## 薄委托：轮播块迁到 CodexCarousel（节点名/尺寸/配色/透明度/接线不变）。
	CodexCarousel.build_carousel(self, hero)


func _build_arrows(hero: Control) -> void:
	CodexCarousel.build_arrows(self, hero)


func _step(delta: int) -> void:
	CodexCarousel.step(self, delta)


func _build_detail(hero: Control) -> void:
	## 薄委托：构建块迁到 CodexUnitsParts（详情卡 + 图鉴墙，节点名/样式/接线不变）。
	CodexUnitsParts.build_detail(self, hero)


func _build_wall(hero: Control) -> void:
	CodexUnitsParts.build_wall(self, hero)


func _make_wall_card(unit_id: String) -> Control:
	return CodexUnitsParts.make_wall_card(self, unit_id)


func _on_wall_card_pressed(unit_id: String) -> void:
	CodexUnitsParts.on_wall_card_pressed(self, unit_id)


func _on_show_all_pressed() -> void:
	CodexUnitsParts.on_show_all_pressed(self)


func _on_skill_detail_pressed() -> void:
	CodexUnitsParts.on_skill_detail_pressed(self)


func _refresh() -> void:
	_refresh_carousel()
	_refresh_dots()
	_refresh_detail()


func _refresh_carousel() -> void:
	CodexCarousel.refresh_carousel(self)


func _make_side_card(unit_id: String, node_name: String, x: float, delta: int) -> Control:
	return CodexCarousel.make_side_card(self, unit_id, node_name, x, delta)


func _on_side_card_pressed(delta: int) -> void:
	CodexCarousel.on_side_card_pressed(self, delta)


func _make_center_card(unit_id: String) -> Control:
	return CodexCarousel.make_center_card(self, unit_id)


func _make_chip(text: String, fill: Color) -> PanelContainer:
	## 薄委托：真值在 CodexCarousel.make_chip（轮播中心卡与详情卡 chips 共用）。
	return CodexCarousel.make_chip(text, fill)


func _refresh_dots() -> void:
	CodexCarousel.refresh_dots(self)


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
	if is_star3(uid):
		_detail_chips.add_child(
			CodexUnitsParts.make_star3_chip(I18n.t("collection.star3"), "CodexDetailStar3")
		)
	if not is_seen(uid):
		_detail_chips.add_child(
			CodexUnitsParts.make_unseen_chip(I18n.t("collection.unseen"), "CodexDetailUnseen")
		)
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
