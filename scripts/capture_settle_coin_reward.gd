extends SceneTree

## 结算卡「本局金币 +N · 余额 M」行真渲染抽帧（人工过目 / OCR 复核，与 golden 无关）：
##   settle_coin_zh.png   主线通关结算（带队人 warm_pad_keeper，先存 3 金 → 本局 +9 · 余额 12）
##   settle_coin_en.png   同屏 en_US 文案
## 用法：godot --path . -s scripts/capture_settle_coin_reward.gd -- --out=DIR
## 冻结手段同 scripts/capture_story_settle.gd：root 720×1560、content_scale_mode=DISABLED、
## Engine.time_scale=0、SceneTree.paused=true。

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
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Engine.time_scale = 0.0
	paused = true
	await _capture()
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


func _free_final_settle_frame(demo: Control) -> void:
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE
	demo._hud_bar.finish_heart_decay()


func _ensure_field(run: RunLoop) -> void:
	if run.field_unit_id(Board.Slot.FRONT_LEFT) != "":
		return
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)


func _play_clear(demo: Control) -> void:
	var run: RunLoop = demo._run
	var guard := 0
	while guard < 60:
		guard += 1
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
			break
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			_ensure_field(run)
			run.go_to_lineup()
		elif phase == RunLoop.Phase.LINEUP:
			run.begin_battle()
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		elif phase == RunLoop.Phase.SETTLE:
			run.return_to_shop()


func _capture() -> void:
	GameSave.new().add_coins(3)
	var demo := _new_demo()
	await process_frame
	_play_clear(demo)
	demo._refresh_phase()
	_free_final_settle_frame(demo)
	await _shot(demo, "settle_coin_zh.png")
	I18n.set_locale("en_US")
	demo._refresh_phase()
	_free_final_settle_frame(demo)
	await _shot(demo, "settle_coin_en.png")
	I18n.reset()
	demo.queue_free()
	await process_frame
