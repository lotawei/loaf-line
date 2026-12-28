extends SceneTree

## 选关页真渲染抽帧（人工过目用，与 golden 无关）：
##   stage_select_locked.png             新存档：stage_1 可选 / stage_2 锁定并提示解锁条件
##   stage_select_unlocked_selected.png  stage_2 已解锁并选中（选中底 = card_selected；stage_1 已通关胶囊）
##   stage_select_hard_selected.png      stage_1_hard 困难关已解锁并选中（困难标识 + unlock_after 提示）
## 走真实主流程：标题 → 带队人 → 选关（StageSelectScreen 组件，与路由页同一实现）。
## 用法：godot --path . -s scripts/capture_stage_select.gd -- --out=DIR

const CaptureWindow := preload("res://scripts/capture_window.gd")
const APP_SHELL := preload("res://view/app_shell.tscn")

var _out_dir := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	if _out_dir == "":
		push_error("缺少 --out=DIR")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Engine.time_scale = 0.0
	paused = true
	await _capture("stage_select_locked.png", false)
	await _capture("stage_select_unlocked_selected.png", true)
	await _capture("stage_select_hard_selected.png", true, "stage_1_hard")
	quit(0)


func _capture(file_name: String, unlocked: bool, select_id: String = "stage_2") -> void:
	if unlocked:
		var unlocked_ids := ["stage_2"]
		if select_id == "stage_1_hard":
			unlocked_ids.append("stage_1_hard")
		GameSave.new().save_meta({"unlocked_stages": unlocked_ids, "cleared_stages": ["stage_1"]})
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await process_frame
	var leader_card := shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control
	leader_card.gui_input.emit(_fake_click())
	await process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	if unlocked:
		var card := shell.find_child("StageCard_%s" % select_id, true, false) as Control
		if card != null:
			card.gui_input.emit(_fake_click())
		await process_frame
	for _i in 8:
		await process_frame
	var img: Image = root.get_texture().get_image()
	var path := "%s/%s" % [_out_dir, file_name]
	print(
		"saved ",
		path,
		" err=",
		img.save_png(path),
		" size=",
		img.get_width(),
		"x",
		img.get_height()
	)
	shell.queue_free()
	await process_frame


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev
