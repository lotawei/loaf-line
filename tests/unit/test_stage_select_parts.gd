extends GutTest

## stage-select-parts-extract：view/stage_select_screen.gd 的静态构建 / 关卡卡 / 静态文案与样式块
## 拆到 view/stage_select_parts.gd 后的行为契约。
## 只验证原样搬迁（节点名 / 文案 / 尺寸 / 样式 / 信号接线 / 薄委托同源 / 源码红线）。

const HOST_SRC := "res://view/stage_select_screen.gd"
const HELPER_SRC := "res://view/stage_select_parts.gd"

var _rec: Dictionary = {}
var _screen_ref: StageSelectScreen


func before_each() -> void:
	_rec = {}
	I18n.reset()
	StageCatalog.new()
	StageService.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	I18n.reset()
	StageService.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _build() -> Control:
	var host := Control.new()
	add_child_autofree(host)
	_screen_ref = StageSelectScreen.new()
	var root := _screen_ref.build(
		host,
		{
			"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1,
			"on_depart": func(id: String) -> void: _rec["depart"] = id,
		}
	)
	_rec["visible_at_build"] = root.visible
	root.visible = true
	return root


func _click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _flat_name(node: Control) -> String:
	var panel := node as PanelContainer
	var style := panel.get_theme_stylebox("panel") if panel != null else null
	return str(style.get_meta("flat", "")) if style != null else ""


func _card_panel(page: Control, stage_id: String) -> PanelContainer:
	return page.find_child("StageCard_%s" % stage_id, true, false) as PanelContainer


func test_chrome_and_card_nodes_baseline() -> void:
	var page := _build()
	assert_false(bool(_rec.get("visible_at_build", true)), "建树当帧 root 隐藏（由调用方决定显示）")
	assert_eq(str(page.name), "StageSelectScreen")
	assert_true(page.find_child("StageSelectCanvas", true, false) is LogicalCanvas, "逻辑画布")
	var content := page.find_child("StageSelectContent", true, false) as Control
	assert_not_null(content)
	assert_eq(content.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var title := page.find_child("StageSelectTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, I18n.t("stage.title"))
	assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(title.get_theme_font_size("font_size"), UiThemeConfig.font_size("h1"))
	assert_eq(title.get_theme_color("font_color"), UiArt.COL_INK)
	for spacer_name in ["StageTopSpacer", "StageBottomSpacer"]:
		var spacer := page.find_child(spacer_name, true, false) as Control
		assert_not_null(spacer, "弹簧占位 %s" % spacer_name)
		assert_eq(spacer.size_flags_vertical, Control.SIZE_EXPAND_FILL)
		assert_eq(spacer.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var list := page.find_child("StageCardList", true, false) as VBoxContainer
	assert_not_null(list)
	assert_eq(list.get_theme_constant("separation"), UiThemeConfig.spacing("md"))
	var back := page.find_child("BtnStageBack", true, false) as Button
	assert_not_null(back)
	assert_eq(back.text, I18n.t("stage.back"))
	assert_eq(back.custom_minimum_size, Vector2(140, 48))
	assert_not_null(back.icon, "返回键图标")
	var go := page.find_child("BtnStageGo", true, false) as Button
	assert_not_null(go)
	assert_eq(go.text, I18n.t("stage.go"))
	assert_eq(go.custom_minimum_size, Vector2(140, 48))
	assert_true(go.disabled, "未选关不能出发")
	assert_not_null(go.icon, "出发键图标")
	back.pressed.emit()
	assert_eq(int(_rec.get("back", 0)), 1, "返回键回调 on_back")
	assert_eq(_screen_ref._root, page, "host._root 回写")
	assert_eq(_screen_ref._list, list, "host._list 回写")
	assert_eq(_screen_ref._btn_go, go, "host._btn_go 回写")

	_screen_ref.refresh({})
	assert_eq(list.get_child_count(), 3, "三关按索引顺序出卡")
	var ids: Array = []
	for child in list.get_children():
		ids.append(str(child.name))
	assert_eq(ids, ["StageCard_stage_1", "StageCard_stage_2", "StageCard_stage_1_hard"])
	var card1 := _card_panel(page, "stage_1")
	assert_eq(card1.custom_minimum_size, Vector2(0, 150))
	assert_eq(card1.mouse_filter, Control.MOUSE_FILTER_STOP)
	var card2 := _card_panel(page, "stage_2")
	var style1 := card1.get_theme_stylebox("panel") as StyleBoxFlat
	var style2 := card2.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(_flat_name(card1), "panel_wood", "解锁卡木框纸底")
	assert_eq(_flat_name(card2), "soft_panel", "锁定卡纸深一档（不透明软面板）")
	assert_eq(style2.bg_color, Color(UiArt.COL_PAPER_MID, 0.97), "锁定卡不透明纸深一档")
	assert_eq(style2.border_width_left, 0, "锁定卡无描边")
	assert_eq(style1.border_width_left, 0, "解锁卡无描边")

	var name1 := page.find_child("StageName_stage_1", true, false) as Label
	assert_eq(name1.text, "午睡公园·第一站")
	assert_eq(name1.get_theme_font_size("font_size"), UiThemeConfig.font_size("h2"))
	assert_eq(name1.get_theme_color("font_color"), UiArt.COL_INK)
	var name2 := page.find_child("StageName_stage_2", true, false) as Label
	assert_eq(name2.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.68), "锁定卡名字压暗")
	var meta1 := page.find_child("StageMeta_stage_1", true, false) as Label
	assert_eq(meta1.text, "第 1 站 · 6 回合 · 5 心 · 事件 5 条")
	assert_eq(meta1.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_eq(meta1.get_theme_font_size("font_size"), UiThemeConfig.font_size("body"))
	assert_eq(meta1.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.82))
	var meta_hard := page.find_child("StageMeta_stage_1_hard", true, false) as Label
	assert_eq(meta_hard.text, "困难 · 6 回合 · 5 心 · 事件 3 条")
	assert_eq(meta_hard.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.68))
	var lock1 := page.find_child("StageLock_stage_1", true, false) as Label
	assert_false(lock1.visible, "默认解锁关不显示锁定提示")
	assert_eq(lock1.get_theme_color("font_color"), UiArt.COL_WOOD_DK)
	assert_eq(lock1.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	var lock2 := page.find_child("StageLock_stage_2", true, false) as Label
	assert_true(lock2.visible)
	assert_eq(lock2.text, "未解锁 · 通关「午睡公园·第一站」解锁")
	var lock_hard := page.find_child("StageLock_stage_1_hard", true, false) as Label
	assert_eq(lock_hard.text, "未解锁 · 通关「午睡公园·第一站」解锁", "困难关读 unlock_after")
	var sprite1 := page.find_child("StageSprite_stage_1", true, false) as TextureRect
	assert_not_null(sprite1)
	assert_eq(sprite1.custom_minimum_size, Vector2(96, 96))
	assert_eq(sprite1.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	assert_eq(sprite1.expand_mode, TextureRect.EXPAND_IGNORE_SIZE)
	assert_not_null(sprite1.texture, "首回合敌将立绘做站点标识")
	assert_eq(sprite1.modulate, Color(1, 1, 1, 1), "解锁立绘不压暗")
	var sprite2 := page.find_child("StageSprite_stage_2", true, false) as TextureRect
	assert_eq(sprite2.modulate, Color(1, 1, 1, 0.45), "锁定立绘压暗")


func test_refresh_unlock_state_and_selection_reset() -> void:
	var page := _build()
	_screen_ref.refresh({"unlocked_stages": ["stage_2"]})
	var list := page.find_child("StageCardList", true, false) as VBoxContainer
	assert_eq(list.get_child_count(), 3)
	assert_false(_screen_ref.is_stage_locked("stage_2"), "meta 解锁 stage_2")
	assert_true(_screen_ref.is_stage_locked("stage_1_hard"), "困难关仍需通关 stage_1")
	assert_false((page.find_child("StageLock_stage_2", true, false) as Label).visible)
	assert_true((page.find_child("StageLock_stage_1_hard", true, false) as Label).visible)
	assert_eq(
		(page.find_child("StageSprite_stage_2", true, false) as TextureRect).modulate,
		Color(1, 1, 1, 1),
		"已解锁立绘不压暗"
	)
	var go := page.find_child("BtnStageGo", true, false) as Button
	assert_true(go.disabled)
	(page.find_child("StageCard_stage_2", true, false) as Control).gui_input.emit(_click())
	await get_tree().process_frame
	assert_eq(_screen_ref.selected_stage_id(), "stage_2")
	assert_false(go.disabled)
	assert_eq(_flat_name(_card_panel(page, "stage_2")), "card_selected", "选中换肚皮暖底")
	assert_eq(_flat_name(_card_panel(page, "stage_1")), "panel_wood", "未选中卡不再是选中态")
	go.pressed.emit()
	assert_eq(str(_rec.get("depart", "")), "stage_2", "出发回调带选中关 id")

	_screen_ref.refresh({})
	assert_eq(_screen_ref.selected_stage_id(), "", "refresh 清空选中")
	assert_true(go.disabled, "清空选中后出发禁用")
	assert_eq(list.get_child_count(), 3, "重画不叠加卡片")
	assert_true(_screen_ref.is_stage_locked("stage_2"))
	(page.find_child("StageCard_stage_2", true, false) as Control).gui_input.emit(_click())
	await get_tree().process_frame
	assert_true(go.disabled, "锁定卡点击不选中")
	_screen_ref.clear_selection()
	assert_eq(_screen_ref.selected_stage_id(), "")


func test_static_copy_helpers_baseline() -> void:
	assert_eq(StageSelectParts.stage_summary("stage_1", 1), "第 1 站 · 6 回合 · 5 心 · 事件 5 条")
	assert_eq(StageSelectParts.stage_summary("stage_2", 2), "第 2 站 · 6 回合 · 5 心 · 事件 4 条")
	assert_eq(StageSelectParts.stage_summary("stage_1_hard", 3), "困难 · 6 回合 · 5 心 · 事件 3 条")
	assert_eq(StageSelectParts.stage_summary("nope", 7), "第 7 站", "未知关卡回退站点摘要")
	assert_eq(StageSelectParts.stage_name("stage_1", "午睡公园·第一站"), "午睡公园·第一站")
	assert_eq(StageSelectParts.stage_name("nope", "原始名"), "原始名", "未知关卡逐字回退")
	var metas: Array = StageService.all_stage_meta({})
	assert_eq(StageSelectParts.lock_hint(metas[0], metas, 0), "未解锁 · 通关上一关解锁")
	assert_eq(StageSelectParts.lock_hint(metas[1], metas, 1), "未解锁 · 通关「午睡公园·第一站」解锁")
	assert_eq(
		StageSelectParts.lock_hint(metas[2], metas, 2),
		"未解锁 · 通关「午睡公园·第一站」解锁",
		"困难关优先读 unlock_after"
	)
	assert_eq(StageSelectParts.lock_hint({"unlock_after": "nope"}, metas, 0), "未解锁 · 通关上一关解锁")
	var stage1 := StageService.load_stage("stage_1")
	var lead: Dictionary = ((stage1["rounds"] as Array)[0]["enemy"] as Array)[0]
	assert_eq(StageSelectParts.emblem_unit_id("stage_1"), str(lead.get("unit_id", "")))
	assert_eq(StageSelectParts.emblem_unit_id("stage_1"), "possum_flop", "数据驱动：首回合第一位敌将")
	assert_eq(StageSelectParts.emblem_unit_id("nope"), "", "未知关卡无标识立绘")
	assert_eq(StageSelectParts._is_left_click(_click()), true)
	var right := _click()
	right.button_index = MOUSE_BUTTON_RIGHT
	assert_eq(StageSelectParts._is_left_click(right), false, "右键不算选关")
	var released := _click()
	released.pressed = false
	assert_eq(StageSelectParts._is_left_click(released), false, "抬起不算选关")


func test_thin_delegates_share_helper() -> void:
	assert_eq(_flat_name_for(StageSelectScreen._card_style("s", true)), "card_selected")
	assert_eq(
		str(StageSelectScreen._card_style("s", false, true).get_meta("flat", "")),
		str(StageSelectParts.card_style("s", false, true).get_meta("flat", "")),
		"锁定卡样式同源"
	)
	var locked_screen := StageSelectScreen._card_style("s", false, true) as StyleBoxFlat
	var locked_helper := StageSelectParts.card_style("s", false, true) as StyleBoxFlat
	assert_eq(locked_screen.bg_color, locked_helper.bg_color)
	assert_eq(locked_screen.border_width_left, locked_helper.border_width_left)
	var plain_screen := StageSelectScreen._card_style("s", false) as StyleBoxFlat
	var plain_helper := StageSelectParts.card_style("s", false) as StyleBoxFlat
	assert_eq(plain_screen.bg_color, plain_helper.bg_color)
	assert_eq(plain_screen.corner_radius_top_left, plain_helper.corner_radius_top_left)
	assert_eq(
		StageSelectScreen._stage_summary("stage_1_hard", 3),
		StageSelectParts.stage_summary("stage_1_hard", 3)
	)
	assert_eq(
		StageSelectScreen._stage_name("stage_1", "午睡公园·第一站"),
		StageSelectParts.stage_name("stage_1", "午睡公园·第一站")
	)
	var metas: Array = StageService.all_stage_meta({})
	assert_eq(
		StageSelectScreen._lock_hint(metas[1], metas, 1),
		StageSelectParts.lock_hint(metas[1], metas, 1)
	)
	assert_eq(
		StageSelectScreen._emblem_unit_id("stage_2"), StageSelectParts.emblem_unit_id("stage_2")
	)
	## _make_card 薄委托：返回同名卡片并写回 host._cards / host._locked
	var page := _build()
	_screen_ref.refresh({})
	var card := _screen_ref._make_card(metas[0], metas, 0)
	assert_eq(str(card.name), "StageCard_stage_1")
	assert_eq(_screen_ref._cards.get("stage_1"), card)
	assert_eq(bool(_screen_ref._locked.get("stage_1", true)), false)
	page.queue_free()


func test_helper_source_contract() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(host_src, "", "读 stage_select_screen.gd")
	assert_ne(helper_src, "", "读 stage_select_parts.gd")
	var host_lines := host_src.split("\n").size()
	var helper_lines := helper_src.split("\n").size()
	assert_lte(host_lines, 210, "stage_select_screen.gd ≤ 210 行（实际 %d）" % host_lines)
	assert_lte(
		helper_lines,
		320,
		(
			"stage_select_parts.gd ≤ 320 行（实际 %d；stage-rule-stage2 专属规则摘要 + stage-cleared-mark 已通关胶囊）"
			% helper_lines
		)
	)
	for line in [
		"StageSelectParts.build_chrome(self, parent)",
		"StageSelectParts.make_card(self, entry, metas, index)",
		"StageSelectParts.card_style(_stage_id, selected, locked)",
		"StageSelectParts.stage_summary(stage_id, order)",
		"StageSelectParts.stage_name(stage_id, raw)",
		"StageSelectParts.lock_hint(entry, metas, index)",
		"StageSelectParts.emblem_unit_id(stage_id)",
	]:
		assert_true(host_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in [
		"StageSelectCanvas",
		"StageTopSpacer",
		"StageCard_%s",
		"StageSprite_%s",
		"UiArt.wood_frame_style(14",
		"stage.summary_station",
		"stage.locked_named",
		"StageService.load_stage",
	]:
		assert_true(host_src.find(moved) < 0, "实现已迁出 stage_select_screen.gd：%s" % moved)
	for fn in [
		"static func build_chrome(",
		"static func make_card(",
		"static func card_style(",
		"static func stage_summary(",
		"static func stage_name(",
		"static func lock_hint(",
		"static func emblem_unit_id(",
	]:
		assert_true(helper_src.find(fn) >= 0, "helper 提供 %s" % fn)
	## 节点名 "StageSelectScreen" 是合法字符串字面量；禁止类型标注 / 静态调用 / 类引用
	for ref in [
		"StageSelectScreen.", ": StageSelectScreen", "is StageSelectScreen", "StageSelectScreen.new"
	]:
		assert_true(helper_src.find(ref) < 0, "helper 不反向引用宿主类：%s" % ref)
	assert_true(helper_src.find("\nfunc ") < 0, "helper 全部为 static func")


func _flat_name_for(style: StyleBox) -> String:
	return str(style.get_meta("flat", "")) if style != null else ""
