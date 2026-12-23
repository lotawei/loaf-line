extends GutTest

## view/codex_carousel.gd（从 view/codex_units_view.gd 迁出的 2.5D 轮播构建/刷新块）直测
## + CodexUnitsView 薄委托 / 源码契约。
## 行为 / 节点名 / 尺寸 / 配色 / 透明度 / 信号接线与原实现一致：不新增 public 入口、不改布局参数。

const VIEW_SRC := "res://view/codex_units_view.gd"
const HELPER_SRC := "res://view/codex_carousel.gd"


func before_each() -> void:
	I18n.reset()
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _pool() -> Array[String]:
	var ids: Array[String] = []
	for raw_id in RosterCatalog.pool_ids("pool_24"):
		ids.append(str(raw_id))
	return ids


func _fresh_host(catalog: UnitCatalog, hooks: Dictionary = {}) -> CodexUnitsView:
	var host := CodexUnitsView.new()
	host._catalog = catalog
	host._ids = _pool()
	host._index = 0
	host._hooks = hooks
	return host


func _hero() -> Control:
	var hero := Control.new()
	add_child_autofree(hero)
	hero.custom_minimum_size = Vector2(CodexUnitsView.PAGE_W, CodexUnitsView.HERO_H)
	return hero


func _unit_name(catalog: UnitCatalog, unit_id: String) -> String:
	return I18n.content_text(
		"units", unit_id, "name", str(catalog.get_unit(unit_id).get("name", unit_id))
	)


func _carousel(host: CodexUnitsView, hero: Control) -> void:
	CodexUnitsParts.build_detail(host, hero)
	CodexCarousel.build_carousel(host, hero)
	CodexCarousel.build_arrows(host, hero)
	CodexCarousel.refresh_carousel(host)
	CodexCarousel.refresh_dots(host)


func test_build_carousel_builds_nodes_styles_and_dots() -> void:
	var catalog := _catalog()
	var ids := _pool()
	var host := _fresh_host(catalog)
	var hero := _hero()
	_carousel(host, hero)

	var layer := hero.find_child("CodexCarousel", true, false) as Control
	assert_not_null(layer, "轮播层节点")
	assert_eq(host._carousel_layer, layer)
	if layer != null:
		assert_eq(layer.position, Vector2(0, CodexUnitsView.CAROUSEL_TOP))
		assert_eq(layer.size, Vector2(720, 600))
		assert_eq(layer.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var drag := hero.find_child("CarouselDragSurface", true, false) as CodexCarouselDrag
	assert_not_null(drag, "拖动层在轮播层之前")
	if drag != null:
		assert_eq(drag.mouse_filter, Control.MOUSE_FILTER_STOP)
		assert_eq(host._drag, drag)
		assert_eq(drag.get_index(), layer.get_index() - 1, "拖动层紧贴 CarouselLayer 下方")
	var dots_row := hero.find_child("CarouselDots", true, false) as HBoxContainer
	assert_not_null(dots_row)
	if dots_row != null:
		assert_eq(dots_row.position, Vector2(0, CodexUnitsView.DOTS_Y))
		assert_eq(dots_row.alignment, BoxContainer.ALIGNMENT_CENTER)
		assert_eq(dots_row.get_child_count(), ids.size(), "圆点 24 颗")
	var first_dot := dots_row.get_child(0) as Panel
	assert_eq(first_dot.name, "CarouselDot_0")
	assert_true(bool(first_dot.get_meta("active", false)), "首颗 active")
	assert_eq(first_dot.custom_minimum_size, Vector2(26, 10), "active 圆点加宽成胶囊")
	var second_dot := dots_row.get_child(1) as Panel
	assert_false(bool(second_dot.get_meta("active", true)))
	assert_eq(second_dot.custom_minimum_size, Vector2(10, 10))
	var dot_sb := first_dot.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(dot_sb)
	if dot_sb != null:
		assert_eq(dot_sb.bg_color, UiArt.COL_ACCENT, "active 圆点橙")
		assert_eq(dot_sb.border_width_top + dot_sb.border_width_left, 0, "圆点无描边")
		assert_eq(dot_sb.corner_radius_top_left, 5)

	var center := hero.find_child("CarouselCenter", true, false) as Panel
	assert_not_null(center, "中卡 400×520")
	if center != null:
		assert_eq(center.position, CodexUnitsView.CENTER_POS)
		assert_eq(center.size, Vector2(400, 520))
		var sb := center.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(sb.bg_color, UiArt.COL_PAPER_HI)
			assert_eq(sb.corner_radius_top_left, CodexUnitsView.CENTER_RADIUS)
			assert_eq(sb.shadow_size, 22)
			assert_eq(sb.shadow_offset, Vector2(0, 10))
			assert_eq(sb.border_width_left + sb.border_width_top, 0, "中卡无描边")
		assert_not_null(center.find_child("CarouselCenterHalo", true, false))
		assert_not_null(center.find_child("CarouselCenterBase", true, false))
		var sprite := center.find_child("CarouselCenterSprite", true, false) as TextureRect
		assert_not_null(sprite)
		if sprite != null:
			assert_not_null(sprite.texture, "中卡真实精灵")
			assert_eq(sprite.position, Vector2(46, 58))
			assert_eq(sprite.size, Vector2(308, 308))
		var name_l := center.find_child("CarouselCenterName", true, false) as Label
		assert_not_null(name_l)
		if name_l != null:
			assert_eq(name_l.text, _unit_name(catalog, ids[0]))
			assert_eq(name_l.get_theme_font_size("font_size"), 42)
			assert_not_null(name_l.get_theme_font("font"))
		var chips := center.find_child("CarouselCenterChips", true, false) as HBoxContainer
		assert_not_null(chips)
		if chips != null:
			assert_true(chips.get_child_count() >= 2, "中卡稀有度/站位/习性 chips")

	for pair in [
		["CarouselSidePrev", CodexUnitsView.SIDE_LEFT_X, -1.0],
		["CarouselSideNext", CodexUnitsView.SIDE_RIGHT_X, 1.0],
	]:
		var side_uid: String = ids[23] if str(pair[0]) == "CarouselSidePrev" else ids[1]
		var side := hero.find_child(str(pair[0]), true, false) as Button
		assert_not_null(side, "侧卡存在：%s" % str(pair[0]))
		if side == null:
			continue
		assert_eq(side.position, Vector2(float(pair[1]), CodexUnitsView.SIDE_TOP))
		assert_eq(side.size, Vector2(220, 300))
		assert_eq(side.pivot_offset, Vector2(110, 150))
		var side_fx := UiMotion.carousel_side_transform(float(pair[2]))
		assert_almost_eq(side.rotation_degrees, float(side_fx.get("rotate_deg", 0.0)), 0.01)
		assert_almost_eq(side.scale.x, float(side_fx.get("scale", 1.0)), 0.001)
		assert_almost_eq(side.modulate.a, float(side_fx.get("opacity", 1.0)), 0.001)
		var side_sb := side.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(side_sb)
		if side_sb != null:
			assert_eq(side_sb.corner_radius_top_left, CodexUnitsView.SIDE_RADIUS)
			assert_almost_eq(side_sb.bg_color.a, CodexUnitsView.SIDE_ALPHA, 0.001)
			assert_eq(side_sb.border_width_top, 0, "侧卡无描边")
		assert_not_null(side.find_child("SideSprite", true, false))
		assert_not_null(side.find_child("SideName", true, false))
		var rarity_l := side.find_child("SideRarity", true, false) as Label
		assert_not_null(rarity_l)
		if rarity_l != null:
			assert_eq(
				rarity_l.text,
				SkillInfoCopy.rarity_label(str(catalog.get_unit(side_uid).get("rarity", "common")))
			)
	var prev_side := hero.find_child("CarouselSidePrev", true, false) as Button
	var prev_name := prev_side.find_child("SideName", true, false) as Label
	assert_eq(prev_name.text, _unit_name(catalog, ids[23]), "首只的上一张是末只（首尾循环）")


func test_arrows_step_wraps_and_refreshes_detail() -> void:
	var catalog := _catalog()
	var ids := _pool()
	var parent := Control.new()
	add_child_autofree(parent)
	var host := CodexUnitsView.new()
	var page := host.build(parent, catalog, {})
	await get_tree().process_frame
	var prev := page.find_child("BtnCarouselPrev", true, false) as Button
	var next := page.find_child("BtnCarouselNext", true, false) as Button
	assert_not_null(prev)
	assert_not_null(next)
	if prev == null or next == null:
		return
	assert_eq(prev.size, Vector2(64, 64))
	assert_eq(next.size, Vector2(64, 64))
	assert_eq(prev.position, Vector2(12, CodexUnitsView.ARROW_Y))
	assert_eq(next.position, Vector2(720 - 64 - 12, CodexUnitsView.ARROW_Y))
	assert_not_null(prev.icon, "chevron_left 图标存在")
	assert_not_null(next.icon, "chevron_right 图标存在")
	assert_eq(prev.get_theme_constant("icon_max_width"), 34)
	var prev_sb := prev.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(prev_sb.corner_radius_top_left, 32, "圆形箭头")
	assert_eq(prev_sb.border_width_top, 0)

	prev.pressed.emit()
	assert_eq(host.current_index(), 23, "首只点上一张循环到末只")
	next.pressed.emit()
	assert_eq(host.current_index(), 0)
	var dots_row := page.find_child("CarouselDots", true, false) as HBoxContainer
	var seen: Dictionary = {}
	for _i in 24:
		seen[host.current_unit_id()] = true
		next.pressed.emit()
	assert_eq(seen.size(), 24, "步进 24 次覆盖全部 24 只")
	assert_eq(host.current_index(), 0, "24 步后回起点")

	CodexCarousel.step(host, 2)
	assert_eq(host.current_unit_id(), ids[2], "CodexCarousel.step 切索引")
	var active: Array = []
	for dot in dots_row.get_children():
		if bool(dot.get_meta("active", false)):
			active.append(str(dot.name))
	assert_eq(active, ["CarouselDot_2"], "圆点 active 跟当前索引")
	var model := SkillInfoCopy.build(catalog, ids[2], 1, {})
	var detail_name := page.find_child("CodexDetailSkillName", true, false) as Label
	assert_eq(detail_name.text, str(model.get("skill_name", "")), "轮播切换后详情卡同步刷新")


func test_side_card_press_and_host_delegates() -> void:
	var catalog := _catalog()
	var host := _fresh_host(catalog)
	var hero := _hero()
	_carousel(host, hero)
	var side_next := hero.find_child("CarouselSideNext", true, false) as Button
	assert_not_null(side_next)
	if side_next == null:
		return
	side_next.pressed.emit()
	assert_eq(host.current_index(), 1, "点右侧卡旋到下一只")
	var rebuilt := hero.find_child("CarouselSidePrev", true, false) as Button
	assert_not_null(rebuilt)
	if rebuilt != null:
		rebuilt.pressed.emit()
	assert_eq(host.current_index(), 0, "点左侧卡旋回上一只")
	CodexCarousel.on_side_card_pressed(host, -1)
	assert_eq(host.current_index(), 23, "CodexCarousel.on_side_card_pressed 首尾循环")
	host._step(1)
	assert_eq(host.current_index(), 0, "host._step 薄委托同源")

	## 宿主同名薄委托：_build_carousel/_build_arrows/_make_* 都经 CodexCarousel。
	var host2 := _fresh_host(catalog)
	var hero2 := _hero()
	CodexUnitsParts.build_detail(host2, hero2)
	host2._build_carousel(hero2)
	host2._build_arrows(hero2)
	host2._refresh_carousel()
	host2._refresh_dots()
	var center2 := hero2.find_child("CarouselCenter", true, false) as Panel
	assert_not_null(center2, "host._build_carousel + _refresh_carousel 等价")
	var chip := host2._make_chip("稀有", UiArt.COL_PAPER_MID)
	assert_eq(chip.get_theme_stylebox("panel").bg_color, UiArt.COL_PAPER_MID)
	assert_eq(chip.get_child(0).text, "稀有")
	assert_eq(chip.get_theme_stylebox("panel").content_margin_left, 12.0)
	assert_true(bool(host2._dots_row.get_child_count() == 24), "host._refresh_dots 24 颗")


func test_drag_layer_wiring_and_snap_target() -> void:
	var host := _fresh_host(_catalog())
	var hero := _hero()
	_carousel(host, hero)
	var drag := host._drag
	assert_not_null(drag)
	if drag == null:
		return
	assert_eq(drag._layer, host._carousel_layer, "拖动层操作 CodexCarousel 层")
	assert_false(drag.is_dragging())
	drag.begin_drag(400.0)
	assert_true(drag.is_dragging())
	drag.drag_to(270.0)
	assert_almost_eq(drag.current_offset_px(), -130.0, 0.001, "拖动只改 offset")
	assert_almost_eq(
		host._carousel_layer.position.x, -130.0, 0.001, "拖动位移落到 CarouselLayer.position.x"
	)
	drag.end_drag()
	assert_true(drag.is_snapping(), "松手进入 snap")
	assert_eq(host.current_index(), 23, "松手余量 -130px → 整格 -1 → 上一只（首尾循环）")
	var cfg := UiMotion.section("carousel_25d")
	assert_almost_eq(
		drag.current_offset_px(), UiMotion.snap_remainder(-130.0, cfg), 0.001, "snap 起点为余量"
	)
	drag.step_snap(0.16)
	assert_true(drag.is_snapping(), "snap 途中")
	drag.step_snap(0.4)
	assert_false(drag.is_snapping(), "0.32s 后 snap 结束")
	assert_almost_eq(host._carousel_layer.position.x, 0.0, 0.001, "snap 结束归零对齐原布局")
	assert_almost_eq(drag.current_offset_px(), 0.0, 0.001)
	drag.begin_drag(100.0)
	drag.drag_to(140.0)
	drag.end_drag()
	assert_eq(host.current_index(), 23, "40px 小拖动不足半格（整格 120px）不切索引")
	assert_true(drag.is_snapping())
	drag.step_snap(0.4)
	assert_almost_eq(host._carousel_layer.position.x, 0.0, 0.001)


func test_empty_pool_and_thin_delegates_source_contract() -> void:
	var host := _fresh_host(_catalog())
	host._ids = [] as Array[String]
	var hero := _hero()
	CodexCarousel.build_carousel(host, hero)
	CodexCarousel.refresh_carousel(host)
	assert_eq(host._carousel_layer.get_child_count(), 0, "空池不建卡不崩")
	CodexCarousel.refresh_dots(host)
	assert_eq(host._dots_row.get_child_count(), 0, "空池 0 颗圆点")
	CodexCarousel.step(host, 3)
	assert_eq(host.current_unit_id(), "", "空池步进无操作")

	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(view_src, "", "读 codex_units_view.gd")
	assert_ne(helper_src, "", "读 codex_carousel.gd")
	var view_lines := view_src.split("\n").size()
	assert_lte(view_lines, 470, "codex_units_view.gd 行数 ≤ 470（实际 %d）" % view_lines)
	for line in [
		"CodexCarousel.build_carousel(self, hero)",
		"CodexCarousel.build_arrows(self, hero)",
		"CodexCarousel.step(self, delta)",
		"CodexCarousel.refresh_carousel(self)",
		"CodexCarousel.make_side_card(self, unit_id, node_name, x, delta)",
		"CodexCarousel.on_side_card_pressed(self, delta)",
		"CodexCarousel.make_center_card(self, unit_id)",
		"CodexCarousel.make_chip(text, fill)",
		"CodexCarousel.refresh_dots(self)",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in [
		"CarouselCenter",
		"CarouselSidePrev",
		"BtnCarouselPrev",
		"CarouselDot_",
		"CodexCarouselDrag.new()",
		"CarouselDragSurface",
	]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 codex_units_view.gd：%s" % moved)
	for fn in [
		"static func build_carousel(",
		"static func build_arrows(",
		"static func step(",
		"static func refresh_carousel(",
		"static func make_side_card(",
		"static func on_side_card_pressed(",
		"static func make_center_card(",
		"static func make_chip(",
		"static func refresh_dots(",
	]:
		assert_true(helper_src.find(fn) >= 0, "helper 提供 %s" % fn)
	assert_true(helper_src.find("CodexUnitsView") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(helper_src.find("\nfunc ") < 0, "helper 全部为 static func")
	for alias in [
		"const PAGE_W := CodexCarousel.PAGE_W",
		"const SIDE_SIZE := CodexCarousel.SIDE_SIZE",
		"const ARROW_SIZE := CodexCarousel.ARROW_SIZE",
		"const CENTER_RADIUS := CodexCarousel.CENTER_RADIUS",
		"const DOTS_Y := CodexCarousel.DOTS_Y",
	]:
		assert_true(view_src.find(alias) >= 0, "常量别名同源：%s" % alias)
