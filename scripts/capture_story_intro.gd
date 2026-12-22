extends SceneTree

## 开场剧情浮层真渲染截图（人工过目用，与 golden 无关）：
##   <leader>_line1.png / <leader>_line2.png   三位带队人各自开场第 1 / 2 句
##   after_finish_shop.png                     「出发」后浮层摘除、露出第一回合商店
## 走真实 app_shell 路径：_on_leader_depart(leader_id) → 选关(_on_stage_depart("stage_1")) → 进入 run_demo + 弹 StoryOverlay。
## 用法：
##   godot --path . -s scripts/capture_story_intro.gd -- --out=/Users/work/loaf-line-artifacts/story-intro
## 冻结手段同 scripts/visual_capture.gd：root 720×1560、Engine.time_scale=0、SceneTree.paused=true。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const APP_SHELL := preload("res://view/app_shell.tscn")
const LEADERS := ["warm_pad_keeper", "park_ranger", "bath_lifeguard"]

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
	for leader_id in LEADERS:
		await _capture_leader(str(leader_id))
	quit(0)


func _capture_leader(leader_id: String) -> void:
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	shell._on_leader_depart(leader_id)
	await process_frame
	shell._on_stage_depart("stage_1")
	await process_frame
	await process_frame
	var overlay: StoryOverlay = shell._story_overlay
	if overlay == null:
		push_error("开场浮层未出现：%s" % leader_id)
		shell.queue_free()
		await process_frame
		return
	await _shot(shell, "%s_line1.png" % leader_id)
	overlay.advance()
	await process_frame
	await _shot(shell, "%s_line2.png" % leader_id)
	overlay.advance()
	await process_frame
	await process_frame
	if leader_id == "warm_pad_keeper":
		await _shot(shell, "after_finish_shop.png")
	shell.queue_free()
	await process_frame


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
