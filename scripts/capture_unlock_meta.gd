extends SceneTree

## 局外解锁（图鉴「手记」+ 结算解锁短条）真渲染抽帧（人工过目 / OCR 复核，与 golden 无关）：
##   journal_locked.png    新存档：手记 0/5，全部锁定卡带「未解锁 · 还差 N 次…」进度提示
##   journal_unlocked.png  通关 3 + 失败 3：手记 3/5，已解锁卡有立绘 + 标题 + 彩蛋正文
##   settle_unlock_toast.png 首次通关（RUN_CLEAR）结算相位上方的「新解锁」短条
## 用法：
##   godot --path . -s scripts/capture_unlock_meta.gd -- --out=/Users/work/loaf-line-artifacts/unlock-meta
## 冻结手段同 scripts/visual_capture.gd：root 720×1560、Engine.time_scale=0、SceneTree.paused=true。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const COLLECTION_SCENE := preload("res://view/collection.tscn")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const LEADER_ID := "bath_lifeguard"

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
	await _capture_journal("journal_locked.png", {})
	await _capture_toast("settle_unlock_toast.png")
	await _capture_journal("journal_unlocked.png", {"runs_cleared": 3, "runs_lost": 3})
	quit(0)


func _capture_journal(file_name: String, meta: Dictionary) -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	if not meta.is_empty():
		GameSave.new().save_meta(meta)
	var page: Control = COLLECTION_SCENE.instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await process_frame
	await process_frame
	var tab := page.find_child("BtnTab_journal", true, false) as Button
	if tab == null:
		push_error("collection: 缺 BtnTab_journal")
		page.queue_free()
		return
	tab.pressed.emit()
	for _i in 4:
		await process_frame
	await _shot(file_name)
	page.queue_free()
	await process_frame


func _capture_toast(file_name: String) -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	var demo: Control = RUN_DEMO.instantiate()
	demo.pending_leader_id = LEADER_ID
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	demo._story_beat_toast.clear()
	var run: RunLoop = demo._run
	var guard := 0
	while int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR:
		guard += 1
		if guard > 64:
			push_error("run did not reach RUN_CLEAR within 64 transitions")
			demo.queue_free()
			return
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			run.go_to_lineup()
		elif phase == RunLoop.Phase.LINEUP:
			run.begin_battle()
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		elif phase == RunLoop.Phase.SETTLE:
			run.return_to_shop()
	demo._refresh_phase()
	if not demo._story_beat_toast.is_active():
		push_error("解锁短条未出现")
		demo.queue_free()
		return
	for _i in 4:
		await process_frame
	await _shot(file_name)
	demo.queue_free()
	await process_frame


func _shot(file_name: String) -> void:
	for _i in 6:
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % file_name)
		return
	var path := "%s/%s" % [_out_dir, file_name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())
