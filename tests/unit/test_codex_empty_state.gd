extends GutTest

## 图鉴棋子空态构建块（队列 `codex-empty-extract`）：
## `view/codex_units_view.gd` 的 `_build_empty` 原样迁到 `CodexUnitsParts.build_empty(host)`，
## view 留同名薄委托。节点名 / 文案 / 尺寸 / 样式 / 布局逐字不变：
## CodexEmpty (PAGE_W×360) + CodexEmptyCard (28,120,664,200) paper_style(18,0.98) 无描边
## + CodexEmptyMargin (l/r 24, t/b 36) + CodexEmptyCol (separation 12)
## + CodexEmptyTitle (30 粗体居中文案 collection.search_empty)
## + CodexEmptyHint (22 居中自动换行 collection.search_empty_hint，COL_INK 0.72)。

const VIEW_SRC := "res://view/codex_units_view.gd"
const PARTS_SRC := "res://view/codex_units_parts.gd"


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


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func _build_empty_page() -> Control:
	var parent := Control.new()
	add_child_autofree(parent)
	var view := CodexUnitsView.new()
	var page := view.build(parent, _catalog(), {"unit_ids": []})
	page.set_meta("view_ref", view)
	return page


func test_empty_page_builds_nodes_copy_and_layout() -> void:
	var page := _build_empty_page()
	assert_eq(page.name, "CodexUnitsPage")
	assert_null(page.find_child("CodexHero", true, false), "空态不建轮播 hero")
	assert_null(page.find_child("CarouselCenter", true, false), "空态不建轮播中卡")
	var box := page.get_node_or_null("CodexEmpty") as Control
	assert_not_null(box, "CodexEmpty 空态容器")
	if box == null:
		return
	assert_eq(box.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(box.custom_minimum_size, Vector2(CodexUnitsView.PAGE_W, 360.0))

	var card := box.get_node_or_null("CodexEmptyCard") as PanelContainer
	assert_not_null(card, "CodexEmptyCard 纸卡")
	if card == null:
		return
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(card.position, Vector2(28, 120))
	assert_eq(card.size, Vector2(664, 200))
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "空态纸卡有 StyleBoxFlat")
	var expected := UiArt.paper_style(18, 0.98) as StyleBoxFlat
	if sb != null and expected != null:
		assert_eq(
			sb.corner_radius_top_left, expected.corner_radius_top_left, "与 paper_style(18, 0.98) 同源"
		)
		assert_eq(sb.content_margin_left, 18.0, "内边距 18")
		assert_almost_eq(sb.bg_color.a, 0.98, 0.001, "纸卡 alpha 0.98")
		assert_eq(
			(
				sb.border_width_left
				+ sb.border_width_right
				+ sb.border_width_top
				+ sb.border_width_bottom
			),
			0,
			"空态纸卡无描边"
		)

	var margin := card.get_node_or_null("CodexEmptyMargin") as MarginContainer
	assert_not_null(margin, "CodexEmptyMargin")
	if margin == null:
		return
	assert_eq(margin.get_theme_constant("margin_left"), 24)
	assert_eq(margin.get_theme_constant("margin_right"), 24)
	assert_eq(margin.get_theme_constant("margin_top"), 36)
	assert_eq(margin.get_theme_constant("margin_bottom"), 36)

	var col := margin.get_node_or_null("CodexEmptyCol") as VBoxContainer
	assert_not_null(col, "CodexEmptyCol")
	if col == null:
		return
	assert_eq(col.get_theme_constant("separation"), 12)

	var title := col.get_node_or_null("CodexEmptyTitle") as Label
	assert_not_null(title, "CodexEmptyTitle")
	if title != null:
		assert_eq(title.text, I18n.t("collection.search_empty"))
		assert_eq(title.text, "没有找到匹配的棋子")
		assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
		assert_eq(title.get_theme_font_size("font_size"), 30)
		assert_not_null(title.get_theme_font("font"), "标题走粗体字体")
		assert_eq(title.get_theme_color("font_color"), UiArt.COL_INK)

	var hint := col.get_node_or_null("CodexEmptyHint") as Label
	assert_not_null(hint, "CodexEmptyHint")
	if hint != null:
		assert_eq(hint.text, I18n.t("collection.search_empty_hint"))
		assert_eq(hint.text, "换个关键词，或清除搜索")
		assert_eq(hint.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
		assert_eq(hint.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
		assert_eq(hint.get_theme_font_size("font_size"), 22)
		assert_eq(hint.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.72))


func test_parts_build_empty_direct_on_fresh_host() -> void:
	var host := CodexUnitsView.new()
	var parent := Control.new()
	add_child_autofree(parent)
	host._page = VBoxContainer.new()
	host._page.name = "CodexUnitsPage"
	parent.add_child(host._page)
	CodexUnitsParts.build_empty(host)

	var box := host._page.get_node_or_null("CodexEmpty") as Control
	assert_not_null(box, "helper 直接调用也建 CodexEmpty")
	if box == null:
		return
	assert_not_null(box.get_node_or_null("CodexEmptyCard"), "helper 建 CodexEmptyCard")
	assert_not_null(box.find_child("CodexEmptyTitle", true, false), "helper 建 CodexEmptyTitle")
	assert_not_null(box.find_child("CodexEmptyHint", true, false), "helper 建 CodexEmptyHint")


func test_view_thin_delegate_calls_parts() -> void:
	var view := CodexUnitsView.new()
	var parent := Control.new()
	add_child_autofree(parent)
	view._page = VBoxContainer.new()
	view._page.name = "CodexUnitsPage"
	parent.add_child(view._page)
	view._build_empty()
	var box := view._page.get_node_or_null("CodexEmpty") as Control
	assert_not_null(box, "view._build_empty 薄委托走通")
	if box != null:
		assert_not_null(box.find_child("CodexEmptyTitle", true, false))
		assert_not_null(box.find_child("CodexEmptyHint", true, false))


func test_en_us_empty_copy_has_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	var page := _build_empty_page()
	var title := page.find_child("CodexEmptyTitle", true, false) as Label
	var hint := page.find_child("CodexEmptyHint", true, false) as Label
	assert_not_null(title)
	assert_not_null(hint)
	if title != null:
		assert_false(_has_cjk(title.text), "en_US 空态标题无中文: %s" % title.text)
	if hint != null:
		assert_false(_has_cjk(hint.text), "en_US 空态提示无中文: %s" % hint.text)


func test_source_contract_and_line_budget() -> void:
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var parts_src := FileAccess.get_file_as_string(PARTS_SRC)
	assert_ne(view_src, "", "读 codex_units_view.gd")
	assert_ne(parts_src, "", "读 codex_units_parts.gd")
	var view_lines := view_src.split("\n").size()
	assert_lte(view_lines, 320, "codex_units_view.gd 行数 ≤ 320（实际 %d）" % view_lines)
	assert_true(view_src.find("CodexUnitsParts.build_empty(self)") >= 0, "view 留同名薄委托")
	for moved in [
		"CodexEmptyCard",
		"CodexEmptyMargin",
		"CodexEmptyCol",
		"CodexEmptyTitle",
		"CodexEmptyHint",
		"paper_style(18, 0.98)",
	]:
		assert_true(view_src.find(moved) < 0, "空态实现已迁出 codex_units_view.gd：%s" % moved)
	assert_true(parts_src.find("static func build_empty(") >= 0, "helper 提供 build_empty")
	assert_true(parts_src.find("CodexUnitsView") < 0, "helper 不反向引用宿主类")
	assert_true(parts_src.find("\nfunc ") < 0, "helper 全部为 static func")
