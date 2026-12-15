extends SceneTree

## M1-1/M1-2 存档能力截图 + 自检（真渲染）：
##   godot --path . -s scripts/capture_save_meta.gd -- --out=DIR
## 截图：标题/带队人页「继续上一局」、设置关掉→重启后保持、继续进入布阵断点。
## 全程用 MemorySaveStore 注入，不读写真实 user:// 存档目录。

const DEFAULT_OUT := "/Users/work/loaf-line-artifacts/save-meta"
const APP_SHELL_SCENE := preload("res://view/app_shell.tscn")

var _out_dir := DEFAULT_OUT
var _memory: MemorySaveStore
var _failures: Array = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_memory = MemorySaveStore.new()
	SaveStore.set_shared(_memory)
	Sfx.muted = false
	_seed_run()
	root.size = Vector2i(720, 1560)
	Engine.time_scale = 0.0
	paused = true

	var shell: Control = await _new_shell()
	var title_btn := shell.find_child("BtnContinueRun", true, false) as Button
	_expect(title_btn != null and title_btn.visible, "标题页应显示继续上一局")
	if title_btn != null:
		_expect(title_btn.text.find("继续上一局") >= 0, "标题页按钮文案含继续上一局")
		_expect(title_btn.text.find("第 3 回合") >= 0, "标题页摘要带回合")
		_expect(title_btn.text.find("4 心") >= 0, "标题页摘要带血量")
	await _shot(shell, "01-title-continue")

	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await _shot(shell, "02-leader-continue")
	var leader_btn := shell.find_child("BtnLeaderContinue", true, false) as Button
	_expect(leader_btn != null and leader_btn.visible, "带队人页应显示继续上一局")
	if leader_btn != null:
		_expect(leader_btn.text.find("第 3 回合") >= 0, "带队人页摘要带回合/血量")
	(shell.find_child("BtnLeaderBack", true, false) as Button).pressed.emit()

	## 设置：关掉音效 + 震动，落盘后重启外壳仍保持
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	(shell.find_child("BtnSfxOff", true, false) as Button).pressed.emit()
	(shell.find_child("BtnHapticOff", true, false) as Button).pressed.emit()
	await _shot(shell, "03-settings-off")
	_expect(Sfx.muted, "关音效应接到 Sfx.muted")
	_expect(not GameSave.new().haptics_enabled(), "震动关应写入存档")
	shell.queue_free()
	await process_frame
	Sfx.muted = false
	var shell2: Control = await _new_shell()
	_expect(Sfx.muted, "重启后音效关保持")
	_expect(GameSave.new().sfx_muted(), "重启后存档 sfx_muted 为 true")
	var off_sfx := shell2.find_child("BtnSfxOff", true, false) as Button
	_expect(
		off_sfx.get_theme_stylebox("normal") == UiArt.button_styles("primary")["normal"],
		"重启后设置页音效关处于选中态"
	)
	(shell2.find_child("BtnSettings", true, false) as Button).pressed.emit()
	var off_haptic := shell2.find_child("BtnHapticOff", true, false) as Button
	_expect(
		off_haptic.get_theme_stylebox("normal") == UiArt.button_styles("primary")["normal"],
		"重启后设置页震动关处于选中态"
	)
	await _shot(shell2, "04-settings-persisted-after-restart")

	## 继续上一局：恢复断点相位（布阵）与进度
	(shell2.find_child("BtnSettingsBack", true, false) as Button).pressed.emit()
	var title_btn2 := shell2.find_child("BtnContinueRun", true, false) as Button
	_expect(title_btn2 != null and title_btn2.visible, "返回标题后继续入口仍在")
	title_btn2.pressed.emit()
	await process_frame
	await process_frame
	_expect(shell2.is_in_run(), "点继续应进入一趟")
	var demo: Node = shell2._run_demo
	if demo != null:
		var snap: Dictionary = demo._run.snapshot()
		_expect(int(snap["phase"]) == RunLoop.Phase.LINEUP, "断点恢复到布阵相位")
		_expect(int(snap["round_index"]) == 3, "断点回合恢复")
		_expect(int(snap["hearts"]) == 4, "断点血量恢复")
		_expect(str(snap["leader_id"]) == "warm_pad_keeper", "带队人恢复")
		_expect(demo._run.field_unit_id(Board.Slot.FRONT_LEFT) == "otter_towel", "阵容恢复")
		_expect(demo._run.bench_count() >= 1, "备战席恢复")
	await _shot(shell2, "05-resumed-lineup")

	## 回主页清档：继续入口收起
	if demo != null and is_instance_valid(demo):
		RunEndChrome.handle_back_to_title(demo)
		await process_frame
	_expect(not GameSave.new().has_run(), "回主页应清掉进行中的一趟")
	_expect(shell2.is_on_title(), "回主页回到标题")
	var title_btn3 := shell2.find_child("BtnContinueRun", true, false) as Button
	_expect(title_btn3 != null and not title_btn3.visible, "清档后不再显示继续上一局")
	shell2.queue_free()
	await process_frame
	_finish()


func _new_shell() -> Control:
	var shell: Control = APP_SHELL_SCENE.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	return shell


func _seed_run() -> void:
	## 造一个真实的第 3 回合 / 4 心 / 布阵相位断点（前两场放弃掉 2 心）。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	run.apply_leader("warm_pad_keeper")
	for _i in 2:
		_skip_event(run)
		run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
		run.place_from_bench(0, Board.Slot.FRONT_LEFT)
		run.go_to_lineup()
		run.begin_battle()
		run.forfeit_battle()
		run.return_to_shop()
	_skip_event(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT)
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_RIGHT)
	run.go_to_lineup()
	GameSave.new(_memory).save_run(RunSnapshot.capture(run))


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _shot(control: Control, name: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		_failures.append("screenshot failed: %s" % name)
		return
	var path := "%s/%s.png" % [_out_dir, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _expect(cond: bool, message: String) -> void:
	if not cond:
		_failures.append(message)
		print("FAIL: ", message)
	else:
		print("ok: ", message)


func _finish() -> void:
	if _failures.is_empty():
		print("save-meta capture: ALL OK")
		quit(0)
	else:
		print("save-meta capture: ", _failures.size(), " failures")
		quit(1)
