extends SceneTree

## 战斗回放录屏：固定 seed，自动进战斗，按拍跑完整场（一回合），Movie Maker 录制。
## 用法（配合 Godot Movie Maker，PNG 序列 → ffmpeg 压 mp4）：
##   godot --path . --fixed-fps 60 --resolution 720x1560 \
##       --write-movie /tmp/loaf-movie/frame.png -s scripts/visual_battle_movie.gd \
##       -- --seed=7 --markers=/tmp/loaf-movie/markers.json
## 可选 --max-frames=N 防跑飞（默认 3600 = 60s@60fps）；--hold-sec=1.0 结束后停留。
## 输出 markers.json：{fps, total_frames, beats:[{frame, events:[...]}]}，供抽帧拼图定位
## 「起手 / 命中 / 顿帧 / 回弹」时序。frame 为本脚本的帧计数，相对录制起点偏移由
## 驱动脚本用 movie 总帧数 - total_frames 校准。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")
const FPS := 60

var _seed := 7
var _markers_path := ""
var _max_frames := 3600
var _hold_sec := 1.0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = int(arg.substr("--seed=".length()))
		elif arg.begins_with("--markers="):
			_markers_path = arg.substr("--markers=".length())
		elif arg.begins_with("--max-frames="):
			_max_frames = int(arg.substr("--max-frames=".length()))
		elif arg.begins_with("--hold-sec="):
			_hold_sec = float(arg.substr("--hold-sec=".length()))
	CaptureWindow.configure(root, Vector2i(720, 1560))
	## 工程里 window_width_override=360 会把 --resolution 吃掉，Movie Maker 按窗口尺寸写帧；
	## 显式把窗口设成 720×1560，录出来的帧才是设计分辨率。
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(720, 1560))
	Engine.time_scale = 1.0
	var demo: Control = RUN_DEMO_SCENE.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	## 固定 seed：从头开一趟，避免吃 _ready 里的默认种子。
	run.start_run(_seed)
	demo._refresh_phase()
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	## 这套阵容每拍基本都有 plain basic_attack（无技能混拍），
	## 录出来最容易读出「冲刺 → 命中 → 白闪 → 数字」的时序。
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()

	var frame := 0
	var seen_events := 0
	var beats: Array = []
	var hold_frames := int(ceil(_hold_sec * FPS))
	var end_frame := -1
	while frame < _max_frames:
		await process_frame
		frame += 1
		var battle: Battle = run.battle()
		if battle == null:
			continue
		var evs: Array = battle.events()
		if evs.size() > seen_events:
			var added: Array = []
			for i in range(seen_events, evs.size()):
				var ev: Dictionary = evs[i]
				var brief := {"type": str(ev.get("type", ""))}
				for key in [
					"side", "slot", "target_side", "target_slot", "amount", "value", "unit_id"
				]:
					if ev.has(key):
						brief[key] = ev[key]
				added.append(brief)
			beats.append({"frame": frame, "events": added})
			seen_events = evs.size()
		if end_frame < 0 and int(run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
			end_frame = frame
		if end_frame >= 0 and frame >= end_frame + hold_frames:
			break
	_write_markers(beats, frame, end_frame)
	print("movie_script_done frames=", frame, " beats=", beats.size(), " end_frame=", end_frame)
	demo.queue_free()
	quit(0)


func _write_markers(beats: Array, total_frames: int, end_frame: int) -> void:
	if _markers_path == "":
		return
	DirAccess.make_dir_recursive_absolute(_markers_path.get_base_dir())
	var data := {
		"fps": FPS,
		"seed": _seed,
		"total_frames": total_frames,
		"end_frame": end_frame,
		"beats": beats,
	}
	var f := FileAccess.open(_markers_path, FileAccess.WRITE)
	if f == null:
		push_error("markers 写不了: %s" % _markers_path)
		return
	f.store_string(JSON.stringify(data, "  "))
	f.close()
