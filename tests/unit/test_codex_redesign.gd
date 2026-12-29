extends GutTest

## 图鉴页重设计（队列 `ui-codex-redesign`，设计稿 docs/design/ui-redesign/home-codex-redesign.md §3）：
## Header 真实计数 + 分段标签 fraction + 2.5D 轮播（中卡/侧卡/箭头/圆点，首尾循环 24 只全员可达）
## + 详情卡（真实技能文案/数值，技能详情 › 接已有 SkillInfoPanel）+ 图鉴墙 4 卡 + 完整 24 只网格
## + 底部 HomeTabBar（图鉴 active）。只读表现层，不改 sim 规则。

var _rec: Dictionary = {}
var _screen_ref: CollectionScreen


func before_each() -> void:
	_rec = {}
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
		"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1,
	}
	_screen_ref = CollectionScreen.new()
	var root := _screen_ref.build(host, hooks)
	root.visible = true
	return root


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _pool() -> Array[String]:
	var ids: Array[String] = []
	for raw_id in RosterCatalog.pool_ids("pool_24"):
		ids.append(str(raw_id))
	return ids


func _unit_name(catalog: UnitCatalog, unit_id: String) -> String:
	return I18n.content_text(
		"units", unit_id, "name", str(catalog.get_unit(unit_id).get("name", unit_id))
	)


func test_header_tabs_and_bottom_tab_bar_use_real_counts() -> void:
	var page := _build()
	var title := page.find_child("CollectionTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, "图鉴")
	var subtitle := page.find_child("CollectionSubtitle", true, false) as Label
	assert_not_null(subtitle)
	assert_eq(subtitle.text, "24 位伙伴 · 已收集 0 · 3★ 0", "副标读真实 seen_units / star3_units 计数（空存档 0/24）")
	for btn_name in ["BtnCodexSearch", "BtnCodexFilter"]:
		var btn := page.find_child(btn_name, true, false) as Button
		assert_not_null(btn, "Header 应有占位圆钮 %s" % btn_name)
		if btn != null:
			assert_eq(btn.size, Vector2(64, 64))
			btn.pressed.emit()
	assert_eq(
		(page.find_child("BtnTab_units", true, false) as Button).text, "棋子 24/24", "棋子分段带分数计数"
	)
	assert_eq(
		(page.find_child("BtnTab_items", true, false) as Button).text,
		"饰品 0/12",
		"饰品分段读真实已收集（空存档 0/12）"
	)
	assert_eq((page.find_child("BtnTab_habits", true, false) as Button).text, "羁绊 9/9")
	assert_eq((page.find_child("BtnTab_journal", true, false) as Button).text, "手记 0/5")
	var bar := page.find_child("HomeTabBar", true, false) as HomeTabBar
	assert_not_null(bar, "图鉴页复用底部 HomeTabBar")
	if bar != null:
		assert_eq(bar.active_tab_id(), "collection", "图鉴 tab active")
		var house := bar.find_child("Tab_house", true, false) as Button
		assert_not_null(house)
		GameRouter.to_scene(GameRouter.ROUTE_COLLECTION)
		GameRouter.to_scene(GameRouter.ROUTE_COLLECTION)
		house.pressed.emit()
		assert_eq(GameRouter.current_route, GameRouter.ROUTE_MAIN, "点首页 tab 直达 main")
		assert_eq(int(_rec.get("back", 0)), 0, "点首页 tab 不走旧 on_back")
	var legacy_back := page.find_child("BtnCollectionBack", true, false) as Button
	assert_not_null(legacy_back, "旧返回契约节点保留")
	assert_eq(legacy_back.text, "返回")


func test_carousel_center_side_cards_and_detail_card_layout() -> void:
	var page := _build()
	var catalog := _catalog()
	var ids := _pool()
	await get_tree().process_frame
	var hero := page.find_child("CodexHero", true, false) as Control
	assert_not_null(hero)
	if hero != null:
		assert_eq(hero.custom_minimum_size, Vector2(720, 1168))
	var center := page.find_child("CarouselCenter", true, false) as Panel
	assert_not_null(center, "中卡 400×520")
	if center != null:
		assert_eq(center.size, Vector2(400, 520))
		var sb := center.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(sb.border_width_top + sb.border_width_left, 0, "无描边（扁平纸卡）")
	var center_name := page.find_child("CarouselCenterName", true, false) as Label
	assert_not_null(center_name)
	assert_eq(center_name.text, _unit_name(catalog, ids[0]))
	var center_sprite := page.find_child("CarouselCenterSprite", true, false) as TextureRect
	assert_not_null(center_sprite)
	if center_sprite != null:
		assert_not_null(center_sprite.texture, "中卡显示真实精灵")
	var chips := page.find_child("CarouselCenterChips", true, false) as HBoxContainer
	assert_not_null(chips)
	if chips != null:
		assert_true(chips.get_child_count() >= 2, "中卡含稀有度/站位/习性 chips")
	for side_name in ["CarouselSidePrev", "CarouselSideNext"]:
		var side := page.find_child(side_name, true, false) as Button
		assert_not_null(side, "侧卡存在：%s" % side_name)
		if side != null:
			assert_eq(side.size, Vector2(220, 300))
			assert_not_null(side.find_child("SideSprite", true, false))
			assert_not_null(side.find_child("SideName", true, false))
	var prev_side := page.find_child("CarouselSidePrev", true, false) as Button
	var prev_name := prev_side.find_child("SideName", true, false) as Label
	assert_eq(prev_name.text, _unit_name(catalog, ids[23]), "首只的上一张是末只（首尾循环）")
	for arrow_name in ["BtnCarouselPrev", "BtnCarouselNext"]:
		var arrow := page.find_child(arrow_name, true, false) as Button
		assert_not_null(arrow, "箭头存在：%s" % arrow_name)
		if arrow != null:
			assert_eq(arrow.size, Vector2(64, 64))
	var dots := page.find_children("CarouselDot_*", "Panel", true, false)
	assert_eq(dots.size(), 24, "圆点 24 颗")
	var active_count := 0
	for dot in dots:
		if bool(dot.get_meta("active", false)):
			active_count += 1
	assert_eq(active_count, 1, "只有当前圆点 active")
	var detail_card := page.find_child("CodexDetailCard", true, false) as Panel
	assert_not_null(detail_card)
	if detail_card != null:
		assert_eq(detail_card.size, Vector2(664, 214))
		assert_eq(detail_card.position, Vector2(28, 638), "详情卡落在滚动页 y638（屏 y884）")
	var model := SkillInfoCopy.build(catalog, ids[0], 1, {})
	assert_eq(
		(page.find_child("CodexDetailSkillName", true, false) as Label).text,
		str(model.get("skill_name", ""))
	)
	var stats := (page.find_child("CodexDetailStats", true, false) as Label).text
	assert_eq(
		stats,
		I18n.t(
			"collection.detail_stats",
			{
				"row": str(model.get("row_label", "")),
				"atk": int(model.get("atk", 0)),
				"hp": int(model.get("hp", 0))
			}
		)
	)
	assert_true(stats.find("攻 %d" % int(model.get("atk", 0))) >= 0, "详情卡右侧显示真实攻")
	assert_eq(
		(page.find_child("CodexDetailBody", true, false) as Label).text,
		str(model.get("skill_body", ""))
	)
	var detail_chips := page.find_child("CodexDetailChips", true, false) as HBoxContainer
	assert_true(detail_chips.get_child_count() >= 2, "详情卡底部习性与站位 chips")
	assert_eq((page.find_child("BtnCodexSkillDetail", true, false) as Button).text, "技能详情 ›")


func _center_name(page: Node) -> String:
	return (page.find_child("CarouselCenterName", true, false) as Label).text


func test_carousel_navigation_wraps_and_reaches_all_24() -> void:
	var page := _build()
	var catalog := _catalog()
	var ids := _pool()
	var prev_btn := page.find_child("BtnCarouselPrev", true, false) as Button
	var next_btn := page.find_child("BtnCarouselNext", true, false) as Button
	assert_eq(_center_name(page), _unit_name(catalog, ids[0]))
	prev_btn.pressed.emit()
	assert_eq(_center_name(page), _unit_name(catalog, ids[23]), "首只点上一张循环到末只")
	next_btn.pressed.emit()
	assert_eq(_center_name(page), _unit_name(catalog, ids[0]), "末只点下一张循环回首只")
	var seen: Dictionary = {}
	for _i in 24:
		seen[_center_name(page)] = true
		next_btn.pressed.emit()
	assert_eq(seen.size(), 24, "步进 24 次覆盖全部 24 只")
	assert_eq(_center_name(page), _unit_name(catalog, ids[0]), "24 步后回到起点")
	var side_next := page.find_child("CarouselSideNext", true, false) as Button
	side_next.pressed.emit()
	assert_eq(_center_name(page), _unit_name(catalog, ids[1]), "点右侧卡旋到中心")
	var side_prev := page.find_child("CarouselSidePrev", true, false) as Button
	side_prev.pressed.emit()
	assert_eq(_center_name(page), _unit_name(catalog, ids[0]), "点左侧卡旋回中心")
	next_btn.pressed.emit()
	next_btn.pressed.emit()
	var detail_name := page.find_child("CodexDetailSkillName", true, false) as Label
	var model := SkillInfoCopy.build(catalog, ids[2], 1, {})
	assert_eq(detail_name.text, str(model.get("skill_name", "")), "轮播切换后详情卡同步更新")


func test_wall_cards_show_all_and_full_grid() -> void:
	var page := _build()
	var catalog := _catalog()
	var ids := _pool()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq((page.find_child("CodexWallTitle", true, false) as Label).text, "图鉴墙")
	assert_eq((page.find_child("BtnCodexWallAll", true, false) as Button).text, "全部 24 ›")
	for i in 4:
		var wall := page.find_child("WallCard_%s" % ids[i], true, false) as Button
		assert_not_null(wall, "图鉴墙小卡：%s" % ids[i])
		if wall == null:
			continue
		var sprite := wall.find_child("WallSprite_%s" % ids[i], true, false) as TextureRect
		assert_not_null(sprite)
		if sprite != null:
			assert_not_null(sprite.texture)
		var wall_name := wall.find_child("WallName_%s" % ids[i], true, false) as Label
		assert_eq(wall_name.text, _unit_name(catalog, ids[i]))
	(page.find_child("WallCard_%s" % ids[3], true, false) as Button).pressed.emit()
	assert_eq(_center_name(page), _unit_name(catalog, ids[3]), "点图鉴墙小卡选中对应棋子")
	var scroll := page.find_child("CollectionScroll", true, false) as ScrollContainer
	scroll.scroll_vertical = 0
	(page.find_child("BtnCodexWallAll", true, false) as Button).pressed.emit()
	assert_eq(scroll.scroll_vertical, 1168, "「全部 24 ›」滚到完整网格区")
	assert_eq((page.find_child("CodexGridTitle", true, false) as Label).text, "全部棋子")
	var grid_title := page.find_child("CodexGridTitle", true, false) as Label
	assert_not_null(grid_title)
	for uid in ids:
		assert_not_null(page.find_child("UnitCard_%s" % uid, true, false), "完整网格仍有 %s" % uid)


func test_skill_detail_button_opens_existing_panel() -> void:
	var page := _build()
	var catalog := _catalog()
	var ids := _pool()
	var btn := page.find_child("BtnCodexSkillDetail", true, false) as Button
	var panel := page.find_child("CodexSkillInfo", true, false) as SkillInfoPanel
	assert_not_null(btn)
	assert_not_null(panel)
	if panel != null:
		assert_false(panel.is_open())
	btn.pressed.emit()
	var model := SkillInfoCopy.build(catalog, ids[0], 1, {})
	assert_true(panel.is_open(), "技能详情 › 打开已有 SkillInfoPanel")
	assert_true(
		panel.get_title_text().find(_unit_name(catalog, ids[0])) >= 0,
		"面板标题对应当前棋子：%s" % panel.get_title_text()
	)
	panel.close_panel()
	var next_btn := page.find_child("BtnCarouselNext", true, false) as Button
	next_btn.pressed.emit()
	btn.pressed.emit()
	assert_true(
		panel.get_title_text().find(_unit_name(catalog, ids[1])) >= 0,
		"切棋子后再开跟当前棋子：%s" % panel.get_title_text()
	)


func test_other_segments_still_list_data_without_scrollbars() -> void:
	var page := _build()
	var scroll := page.find_child("CollectionScroll", true, false) as ScrollContainer
	assert_eq(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	assert_not_null(page.find_child("ItemCard_bandage", true, false))
	assert_null(page.find_child("CodexUnitsPage", true, false), "切页后轮播页清掉")
	(page.find_child("BtnTab_habits", true, false) as Button).pressed.emit()
	assert_not_null(page.find_child("HabitCard_nap", true, false))
	(page.find_child("BtnTab_journal", true, false) as Button).pressed.emit()
	assert_not_null(page.find_child("JournalCard_first_clear", true, false))
	(page.find_child("BtnTab_units", true, false) as Button).pressed.emit()
	assert_not_null(page.find_child("CodexUnitsPage", true, false), "切回棋子页重建轮播")


func test_codex_redesign_follows_en_us_locale() -> void:
	assert_true(I18n.set_locale("en_US"))
	var page := _build()
	var catalog := _catalog()
	var ids := _pool()
	assert_eq(
		(page.find_child("CollectionSubtitle", true, false) as Label).text,
		"24 companions · Collected 0 · 3★ 0"
	)
	assert_eq((page.find_child("BtnTab_units", true, false) as Button).text, "Units 24/24")
	assert_eq((page.find_child("BtnTab_habits", true, false) as Button).text, "Bonds 9/9")
	assert_eq(
		(page.find_child("BtnCodexSkillDetail", true, false) as Button).text, "Skill Details ›"
	)
	assert_eq((page.find_child("CodexWallTitle", true, false) as Label).text, "Codex Wall")
	assert_eq((page.find_child("BtnCodexWallAll", true, false) as Button).text, "All 24 ›")
	assert_eq((page.find_child("CodexGridTitle", true, false) as Label).text, "All Companions")
	var model := SkillInfoCopy.build(catalog, ids[0], 1, {})
	var stats := (page.find_child("CodexDetailStats", true, false) as Label).text
	assert_eq(
		stats,
		I18n.t(
			"collection.detail_stats",
			{
				"row": str(model.get("row_label", "")),
				"atk": int(model.get("atk", 0)),
				"hp": int(model.get("hp", 0))
			}
		)
	)
	assert_true(stats.find("ATK ") >= 0 and stats.find("HP ") >= 0, "英文详情数值：%s" % stats)
	assert_eq(
		(page.find_child("CarouselCenterName", true, false) as Label).text,
		_unit_name(catalog, ids[0])
	)
	assert_eq(I18n.missing_keys(), [], "图鉴重设计不产生缺 key")
	assert_true(I18n.set_locale("zh_CN"))
