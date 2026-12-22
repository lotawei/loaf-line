extends GutTest

## view/codex_units_parts.gd（从 view/codex_units_view.gd 迁出的详情卡 + 图鉴墙构建块）直测
## + CodexUnitsView 薄委托 / 源码契约。
## 行为 / 文案 / 样式 / 节点名与原实现一致：不新增 public 入口、不改布局参数。

const VIEW_SRC := "res://view/codex_units_view.gd"
const PARTS_SRC := "res://view/codex_units_parts.gd"

var _rec: Dictionary = {}


func before_each() -> void:
	_rec = {}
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


func test_build_detail_builds_nodes_copy_and_button_wiring() -> void:
	var catalog := _catalog()
	var ids := _pool()
	var hooks := {
		"on_skill_detail": func(uid: String) -> void: _rec["skill"] = uid,
	}
	var host := _fresh_host(catalog, hooks)
	var hero := _hero()
	CodexUnitsParts.build_detail(host, hero)

	var card := hero.find_child("CodexDetailCard", true, false) as Panel
	assert_not_null(card, "详情卡节点")
	if card == null:
		return
	assert_eq(card.position, CodexUnitsView.DETAIL_POS, "详情卡位置与节点常量一致")
	assert_eq(card.size, CodexUnitsView.DETAIL_SIZE, "详情卡尺寸与节点常量一致")
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		assert_eq(sb.bg_color, UiArt.COL_PAPER_HI)
		assert_eq(sb.corner_radius_top_left, 36)
		assert_eq(sb.shadow_size, 18)
		assert_eq(sb.border_width_left + sb.border_width_top, 0, "无描边")
	var icon := card.find_child("CodexDetailIcon", true, false) as TextureRect
	assert_not_null(icon)
	if icon != null:
		assert_not_null(icon.texture)
	assert_eq(host._detail_name.text, "")
	var name_l := card.find_child("CodexDetailSkillName", true, false) as Label
	assert_not_null(name_l)
	if name_l != null:
		assert_eq(name_l.get_theme_font_size("font_size"), 34)
		assert_not_null(name_l.get_theme_font("font"))
	var stats := card.find_child("CodexDetailStats", true, false) as Label
	assert_not_null(stats)
	if stats != null:
		assert_eq(stats.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	var body := card.find_child("CodexDetailBody", true, false) as Label
	assert_not_null(body)
	if body != null:
		assert_eq(body.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
		assert_eq(body.max_lines_visible, 3)
	var chips := card.find_child("CodexDetailChips", true, false) as HBoxContainer
	assert_not_null(chips)
	if chips != null:
		assert_eq(chips.get_theme_constant("separation"), 8)
	var btn := card.find_child("BtnCodexSkillDetail", true, false) as Button
	assert_not_null(btn, "技能详情按钮")
	if btn == null:
		return
	assert_eq(btn.text, I18n.t("collection.skill_detail"))
	assert_eq(btn.position, Vector2(508, 158))
	assert_eq(btn.size, Vector2(140, 44))
	btn.pressed.emit()
	assert_eq(str(_rec.get("skill", "")), ids[0], "点技能详情把当前棋子交给 hooks.on_skill_detail")


func test_build_wall_slice_and_show_all_hook() -> void:
	var catalog := _catalog()
	var ids := _pool()
	var hooks := {
		"on_show_all": func() -> void: _rec["all"] = int(_rec.get("all", 0)) + 1,
	}
	var host := _fresh_host(catalog, hooks)
	var hero := _hero()
	CodexUnitsParts.build_wall(host, hero)

	var title := hero.find_child("CodexWallTitle", true, false) as Label
	assert_not_null(title)
	if title != null:
		assert_eq(title.text, I18n.t("collection.wall_title"))
		assert_eq(title.get_theme_font_size("font_size"), 30)
		assert_eq(title.position, CodexUnitsView.WALL_TITLE_POS)
	var all_btn := hero.find_child("BtnCodexWallAll", true, false) as Button
	assert_not_null(all_btn)
	if all_btn == null:
		return
	assert_eq(all_btn.text, "全部 24 ›")
	assert_eq(all_btn.size, CodexUnitsView.WALL_ALL_SIZE)
	all_btn.pressed.emit()
	assert_eq(int(_rec.get("all", 0)), 1, "点「全部 N ›」调 hooks.on_show_all")

	var shelf := hero.find_child("CodexWallShelf", true, false) as Panel
	assert_not_null(shelf)
	if shelf != null:
		assert_eq(shelf.position, CodexUnitsView.WALL_SHELF_POS)
		assert_eq(shelf.size, CodexUnitsView.WALL_SHELF_SIZE)
	for i in CodexUnitsView.WALL_SLICE:
		var wall := hero.find_child("WallCard_%s" % ids[i], true, false) as Button
		assert_not_null(wall, "首屏图鉴墙小卡：%s" % ids[i])
		if wall == null:
			continue
		var sprite := wall.find_child("WallSprite_%s" % ids[i], true, false) as TextureRect
		assert_not_null(sprite)
		if sprite != null:
			assert_eq(sprite.custom_minimum_size, Vector2(112, 112))
			assert_not_null(sprite.texture)
		var name_l := wall.find_child("WallName_%s" % ids[i], true, false) as Label
		assert_not_null(name_l)
		if name_l != null:
			assert_eq(name_l.text, _unit_name(catalog, ids[i]))
			assert_true(name_l.clip_text, "图鉴墙名字省略不撑宽")
	assert_null(
		hero.find_child("WallCard_%s" % ids[CodexUnitsView.WALL_SLICE], true, false),
		"图鉴墙只取首屏 4 卡切片"
	)


func test_wall_card_press_selects_index() -> void:
	var catalog := _catalog()
	var ids := _pool()
	var host := CodexUnitsView.new()
	var parent := Control.new()
	add_child_autofree(parent)
	var page := host.build(parent, catalog, {})
	await get_tree().process_frame
	await get_tree().process_frame

	var card := page.find_child("WallCard_%s" % ids[2], true, false) as Button
	assert_not_null(card)
	if card == null:
		return
	card.pressed.emit()
	assert_eq(host.current_index(), 2, "点图鉴墙小卡切到对应棋子")
	assert_eq(host.current_unit_id(), ids[2])
	var detail_name := page.find_child("CodexDetailSkillName", true, false) as Label
	var model := SkillInfoCopy.build(catalog, ids[2], 1, {})
	assert_eq(detail_name.text, str(model.get("skill_name", "")), "详情卡同步到所选棋子")
	CodexUnitsParts.on_wall_card_pressed(host, "not_a_unit")
	assert_eq(host.current_index(), 2, "未知棋子不改变当前索引")
	CodexUnitsParts.on_wall_card_pressed(host, ids[3])
	assert_eq(host.current_unit_id(), ids[3])


func test_styles_flat_and_transparent_and_host_delegates() -> void:
	var sb := CodexUnitsParts.flat(
		UiArt.COL_PAPER_HI, 24, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6)
	)
	assert_eq(sb.bg_color, UiArt.COL_PAPER_HI)
	assert_eq(sb.corner_radius_top_left, 24)
	assert_eq(
		sb.border_width_left + sb.border_width_right + sb.border_width_top + sb.border_width_bottom,
		0
	)
	assert_eq(sb.shadow_size, 16)
	assert_eq(sb.shadow_offset, Vector2(0, 6))
	var plain := CodexUnitsParts.flat(UiArt.COL_PAPER_HI, 24)
	assert_eq(plain.shadow_size, 0, "无阴影参数时不设阴影")
	var trans := CodexUnitsParts.transparent_style(16)
	assert_eq(trans.bg_color, Color(0, 0, 0, 0))
	assert_eq(trans.corner_radius_top_left, 16)
	assert_eq(trans.border_width_top, 0)
	var host_sb := CodexUnitsView._flat(
		UiArt.COL_PAPER_HI, 24, Color(UiArt.COL_SHADOW, 0.14), 16, Vector2(0, 6)
	)
	assert_eq(host_sb.bg_color, sb.bg_color, "CodexUnitsView._flat 薄委托等价")
	assert_eq(host_sb.corner_radius_top_left, sb.corner_radius_top_left)
	assert_eq(host_sb.shadow_size, sb.shadow_size)
	var host_trans := CodexUnitsView._transparent_style(16)
	assert_eq(host_trans.bg_color, trans.bg_color)
	assert_eq(host_trans.corner_radius_top_left, trans.corner_radius_top_left)


func test_thin_delegates_and_source_contract() -> void:
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	assert_ne(view_src, "", "读 codex_units_view.gd")
	assert_ne(parts_src, "", "读 codex_units_parts.gd")
	var view_lines := view_src.split("\n").size()
	assert_lte(view_lines, 620, "codex_units_view.gd 行数 ≤ 620（实际 %d）" % view_lines)
	for line in [
		"CodexUnitsParts.build_detail(self, hero)",
		"CodexUnitsParts.build_wall(self, hero)",
		"CodexUnitsParts.make_wall_card(self, unit_id)",
		"CodexUnitsParts.on_wall_card_pressed(self, unit_id)",
		"CodexUnitsParts.on_show_all_pressed(self)",
		"CodexUnitsParts.on_skill_detail_pressed(self)",
		"CodexUnitsParts.flat(fill, radius, shadow_color, shadow_size, shadow_offset)",
		"CodexUnitsParts.transparent_style(radius)",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in [
		"CodexDetailCard",
		"CodexWallShelf",
		"WallSprite_",
	]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 codex_units_view.gd：%s" % moved)
	for fn in [
		"static func flat(",
		"static func transparent_style(",
		"static func build_detail(",
		"static func build_wall(",
		"static func make_wall_card(",
		"static func on_wall_card_pressed(",
		"static func on_show_all_pressed(",
		"static func on_skill_detail_pressed(",
	]:
		assert_true(parts_src.find(fn) >= 0, "helper 提供 %s" % fn)
	assert_true(parts_src.find("CodexUnitsView") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(parts_src.find("\nfunc ") < 0, "helper 全部为 static func")
