class_name RunEndChrome
extends RefCounted

## 整趟结束表现：整页纸纹（标题木牌、收获空位、再来一局、回标题）。
## 中途结算仍是弹层；不改模拟层 settle_actions。


static func build(settle_panel: VBoxContainer, on_back_title: Callable) -> void:
	if settle_panel.get_node_or_null("RunHarvestSlot") != null:
		return
	## 插在主按钮行之前：标题/备注 → 收获空位 → 再来一局 → 回标题
	var insert_at := maxi(settle_panel.get_child_count() - 1, 0)

	var mascot := _mascot_row()
	mascot.name = "RunEndMascot"
	mascot.visible = false
	settle_panel.add_child(mascot)
	settle_panel.move_child(mascot, insert_at)
	insert_at += 1

	var harvest := PanelContainer.new()
	harvest.name = "RunHarvestSlot"
	harvest.visible = false
	harvest.custom_minimum_size = Vector2(0, 120)
	harvest.add_theme_stylebox_override("panel", UiArt.wood_frame_style(12, 0.96))
	## 空位：不要写「后置」，不要编奖励文案。
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size = Vector2(0, 96)
	harvest.add_child(spacer)
	settle_panel.add_child(harvest)
	settle_panel.move_child(harvest, insert_at)

	var back := Button.new()
	back.name = "BtnBackToTitle"
	back.text = I18n.t("run_end.back_title")
	back.visible = false
	back.custom_minimum_size = Vector2(220, 48)
	UiArt.set_button_icon(back, "home")
	UiArt.style_button(back, "paper")
	back.pressed.connect(on_back_title)
	var wrap := CenterContainer.new()
	wrap.name = "BackToTitleRow"
	wrap.visible = false
	## 隐藏时也保留高度，避免整趟结束再显示时被压成 0。
	wrap.custom_minimum_size = Vector2(0, 52)
	wrap.add_child(back)
	settle_panel.add_child(wrap)


static func apply(settle_panel: VBoxContainer, phase: int) -> void:
	var run_end := phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER
	var harvest := settle_panel.get_node_or_null("RunHarvestSlot") as Control
	var back_row := settle_panel.get_node_or_null("BackToTitleRow") as Control
	var back := settle_panel.find_child("BtnBackToTitle", true, false) as Button
	var mascot := settle_panel.get_node_or_null("RunEndMascot") as Control
	if harvest != null:
		harvest.visible = run_end
	if back_row != null:
		back_row.visible = run_end
	if back != null:
		back.visible = run_end
	if mascot != null:
		mascot.visible = run_end


static func present_full_page(
	settle_card: PanelContainer,
	modal_dim: CanvasItem,
	board_host: CanvasItem,
	phase: int,
	hud: CanvasItem = null
) -> bool:
	## 整趟结束：整页纸纹，不压暗战场。中途结算返回 false，继续用弹层。
	var run_end := phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER
	if not run_end:
		settle_card.custom_minimum_size = Vector2(540, 0)
		settle_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		settle_card.offset_left = 0
		settle_card.offset_top = 0
		settle_card.offset_right = 0
		settle_card.offset_bottom = 0
		if hud != null:
			hud.visible = true
		return false
	if modal_dim != null:
		modal_dim.visible = false
	if board_host != null:
		board_host.visible = false
	if hud != null:
		## 顶部信息常驻：整趟结束页也不收起 HUD（卡片高度留出顶部一条，不和 HUD 叠）。
		hud.visible = true
	settle_card.visible = true
	settle_card.custom_minimum_size = Vector2(640, 1340)
	settle_card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(28, 1.0))
	return true


static func _mascot_row() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiArt.wood_frame_style(10, 1.0))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	frame.add_child(row)
	for unit_id in ["corgi_wiggle", "snore_cotton", "sparrow_chorus"]:
		var tex := UnitSprites.load_idle_texture(str(unit_id))
		var sprite := TextureRect.new()
		sprite.custom_minimum_size = Vector2(80, 80)
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.texture_filter = UnitArtFlat.filter_for(tex)
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if tex != null:
			sprite.texture = tex
		row.add_child(sprite)
	return frame


static func handle_settle_pressed(demo: Node) -> void:
	var run: RunLoop = demo._run
	var phase := int(run.snapshot()["phase"])
	if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		demo._append_log(I18n.t("battle.oplog.again"))
		demo.replay_requested.emit()
		return
	if run.return_to_shop():
		## 结算收尾、进商店之前：阵亡回备战席的棋子自动补位（只填空位、幂等、不碰敌方）。
		## 补位后旧的开战快照作废，商店棋盘不再画幽灵格，顶部提示条说一句人话。
		var res := SettleAutoPlace.apply(run, demo._pre_battle_field)
		if str(res["note"]) != "":
			demo._toast_show(str(res["note"]))
		demo._append_log(I18n.t("battle.oplog.back_shop"))
		demo._refresh_phase()


static func handle_back_to_title(demo: Node) -> void:
	demo.exit_to_title.emit()
