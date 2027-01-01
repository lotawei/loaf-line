extends SceneTree

## App Store 1.0.0 上架截图抽帧（真渲染，高分辨率 1320×2860 → 后续用
## python_store_size_crop_tool 精确裁成 Apple 6.9" 1320×2868 / 6.5" 1284×2778）。
## 用法：
##   godot --path . -s scripts/capture_appstore.gd -- --out=DIR --locale=zh_CN
## 覆盖 8 屏：home / leader / shop / battle / settle / collection / profile / stall。
## 必须真渲染（不能 --headless）；冻结手段同 scripts/visual_capture.gd。
## 注意：不要设 content_scale_mode = DISABLED，保持 canvas_items 让 720×1560
## 逻辑画布以 1.833× 原生放大，截图比先 720×1560 再放大更清晰。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const APP_SHELL_SCENE := preload("res://view/app_shell.tscn")
const COLLECTION_SCENE := preload("res://view/collection.tscn")
const PROFILE_SCENE := preload("res://view/profile.tscn")
const STALL_SCENE := preload("res://view/stall.tscn")
const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")
const CAPTURE_DATE := "2026-12-21"
const WINDOW_SIZE := Vector2i(1320, 2868)

var _out_dir := ""
var _locale := "zh_CN"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
		elif arg.begins_with("--locale="):
			_locale = arg.substr("--locale=".length())
	if _out_dir == "":
		push_error("缺少 --out=DIR")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	SaveStore.set_shared(MemorySaveStore.new())
	DailyChallenge.override_today(CAPTURE_DATE)
	StoryCopy.reset()
	CaptureWindow.configure(root, WINDOW_SIZE)
	Engine.time_scale = 0.0
	paused = true
	_prepare_locale()
	await _capture_shell_screens()
	await _capture_collection()
	await _capture_profile()
	await _capture_stall()
	for screen in ["shop", "battle", "settle"]:
		await _capture_run(screen)
	DailyChallenge.override_today("")
	quit(0)


func _prepare_locale() -> void:
	GameSave.new().save_meta(_sample_meta())
	GameSave.new().set_locale(_locale)
	if not I18n.set_locale(_locale):
		push_error("locale 不可用: %s" % _locale)


func _sample_meta() -> Dictionary:
	var seen: Array = CodexCollection.pool_ids()
	var items: Array = CodexCollection.item_pool_ids()
	return {
		"coins": 128,
		"runs_cleared": 12,
		"runs_started": 18,
		"runs_lost": 6,
		"best_round": 6,
		"seen_units": seen,
		"seen_items": items,
		"star3_units": seen.slice(0, 6),
		"daily_best":
		{
			"2026-12-20": {"cleared": true, "rounds": 6},
			"2026-12-21": {"cleared": true, "rounds": 6},
		},
		"stall_owned": ["title_nap_master", "title_shop_legend"],
		"stall_equipped": "title_nap_master",
		"tutorial_done": true,
	}


func _shot(node_name: String, screen: String) -> void:
	for _i in 12:
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % node_name)
		return
	var path := "%s/%s.png" % [_out_dir, screen]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _capture_shell_screens() -> void:
	var shell: Control = APP_SHELL_SCENE.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await _shot("shell", "home")
	shell._show_leader()
	await process_frame
	var card := shell.find_child("LeaderCard_park_ranger", true, false) as Control
	if card != null:
		card.gui_input.emit(_fake_click())
	await _shot("shell", "leader")
	shell.queue_free()
	await process_frame


func _capture_collection() -> void:
	var page: Control = COLLECTION_SCENE.instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await _shot("collection", "collection")
	page.queue_free()
	await process_frame


func _capture_profile() -> void:
	var page: Control = PROFILE_SCENE.instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await _shot("profile", "profile")
	page.queue_free()
	await process_frame


func _capture_stall() -> void:
	var page: Control = STALL_SCENE.instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await _shot("stall", "stall")
	page.queue_free()
	await process_frame


func _new_demo() -> Control:
	var demo: Control = RUN_DEMO_SCENE.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	return demo


func _skip_shop_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _free_final_settle_frame(demo: Control) -> void:
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE
	demo._hud_bar.finish_heart_decay()


func _capture_run(screen: String) -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	match screen:
		"shop":
			_skip_shop_event(run)
			run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
			run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2})
			run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
			demo._refresh_phase()
		"battle":
			_skip_shop_event(run)
			run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
			run.debug("add_bench", {"unit_id": "snore_cotton", "star": 2})
			run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
			run.go_to_lineup()
			run.begin_battle()
			demo._refresh_phase()
		"settle":
			_skip_shop_event(run)
			var lineup := [
				["otter_towel", Board.Slot.FRONT_LEFT],
				["snore_cotton", Board.Slot.FRONT_RIGHT],
				["hamster_cheek", Board.Slot.BACK_MIDDLE],
				["sparrow_chorus", Board.Slot.BACK_RIGHT],
			]
			for entry in lineup:
				run.debug("add_bench", {"unit_id": str(entry[0]), "star": 1})
			for i in lineup.size():
				run.place_from_bench(0, int(lineup[i][1]))
			run.go_to_lineup()
			run.begin_battle()
			var guard := 0
			while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 300:
				run.step_battle()
				guard += 1
			demo._refresh_phase()
			_free_final_settle_frame(demo)
	if demo._story_beat_toast != null:
		demo._story_beat_toast.clear()
	await _shot("run", screen)
	demo.queue_free()
	await process_frame
