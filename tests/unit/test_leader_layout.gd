extends GutTest

## 带队人页 v2（`ux-leader-v2`）布局：三张 664×356 纸卡填满 (28,166) 664×1100 绝对区、
## 精灵 184×184 在 196×216 纸底上（不压暗不描边）、阶段小格默认摘要 + 展开框内滚动看完整文案；
## 720×1560 与 720×1400 下展开都不溢出。

const LEADER_IDS := ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]


func before_each() -> void:
	I18n.reset()
	UiMotion.enabled = false


func after_each() -> void:
	UiMotion.enabled = true
	I18n.reset()


func _hooks() -> Dictionary:
	return {
		"on_back": func() -> void: pass,
		"on_depart": func(_id: String) -> void: pass,
		"on_continue": func() -> void: pass,
	}


func _open(host_size: Vector2) -> Dictionary:
	var host := Control.new()
	host.name = "LeaderLayoutHost"
	host.size = host_size
	add_child_autofree(host)
	var leader_screen := LeaderScreen.new()
	var screen := leader_screen.build(host, _hooks())
	screen.visible = true
	for _i in 3:
		await get_tree().process_frame
	return {"host": host, "screen": screen, "leader_screen": leader_screen}


func _def(leader_id: String) -> Dictionary:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	return leaders.get_leader(leader_id)


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


func _card(screen: Control, leader_id: String) -> Control:
	return screen.find_child("LeaderCard_%s" % leader_id, true, false) as Control


func _in_scroll(node: Node) -> bool:
	var p := node.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _assert_labels_inside_card(card: Control, leader_id: String, ctx: String) -> void:
	var card_rect := card.get_global_rect()
	var labels := card.find_children("*", "Label", true, false)
	assert_gt(labels.size(), 0, "%s %s 有文案" % [ctx, leader_id])
	for node in labels:
		var label := node as Label
		if label == null or not label.is_visible_in_tree() or _in_scroll(label):
			continue
		var r := label.get_global_rect()
		assert_true(
			r.position.x >= card_rect.position.x - 1.5 and r.end.x <= card_rect.end.x + 1.5,
			(
				"%s %s/%s 横向不出卡（label=%s card=%s）"
				% [ctx, leader_id, label.name, str(r), str(card_rect)]
			)
		)
		assert_true(
			r.position.y >= card_rect.position.y - 1.5 and r.end.y <= card_rect.end.y + 1.5,
			(
				"%s %s/%s 纵向不出卡（label=%s card=%s）"
				% [ctx, leader_id, label.name, str(r), str(card_rect)]
			)
		)


func test_cards_are_fixed_664x356_stacked_in_absolute_region() -> void:
	var lay: Dictionary = await _open(Vector2(720, 1560))
	var screen: Control = lay["screen"]
	assert_null(screen.find_child("LeaderTopSpacer", true, false), "没有顶部弹簧")
	assert_null(screen.find_child("LeaderBottomSpacer", true, false), "没有底部弹簧")
	var list := screen.find_child("LeaderCardList", true, false) as Control
	assert_not_null(list)
	assert_eq(list.position, Vector2(28, 166), "卡片区 (28,166)（逻辑坐标）")
	assert_eq(list.size, Vector2(664, 1100), "卡片区 664×1100（3×356 + 2×16）")
	assert_eq(list.get_global_rect().position, Vector2(28, 166), "720×1560 下全局坐标一致")
	var offsets := [0.0, 372.0, 744.0]
	for i in LEADER_IDS.size():
		var card := _card(screen, LEADER_IDS[i])
		assert_not_null(card, "有卡 %s" % LEADER_IDS[i])
		assert_eq(
			card.position, Vector2(0, offsets[i]), "%s 卡带内 y=%d" % [LEADER_IDS[i], int(offsets[i])]
		)
		assert_eq(card.size, Vector2(664, 356), "%s 664×356" % LEADER_IDS[i])
		var r := card.get_global_rect()
		assert_lte(r.end.x, 720.5, "%s 不出屏宽" % LEADER_IDS[i])


func test_sprites_are_184_on_196x216_plate_and_unmodified() -> void:
	var lay: Dictionary = await _open(Vector2(720, 1560))
	var screen: Control = lay["screen"]
	for leader_id in LEADER_IDS:
		var card := _card(screen, leader_id)
		var plate := card.find_child("LeaderSpritePlate_%s" % leader_id, true, false) as Panel
		assert_not_null(plate, "有精灵纸底 %s" % leader_id)
		assert_eq(plate.size, Vector2(196, 216), "%s 纸底 196×216" % leader_id)
		var sprite := card.find_child("LeaderSprite_%s" % leader_id, true, false) as TextureRect
		assert_not_null(sprite, "有精灵 %s" % leader_id)
		assert_eq(sprite.position, Vector2(30, 44), "%s 精灵在纸底内 @(30,44)" % leader_id)
		assert_eq(sprite.size, Vector2(184, 184), "%s 精灵 184×184" % leader_id)
		var tex := sprite.texture
		assert_not_null(tex, "精灵贴图已加载")
		var aspect := float(tex.get_width()) / float(maxf(tex.get_height(), 1.0))
		var shown_w := minf(sprite.size.x, sprite.size.y * aspect)
		assert_gte(shown_w, 180.0, "%s 精灵实际显示宽度 ≥ 180（%.1f）" % [leader_id, shown_w])
		assert_true(sprite.modulate.is_equal_approx(Color(1, 1, 1, 1)), "%s 精灵不压暗" % leader_id)
		assert_true(sprite.self_modulate.is_equal_approx(Color(1, 1, 1, 1)), "%s 精灵不染色" % leader_id)
		assert_eq(sprite.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		var plate_style := plate.get_theme_stylebox("panel") as StyleBoxFlat
		assert_not_null(plate_style, "纸底 StyleBoxFlat")
		assert_eq(plate_style.border_width_left, 0, "纸底无描边")


func test_stage_steps_default_summary_and_detail_scroll_toggle() -> void:
	var lay: Dictionary = await _open(Vector2(720, 1560))
	var screen: Control = lay["screen"]
	var leader_screen: LeaderScreen = lay["leader_screen"]
	var go := screen.find_child("BtnLeaderGo", true, false) as Button
	assert_true(go.disabled, "默认未选不能出发")
	for leader_id in LEADER_IDS:
		var card := _card(screen, leader_id)
		var def := _def(leader_id)
		var steps := card.find_child("LeaderStageSteps_%s" % leader_id, true, false) as Control
		var scroll := (
			card.find_child("LeaderStagesScroll_%s" % leader_id, true, false) as ScrollContainer
		)
		var detail := card.find_child("LeaderStagesDetail_%s" % leader_id, true, false) as Label
		var summary := card.find_child("LeaderStages_%s" % leader_id, true, false) as Label
		var toggle := card.find_child("LeaderStagesToggle_%s" % leader_id, true, false) as Button
		assert_not_null(steps)
		assert_not_null(scroll)
		assert_not_null(detail)
		assert_not_null(summary)
		assert_not_null(toggle)
		assert_true(steps.visible, "%s 三回合小格默认可见" % leader_id)
		assert_false(scroll.visible, "%s 展开区默认折叠" % leader_id)
		assert_false(detail.visible, "%s 详情默认折叠" % leader_id)
		assert_false(summary.visible, "%s 旧摘要行保留但隐藏" % leader_id)
		assert_eq(summary.text, SkillInfoCopy.leader_stage_line(def), "旧摘要文案契约保持")
		assert_eq(summary.tooltip_text, SkillInfoCopy.leader_stage_tooltip(def), "旧 tooltip 契约保持")
		assert_eq(toggle.text, I18n.t("leader.stages_toggle"))
		assert_eq(toggle.text, "阶段详情")
		assert_eq(toggle.mouse_filter, Control.MOUSE_FILTER_STOP, "按钮自吞点击")
		var stages: Array = def.get("stages", [])
		assert_eq(steps.get_child_count(), stages.size(), "%s 阶数小格 = 阶段数" % leader_id)
		for i in stages.size():
			var stage: Dictionary = stages[i]
			var tile := card.find_child("LeaderStageStep_%s_%d" % [leader_id, i], true, false)
			var round_l := (
				card.find_child("LeaderStageRound_%s_%d" % [leader_id, i], true, false) as Label
			)
			var name_l := (
				card.find_child("LeaderStageName_%s_%d" % [leader_id, i], true, false) as Label
			)
			assert_not_null(tile, "%s 第 %d 格" % [leader_id, i])
			assert_not_null(round_l)
			assert_not_null(name_l)
			assert_eq(
				round_l.text,
				I18n.t("leader.stage_round", {"round": int(stage.get("at_round", 0))}),
				"回合标签"
			)
			assert_eq(
				name_l.text,
				I18n.content_text(
					"leaders",
					leader_id,
					"stage%d_name" % int(stage.get("index", i + 1)),
					str(stage.get("name", ""))
				),
				"阶段名"
			)
	## 展开：隐藏小格 → 框内滚动显示完整三行；不触发卡片选中；其他卡独立。
	var card0 := _card(screen, "warm_pad_keeper")
	var steps0 := card0.find_child("LeaderStageSteps_warm_pad_keeper", true, false) as Control
	var scroll0 := (
		card0.find_child("LeaderStagesScroll_warm_pad_keeper", true, false) as ScrollContainer
	)
	var detail0 := card0.find_child("LeaderStagesDetail_warm_pad_keeper", true, false) as Label
	var toggle0 := card0.find_child("LeaderStagesToggle_warm_pad_keeper", true, false) as Button
	var box0 := card0.find_child("LeaderStagesBox_warm_pad_keeper", true, false) as Control
	toggle0.pressed.emit()
	await get_tree().process_frame
	assert_true(scroll0.visible, "展开后滚动区可见")
	assert_true(detail0.visible, "展开后详情可见")
	assert_false(steps0.visible, "展开后小格隐藏")
	assert_eq(toggle0.text, I18n.t("leader.stages_collapse"))
	assert_eq(toggle0.text, "收起")
	assert_eq(detail0.text, "\n".join(SkillInfoCopy.leader_stage_rows(_def("warm_pad_keeper"))))
	assert_eq(detail0.get_parent(), scroll0, "详情在 ScrollContainer 里可滚动")
	var box_rect := box0.get_global_rect()
	var scroll_rect := scroll0.get_global_rect()
	assert_true(
		(
			scroll_rect.position.y >= box_rect.position.y - 0.5
			and scroll_rect.end.y <= box_rect.end.y + 0.5
		),
		"滚动区在阶段框内"
	)
	assert_lte(scroll0.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER, "滚动条不显示")
	assert_eq(leader_screen.selected_leader_id(), "", "点 toggle 不触发卡片选中")
	assert_true(go.disabled, "未选仍不能出发")
	var other_detail := (
		_card(screen, "park_ranger").find_child("LeaderStagesDetail_park_ranger", true, false)
		as Label
	)
	assert_false(other_detail.visible, "其他卡展开状态独立，仍默认折叠")
	toggle0.pressed.emit()
	await get_tree().process_frame
	assert_false(scroll0.visible, "再点收起")
	assert_true(steps0.visible, "收起恢复小格")
	assert_eq(toggle0.text, I18n.t("leader.stages_toggle"))


func test_toggle_does_not_select_and_card_click_selects() -> void:
	var lay: Dictionary = await _open(Vector2(720, 1560))
	var screen: Control = lay["screen"]
	var leader_screen: LeaderScreen = lay["leader_screen"]
	var go := screen.find_child("BtnLeaderGo", true, false) as Button
	var card := _card(screen, "park_ranger")
	var toggle := card.find_child("LeaderStagesToggle_park_ranger", true, false) as Button
	toggle.pressed.emit()
	await get_tree().process_frame
	assert_true(go.disabled, "点 toggle 不选中卡片，出发仍禁用")
	assert_eq(leader_screen.selected_leader_id(), "")
	card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	assert_false(go.disabled, "点卡片其他地方可选中，出发可用")
	assert_eq(leader_screen.selected_leader_id(), "park_ranger")
	toggle.pressed.emit()
	await get_tree().process_frame
	assert_false(go.disabled, "展开/收起不影响已选状态")
	assert_eq(leader_screen.selected_leader_id(), "park_ranger")


func test_expanded_details_do_not_overflow_cards_at_720x1560_and_720x1400() -> void:
	for host_size in [Vector2(720, 1560), Vector2(720, 1400)]:
		var lay: Dictionary = await _open(host_size)
		var screen: Control = lay["screen"]
		var ctx := "%dx%d" % [int(host_size.x), int(host_size.y)]
		for leader_id in LEADER_IDS:
			var card := _card(screen, leader_id)
			var toggle := (
				card.find_child("LeaderStagesToggle_%s" % leader_id, true, false) as Button
			)
			toggle.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		for leader_id in LEADER_IDS:
			var card := _card(screen, leader_id)
			var detail := card.find_child("LeaderStagesDetail_%s" % leader_id, true, false) as Label
			assert_true(detail.visible, "%s %s 展开详情可见" % [ctx, leader_id])
			var card_rect := card.get_global_rect()
			assert_eq(card.size, Vector2(664, 356), "%s %s 展开后卡仍 664×356" % [ctx, leader_id])
			assert_gte(card_rect.position.x, -0.5, "%s %s 不出左缘" % [ctx, leader_id])
			assert_lte(card_rect.end.x, host_size.x + 0.5, "%s %s 不出屏宽" % [ctx, leader_id])
			_assert_labels_inside_card(card, leader_id, ctx)
