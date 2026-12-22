extends SceneTree

## 真渲染截屏：商店 / 布阵 / 战斗 / 结算四屏，供重构前后逐像素比对。
## 用法：
##   "$GODOT_BIN" --path . -s scripts/capture_run_demo_phases.gd -- --out=DIR --prefix=before
## 时间轴冻结（Engine.time_scale = 0）：待机帧停在 0 帧，两次跑出来必须一模一样，
## 否则像素比对就是在比动画相位，不是在比重构前后的界面。

const CaptureWindow := preload("res://scripts/capture_window.gd")
var _out_dir := ""
var _prefix := "shot"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
		elif arg.begins_with("--prefix="):
			_prefix = arg.substr("--prefix=".length())
	if _out_dir == "":
		push_error("缺少 --out=DIR")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	Engine.time_scale = 0.0
	await _capture_shop()
	await _capture_lineup()
	await _capture_battle()
	await _capture_settle()
	quit(0)


func _new_demo() -> Control:
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	return demo


func _free_final_settle_frame(demo: Control) -> void:
	## 结算卡有弹入 tween（真实时间推进，不吃 time_scale）。截图前统一按「已播完」的终值定格，
	## 否则每次跑到的中间帧不同，像素比对就噪声了。
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE


func _shot(control: Control, name: String) -> void:
	for _i in 6:
		await process_frame
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	var path := "%s/%s_%s" % [_out_dir, _prefix, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _capture_shop() -> void:
	var demo := _new_demo()
	await process_frame
	demo._refresh_phase()
	await _shot(demo, "1_shop.png")
	demo.queue_free()
	await process_frame


func _capture_lineup() -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.go_to_lineup()
	demo._refresh_phase()
	await _shot(demo, "2_lineup.png")
	demo.queue_free()
	await process_frame


func _capture_battle() -> void:
	var demo := _new_demo()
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
	await _shot(demo, "3_battle.png")
	demo.queue_free()
	await process_frame


func _capture_settle() -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.go_to_lineup()
	run.begin_battle()
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	_free_final_settle_frame(demo)
	await _shot(demo, "4_settle.png")
	demo.queue_free()
	await process_frame
