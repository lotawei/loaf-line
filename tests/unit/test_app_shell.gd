extends GutTest

## v1.0 外壳：启动进标题；设置只接 Sfx；开始冒险进带队人；整趟结束可回标题。

const APP_SHELL := preload("res://view/app_shell.tscn")
const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	## 存档隔离：外壳用例用内存实现，不读写真实 user:// 存档目录。
	SaveStore.set_shared(MemorySaveStore.new())


func test_project_main_scene_is_app_shell() -> void:
	var main := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	assert_eq(main, "res://view/app_shell.tscn", "启动须进外壳标题，不再直接进 run_demo")


func test_shell_opens_on_title_not_shop() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_true(shell.has_method("is_on_title") and shell.is_on_title(), "启动应停在标题页")
	assert_false(shell.has_method("is_in_run") and shell.is_in_run(), "标题页不应已开一趟")
	var start_btn: Button = shell.find_child("BtnStartAdventure", true, false) as Button
	var settings_btn: Button = shell.find_child("BtnSettings", true, false) as Button
	assert_not_null(start_btn, "须有「开始冒险」")
	assert_not_null(settings_btn, "须有「设置」")
	assert_eq(start_btn.text, "开始冒险")
	assert_eq(settings_btn.text, "设置")
	var title: Label = shell.find_child("TitleMain", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, "趴趴战线")
	var sub: Label = shell.find_child("TitleSub", true, false) as Label
	assert_not_null(sub)
	assert_eq(sub.text, "Loaf Line")
	## 原型底部「预留 / 进度位置（后置）」不得做成玩家文案
	var tree_text := _collect_label_text(shell)
	assert_true(tree_text.find("预留") < 0, "不要展示预留框文案")
	assert_true(tree_text.find("后置") < 0, "不要展示后置字样")
	assert_true(tree_text.find("进度位置") < 0, "不要展示进度占位文案")


func test_start_adventure_opens_leader_picker() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	var start_btn: Button = shell.find_child("BtnStartAdventure", true, false) as Button
	start_btn.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "开始冒险应先选带队人")
	assert_false(shell.is_in_run())
	var tree_text := _collect_label_text(shell)
	assert_true(tree_text.find("暖垫店长") >= 0, "应展示暖垫店长")
	assert_true(tree_text.find("公园巡查员") >= 0)
	assert_true(tree_text.find("浴场救生员") >= 0)
	assert_true(tree_text.find("剪影") < 0, "不要展示剪影占位文案")
	assert_true(tree_text.find("预留") < 0, "不要展示预留文案")
	var go: Button = shell.find_child("BtnLeaderGo", true, false) as Button
	assert_not_null(go)
	assert_true(go.disabled, "未选不能出发")


func test_leader_depart_enters_shop_with_starter() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var card: Control = shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control
	assert_not_null(card)
	card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	var go: Button = shell.find_child("BtnLeaderGo", true, false) as Button
	assert_false(go.disabled)
	go.pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_stage_select(), "选完带队人先到选关页")
	(shell.find_child("StageCard_stage_1", true, false) as Control).gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnStageGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_in_run())
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP)
	assert_eq(str(demo._run.snapshot().get("leader_id", "")), "warm_pad_keeper")
	assert_eq(demo._run.bench_count(), 1)
	assert_eq(str(demo._run.bench_piece(0).get("unit_id", "")), "snore_cotton")


func test_settings_toggles_sfx_mute_and_returns() -> void:
	var was_muted := Sfx.muted
	Sfx.muted = false
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.has_method("is_on_settings") and shell.is_on_settings())
	var off_btn: Button = shell.find_child("BtnSfxOff", true, false) as Button
	assert_not_null(off_btn, "设置须有音效关")
	off_btn.pressed.emit()
	await get_tree().process_frame
	assert_true(Sfx.muted, "关音效应接到现有 Sfx.muted")
	var on_btn: Button = shell.find_child("BtnSfxOn", true, false) as Button
	on_btn.pressed.emit()
	await get_tree().process_frame
	assert_false(Sfx.muted, "开音效应清掉静音")
	(shell.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "返回应回标题")
	Sfx.muted = was_muted


func test_run_end_has_replay_and_back_to_title_without_fake_loot() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	await _start_run_via_leader(shell, "park_ranger")
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	## 直接把模拟层推到整趟通关，只测外壳按钮
	_force_run_clear(demo)
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(str(demo._run.settle_info().get("title", "")), "本趟通关")
	assert_eq(demo._run.settle_actions(), ["再来一局"], "模拟层动作仍只有再来一局")
	var replay: Button = demo.find_child("SettlePrimaryBtn", true, false) as Button
	var back: Button = demo.find_child("BtnBackToTitle", true, false) as Button
	assert_not_null(replay)
	assert_not_null(back, "整趟结束须有回标题")
	assert_eq(replay.text, "再来一局")
	assert_eq(back.text, "回标题")
	var harvest := demo.find_child("RunHarvestSlot", true, false)
	assert_not_null(harvest, "须留本趟收获空位")
	var harvest_text := _collect_label_text(harvest)
	assert_true(harvest_text.find("后置") < 0, "空位不要写后置")
	assert_true(harvest_text.find("成就") < 0, "不要编成就")
	assert_true(harvest_text.find("奖励") < 0, "不要编奖励")
	back.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "回标题应回到外壳标题页")
	assert_false(shell.is_in_run())


func test_mid_settle_keeps_only_return_shop() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).mark_fainted()
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(str(run.settle_info()["title"]), "本场落败")
	var primary: Button = demo.find_child("SettlePrimaryBtn", true, false) as Button
	assert_not_null(primary)
	assert_eq(primary.text, "回商店")
	var back: Button = demo.find_child("BtnBackToTitle", true, false) as Button
	assert_true(back == null or not back.is_visible_in_tree(), "中途结算不要回标题")
	var harvest := demo.find_child("RunHarvestSlot", true, false) as Control
	assert_true(harvest == null or not harvest.is_visible_in_tree(), "中途结算不要展示收获空位")


func test_leader_hooks_still_present() -> void:
	var script := load("res://view/app_shell.gd")
	assert_not_null(script)
	var src := (script as GDScript).source_code
	assert_true(src.find("_after_leader_pick") >= 0)
	assert_true(src.find("_on_start_adventure") >= 0)


func _force_run_clear(demo: Node) -> void:
	var run: RunLoop = demo._run
	var guard := 0
	while int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR:
		# 失败时若流程卡住不推进，未加保护的 while 会无限循环；GUT 在 headless 下
		# 仍往 RichTextLabel 追加输出，耗尽 RID 后会递归刷错把日志撑到 GB 级。
		guard += 1
		if guard > 64:
			assert_true(false, "run did not reach RUN_CLEAR within 64 transitions")
			return
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			assert_true(run.go_to_lineup())
		elif phase == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle())
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		else:
			assert_true(false, "unexpected phase %d" % phase)
			return


func _collect_label_text(node: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	_walk_labels(node, parts)
	return "\n".join(parts)


func _walk_labels(node: Node, parts: PackedStringArray) -> void:
	if node is Label:
		parts.append((node as Label).text)
	elif node is Button:
		parts.append((node as Button).text)
	for child in node.get_children():
		_walk_labels(child, parts)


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


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _card_style(shell: Node, leader_id: String) -> StyleBox:
	## 扁平矢量皮肤：面板样式是代码生成 StyleBoxFlat，状态靠 meta "flat" 变体名区分。
	var card: PanelContainer = (
		shell.find_child("LeaderCard_%s" % leader_id, true, false) as PanelContainer
	)
	return card.get_theme_stylebox("panel")


func _flat_name(style: StyleBox) -> String:
	return str(style.get_meta("flat", "")) if style != null else ""


func test_selected_leader_card_has_clear_selected_look() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("LeaderCard_park_ranger", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	var picked := _card_style(shell, "park_ranger")
	var other := _card_style(shell, "bath_lifeguard")
	assert_true(picked is StyleBoxFlat, "扁平皮肤样式是圆角 StyleBoxFlat")
	assert_eq((picked as StyleBoxFlat).bg_color, Color("FFEAD9"), "选中卡换暖橙纸底")
	assert_eq((other as StyleBoxFlat).bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "未选中卡是纸底")
	assert_ne((picked as StyleBoxFlat).bg_color, (other as StyleBoxFlat).bg_color, "选中态靠换底色，不描边")
	## 改选另一位：旧的选中表现要收回
	(shell.find_child("LeaderCard_bath_lifeguard", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	assert_eq(
		(_card_style(shell, "bath_lifeguard") as StyleBoxFlat).bg_color,
		Color("FFEAD9"),
		"改选后新卡选中暖橙纸底"
	)
	assert_ne(
		(_card_style(shell, "park_ranger") as StyleBoxFlat).bg_color, Color("FFEAD9"), "改选后原卡不再是选中态"
	)


func test_replay_returns_to_leader_picker_without_previous_selection() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	await _start_run_via_leader(shell, "park_ranger")
	var demo: Node = shell.find_child("RunDemo", true, false)
	_force_run_clear(demo)
	demo._refresh_phase()
	await get_tree().process_frame
	(demo.find_child("SettlePrimaryBtn", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "再来一局回到带队人选择页")
	var go: Button = shell.find_child("BtnLeaderGo", true, false) as Button
	assert_true(go.disabled, "再来一局后没重新选，不能出发")
	for leader_id in ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]:
		assert_ne(
			(_card_style(shell, leader_id) as StyleBoxFlat).bg_color,
			Color("FFEAD9"),
			"再来一局后不保留上次选中"
		)


func test_leader_back_then_start_again_clears_selection() -> void:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("LeaderCard_park_ranger", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderBack", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var go: Button = shell.find_child("BtnLeaderGo", true, false) as Button
	assert_true(go.disabled, "重新进入选择页时不保留上次选中")
