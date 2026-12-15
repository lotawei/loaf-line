extends SceneTree

## 真渲染截屏（配合 xvfb）：标题 / 设置 / 商店 / 上阵备战席 / 战斗 / 整趟结束。

const OUT := "/workspace/v1-shell-check"
const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(720, 1560)
	await _capture_shell_title_settings()
	await _capture_shop_and_lineup()
	await _capture_battle()
	await _capture_run_end()
	quit(0)


func _shot(control: Control, name: String) -> void:
	for _i in 8:
		await process_frame
	var tex: ViewportTexture = control.get_viewport().get_texture()
	var img: Image = tex.get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	var path := "%s/%s.png" % [OUT, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _capture_shell_title_settings() -> void:
	var shell: Control = load("res://view/app_shell.tscn").instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await _shot(shell, "01-title")
	(shell.find_child("BtnSettings", true, false) as Button).pressed.emit()
	await _shot(shell, "02-settings")
	shell.queue_free()
	await process_frame


func _capture_shop_and_lineup() -> void:
	var demo: Control = RUN_DEMO_SCENE.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for _i in RunLoop.BENCH_SLOT_COUNT:
		run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
	run.go_to_lineup()
	run.begin_battle()
	run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).mark_fainted()
	run.debug("finish_battle", {"won": false})
	run.return_to_shop()
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	var scroll: ScrollContainer = demo._shop_bench_row.get_parent() as ScrollContainer
	if scroll != null:
		scroll.scroll_horizontal = 9999
	await _shot(demo, "03-shop-bench-scroll")
	if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
		run.debug("add_bench", {"unit_id": "snore_cotton", "star": 2})
		run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT)
	run.go_to_lineup()
	demo._refresh_phase()
	var lineup_scroll: ScrollContainer = demo._bench_row.get_parent() as ScrollContainer
	if lineup_scroll != null:
		lineup_scroll.scroll_horizontal = 9999
	await _shot(demo, "04-lineup-bench-scroll")
	demo.queue_free()
	await process_frame


func _capture_battle() -> void:
	var demo: Control = RUN_DEMO_SCENE.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.go_to_lineup()
	run.begin_battle()
	demo._refresh_phase()
	await _shot(demo, "06-battle")
	demo.queue_free()
	await process_frame


func _capture_run_end() -> void:
	var demo: Control = RUN_DEMO_SCENE.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	for _i in RunEconomy.WINS_TO_CLEAR:
		_force_win(run)
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
			run.return_to_shop()
	demo._refresh_phase()
	await _shot(demo, "05-run-end")
	demo.queue_free()
	await process_frame


func _force_win(run: RunLoop) -> void:
	var phase := int(run.snapshot()["phase"])
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		if str(run.shop_event().get("state", "")) == "pending":
			run.skip_shop_event()
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
			run.place_from_bench(0, Board.Slot.FRONT_LEFT)
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
			run.go_to_lineup()
		run.begin_battle()
	if int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
		run.debug("finish_battle", {"won": true})
