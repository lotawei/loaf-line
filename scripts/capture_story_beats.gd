extends SceneTree

## 局中叙事节拍真渲染抽帧（人工过目 / OCR 复核，与 golden 无关）：
##   shop_round1.png        第 1 回合开始短条（压羁绊条下沿）
##   shop_star3.png         合出 3★ 的短条（{name} 已替换）
##   shop_match_point.png   差一胜通关的赛点短条
##   settle_streak.png      2 连败进入结算时的短条（非商店定位）
## 用法：
##   godot --path . -s scripts/capture_story_beats.gd -- --out=/Users/work/loaf-line-artifacts/story-beats
## 冻结手段同 scripts/visual_capture.gd：root 720×1560、Engine.time_scale=0、SceneTree.paused=true。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const LEADER_ID := "bath_lifeguard"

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
	await _capture_round1("shop_round1.png")
	await _capture_star3("shop_star3.png")
	await _capture_match_point("shop_match_point.png")
	await _capture_streak("settle_streak.png")
	quit(0)


func _new_demo() -> Control:
	var demo: Control = RUN_DEMO.instantiate()
	demo.pending_leader_id = LEADER_ID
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


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _ensure_field(run: RunLoop) -> void:
	if run.field_unit_id(0) != "":
		return
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) == "":
			run.place_from_bench(0, slot)
			return


func _finish_round(demo: Control, won: bool) -> void:
	var run: RunLoop = demo._run
	_skip_event(run)
	_ensure_field(run)
	run.go_to_lineup()
	run.begin_battle()
	run.debug("finish_battle", {"won": won})


func _capture_round1(file_name: String) -> void:
	var demo := _new_demo()
	await process_frame
	await _shot(demo, file_name)
	demo.queue_free()
	await process_frame


func _capture_star3(file_name: String) -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	demo._story_beat_toast.clear()
	_skip_event(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	demo._refresh_phase()
	await _shot(demo, file_name)
	demo.queue_free()
	await process_frame


func _capture_match_point(file_name: String) -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	demo._story_beat_toast.clear()
	for _round in 4:
		_finish_round(demo, true)
		run.return_to_shop()
		demo._refresh_phase()
		demo._story_beat_toast.clear()
	## 第 5 场拿下后 wins = 5 = cap-1；回商店刷新时入队 round_open:final 与 match_point
	_finish_round(demo, true)
	run.return_to_shop()
	demo._refresh_phase()
	var guard := 0
	while (
		demo._story_beat_toast.is_active()
		and demo._story_beat_toast.current_key() != "match_point"
		and guard < 4
	):
		demo._story_beat_toast.skip_current()
		guard += 1
	await _shot(demo, file_name)
	demo.queue_free()
	await process_frame


func _capture_streak(file_name: String) -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	demo._story_beat_toast.clear()
	_finish_round(demo, false)
	demo._refresh_phase()
	run.return_to_shop()
	demo._refresh_phase()
	demo._story_beat_toast.clear()
	_finish_round(demo, false)
	demo._refresh_phase()
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE
	demo._hud_bar.finish_heart_decay()
	await _shot(demo, file_name)
	demo.queue_free()
	await process_frame
