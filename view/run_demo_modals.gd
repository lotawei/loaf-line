class_name RunDemoModals
extends RefCounted

## 结算 / 暂停弹层（不参与流式排版）：
##   ModalDim（压一层薄幕，挂在逻辑画布下但外扩到宿主视口挡 letterbox 露缝）
##   ModalLayer（CenterContainer）→ 结算卡（标题/备注/本场之最/叙事/主按钮/整趟结束件）
##                               → 暂停卡（继续 / 放弃本场）。
## 显隐与文案刷新按相位在 view/run_demo_phase.gd；这里只搭节点、接信号，并承载
## 暂停三态（暂停 / 继续 / 放弃本场）的 handler —— run_demo.gd 自限 1000 行，别堆回去。
## build() 用 demo(Node) 直写成员：沿用 RunEndChrome.handle_settle_pressed(demo) 的既有模式
## （外部测试/脚本直接读 demo._settle_panel/_modal_layer 等字段，字段名不能改）。


static func build(demo: Node, canvas: Control, callbacks: Dictionary) -> void:
	## 结算/暂停时压一层薄幕，让弹卡成为焦点，同时挡住背后的误点。
	var dim := ColorRect.new()
	dim.name = "ModalDim"
	dim.color = Color(UiArt.COL_SHADOW, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.visible = false
	canvas.add_child(dim)
	canvas.register_host_bleed(dim)

	## 模态层：结算/暂停卡居中覆盖，不参与任何流式排版
	var layer := CenterContainer.new()
	layer.name = "ModalLayer"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	demo._modal_dim = dim
	demo._modal_layer = layer
	_build_settle_card(demo, callbacks)
	_build_pause_card(demo, callbacks)


static func _build_settle_card(demo: Node, callbacks: Dictionary) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiArt.paper_style(24, 1.0))
	card.custom_minimum_size = Vector2(540, 0)
	card.visible = false
	demo._modal_layer.add_child(card)
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	card.add_child(panel)
	var kicker := Label.new()
	kicker.text = I18n.t("settle.kicker")
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	kicker.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	panel.add_child(kicker)
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	panel.add_child(title)
	var note := Label.new()
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	note.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	panel.add_child(note)
	RunBattleAwards.build(panel)
	StorySettlePanel.build(panel)
	RunItemCosts.build(panel)
	SettleStageUnlock.build(panel)
	SettleCoinReward.build(panel)
	SettleNextStage.build(panel, callbacks)
	DailyShareCard.build(panel, {"on_toast": callbacks.get("on_toast", Callable())})
	var btn := Button.new()
	btn.name = "SettlePrimaryBtn"
	btn.custom_minimum_size = Vector2(220, 54)
	btn.pressed.connect(callbacks["on_settle"])
	UiArt.set_button_icon(btn, "back")
	UiArt.style_button(btn, "primary")
	var settle_row := CenterContainer.new()
	settle_row.add_child(btn)
	panel.add_child(settle_row)
	RunEndChrome.build(panel, callbacks["on_back_to_title"])
	demo._settle_card = card
	demo._settle_panel = panel
	demo._settle_title = title
	demo._settle_note = note
	demo._settle_btn = btn


static func _build_pause_card(demo: Node, callbacks: Dictionary) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiArt.paper_style(16, 0.97))
	card.custom_minimum_size = Vector2(460, 0)
	card.visible = false
	demo._modal_layer.add_child(card)
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	card.add_child(panel)
	var pause_title := Label.new()
	pause_title.text = I18n.t("battle.pause")
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	pause_title.add_theme_color_override("font_color", UiArt.COL_INK)
	panel.add_child(pause_title)
	var btn_resume := Button.new()
	btn_resume.text = I18n.t("battle.resume")
	btn_resume.custom_minimum_size = Vector2(0, 50)
	btn_resume.pressed.connect(callbacks["on_resume"])
	UiArt.set_button_icon(btn_resume, "go")
	UiArt.style_button(btn_resume, "primary")
	panel.add_child(btn_resume)
	var btn_forfeit := Button.new()
	btn_forfeit.text = I18n.t("battle.forfeit")
	btn_forfeit.tooltip_text = I18n.t("battle.forfeit_tooltip")
	btn_forfeit.custom_minimum_size = Vector2(0, 48)
	btn_forfeit.pressed.connect(callbacks["on_forfeit"])
	UiArt.set_button_icon(btn_forfeit, "exit")
	UiArt.style_button(btn_forfeit, "paper")
	panel.add_child(btn_forfeit)
	demo._pause_card = card
	demo._pause_panel = panel


static func on_next_stage_pressed(demo: Node) -> void:
	## 结算卡「下一关」：带 stage_id 路由参数去选关页（层级页压历史栈；选关页读参预选下一关）。
	var next_id := SettleNextStage.current_next_id(demo._settle_panel)
	if next_id == "":
		return
	GameRouter.to_scene(GameRouter.ROUTE_STAGE_SELECT, {"stage_id": next_id})


static func toggle_pause(demo: Node) -> void:
	if int(demo._run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		return
	demo._paused = true
	demo._playing = false
	demo._battle_bar.visible = false
	demo._pause_card.visible = true
	demo._append_log(I18n.t("battle.oplog.pause"))


static func resume_from_pause(demo: Node) -> void:
	if int(demo._run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		return
	demo._paused = false
	demo._playing = true
	demo._pause_card.visible = false
	demo._battle_bar.visible = true
	demo._btn_pause.text = I18n.t("battle.pause")
	demo._append_log(I18n.t("battle.oplog.resume"))


static func forfeit_battle(demo: Node) -> void:
	if not demo._run.forfeit_battle():
		demo._append_log(I18n.t("battle.oplog.forfeit_fail"))
		return
	demo._paused = false
	demo._playing = false
	demo._pause_card.visible = false
	demo._append_log(I18n.t("battle.oplog.forfeit"))
	demo._refresh_phase()
