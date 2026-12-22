extends GutTest

## 带队人页重排：三张卡填满标题与底栏之间的纵向空间（无上下大弹簧）、精灵放大、
## 阶段文案默认折叠可展开；720×1560 与 720×1400 下展开状态都不溢出卡片。

const LEADER_IDS := ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]


func before_each() -> void:
	I18n.reset()


func after_each() -> void:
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


func _assert_labels_inside_card(card: Control, leader_id: String, ctx: String) -> void:
	var card_rect := card.get_global_rect()
	var labels := card.find_children("*", "Label", true, false)
	assert_gt(labels.size(), 0, "%s %s 有文案" % [ctx, leader_id])
	for node in labels:
		var label := node as Label
		if label == null or not label.is_visible_in_tree():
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


func test_cards_fill_vertical_space_without_spacers() -> void:
	var lay: Dictionary = await _open(Vector2(720, 1560))
	var screen: Control = lay["screen"]
	assert_null(screen.find_child("LeaderTopSpacer", true, false), "去掉顶部弹簧")
	assert_null(screen.find_child("LeaderBottomSpacer", true, false), "去掉底部弹簧")
	var title := screen.find_child("LeaderTitle", true, false) as Control
	var list := screen.find_child("LeaderCardList", true, false) as Control
	var back := screen.find_child("BtnLeaderBack", true, false) as Control
	var go := screen.find_child("BtnLeaderGo", true, false) as Control
	assert_not_null(title)
	assert_not_null(list)
	assert_not_null(back)
	assert_not_null(go)
	var title_rect := title.get_global_rect()
	var title_card_rect := title.get_parent_control().get_global_rect()
	assert_lte(list.get_global_rect().position.y - title_card_rect.end.y, 60.0, "标题到卡片列表留白小")
	assert_lte(title_rect.end.y, title_card_rect.end.y, "标题在标题卡内")
	var list_rect := list.get_global_rect()
	var bottom_top := minf(back.get_global_rect().position.y, go.get_global_rect().position.y)
	var total_cards := 0.0
	var first_rect := Rect2()
	var last_rect := Rect2()
	for i in LEADER_IDS.size():
		var card := _card(screen, LEADER_IDS[i])
		assert_not_null(card, "有卡 %s" % LEADER_IDS[i])
		var r := card.get_global_rect()
		assert_gte(r.size.y, 280.0, "%s 卡片高度 ≥ 280" % LEADER_IDS[i])
		assert_gte(r.position.x, -0.5, "%s 不出左缘" % LEADER_IDS[i])
		assert_lte(r.end.x, 720.5, "%s 不出 720 宽" % LEADER_IDS[i])
		if i == 0:
			first_rect = r
		if i == LEADER_IDS.size() - 1:
			last_rect = r
		total_cards += r.size.y
	assert_lte(first_rect.position.y - title_card_rect.end.y, 60.0, "标题底到第一张卡顶 ≤ 60")
	assert_lte(list_rect.position.y - title_card_rect.end.y, 60.0, "列表顶端贴标题")
	assert_lte(bottom_top - last_rect.end.y, 60.0, "末卡底到底部按钮顶 ≤ 60")
	assert_gte(total_cards / list_rect.size.y, 0.6, "三张卡总高占列表区 ≥ 60%")
	assert_gt(last_rect.end.y, 1100.0, "卡片区向下铺开，不再挤在上半屏")


func test_sprites_are_large_and_unmodified() -> void:
	var lay: Dictionary = await _open(Vector2(720, 1560))
	var screen: Control = lay["screen"]
	for leader_id in LEADER_IDS:
		var card := _card(screen, leader_id)
		var sprite := card.find_child("LeaderSprite_%s" % leader_id, true, false) as TextureRect
		assert_not_null(sprite, "有精灵 %s" % leader_id)
		var rect := sprite.get_global_rect()
		var tex := sprite.texture
		assert_not_null(tex, "精灵贴图已加载")
		var aspect := float(tex.get_width()) / float(maxf(tex.get_height(), 1.0))
		var shown_w := minf(rect.size.x, rect.size.y * aspect)
		assert_gte(shown_w, 180.0, "%s 精灵实际显示宽度 ≥ 180（%.1f）" % [leader_id, shown_w])
		assert_true(sprite.modulate.is_equal_approx(Color(1, 1, 1, 1)), "%s 精灵不压暗不染色" % leader_id)
		assert_true(
			sprite.self_modulate.is_equal_approx(Color(1, 1, 1, 1)), "%s 精灵自着色保持纯白" % leader_id
		)
		assert_true(
			rect.size.y >= card.get_global_rect().size.y * 0.55,
			"%s 精灵纵向铺满卡片大头（%.1f / %.1f）" % [leader_id, rect.size.y, card.get_global_rect().size.y]
		)
		assert_gte(sprite.custom_minimum_size.x, 220.0, "%s 精灵最小宽度 ≥ 220" % leader_id)


func test_stage_detail_defaults_collapsed_and_toggle_switches() -> void:
	var lay: Dictionary = await _open(Vector2(720, 1560))
	var screen: Control = lay["screen"]
	var leader_screen: LeaderScreen = lay["leader_screen"]
	var go := screen.find_child("BtnLeaderGo", true, false) as Button
	assert_true(go.disabled, "默认未选不能出发")
	for leader_id in LEADER_IDS:
		var card := _card(screen, leader_id)
		var summary := card.find_child("LeaderStages_%s" % leader_id, true, false) as Label
		var detail := card.find_child("LeaderStagesDetail_%s" % leader_id, true, false) as Label
		var toggle := card.find_child("LeaderStagesToggle_%s" % leader_id, true, false) as Button
		assert_not_null(summary)
		assert_not_null(detail)
		assert_not_null(toggle)
		assert_true(summary.visible, "%s 摘要行默认可见" % leader_id)
		assert_eq(summary.text, SkillInfoCopy.leader_stage_line(_def(leader_id)))
		assert_false(detail.visible, "%s 详情默认折叠" % leader_id)
		assert_true(toggle.visible, "%s 折叠按钮可见" % leader_id)
		assert_eq(toggle.mouse_filter, Control.MOUSE_FILTER_STOP, "按钮自吞点击")
		assert_eq(toggle.text, I18n.t("leader.stages_toggle"))
	## 点展开：详情出现、含三阶段 at_round 文本；未触发卡片选中；再点收起。
	var card0 := _card(screen, "warm_pad_keeper")
	var detail0 := card0.find_child("LeaderStagesDetail_warm_pad_keeper", true, false) as Label
	var toggle0 := card0.find_child("LeaderStagesToggle_warm_pad_keeper", true, false) as Button
	toggle0.pressed.emit()
	await get_tree().process_frame
	assert_true(detail0.visible, "展开后详情可见")
	assert_eq(toggle0.text, I18n.t("leader.stages_collapse"))
	assert_eq(leader_screen.selected_leader_id(), "", "点 toggle 不触发卡片选中")
	assert_true(go.disabled, "未选仍不能出发")
	var def0 := _def("warm_pad_keeper")
	for st in def0.get("stages", []) as Array:
		var stage: Dictionary = st
		var mark := "第%d回合" % int(stage.get("at_round", 0))
		assert_true(detail0.text.find(mark) >= 0, "详情含 %s" % mark)
		assert_true(detail0.text.find(str(stage.get("name", ""))) >= 0, "详情含阶段名")
	## 独立状态：其余两张仍收起。
	var other := _card(screen, "park_ranger")
	var other_detail := other.find_child("LeaderStagesDetail_park_ranger", true, false) as Label
	assert_false(other_detail.visible, "其他卡展开状态独立，仍默认收起")
	toggle0.pressed.emit()
	await get_tree().process_frame
	assert_false(detail0.visible, "再点收起")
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
	## 选中后切换展开也不改选中态。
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
			assert_gte(card_rect.size.y, 280.0, "%s %s 展开后卡高仍 ≥ 280" % [ctx, leader_id])
			assert_gte(card_rect.position.x, -0.5, "%s %s 不出左缘" % [ctx, leader_id])
			assert_lte(card_rect.end.x, host_size.x + 0.5, "%s %s 不出屏宽" % [ctx, leader_id])
			_assert_labels_inside_card(card, leader_id, ctx)
