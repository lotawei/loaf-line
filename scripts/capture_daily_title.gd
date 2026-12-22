extends SceneTree

## 每日挑战标题入口真渲染抽帧（人工过目 / OCR 复核用，与 golden 无关）：
##   daily_title_fresh.png  新存档：标题页「今日挑战 · 12-21」（无今日最佳）
##   daily_title_best.png   有今日最佳：标题页「今日挑战 · 12-21 · 今日最佳 通关」
## 走真实 app_shell（与 golden 同一实现）。
## 用法：godot --path . -s scripts/capture_daily_title.gd -- --out=DIR

const CaptureWindow := preload("res://scripts/capture_window.gd")
const APP_SHELL := preload("res://view/app_shell.tscn")

var _out_dir := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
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
	SaveStore.set_shared(MemorySaveStore.new())
	await _capture("daily_title_fresh.png")
	GameSave.new().record_daily_result(
		DailyChallenge.today_date_key(),
		DailyChallenge.make_record(
			{
				"cleared": true,
				"wins": 6,
				"rounds": 6,
				"stars": 4,
				"hearts": 2,
				"leader": "park_ranger",
			}
		)
	)
	await _capture("daily_title_best.png")
	quit(0)


func _capture(file_name: String) -> void:
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	for _i in 8:
		await process_frame
	var img: Image = root.get_texture().get_image()
	var path := "%s/%s" % [_out_dir, file_name]
	print("saved ", path, " err=", img.save_png(path), " size=", img.get_width(), "x", img.get_height())
	shell.queue_free()
	await process_frame
