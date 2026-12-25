extends GutTest

## leader-screen-parts-extract：view/leader_screen.gd 的页面构建 / 带队人卡 / 样式块
## 拆到 view/leader_parts.gd 后的行为契约。
## 只验证原样搬迁（节点名 / 文案 / 尺寸 / 样式 / 信号接线 / 薄委托同源 / 源码红线）。

const HOST_SRC := "res://view/leader_screen.gd"
const HELPER_SRC := "res://view/leader_parts.gd"
const LEADER_IDS := ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]

var _rec: Dictionary = {}
var _screen_ref: LeaderScreen


func before_each() -> void:
	_rec = {}
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _hooks() -> Dictionary:
	return {
		"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1,
		"on_depart": func(id: String) -> void: _rec["depart"] = id,
		"on_continue": func() -> void: _rec["continue"] = int(_rec.get("continue", 0)) + 1,
	}


func _build() -> Control:
	var host := Control.new()
	add_child_autofree(host)
	_screen_ref = LeaderScreen.new()
	var root := _screen_ref.build(host, _hooks())
	_rec["visible_at_build"] = root.visible
	root.visible = true
	return root


func _def(leader_id: String) -> Dictionary:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	return leaders.get_leader(leader_id)


func _click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _flat_name(node: Control) -> String:
	var panel := node as PanelContainer
	var style := panel.get_theme_stylebox("panel") if panel != null else null
	return str(style.get_meta("flat", "")) if style != null else ""


func _card(page: Control, leader_id: String) -> PanelContainer:
	return page.find_child("LeaderCard_%s" % leader_id, true, false) as PanelContainer


func test_chrome_and_card_nodes_baseline() -> void:
	var page := _build()
	assert_false(bool(_rec.get("visible_at_build", true)), "建树当帧 root 隐藏（由调用方决定显示）")
	assert_eq(str(page.name), "LeaderScreen")
	assert_true(page.find_child("LogicalCanvas", true, false) is LogicalCanvas, "逻辑画布")
	var content := page.find_child("LeaderContent", true, false) as Control
	assert_not_null(content)
	assert_eq(content.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var title := page.find_child("LeaderTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, I18n.t("leader.title"))
	assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(title.get_theme_font_size("font_size"), UiThemeConfig.font_size("h1"))
	assert_eq(title.get_theme_color("font_color"), UiArt.COL_INK)
	var cont := page.find_child("BtnLeaderContinue", true, false) as Button
	assert_not_null(cont)
	assert_eq(cont.text, I18n.t("leader.continue"))
	assert_false(cont.visible, "无断点存档时继续钮不显示")
	assert_eq(cont.custom_minimum_size, Vector2(0, 52))
	assert_not_null(cont.icon, "继续钮图标")
	cont.pressed.emit()
	assert_eq(int(_rec.get("continue", 0)), 1, "继续钮回调 on_continue")
	var list := page.find_child("LeaderCardList", true, false) as VBoxContainer
	assert_not_null(list)
	assert_eq(list.size_flags_vertical, Control.SIZE_EXPAND_FILL, "卡片列表吃掉纵向空间")
	assert_eq(list.get_theme_constant("separation"), UiThemeConfig.spacing("md"))
	var ids: Array = []
	for child in list.get_children():
		ids.append(str(child.name))
	assert_eq(
		ids,
		[
			"LeaderCard_warm_pad_keeper",
			"LeaderCard_park_ranger",
			"LeaderCard_bath_lifeguard",
		],
		"固定展示顺序：暖垫店长 → 公园巡查员 → 浴场救生员"
	)
	var back := page.find_child("BtnLeaderBack", true, false) as Button
	assert_not_null(back)
	assert_eq(back.text, I18n.t("leader.back"))
	assert_eq(back.custom_minimum_size, Vector2(140, 48))
	assert_not_null(back.icon, "返回键图标")
	back.pressed.emit()
	assert_eq(int(_rec.get("back", 0)), 1, "返回键回调 on_back")
	var go := page.find_child("BtnLeaderGo", true, false) as Button
	assert_not_null(go)
	assert_eq(go.text, I18n.t("leader.go"))
	assert_eq(go.custom_minimum_size, Vector2(140, 48))
	assert_true(go.disabled, "未选带队人不能出发")
	assert_not_null(go.icon, "出发键图标")
	assert_eq(_screen_ref._root, page, "host._root 回写")
	assert_eq(_screen_ref._btn_continue, cont, "host._btn_continue 回写")
	assert_eq(_screen_ref._btn_go, go, "host._btn_go 回写")
	assert_eq(_screen_ref._cards.size(), 3, "三张卡写入 host._cards")

	for leader_id in LEADER_IDS:
		var def := _def(leader_id)
		var card := _card(page, leader_id)
		assert_not_null(card, "有卡 %s" % leader_id)
		assert_eq(card.custom_minimum_size, Vector2(0, 280))
		assert_eq(card.size_flags_vertical, Control.SIZE_EXPAND_FILL)
		assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP)
		assert_eq(_flat_name(card), "panel_wood", "%s 未选中是厚木面板" % leader_id)
		var sprite := card.find_child("LeaderSprite_%s" % leader_id, true, false) as TextureRect
		assert_not_null(sprite, "有精灵 %s" % leader_id)
		assert_eq(sprite.custom_minimum_size, Vector2(224, 224))
		assert_eq(sprite.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		assert_eq(sprite.expand_mode, TextureRect.EXPAND_IGNORE_SIZE)
		assert_eq(sprite.modulate, Color(1, 1, 1, 1), "精灵不压暗")
		assert_eq(sprite.self_modulate, Color(1, 1, 1, 1), "精灵不染色")
		assert_not_null(sprite.texture, "%s 起始宠物待机精灵" % leader_id)
		var name_l := card.find_child("LeaderName_%s" % leader_id, true, false) as Label
		assert_not_null(name_l)
		assert_eq(
			name_l.text,
			I18n.content_text("leaders", leader_id, "name", str(def.get("name", leader_id)))
		)
		assert_eq(name_l.get_theme_font_size("font_size"), UiThemeConfig.font_size("h1"))
		var starter := str(def.get("starter_unit_id", ""))
		var starter_l := card.find_child("LeaderStarter_%s" % leader_id, true, false) as Label
		assert_not_null(starter_l)
		var starter_name := I18n.content_text(
			"units", starter, "name", str(def.get("starter_name", starter))
		)
		assert_eq(starter_l.text, I18n.t("leader.starter", {"name": starter_name}))
		assert_not_null(starter_l.get_theme_stylebox("normal"), "起始宠物纸胶囊")
		var passive_l := card.find_child("LeaderPassive_%s" % leader_id, true, false) as Label
		assert_not_null(passive_l)
		assert_eq(
			passive_l.text,
			I18n.content_text("leaders", leader_id, "passive", str(def.get("passive", "")))
		)
		assert_eq(passive_l.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
		var stages := card.find_child("LeaderStages_%s" % leader_id, true, false) as Label
		assert_not_null(stages)
		assert_true(stages.visible, "%s 摘要行默认可见" % leader_id)
		assert_eq(stages.text, SkillInfoCopy.leader_stage_line(def))
		assert_eq(stages.tooltip_text, SkillInfoCopy.leader_stage_tooltip(def))
		assert_eq(stages.max_lines_visible, 1)
		assert_eq(stages.text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS)
		var detail := card.find_child("LeaderStagesDetail_%s" % leader_id, true, false) as Label
		assert_not_null(detail)
		assert_false(detail.visible, "%s 详情默认折叠" % leader_id)
		assert_eq(detail.text, "\n".join(SkillInfoCopy.leader_stage_rows(def)))
		var toggle := card.find_child("LeaderStagesToggle_%s" % leader_id, true, false) as Button
		assert_not_null(toggle)
		assert_eq(toggle.text, I18n.t("leader.stages_toggle"))
		assert_eq(toggle.custom_minimum_size, Vector2(56, 28))
		assert_eq(toggle.mouse_filter, Control.MOUSE_FILTER_STOP, "按钮自吞点击")


func test_stage_toggle_folds_without_selecting() -> void:
	var page := _build()
	var go := page.find_child("BtnLeaderGo", true, false) as Button
	var card := _card(page, "warm_pad_keeper")
	var detail := card.find_child("LeaderStagesDetail_warm_pad_keeper", true, false) as Label
	var toggle := card.find_child("LeaderStagesToggle_warm_pad_keeper", true, false) as Button
	toggle.pressed.emit()
	assert_true(detail.visible, "展开后详情可见")
	assert_eq(toggle.text, I18n.t("leader.stages_collapse"))
	assert_eq(_screen_ref.selected_leader_id(), "", "点 toggle 不触发卡片选中")
	assert_true(go.disabled, "未选仍不能出发")
	var other_detail := (
		_card(page, "park_ranger").find_child("LeaderStagesDetail_park_ranger", true, false)
		as Label
	)
	assert_false(other_detail.visible, "其他卡展开状态独立，仍默认收起")
	toggle.pressed.emit()
	assert_false(detail.visible, "再点收起")
	assert_eq(toggle.text, I18n.t("leader.stages_toggle"))


func test_card_click_selects_and_go_departs() -> void:
	var page := _build()
	var go := page.find_child("BtnLeaderGo", true, false) as Button
	_card(page, "park_ranger").gui_input.emit(_click())
	assert_eq(_screen_ref.selected_leader_id(), "park_ranger")
	assert_false(go.disabled, "选中后出发可用")
	assert_eq(_flat_name(_card(page, "park_ranger")), "card_selected", "选中换肚皮暖底")
	assert_eq(_flat_name(_card(page, "warm_pad_keeper")), "panel_wood", "未选中卡是厚木面板")
	for id2 in ["park_ranger", "bath_lifeguard"]:
		var pick := _card(page, id2)
		if id2 == "park_ranger":
			continue
		pick.gui_input.emit(_click())
		assert_eq(_screen_ref.selected_leader_id(), id2, "点另一张卡换选中")
		assert_eq(_flat_name(_card(page, id2)), "card_selected")
		assert_eq(_flat_name(_card(page, "park_ranger")), "panel_wood", "旧选中卡恢复木面板")
	go.pressed.emit()
	assert_eq(str(_rec.get("depart", "")), "bath_lifeguard", "出发回调带选中带队人 id")
	_screen_ref.clear_selection()
	assert_eq(_screen_ref.selected_leader_id(), "", "清空选中")
	assert_true(go.disabled, "清空选中后出发禁用")
	assert_eq(_flat_name(_card(page, "bath_lifeguard")), "panel_wood", "清空后卡片回木面板")
	var right := _click()
	right.button_index = MOUSE_BUTTON_RIGHT
	_card(page, "park_ranger").gui_input.emit(right)
	assert_eq(_screen_ref.selected_leader_id(), "", "右键不算选中")


func test_thin_delegates_share_helper() -> void:
	var sel := LeaderScreen._card_style(true) as StyleBoxFlat
	var sel_helper := LeaderParts.card_style(true) as StyleBoxFlat
	assert_eq(_flat_name_from(sel), "card_selected")
	assert_eq(_flat_name_from(sel_helper), "card_selected")
	assert_eq(sel.bg_color, sel_helper.bg_color)
	assert_eq(sel.border_width_left, sel_helper.border_width_left, "选中卡无描边")
	var plain := LeaderScreen._card_style(false) as StyleBoxFlat
	var plain_helper := LeaderParts.card_style(false) as StyleBoxFlat
	assert_eq(_flat_name_from(plain), "panel_wood")
	assert_eq(_flat_name_from(plain_helper), "panel_wood")
	assert_eq(plain.bg_color, plain_helper.bg_color)
	assert_eq(plain.corner_radius_top_left, plain_helper.corner_radius_top_left)
	assert_eq(
		LeaderScreen.LEADER_ORDER, ["warm_pad_keeper", "park_ranger", "bath_lifeguard"], "宿主常量别名"
	)
	assert_eq(LeaderScreen.LEADER_ORDER, LeaderParts.LEADER_ORDER, "常量真值同源")
	## _make_card 薄委托：返回同名卡片并写回 host._cards（不依赖宿主已 build）。
	var host := LeaderScreen.new()
	var card := host._make_card("bath_lifeguard", _def("bath_lifeguard"))
	assert_eq(str(card.name), "LeaderCard_bath_lifeguard")
	assert_eq(host._cards.get("bath_lifeguard"), card, "写回 host._cards")
	assert_eq(_flat_name(card), "panel_wood", "新卡默认未选中木面板")
	card.free()


func test_helper_source_contract() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(host_src, "", "读 leader_screen.gd")
	assert_ne(helper_src, "", "读 leader_parts.gd")
	var host_lines := host_src.split("\n").size()
	var helper_lines := helper_src.split("\n").size()
	assert_lte(host_lines, 120, "leader_screen.gd ≤ 120 行（实际 %d）" % host_lines)
	assert_lte(helper_lines, 270, "leader_parts.gd ≤ 270 行（实际 %d）" % helper_lines)
	for line in [
		"LeaderParts.build_chrome(self, parent)",
		"LeaderParts.make_card(self, leader_id, def)",
		"LeaderParts.card_style(selected)",
	]:
		assert_true(host_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in [
		"LeaderCardList",
		"BtnLeaderContinue",
		"LeaderStagesToggle_%s",
		"UiArt.wood_frame_style(14",
		"leader.stages_collapse",
		"SkillInfoCopy.leader_stage_line",
		"LeaderCatalog.new()",
	]:
		assert_true(host_src.find(moved) < 0, "实现已迁出 leader_screen.gd：%s" % moved)
	for fn in [
		"static func build_chrome(",
		"static func make_card(",
		"static func card_style(",
	]:
		assert_true(helper_src.find(fn) >= 0, "helper 提供 %s" % fn)
	## 节点名 \"LeaderScreen\" 是合法字符串字面量；禁止类型标注 / 静态调用 / 类引用
	for ref in ["LeaderScreen.", ": LeaderScreen", "is LeaderScreen", "LeaderScreen.new"]:
		assert_true(helper_src.find(ref) < 0, "helper 不反向引用宿主类：%s" % ref)
	assert_true(helper_src.find("\nfunc ") < 0, "helper 全部为 static func")


func _flat_name_from(style: StyleBox) -> String:
	return str(style.get_meta("flat", "")) if style != null else ""
