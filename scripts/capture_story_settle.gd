extends SceneTree

## 叙事层真渲染截图（人工过目用，与 golden 无关）：
##   win.png            整趟通关（RUN_CLEAR）：结局主副句 + 这一站学会了 + 感悟卡 + 羁绊彩蛋
##   lose.png           冒险失败（RUN_OVER）：同上，失败版
##   event_flavor.png   商店事件接受后的 flavor toast（集体午睡铃）
##   settle_line.png    中途结算（SETTLE）：本场代表棋子的「赛后一句」
## 用法：
##   godot --path . -s scripts/capture_story_settle.gd -- --out=/Users/work/loaf-line-artifacts/story-settle
## 冻结手段同 scripts/visual_capture.gd：root 720×1560、Engine.time_scale=0、SceneTree.paused=true。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const LEADER_ID := "warm_pad_keeper"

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
	Engine.time_scale = 0.0
	paused = true
	await _capture_ending(true, "win.png")
	await _capture_ending(false, "lose.png")
	await _capture_event_flavor("event_flavor.png")
	await _capture_settle_line("settle_line.png")
	quit(0)


func _new_demo(leader_id: String = "") -> Control:
	var demo: Control = RUN_DEMO.instantiate()
	demo.pending_leader_id = leader_id
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	return demo


func _shot(control: Control, file_name: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % file_name)
		return
	var path := "%s/%s" % [_out_dir, file_name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _free_final_settle_frame(demo: Control) -> void:
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE
	demo._hud_bar.finish_heart_decay()


func _place_all_bench(run: RunLoop) -> void:
	var guard := 0
	while run.bench_count() > 0 and guard < 12:
		guard += 1
		var piece: Dictionary = run.bench_piece(0)
		if str(piece.get("unit_id", "")) == "":
			break
		var slot := -1
		for s in Board.SLOT_COUNT:
			if run.field_unit_id(s) == "":
				slot = s
				break
		if slot < 0:
			break
		run.place_from_bench(0, slot)


func _capture_ending(won: bool, file_name: String) -> void:
	var demo := _new_demo(LEADER_ID)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for unit_id in ["owl_tilt", "fox_envy", "snore_cotton", "capybara_drift"]:
		run.debug("add_bench", {"unit_id": unit_id, "star": 1})
	_place_all_bench(run)
	for _i in 48:
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
			break
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			run.go_to_lineup()
		elif phase == RunLoop.Phase.LINEUP:
			run.begin_battle()
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": won})
		elif phase == RunLoop.Phase.SETTLE:
			run.return_to_shop()
	demo._refresh_phase()
	_free_final_settle_frame(demo)
	await _shot(demo, file_name)
	demo.queue_free()
	await process_frame


func _capture_event_flavor(file_name: String) -> void:
	var demo := _new_demo(LEADER_ID)
	await process_frame
	var run: RunLoop = demo._run
	run.debug("force_shop_event", {"id": "nap_bell"})
	demo._refresh_phase()
	demo._on_accept_event()
	await _shot(demo, file_name)
	demo.queue_free()
	await process_frame


func _capture_settle_line(file_name: String) -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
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
	await _shot(demo, file_name)
	demo.queue_free()
	await process_frame
