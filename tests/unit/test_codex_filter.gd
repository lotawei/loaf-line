extends GutTest

## 图鉴棋子筛选（队列 `codex-filter`，设计稿 docs/design/ui-redesign/home-codex-redesign.md §3「筛选真接」）：
## 点 BtnCodexFilter 弹 `CodexFilterPanel`（全部 / 常见 / 少见 / 稀有），选中后棋子分段的
## 轮播 / 圆点 / 图鉴墙 / 网格只显示该稀有度棋子（pool_24 真实 12/8/4），未选 = 全部 24；
## 非棋子分段不弹面板；切 tab 收起面板并保留筛选；筛选钮 meta filter_active + 橙色图标；未知值回落全部。

const RARE := "rare"
const UNCOMMON := "uncommon"
const COMMON := "common"


func before_each() -> void:
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _build(meta: Dictionary = {}) -> Control:
	var host := Control.new()
	add_child_autofree(host)
	var hooks := {
		"meta": meta,
		"on_back": func() -> void: pass,
	}
	var screen := CollectionScreen.new()
	var root := screen.build(host, hooks)
	root.set_meta("screen_ref", screen)
	root.visible = true
	return root


func _screen(page: Control) -> CollectionScreen:
	return page.get_meta("screen_ref") as CollectionScreen


func _filter_btn(page: Control) -> Button:
	return page.find_child("BtnCodexFilter", true, false) as Button


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _pool_ids() -> Array[String]:
	var ids: Array[String] = []
	for raw_id in RosterCatalog.pool_ids("pool_24"):
		ids.append(str(raw_id))
	return ids


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func _count_named(root: Node, prefix: String) -> int:
	var n := 0
	for child in root.find_children("%s*" % prefix, "", true, false):
		if str(child.name).begins_with(prefix):
			n += 1
	return n


func test_filtered_ids_matches_real_pool_rarity() -> void:
	var catalog := _catalog()
	assert_eq(CodexFilter.filtered_ids(catalog, "").size(), 24, "未选 = 全部 24")
	assert_eq(CodexFilter.filtered_ids(catalog, COMMON).size(), 12, "pool_24 common 12")
	assert_eq(CodexFilter.filtered_ids(catalog, UNCOMMON).size(), 8, "pool_24 uncommon 8")
	assert_eq(CodexFilter.filtered_ids(catalog, RARE).size(), 4, "pool_24 rare 4")
	var rare_ids := CodexFilter.filtered_ids(catalog, RARE)
	for uid in rare_ids:
		assert_eq(str(catalog.get_unit(uid).get("rarity", "")), RARE, "筛选结果稀有度一致: %s" % uid)
	assert_eq(CodexFilter.filtered_ids(catalog, "bogus"), _pool_ids(), "未知稀有度回落全部（顺序同 pool_24）")
	assert_eq(CodexFilter.filtered_ids(null, RARE), _pool_ids(), "缺 catalog 回落全部不崩")


func test_filter_button_toggles_panel_with_four_chips() -> void:
	var page := _build()
	var btn := _filter_btn(page)
	assert_not_null(btn)
	assert_eq(btn.tooltip_text, "筛选", "筛选钮 tooltip 不再写「后续开放」")
	assert_eq(btn.get_meta("filter_active", true), false, "初始未筛选")
	assert_null(page.find_child("CodexFilterPanel", true, false), "初始无面板")
	btn.pressed.emit()
	var panel := page.find_child("CodexFilterPanel", true, false) as Control
	assert_not_null(panel, "点筛选钮弹出面板")
	if panel == null:
		return
	var labels: Array = []
	for key in ["all", COMMON, UNCOMMON, RARE]:
		var chip := panel.find_child("FilterChip_%s" % key, true, false) as Button
		assert_not_null(chip, "面板应有 FilterChip_%s" % key)
		if chip != null:
			labels.append(chip.text)
			var sb := chip.get_theme_stylebox("normal") as StyleBoxFlat
			assert_not_null(sb)
			if sb != null:
				assert_eq(sb.border_width_top + sb.border_width_left, 0, "胶囊无描边")
	assert_eq(labels, ["全部", "常见", "少见", "稀有"], "四枚胶囊文案（稀有度复用 enum.rarity.*）")
	var all_chip := panel.find_child("FilterChip_all", true, false) as Button
	assert_eq(all_chip.get_meta("chip_selected", false), true, "未筛选时「全部」为选中态")
	btn.pressed.emit()
	assert_null(page.find_child("CodexFilterPanel", true, false), "再点一次收起面板")


func test_selecting_rare_filters_carousel_dots_wall_and_grid() -> void:
	var page := _build()
	var catalog := _catalog()
	var rare_ids := CodexFilter.filtered_ids(catalog, RARE)
	_filter_btn(page).pressed.emit()
	var chip := page.find_child("FilterChip_rare", true, false) as Button
	assert_not_null(chip)
	chip.pressed.emit()
	assert_null(page.find_child("CodexFilterPanel", true, false), "选完自动收起面板")
	assert_eq(_screen(page).unit_filter(), RARE)
	assert_eq(_count_named(page, "CarouselDot_"), 4, "圆点按筛选后数量 4")
	assert_eq(_count_named(page, "WallCard_"), 4, "图鉴墙 4 卡（筛选子集）")
	assert_eq(_count_named(page, "UnitCard_"), 4, "网格只列 4 只稀有")
	for uid in rare_ids:
		assert_not_null(page.find_child("UnitCard_%s" % uid, true, false), "网格有稀有棋子 %s" % uid)
	var center_name := page.find_child("CarouselCenterName", true, false) as Label
	assert_not_null(center_name)
	if center_name != null:
		var def: Dictionary = catalog.get_unit(rare_ids[0])
		assert_eq(
			center_name.text,
			I18n.content_text("units", rare_ids[0], "name", str(def.get("name", rare_ids[0]))),
			"轮播首只落在筛选子集第一只"
		)
	var btn := _filter_btn(page)
	assert_eq(btn.get_meta("filter_active", false), true, "筛选生效 meta filter_active=true")
	assert_eq(btn.icon, UiIcons.texture("filter", UiArt.COL_ACCENT), "筛选生效图标变橙")
	# 筛选子集内仍可首尾循环：4 只按 4 次 Next 回到首只
	var before := center_name.text if center_name != null else ""
	var next_btn := page.find_child("BtnCarouselNext", true, false) as Button
	assert_not_null(next_btn)
	for i in 4:
		next_btn.pressed.emit()
	assert_eq(center_name.text if center_name != null else "", before, "筛选子集内 4 步循环回原棋")


func test_each_rarity_count_and_back_to_all() -> void:
	var page := _build()
	var expected := {COMMON: 12, UNCOMMON: 8, RARE: 4}
	for rarity in [COMMON, UNCOMMON, RARE]:
		_filter_btn(page).pressed.emit()
		var chip := page.find_child("FilterChip_%s" % rarity, true, false) as Button
		assert_not_null(chip)
		chip.pressed.emit()
		assert_eq(_count_named(page, "UnitCard_"), int(expected[rarity]), "%s 网格计数" % rarity)
		assert_eq(_count_named(page, "CarouselDot_"), int(expected[rarity]), "%s 圆点计数" % rarity)
	_filter_btn(page).pressed.emit()
	var all_chip := page.find_child("FilterChip_all", true, false) as Button
	assert_not_null(all_chip)
	all_chip.pressed.emit()
	assert_eq(_screen(page).unit_filter(), "", "选「全部」清筛选")
	assert_eq(_count_named(page, "UnitCard_"), 24, "恢复 24 只")
	assert_eq(_filter_btn(page).get_meta("filter_active", true), false, "清筛选后激活态复位")


func test_reselect_same_filter_keeps_current_index() -> void:
	var page := _build()
	_filter_btn(page).pressed.emit()
	(page.find_child("FilterChip_rare", true, false) as Button).pressed.emit()
	var next_btn := page.find_child("BtnCarouselNext", true, false) as Button
	next_btn.pressed.emit()
	var center_name := page.find_child("CarouselCenterName", true, false) as Label
	var picked := center_name.text
	_filter_btn(page).pressed.emit()
	var chip := page.find_child("FilterChip_rare", true, false) as Button
	assert_eq(chip.get_meta("chip_selected", false), true, "当前筛选胶囊为选中态")
	assert_eq(
		(page.find_child("FilterChip_all", true, false) as Button).get_meta("chip_selected", true),
		false,
		"「全部」胶囊在筛选生效时非选中"
	)
	chip.pressed.emit()
	assert_null(page.find_child("CodexFilterPanel", true, false), "同值选择也收起面板")
	assert_eq(center_name.text, picked, "同值不重建列表，当前棋子不变")


func test_switch_tab_closes_panel_and_keeps_filter() -> void:
	var page := _build()
	_filter_btn(page).pressed.emit()
	assert_not_null(page.find_child("CodexFilterPanel", true, false))
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	assert_null(page.find_child("CodexFilterPanel", true, false), "切 tab 收起筛选面板")
	assert_eq(_screen(page).current_tab(), "items")
	_filter_btn(page).pressed.emit()
	assert_null(page.find_child("CodexFilterPanel", true, false), "非棋子的分段点筛选钮不弹面板")
	(page.find_child("BtnTab_units", true, false) as Button).pressed.emit()
	_filter_btn(page).pressed.emit()
	(page.find_child("FilterChip_rare", true, false) as Button).pressed.emit()
	assert_eq(_count_named(page, "UnitCard_"), 4)
	(page.find_child("BtnTab_habits", true, false) as Button).pressed.emit()
	(page.find_child("BtnTab_units", true, false) as Button).pressed.emit()
	assert_eq(_screen(page).unit_filter(), RARE, "来回切 tab 保留筛选")
	assert_eq(_count_named(page, "UnitCard_"), 4, "回到棋子分段仍是筛选后 4 只")
	assert_eq(_filter_btn(page).get_meta("filter_active", false), true)


func test_unknown_filter_resets_to_all() -> void:
	var page := _build()
	var screen := _screen(page)
	CodexFilter.set_filter(screen, RARE)
	assert_eq(_count_named(page, "UnitCard_"), 4)
	CodexFilter.set_filter(screen, "bogus")
	assert_eq(screen.unit_filter(), "", "未知稀有度回落全部")
	assert_eq(_count_named(page, "UnitCard_"), 24)


func test_en_us_filter_chips_have_no_cjk() -> void:
	assert_true(I18n.set_locale("en_US"))
	var page := _build()
	_filter_btn(page).pressed.emit()
	var panel := page.find_child("CodexFilterPanel", true, false) as Control
	assert_not_null(panel)
	for key in ["all", COMMON, UNCOMMON, RARE]:
		var chip := panel.find_child("FilterChip_%s" % key, true, false) as Button
		assert_not_null(chip)
		if chip != null:
			assert_false(_has_cjk(chip.text), "en_US 胶囊无中文: %s" % chip.text)
	assert_eq((panel.find_child("FilterChip_all", true, false) as Button).text, "All")
