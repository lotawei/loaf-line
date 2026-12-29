extends GutTest

## view/codex_units_grid.gd（从 view/codex_units_view.gd 迁出的下方 24 只网格构建块）直测
## + CodexUnitsView 薄委托 / 源码契约。
## 行为 / 文案 / 样式 / 节点名与原实现一致：不新增 public 入口、不改布局参数。

const VIEW_SRC := "res://view/codex_units_view.gd"
const GRID_SRC := "res://view/codex_units_grid.gd"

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


func _fresh_host(catalog: UnitCatalog, ids: Array[String] = []) -> CodexUnitsView:
	var host := CodexUnitsView.new()
	host._catalog = catalog
	host._ids = ids if not ids.is_empty() else _pool()
	host._index = 0
	host._hooks = {}
	host._page = VBoxContainer.new()
	host._page.name = "CodexUnitsPage"
	add_child_autofree(host._page)
	return host


func _unit_name(catalog: UnitCatalog, unit_id: String) -> String:
	return I18n.content_text(
		"units", unit_id, "name", str(catalog.get_unit(unit_id).get("name", unit_id))
	)


func _child_names(node: Node) -> Array:
	var out: Array = []
	for child in node.get_children():
		out.append(str(child.name))
	return out


func test_build_grid_builds_nodes_and_margins() -> void:
	var catalog := _catalog()
	var host := _fresh_host(catalog)
	CodexUnitsGrid.build_grid(host)

	var margin := host._page.find_child("CodexGridSection", true, false) as MarginContainer
	assert_not_null(margin, "网格区节点 CodexGridSection")
	if margin == null:
		return
	assert_eq(margin.size_flags_horizontal, Control.SIZE_EXPAND_FILL)
	assert_eq(margin.get_theme_constant("margin_left"), CodexUnitsView.GRID_MARGIN)
	assert_eq(margin.get_theme_constant("margin_right"), CodexUnitsView.GRID_MARGIN)
	assert_eq(margin.get_theme_constant("margin_top"), 8)
	assert_eq(margin.get_theme_constant("margin_bottom"), 40)
	var col := margin.find_child("CodexGridList", true, false) as VBoxContainer
	assert_not_null(col, "网格列表 CodexGridList")
	var title := margin.find_child("CodexGridTitle", true, false) as Label
	assert_not_null(title, "网格标题 CodexGridTitle")
	if title != null:
		assert_eq(title.text, I18n.t("collection.grid_title"))
		assert_eq(title.get_theme_font_size("font_size"), 30)
		assert_eq(title.get_theme_color("font_color"), UiArt.COL_INK)
	var cards := 0
	for child in col.get_children():
		if str(child.name).begins_with("UnitCard_"):
			cards += 1
	assert_eq(cards, 24, "完整 24 只网格卡")
	for uid in host._ids:
		assert_not_null(host._page.find_child("UnitCard_%s" % uid, true, false), "网格含 %s" % uid)


func test_make_unit_card_baseline_and_filtered_subset() -> void:
	var catalog := _catalog()
	var uid := "otter_towel"
	var host := _fresh_host(catalog, [uid] as Array[String])
	CodexUnitsGrid.build_grid(host)

	var cards := 0
	var col := host._page.find_child("CodexGridList", true, false) as VBoxContainer
	for child in col.get_children():
		if str(child.name).begins_with("UnitCard_"):
			cards += 1
	assert_eq(cards, 1, "子集只建 1 张网格卡")

	var card := col.find_child("UnitCard_%s" % uid, true, false) as PanelContainer
	assert_not_null(card, "UnitCard_<id> 节点")
	if card == null:
		return
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_PASS)
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		var ref := UiArt.wood_frame_style(14, 1.0)
		assert_eq(sb.bg_color, ref.bg_color, "网格卡沿用 wood_frame_style(14, 1.0)")
		assert_eq(
			(
				sb.border_width_left
				+ sb.border_width_right
				+ sb.border_width_top
				+ sb.border_width_bottom
			),
			(
				ref.border_width_left
				+ ref.border_width_right
				+ ref.border_width_top
				+ ref.border_width_bottom
			)
		)

	var sprite := card.find_child("UnitSprite_%s" % uid, true, false) as TextureRect
	assert_not_null(sprite, "UnitSprite_<id>")
	if sprite != null:
		assert_eq(sprite.custom_minimum_size, Vector2(92, 92))
		assert_eq(sprite.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		assert_eq(sprite.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_true(sprite.texture != null, "立绘贴图已挂")

	var name_l := card.find_child("UnitName_%s" % uid, true, false) as Label
	assert_not_null(name_l)
	if name_l != null:
		assert_eq(name_l.text, _unit_name(catalog, uid))
		assert_eq(name_l.get_theme_font_size("font_size"), UiThemeConfig.font_size("h2"))

	var def := catalog.get_unit(uid)
	var rarity := str(def.get("rarity", "common"))
	var meta_l := card.find_child("UnitMeta_%s" % uid, true, false) as Label
	assert_not_null(meta_l)
	if meta_l != null:
		assert_eq(
			meta_l.text,
			(
				I18n
				. t(
					"collection.meta_price",
					{
						"kind": SkillInfoCopy.rarity_label(rarity),
						"price": Balance.rarity_price(rarity, 1),
					}
				)
			)
		)

	var habit_names: PackedStringArray = PackedStringArray()
	for hid in def.get("habits", []):
		var habit_id := str(hid)
		var hdef: Dictionary = catalog.get_habit(habit_id)
		habit_names.append(
			I18n.content_text("habits", habit_id, "name", str(hdef.get("name", habit_id)))
		)
	var habit_l := card.find_child("UnitHabit_%s" % uid, true, false) as Label
	assert_not_null(habit_l)
	if habit_l != null:
		assert_eq(habit_l.text, I18n.t("collection.habit_line", {"names": " · ".join(habit_names)}))
		assert_eq(habit_l.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)

	var line_text := StoryCopy.roster_line(uid)
	var line_l := card.find_child("UnitLine_%s" % uid, true, false) as Label
	if line_text != "":
		assert_not_null(line_l, "有台词则建 UnitLine_<id>")
		if line_l != null:
			assert_eq(line_l.text, line_text)
	else:
		assert_null(line_l, "无台词不建 UnitLine_<id>")

	var model := SkillInfoCopy.build(catalog, uid, 1)
	var body := str(model.get("skill_body", ""))
	var skill1_text := I18n.t("collection.skill_plain", {"star": 1, "text": body})
	var skill_name := str(model.get("skill_name", ""))
	if skill_name != "":
		skill1_text = I18n.t(
			"collection.skill_named", {"star": 1, "name": skill_name, "body": body}
		)
	var s1 := card.find_child("UnitSkill_%s_1" % uid, true, false) as Label
	assert_not_null(s1, "1★ 技能行")
	if s1 != null:
		assert_eq(s1.text, skill1_text)
		assert_eq(s1.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
		assert_eq(s1.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.86))
	var s2 := card.find_child("UnitSkill_%s_2" % uid, true, false) as Label
	var star2 := str(model.get("star2", ""))
	if star2 != "":
		assert_not_null(s2, "2★ 技能行")
		if s2 != null:
			assert_eq(s2.text, I18n.t("collection.skill_plain", {"star": 2, "text": star2}))
			assert_eq(s2.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.72))
	else:
		assert_null(s2)
	var s3 := card.find_child("UnitSkill_%s_3" % uid, true, false) as Label
	var star3 := str(model.get("star3", ""))
	if star3 != "":
		assert_not_null(s3, "3★ 技能行")
		if s3 != null:
			assert_eq(s3.text, I18n.t("collection.skill_plain", {"star": 3, "text": star3}))
			assert_eq(s3.get_theme_color("font_color"), UiArt.COL_ACCENT_DK)
	else:
		assert_null(s3)


func test_skill_label_and_host_delegate_are_same() -> void:
	var col := Color(UiArt.COL_INK, 0.86)
	var a := CodexUnitsGrid.skill_label("ProbeSkill", "技能文案", col)
	add_child_autofree(a)
	assert_eq(a.name, "ProbeSkill")
	assert_eq(a.text, "技能文案")
	assert_eq(a.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_eq(a.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(a.get_theme_color("font_color"), col)
	var host := _fresh_host(_catalog())
	var b := host._skill_label("ProbeSkill", "技能文案", col)
	add_child_autofree(b)
	assert_eq(b.text, a.text, "宿主 _skill_label 与 helper 同源")
	assert_eq(b.autowrap_mode, a.autowrap_mode)
	assert_eq(b.get_theme_font_size("font_size"), a.get_theme_font_size("font_size"))
	assert_eq(b.get_theme_color("font_color"), a.get_theme_color("font_color"))


func test_host_build_grid_and_helper_direct_call_match() -> void:
	var catalog := _catalog()
	var via_host := _fresh_host(catalog)
	via_host._build_grid()
	var via_helper := _fresh_host(catalog)
	CodexUnitsGrid.build_grid(via_helper)
	assert_eq(_child_names(via_host._page), _child_names(via_helper._page), "页子节点一致")
	var col_a := via_host._page.find_child("CodexGridList", true, false) as VBoxContainer
	var col_b := via_helper._page.find_child("CodexGridList", true, false) as VBoxContainer
	assert_eq(col_a.get_child_count(), col_b.get_child_count(), "网格子节点数一致")
	for i in col_a.get_child_count():
		var ca := col_a.get_child(i)
		var cb := col_b.get_child(i)
		assert_eq(str(ca.name), str(cb.name), "网格第 %d 个子节点名一致" % i)
		assert_eq(ca.get_class(), cb.get_class(), "网格第 %d 个子节点类型一致" % i)
		assert_eq(ca.get_child_count(), cb.get_child_count(), "网格第 %d 个子节点子树一致" % i)
		if ca is Label:
			assert_eq((ca as Label).text, (cb as Label).text, "网格第 %d 个 Label 文案一致" % i)


func test_thin_delegates_and_source_contract() -> void:
	assert_eq(CodexUnitsView.GRID_MARGIN, CodexUnitsGrid.GRID_MARGIN, "GRID_MARGIN 常量别名同源")
	assert_eq(CodexUnitsView.GRID_MARGIN, 28)
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var grid_src := FileAccess.get_file_as_string(GRID_SRC)
	assert_ne(view_src, "", "读 codex_units_view.gd")
	assert_ne(grid_src, "", "读 codex_units_grid.gd")
	var view_lines := view_src.split("\n").size()
	var grid_lines := grid_src.split("\n").size()
	assert_lte(view_lines, 340, "codex_units_view.gd 行数 ≤ 340（实际 %d）" % view_lines)
	assert_lte(grid_lines, 200, "codex_units_grid.gd 行数 ≤ 200（实际 %d）" % grid_lines)
	for line in [
		"CodexUnitsGrid.build_grid(self)",
		"CodexUnitsGrid.make_unit_card(self, unit_id)",
		"CodexUnitsGrid.skill_label(node_name, text, color)",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in ["CodexGridSection", "CodexGridList", "UnitCard_%s", "wood_frame_style"]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 codex_units_view.gd：%s" % moved)
	for fn in [
		"static func build_grid(",
		"static func make_unit_card(",
		"static func skill_label(",
	]:
		assert_true(grid_src.find(fn) >= 0, "helper 提供 %s" % fn)
	assert_true(grid_src.find("CodexUnitsView") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(grid_src.find("\nfunc ") < 0, "helper 全部为 static func")
	assert_true(grid_src.find("const GRID_MARGIN := 28") >= 0, "GRID_MARGIN 真值在 helper")
