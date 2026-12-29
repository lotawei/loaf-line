extends GutTest

## leader 页 v2（`ux-leader-v2`）：节点名 / 文案 / 尺寸 / 纸卡无描边 / 选中态 / 底部栏 /
## 薄委托与源码契约；en_US 无 CJK 无文本裁剪。

const HOST_SRC := "res://view/leader_screen.gd"
const HELPER_SRC := "res://view/leader_parts.gd"
const LEADER_IDS := ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]

var _rec: Dictionary = {}
var _screen_ref: LeaderScreen


func before_each() -> void:
	_rec = {}
	I18n.reset()
	UiMotion.enabled = false


func after_each() -> void:
	UiMotion.enabled = true
	I18n.reset()


func _hooks() -> Dictionary:
	return {
		"on_back": func() -> void: _rec["back"] = int(_rec.get("back", 0)) + 1,
		"on_depart": func(id: String) -> void: _rec["depart"] = id,
		"on_continue": func() -> void: _rec["continue"] = int(_rec.get("continue", 0)) + 1,
	}


func _build(host_size: Vector2 = Vector2(720, 1560)) -> Control:
	var host := Control.new()
	host.size = host_size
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


func _card(page: Control, leader_id: String) -> PanelContainer:
	return page.find_child("LeaderCard_%s" % leader_id, true, false) as PanelContainer


func _style(panel: Control, name: String = "panel") -> StyleBoxFlat:
	return panel.get_theme_stylebox(name) as StyleBoxFlat


func _assert_no_border(sb: StyleBoxFlat, ctx: String) -> void:
	if sb == null:
		return
	assert_eq(sb.border_width_left, 0, "%s 左无描边" % ctx)
	assert_eq(sb.border_width_top, 0, "%s 上无描边" % ctx)
	assert_eq(sb.border_width_right, 0, "%s 右无描边" % ctx)
	assert_eq(sb.border_width_bottom, 0, "%s 下无描边" % ctx)


func _habit_name(habit_id: String) -> String:
	return LeaderParts.habit_display_name(habit_id)


func test_chrome_header_and_count_pill_baseline() -> void:
	var page := _build()
	assert_false(bool(_rec.get("visible_at_build", true)), "建树当帧 root 隐藏（由调用方决定显示）")
	assert_eq(str(page.name), "LeaderScreen")
	var scrim := page.find_child("LeaderScrim", true, false) as ColorRect
	assert_not_null(scrim, "有暖纸洗色遮罩 LeaderScrim")
	assert_eq(scrim.color, Color(UiArt.COL_PAPER, 0.62))
	assert_true(page.find_child("LogicalCanvas", true, false) is LogicalCanvas, "逻辑画布")
	var content := page.find_child("LeaderContent", true, false) as Control
	assert_not_null(content)
	assert_eq(content.mouse_filter, Control.MOUSE_FILTER_IGNORE)

	var header := page.find_child("LeaderHeader", true, false) as Control
	assert_not_null(header)
	assert_eq(header.position, Vector2(28, 44), "Header (28,44)")
	assert_eq(header.size, Vector2(664, 108), "Header 664×108")
	var title := page.find_child("LeaderTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, I18n.t("leader.title"))
	assert_eq(title.get_theme_font_size("font_size"), 56, "标题 56 粗体")
	assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "标题左对齐")
	assert_eq(title.get_theme_color("font_color"), UiArt.COL_INK)
	assert_eq(title.get_theme_font("font"), HomeTabBar.bold_font(), "标题用粗体字")
	var subtitle := page.find_child("LeaderSubtitle", true, false) as Label
	assert_not_null(subtitle)
	assert_eq(subtitle.text, I18n.t("leader.subtitle"))
	assert_eq(subtitle.text, "选一位搭档，开启不同的开局节奏")
	assert_eq(subtitle.get_theme_font_size("font_size"), 22)
	assert_true(subtitle.position.y >= title.position.y, "副标题在标题下方")

	var pill := page.find_child("LeaderCountPill", true, false) as Panel
	assert_not_null(pill, "有 LeaderCountPill")
	assert_eq(pill.size, Vector2(168, 44), "数量胶囊 168×44")
	assert_eq(pill.position, Vector2(496, 20), "数量胶囊贴 Header 右侧")
	var pill_style := _style(pill)
	_assert_no_border(pill_style, "数量胶囊")
	assert_eq(pill_style.corner_radius_top_left, 22, "胶囊圆角")
	var cat := pill.find_child("LeaderCountIcon", true, false) as TextureRect
	assert_not_null(cat)
	assert_not_null(cat.texture, "cat 图标")
	var count_l := pill.find_child("LeaderCountLabel", true, false) as Label
	assert_not_null(count_l)
	assert_eq(count_l.text, I18n.t("leader.count_pill", {"count": 3}))
	assert_eq(count_l.text, "3 位可选")
	assert_eq(count_l.get_theme_font_size("font_size"), 20)


func test_card_nodes_and_texts_baseline() -> void:
	var page := _build()
	for leader_id in LEADER_IDS:
		var def := _def(leader_id)
		var card := _card(page, leader_id)
		assert_not_null(card, "有卡 %s" % leader_id)
		assert_eq(card.custom_minimum_size, Vector2(0, 356), "卡高 356")
		assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP)
		var plate := card.find_child("LeaderSpritePlate_%s" % leader_id, true, false) as Panel
		assert_not_null(plate)
		var plate_style := _style(plate)
		_assert_no_border(plate_style, "精灵纸底")
		assert_eq(plate_style.bg_color, Color(UiArt.COL_PAPER_MID, 0.5), "未选精灵纸底")
		var sprite := card.find_child("LeaderSprite_%s" % leader_id, true, false) as TextureRect
		assert_not_null(sprite)
		assert_not_null(sprite.texture, "%s 起始宠物待机精灵" % leader_id)
		assert_eq(sprite.modulate, Color(1, 1, 1, 1), "精灵不压暗")
		assert_eq(sprite.self_modulate, Color(1, 1, 1, 1), "精灵不染色")

		var starter := str(def.get("starter_unit_id", ""))
		var starter_name := I18n.content_text(
			"units", starter, "name", str(def.get("starter_name", starter))
		)
		var starter_l := card.find_child("LeaderStarter_%s" % leader_id, true, false) as Label
		assert_not_null(starter_l)
		assert_eq(starter_l.text, I18n.t("leader.starter", {"name": starter_name}))
		var starter_style := _style(starter_l, "normal")
		assert_not_null(starter_style, "起始宠物纸胶囊")
		_assert_no_border(starter_style, "起始胶囊")
		assert_eq(starter_style.corner_radius_top_left, 17)
		assert_not_null(
			card.find_child("LeaderStarterIcon_%s" % leader_id, true, false), "起始胶囊 cat 图标"
		)

		var habit_id := str((def.get("affinity", {}) as Dictionary)["habits"][0])
		var habit_row := card.find_child("LeaderHabit_%s" % leader_id, true, false) as Control
		assert_not_null(habit_row, "推荐胶囊行")
		assert_eq(habit_row.size, Vector2(196, 30))
		var habit_l := card.find_child("LeaderHabitLabel_%s" % leader_id, true, false) as Label
		assert_not_null(habit_l)
		assert_eq(habit_l.text, I18n.t("leader.recommend_habit", {"habit": _habit_name(habit_id)}))
		assert_eq(habit_l.text, "推荐 · 午睡俱乐部" if leader_id == "warm_pad_keeper" else habit_l.text)
		assert_not_null(
			habit_row.find_child("HabitDot_%s" % habit_id, true, false), "习性色点复用 HabitBadge"
		)

		var name_l := card.find_child("LeaderName_%s" % leader_id, true, false) as Label
		assert_not_null(name_l)
		assert_eq(
			name_l.text,
			I18n.content_text("leaders", leader_id, "name", str(def.get("name", leader_id)))
		)
		assert_eq(name_l.get_theme_font_size("font_size"), 40, "名字 40 粗体")
		assert_eq(name_l.get_theme_font("font"), HomeTabBar.bold_font())
		var blurb := card.find_child("LeaderBlurb_%s" % leader_id, true, false) as Label
		assert_not_null(blurb)
		assert_eq(blurb.text, I18n.t("leader.blurb.%s" % leader_id))
		assert_eq(blurb.get_theme_font_size("font_size"), 20)

		var pbox := card.find_child("LeaderPassiveBox_%s" % leader_id, true, false) as Panel
		assert_not_null(pbox)
		assert_eq(pbox.size, Vector2(404, 108), "被动框 404×108")
		var pbox_style := _style(pbox)
		_assert_no_border(pbox_style, "被动框")
		assert_eq(pbox_style.corner_radius_top_left, 20)
		var prefix := card.find_child("LeaderPassivePrefix_%s" % leader_id, true, false) as Label
		assert_not_null(prefix)
		assert_eq(prefix.text, I18n.t("leader.passive_prefix"))
		assert_eq(prefix.text, "被动：")
		var passive_l := card.find_child("LeaderPassive_%s" % leader_id, true, false) as Label
		assert_not_null(passive_l)
		assert_eq(
			passive_l.text,
			I18n.content_text("leaders", leader_id, "passive", str(def.get("passive", ""))),
			"被动正文保持纯 passive 文本"
		)
		assert_eq(passive_l.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)

		var sbox := card.find_child("LeaderStagesBox_%s" % leader_id, true, false) as Panel
		assert_not_null(sbox)
		assert_eq(sbox.position, Vector2(236, 216), "成长阶段框位置")
		assert_eq(sbox.size, Vector2(404, 126), "成长阶段框 404×126")
		_assert_no_border(_style(sbox), "成长阶段框")
		var slabel := card.find_child("LeaderStagesLabel_%s" % leader_id, true, false) as Label
		assert_not_null(slabel)
		assert_eq(slabel.text, I18n.t("leader.stages_label"))
		assert_eq(slabel.text, "成长阶段")
		var toggle := card.find_child("LeaderStagesToggle_%s" % leader_id, true, false) as Button
		assert_not_null(toggle)
		assert_eq(toggle.size, Vector2(100, 37), "阶段详情钮宽 100 高按字体行高 37")
		assert_eq(toggle.mouse_filter, Control.MOUSE_FILTER_STOP)
		var badge := card.find_child("LeaderSelectedBadge_%s" % leader_id, true, false) as Panel
		assert_not_null(badge, "%s 有已选徽标节点" % leader_id)
		assert_false(badge.visible, "默认未选不显示徽标")
		var badge_style := _style(badge)
		assert_eq(badge_style.bg_color, UiArt.COL_ACCENT, "已选徽标橙底")
		_assert_no_border(badge_style, "已选徽标")
		var badge_l := card.find_child("LeaderSelectedLabel_%s" % leader_id, true, false) as Label
		assert_eq(badge_l.text, I18n.t("leader.selected"))
		assert_eq(badge_l.text, "已选")
		assert_not_null(card.find_child("LeaderSelectedIcon_%s" % leader_id, true, false))


func test_card_paper_style_no_border_and_selected_state() -> void:
	var page := _build()
	var go := page.find_child("BtnLeaderGo", true, false) as Button
	var gradient := page.find_child("LeaderGoGradient", true, false) as UiGradientRect
	assert_not_null(gradient, "有渐变 CTA 底")
	assert_false(gradient.visible, "未选隐藏渐变")
	assert_true(go.disabled, "未选不能出发")
	var plain := _style(_card(page, "warm_pad_keeper"))
	assert_not_null(plain)
	assert_eq(plain.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "未选纸底")
	assert_eq(plain.corner_radius_top_left, 36, "卡圆角 36")
	assert_eq(plain.shadow_size, 16, "未选柔影 16")
	assert_eq(plain.shadow_offset, Vector2(0, 6))
	assert_eq(plain.get_meta("flat", ""), "", "不再写 flat meta（直接 StyleBoxFlat）")
	_assert_no_border(plain, "未选卡")

	_card(page, "park_ranger").gui_input.emit(_click())
	assert_eq(_screen_ref.selected_leader_id(), "park_ranger")
	assert_false(go.disabled, "选中后出发可用")
	assert_true(gradient.visible, "选中恢复渐变 CTA")
	var picked := _style(_card(page, "park_ranger"))
	assert_eq(picked.bg_color, Color("FFEAD9"), "选中暖橙纸底")
	assert_eq(picked.corner_radius_top_left, 36)
	assert_eq(picked.shadow_size, 26, "选中橙棕柔影 26")
	assert_eq(picked.shadow_offset, Vector2(0, 10))
	assert_almost_eq(picked.shadow_color.r, 180.0 / 255.0, 0.01)
	assert_almost_eq(picked.shadow_color.a, 0.34, 0.01)
	_assert_no_border(picked, "选中卡")
	assert_true(
		(
			(
				_card(page, "park_ranger").find_child(
					"LeaderSelectedBadge_park_ranger", true, false
				)
				as Control
			)
			. visible
		),
		"选中卡显示已选徽标"
	)
	assert_false(
		(
			(
				_card(page, "bath_lifeguard").find_child(
					"LeaderSelectedBadge_bath_lifeguard", true, false
				)
				as Control
			)
			. visible
		),
		"未选卡不显示徽标"
	)
	var picked_plate := _style(
		_card(page, "park_ranger").find_child("LeaderSpritePlate_park_ranger", true, false) as Panel
	)
	assert_eq(picked_plate.bg_color, Color(UiArt.COL_PAPER_HI, 0.85), "选中精灵纸底提亮")

	_card(page, "bath_lifeguard").gui_input.emit(_click())
	assert_eq(_screen_ref.selected_leader_id(), "bath_lifeguard", "点另一张卡换选中")
	assert_eq(_style(_card(page, "bath_lifeguard")).bg_color, Color("FFEAD9"))
	assert_ne(_style(_card(page, "park_ranger")).bg_color, Color("FFEAD9"), "旧选中卡恢复纸底")
	assert_false(
		(
			(
				_card(page, "park_ranger").find_child(
					"LeaderSelectedBadge_park_ranger", true, false
				)
				as Control
			)
			. visible
		),
		"旧选中卡徽标收起"
	)
	go.pressed.emit()
	assert_eq(str(_rec.get("depart", "")), "bath_lifeguard", "出发回调带选中带队人 id")
	_screen_ref.clear_selection()
	assert_eq(_screen_ref.selected_leader_id(), "", "清空选中")
	assert_true(go.disabled, "清空选中后出发禁用")
	assert_false(gradient.visible, "清空选中隐藏渐变")
	assert_eq(_style(_card(page, "bath_lifeguard")).bg_color, Color(UiArt.COL_PAPER_HI, 0.95))
	var right := _click()
	right.button_index = MOUSE_BUTTON_RIGHT
	_card(page, "park_ranger").gui_input.emit(right)
	assert_eq(_screen_ref.selected_leader_id(), "", "右键不算选中")


func test_continue_and_bottom_bar_baseline() -> void:
	var page := _build()
	var cont := page.find_child("BtnLeaderContinue", true, false) as Button
	assert_not_null(cont)
	assert_eq(cont.text, I18n.t("leader.continue"))
	assert_false(cont.visible, "无断点存档时继续钮不显示")
	assert_eq(cont.position, Vector2(32, 1280))
	assert_eq(cont.size, Vector2(656, 72))
	_assert_no_border(_style(cont, "normal"), "继续钮")
	assert_eq(_style(cont, "normal").corner_radius_top_left, 28)
	assert_not_null(cont.icon, "继续钮图标")
	assert_not_null(page.find_child("LeaderContinueChevron", true, false), "继续钮右侧 chevron")
	cont.pressed.emit()
	assert_eq(int(_rec.get("continue", 0)), 1, "继续钮回调 on_continue")

	var bar := page.find_child("LeaderBottomBar", true, false) as Panel
	assert_not_null(bar)
	assert_eq(bar.position, Vector2(32, 1396), "底部悬浮栏 (32,1396)")
	assert_eq(bar.size, Vector2(656, 124), "底部悬浮栏 656×124")
	var bar_style := _style(bar)
	assert_eq(bar_style.corner_radius_top_left, 44)
	_assert_no_border(bar_style, "底部悬浮栏")

	var back := page.find_child("BtnLeaderBack", true, false) as Button
	assert_not_null(back)
	assert_eq(back.text, I18n.t("leader.back"))
	assert_eq(back.position, Vector2(12, 14), "返回钮在栏内 (12,14)")
	assert_eq(back.size, Vector2(112, 96))
	assert_eq(back.get_global_rect().size, Vector2(112, 96), "返回钮 112×96")
	_assert_no_border(_style(back, "normal"), "返回钮")
	assert_eq(_style(back, "normal").bg_color, UiArt.COL_PAPER)
	assert_not_null(back.icon, "返回键图标")
	back.pressed.emit()
	assert_eq(int(_rec.get("back", 0)), 1, "返回键回调 on_back")

	var go := page.find_child("BtnLeaderGo", true, false) as Button
	assert_not_null(go)
	assert_eq(go.text, I18n.t("leader.go"))
	assert_eq(go.position, Vector2(136, 14), "出发钮在栏内 (136,14)")
	assert_eq(go.size, Vector2(508, 96))
	assert_eq(go.get_global_rect().size, Vector2(508, 96), "出发钮 508×96")
	assert_eq(go.get_theme_font_size("font_size"), 42, "出发 42 号")
	assert_not_null(go.icon, "出发键图标")
	assert_true(go.disabled)
	var disabled_style := _style(go, "disabled")
	assert_not_null(disabled_style)
	assert_eq(disabled_style.bg_color, LeaderParts.COL_DISABLED, "禁用纸灰底")
	_assert_no_border(disabled_style, "出发禁用态")
	assert_eq(_style(go, "normal").bg_color.a, 0.0, "启用态透明叠在渐变上")
	assert_eq(go.get_theme_color("font_disabled_color"), LeaderParts.COL_DISABLED_TEXT)

	assert_eq(_screen_ref._root, page, "host._root 回写")
	assert_eq(_screen_ref._btn_continue, cont, "host._btn_continue 回写")
	assert_eq(_screen_ref._btn_go, go, "host._btn_go 回写")
	assert_not_null(_screen_ref._btn_go_gradient, "host._btn_go_gradient 回写")
	assert_eq(_screen_ref._cards.size(), 3, "三张卡写入 host._cards")


func test_thin_delegates_share_helper_and_consts() -> void:
	var sel := LeaderScreen._card_style(true) as StyleBoxFlat
	var sel_helper := LeaderParts.card_style(true) as StyleBoxFlat
	assert_eq(sel.bg_color, Color("FFEAD9"))
	assert_eq(sel.bg_color, sel_helper.bg_color)
	assert_eq(sel.shadow_size, sel_helper.shadow_size)
	_assert_no_border(sel, "宿主选中卡样式")
	var plain := LeaderScreen._card_style(false) as StyleBoxFlat
	var plain_helper := LeaderParts.card_style(false) as StyleBoxFlat
	assert_eq(plain.bg_color, plain_helper.bg_color)
	assert_eq(plain.corner_radius_top_left, plain_helper.corner_radius_top_left)
	assert_eq(
		LeaderScreen.LEADER_ORDER, ["warm_pad_keeper", "park_ranger", "bath_lifeguard"], "宿主常量别名"
	)
	assert_eq(LeaderScreen.LEADER_ORDER, LeaderParts.LEADER_ORDER, "常量真值同源")
	var host := LeaderScreen.new()
	var card := host._make_card("bath_lifeguard", _def("bath_lifeguard"))
	assert_eq(str(card.name), "LeaderCard_bath_lifeguard")
	assert_eq(host._cards.get("bath_lifeguard"), card, "写回 host._cards")
	assert_eq(_style(card).bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "新卡默认未选纸底")
	card.free()


func test_en_us_no_cjk_and_no_text_clip() -> void:
	I18n.set_locale("en_US")
	var page := _build()
	await get_tree().process_frame
	await get_tree().process_frame
	## 无中文残留（可见标签 / 按钮）。
	for node in page.find_children("*", "Label", true, false):
		var label := node as Label
		if label == null or not label.is_visible_in_tree():
			continue
		if str(label.name).begins_with("HabitDot_"):
			continue
		assert_false(_has_cjk(label.text), "en_US 标签 %s 不得含中文：%s" % [label.name, label.text])
	for node in page.find_children("*", "Button", true, false):
		var btn := node as Button
		if btn != null and btn.is_visible_in_tree():
			assert_false(_has_cjk(btn.text), "en_US 按钮 %s 不得含中文：%s" % [btn.name, btn.text])
	assert_eq(I18n.t("leader.count_pill", {"count": 3}), "3 available", "en 数量胶囊")
	assert_eq(I18n.t("leader.stages_toggle"), "Details")
	assert_eq(I18n.t("leader.stages_collapse"), "Hide")
	assert_eq(I18n.t("leader.selected"), "Selected")
	## 单行标签（含 clip_text）文字宽度不超过自身可用宽度。
	for node in page.find_children("*", "Label", true, false):
		var label := node as Label
		if label == null or not label.is_visible_in_tree():
			continue
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.text == "":
			continue
		var font := label.get_theme_font("font")
		var fs := label.get_theme_font_size("font_size")
		if font == null:
			continue
		var tw := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pad := 0.0
		var sb := label.get_theme_stylebox("normal")
		if sb != null:
			pad = sb.content_margin_left + sb.content_margin_right
		assert_lte(
			tw,
			label.size.x - pad + 1.5,
			(
				"en_US %s 文本宽 %.1f 不超可用 %.1f（%s）"
				% [label.name, tw, label.size.x - pad, label.text.left(40)]
			)
		)
	## 自动换行标签最小高度不超自身矩形（被动 / 阶段名 / 详情都在界内）。
	for node in page.find_children("*", "Label", true, false):
		var label := node as Label
		if label == null or not label.is_visible_in_tree():
			continue
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			continue
		if _in_scroll(label):
			continue
		var mn := label.get_combined_minimum_size()
		assert_lte(mn.y, label.size.y + 1.5, "en_US 换行标签 %s 不溢出" % label.name)


func test_no_stylebox_borders_in_page() -> void:
	var page := _build()
	for node in page.find_children("*", "Control", true, false):
		if str(node.name).begins_with("_"):
			continue
		var panel := node as PanelContainer
		if panel != null:
			_assert_no_border(_style(panel), str(panel.name))
		var p := node as Panel
		if p != null:
			_assert_no_border(_style(p), str(p.name))
		var b := node as Button
		if b != null:
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				_assert_no_border(_style(b, state), "%s/%s[%s]" % [b.get_path(), b.name, state])
		var l := node as Label
		if l != null:
			_assert_no_border(_style(l, "normal"), "%s[normal]" % l.name)


func test_helper_source_contract() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(host_src, "", "读 leader_screen.gd")
	assert_ne(helper_src, "", "读 leader_parts.gd")
	var host_lines := host_src.split("\n").size()
	var helper_lines := helper_src.split("\n").size()
	assert_lte(host_lines, 120, "leader_screen.gd ≤ 120 行（实际 %d）" % host_lines)
	assert_lte(helper_lines, 760, "leader_parts.gd ≤ 760 行（实际 %d）" % helper_lines)
	for line in [
		"LeaderParts.build_chrome(self, parent)",
		"LeaderParts.make_card(self, leader_id, def)",
		"LeaderParts.card_style(selected)",
		"LeaderParts.set_card_selected(card",
	]:
		assert_true(host_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in [
		"LeaderCardList",
		"BtnLeaderContinue",
		"LeaderStagesToggle_%s",
		"LeaderCatalog.new()",
		"LeaderCountPill",
	]:
		assert_true(host_src.find(moved) < 0, "实现已迁出 leader_screen.gd：%s" % moved)
	for fn in [
		"static func build_chrome(",
		"static func make_card(",
		"static func card_style(",
		"static func set_card_selected(",
	]:
		assert_true(helper_src.find(fn) >= 0, "helper 提供 %s" % fn)
	## 节点名 "LeaderScreen" 是合法字符串字面量；禁止类型标注 / 静态调用 / 类引用
	for ref in ["LeaderScreen.", ": LeaderScreen", "is LeaderScreen", "LeaderScreen.new"]:
		assert_true(helper_src.find(ref) < 0, "helper 不反向引用宿主类：%s" % ref)
	assert_true(helper_src.find("\nfunc ") < 0, "helper 全部为 static func")
	## 无描边 / 不用旧木框。
	for banned in ["wood_frame_style", "border_width_left = 1", "border_width_all(1"]:
		assert_true(helper_src.find(banned) < 0, "v2 纸卡无描边无木框：%s" % banned)


func _in_scroll(node: Node) -> bool:
	var p := node.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0x4E00 and c <= 0x9FFF:
			return true
		if c >= 0x3000 and c <= 0x303F:
			return true
	return false
