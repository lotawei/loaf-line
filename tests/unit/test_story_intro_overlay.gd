extends GutTest

## 开场叙事浮层 StoryOverlay：2 句逐句推进 / 继续·出发按钮 / 点击与键盘 / 跳过 / finished 自摘除；
## app_shell 只在「标题→选带队人→开新局」弹开场，断点续玩与直接实例化 run_demo 不弹。

const APP_SHELL := preload("res://view/app_shell.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _open_overlay(
	lines: Array, speaker: String = "浴场救生员", art_unit_id: String = "otter_towel"
) -> StoryOverlay:
	var overlay := StoryOverlay.new()
	overlay.free_on_finish = false
	add_child_autofree(overlay)
	var ok := overlay.open(
		{"speaker": speaker, "lines": lines, "art_unit_id": art_unit_id, "cta": "出发"}
	)
	assert_true(ok, "有台词应能打开")
	return overlay


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	return ev


func test_overlay_shows_intro_lines_one_by_one_then_finishes() -> void:
	var lines := StoryCopy.intro_lines("bath_lifeguard")
	assert_eq(lines.size(), 2, "浴场救生员开场 2 句")
	var overlay := _open_overlay(lines)
	watch_signals(overlay)
	assert_true(overlay.is_open())
	assert_true(overlay.visible)
	assert_eq(overlay.line_count(), 2)
	assert_eq(overlay.current_index(), 0, "从第 1 句开始")
	assert_eq(overlay.current_line(), str(lines[0]))
	var line_label := overlay.find_child("StoryOverlayLine", true, false) as Label
	assert_not_null(line_label, "须有台词正文")
	assert_eq(line_label.text, str(lines[0]), "第 1 句文本完整展示")
	var speaker_label := overlay.find_child("StoryOverlaySpeaker", true, false) as Label
	assert_not_null(speaker_label)
	assert_eq(speaker_label.text, "浴场救生员", "带队人名与旁白分层")
	var cta := overlay.find_child("StoryOverlayCta", true, false) as Button
	assert_not_null(cta)
	assert_eq(cta.text, "继续", "第 1 句按钮是「继续」")
	var skip_btn := overlay.find_child("StoryOverlaySkip", true, false) as Button
	assert_not_null(skip_btn)
	assert_true(skip_btn.is_visible_in_tree(), "右上跳过须可见")
	assert_eq(skip_btn.text, "跳过")
	var dots := overlay.find_child("StoryOverlayDots", true, false) as HBoxContainer
	assert_not_null(dots)
	assert_eq(dots.get_child_count(), 2, "两句对应两枚进度点")

	overlay.advance()
	assert_eq(overlay.current_index(), 1, "继续后进入第 2 句")
	assert_eq(overlay.current_line(), str(lines[1]))
	assert_eq(line_label.text, str(lines[1]))
	assert_eq(cta.text, "出发", "最后一句按钮是「出发」")
	assert_true(overlay.is_open(), "未关闭前仍在展示")
	assert_signal_not_emitted(overlay, "finished")

	overlay.advance()
	assert_signal_emit_count(overlay, "finished", 1, "最后一句后发 finished 且只发一次")
	assert_signal_not_emitted(overlay, "skipped", "读完不算跳过")
	assert_false(overlay.is_open())
	assert_false(overlay.visible)
	overlay.advance()
	assert_signal_emit_count(overlay, "finished", 1, "结束后再 advance 不重复发信号")


func test_overlay_skip_emits_finished_and_frees_itself() -> void:
	var overlay := StoryOverlay.new()
	add_child(overlay)
	watch_signals(overlay)
	assert_true(overlay.open({"speaker": "公园巡查员", "lines": StoryCopy.intro_lines("park_ranger")}))
	overlay.skip()
	assert_signal_emitted(overlay, "skipped", "跳过发 skipped")
	assert_signal_emit_count(overlay, "finished", 1, "跳过同样发 finished")
	assert_false(overlay.visible)
	assert_true(overlay.is_queued_for_deletion(), "默认结束即自摘除，不留孤儿层")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(overlay), "节点应从树中释放干净")


func test_overlay_click_anywhere_and_keyboard_advance_cancel_skips() -> void:
	var overlay := _open_overlay(["一", "二"])
	watch_signals(overlay)
	overlay._gui_input(_fake_click())
	assert_eq(overlay.current_index(), 1, "点击任意处前进一句")
	overlay.advance()
	assert_signal_emitted(overlay, "finished")

	assert_true(overlay.open({"speaker": "暖垫店长", "lines": ["一", "二"]}))
	overlay._input(_key(KEY_ENTER))
	assert_eq(overlay.current_index(), 1, "确定键前进")
	overlay._input(_key(KEY_ESCAPE))
	assert_signal_emitted(overlay, "skipped", "取消键跳过")
	assert_false(overlay.is_open())


func test_overlay_buttons_advance_and_skip() -> void:
	var overlay := _open_overlay(["一", "二"])
	watch_signals(overlay)
	var cta := overlay.find_child("StoryOverlayCta", true, false) as Button
	cta.pressed.emit()
	assert_eq(overlay.current_index(), 1, "按钮「继续」前进")
	assert_eq(cta.text, "出发")
	cta.pressed.emit()
	assert_signal_emitted(overlay, "finished", "按钮「出发」关闭")

	assert_true(overlay.open({"speaker": "暖垫店长", "lines": ["一", "二"]}))
	var skip_btn := overlay.find_child("StoryOverlaySkip", true, false) as Button
	skip_btn.pressed.emit()
	assert_signal_emitted(overlay, "skipped", "跳过按钮直接结束")
	assert_signal_emit_count(overlay, "finished", 2, "读完一次 + 跳过一次")


func test_overlay_empty_lines_finish_immediately_without_blocking() -> void:
	var overlay := StoryOverlay.new()
	overlay.free_on_finish = false
	add_child_autofree(overlay)
	watch_signals(overlay)
	var ok := overlay.open({"speaker": "未知", "lines": []})
	assert_false(ok, "空台词不展示")
	assert_false(overlay.visible)
	assert_signal_emitted(overlay, "finished", "空台词立即结束，不卡流程")


func test_overlay_flat_paper_card_style_and_art() -> void:
	var overlay := _open_overlay(StoryCopy.intro_lines("bath_lifeguard"))
	var card := overlay.find_child("StoryOverlayCard", true, false) as PanelContainer
	assert_not_null(card)
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(style, "纸卡是代码生成 StyleBoxFlat")
	assert_eq(
		(
			style.border_width_left
			+ style.border_width_top
			+ style.border_width_right
			+ style.border_width_bottom
		),
		0,
		"无描边"
	)
	assert_eq(style.corner_radius_top_left, UiThemeConfig.radius("xl"), "圆角纸卡")
	assert_gte(style.shadow_size, 1, "柔和投影")
	assert_eq(str(style.get_meta("flat", "")), "panel_modal", "复用亮卡模态样式族")
	var line_label := overlay.find_child("StoryOverlayLine", true, false) as Label
	assert_eq(line_label.get_theme_font_size("font_size"), UiThemeConfig.font_size("h1"), "正文用主题字号")
	assert_eq(line_label.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "中文自动换行留白")
	var sprite := overlay.find_child("StoryOverlaySprite", true, false) as TextureRect
	assert_not_null(sprite)
	assert_not_null(sprite.texture, "复用起始棋子立绘做氛围插画")
	var dim := overlay.find_child("StoryDim", true, false) as ColorRect
	assert_not_null(dim, "全屏遮罩压暗底层、只盖最上层")


func test_app_shell_fresh_run_shows_intro_then_shop() -> void:
	var shell := await _new_shell()
	await _start_run_via_leader(shell, "bath_lifeguard")
	var overlay := shell.find_child("StoryOverlay", true, false) as StoryOverlay
	assert_not_null(overlay, "标题→选带队人→新开一局应弹开场浮层")
	assert_true(overlay.is_open())
	assert_true(overlay.visible)
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	assert_true(shell.is_in_run())
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "底层已是商店，浮层只盖最上层")
	var lines := StoryCopy.intro_lines("bath_lifeguard")
	assert_eq(overlay.current_line(), str(lines[0]))
	var speaker_label := overlay.find_child("StoryOverlaySpeaker", true, false) as Label
	assert_eq(speaker_label.text, "浴场救生员")
	assert_eq((overlay.find_child("StoryOverlayCta", true, false) as Button).text, "继续")
	overlay.advance()
	await get_tree().process_frame
	assert_eq(overlay.current_line(), str(lines[1]))
	assert_eq((overlay.find_child("StoryOverlayCta", true, false) as Button).text, "出发")
	overlay.advance()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(shell.find_child("StoryOverlay", true, false), "「出发」后浮层自摘除")
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "关掉浮层后停在第一回合商店")
	assert_eq(str(demo._run.snapshot().get("leader_id", "")), "bath_lifeguard")


func test_app_shell_resume_from_breakpoint_never_shows_intro() -> void:
	var shell := await _new_shell()
	await _start_run_via_leader(shell, "park_ranger")
	var overlay := shell.find_child("StoryOverlay", true, false) as StoryOverlay
	assert_not_null(overlay)
	overlay.skip()
	await get_tree().process_frame
	await get_tree().process_frame
	var snap: Dictionary = GameSave.new().load_run()
	assert_true(RunSnapshot.can_resume(snap), "新开一局进商店应落好断点")

	var shell2 := await _new_shell()
	await get_tree().process_frame
	var cont := shell2.find_child("BtnContinueRun", true, false) as Button
	assert_not_null(cont, "有断点应出现「继续上一局」")
	assert_true(cont.visible)
	cont.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell2.is_in_run(), "续玩应进 run")
	assert_null(shell2.find_child("StoryOverlay", true, false), "断点续玩不弹开场")
	var demo2: Node = shell2.find_child("RunDemo", true, false)
	assert_not_null(demo2)
	assert_eq(str(demo2._run.snapshot().get("leader_id", "")), "park_ranger")


func test_app_shell_leaving_while_intro_open_dismisses_overlay() -> void:
	var shell := await _new_shell()
	await _start_run_via_leader(shell, "warm_pad_keeper")
	assert_not_null(shell.find_child("StoryOverlay", true, false))
	shell._on_replay_requested()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(shell.find_child("StoryOverlay", true, false), "回带队人页时收起未读完的开场浮层")
	assert_true(shell.is_on_leader())


func _new_shell() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	return shell


func _start_run_via_leader(shell: Node, leader_id: String) -> void:
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var card: Control = shell.find_child("LeaderCard_%s" % leader_id, true, false) as Control
	card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("StageCard_stage_1", true, false) as Control).gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnStageGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
