extends SceneTree

## 像素风 UI 真渲染截屏（720×1560）：标题 / 带队人 / 商店 / 布阵 / 战斗 / 退出确认 / 结算。
## 用法：
##   godot --path . -s scripts/capture_pixel_ui.gd -- --out=DIR
## 时间轴冻结（Engine.time_scale = 0），结算弹入 tween 定格在终值，两次跑结果一致。
## 只截图，不改任何规则或节点结构。

var _out_dir := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	if _out_dir == "":
		_out_dir = "/Users/work/loaf-line-artifacts/pixel-ui"
	DirAccess.make_dir_recursive_absolute(_out_dir)
	root.size = Vector2i(720, 1560)
	Engine.time_scale = 0.0
	await _capture_title_and_leader()
	await _capture_shop()
	await _capture_lineup()
	await _capture_battle()
	await _capture_settle()
	quit(0)


func _shot(control: Control, name: String) -> void:
	for _i in 6:
		await process_frame
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	var path := "%s/%s" % [_out_dir, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _new_demo() -> Control:
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	return demo


func _freeze_settle(demo: Control) -> void:
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE


func _skip_event(demo: Control) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _capture_title_and_leader() -> void:
	var shell: Control = load("res://view/app_shell.tscn").instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await _shot(shell, "01_title.png")
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await process_frame
	var card: Control = shell.find_child("LeaderCard_park_ranger", true, false) as Control
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	card.gui_input.emit(ev)
	await _shot(shell, "02_leader.png")
	shell.queue_free()
	await process_frame


func _capture_shop() -> void:
	var demo := _new_demo()
	await process_frame
	_skip_event(demo)
	demo._refresh_phase()
	await _shot(demo, "03_shop.png")
	demo.queue_free()
	await process_frame


func _capture_lineup() -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.go_to_lineup()
	demo._selected_bench = demo._run.bench_count() - 1
	demo._refresh_phase()
	await _shot(demo, "04_lineup.png")
	demo.queue_free()
	await process_frame


func _capture_battle() -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.go_to_lineup()
	run.begin_battle()
	demo._refresh_phase()
	await _shot(demo, "05_battle.png")
	demo._battle_exit.open()
	await _shot(demo, "06_battle_exit_confirm.png")
	demo._battle_exit.close()
	demo.queue_free()
	await process_frame


func _capture_settle() -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.go_to_lineup()
	run.begin_battle()
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	_freeze_settle(demo)
	await _shot(demo, "07_settle.png")
	demo.queue_free()
	await process_frame
