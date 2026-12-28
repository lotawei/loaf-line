extends SceneTree

## 战斗双方羁绊条真渲染抽帧（720×1560，人工过目 / OCR 复核）：
##   strip_zh.png          BATTLE 相位：左敌方 / 右我方 已激活羁绊（图标 + 个数）
##   strip_panel_zh.png    点敌方午睡 chip 后的羁绊面板（含 DetailSideTag / 两档效果 / 携带棋子）
##   strip_en.png          en_US 条
##   strip_panel_en.png    en_US 面板
## 用法：godot --path . -s scripts/capture_battle_synergy.gd -- --out=DIR
## 冻结手段同 scripts/capture_profile.gd：root 720×1560 + content_scale_mode=DISABLED、
## Engine.time_scale=0、SceneTree.paused=true（面板尺寸在暂停下手动校准一次）。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const RUN_DEMO := preload("res://view/run_demo.tscn")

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
	await _capture_pair("zh_CN", "zh")
	await _capture_pair("en_US", "en")
	quit(0)


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _place(run: RunLoop, unit_id: String, slot: int, star: int = 1) -> void:
	run.debug("add_bench", {"unit_id": unit_id, "star": star})
	run.place_from_bench(run.bench_count() - 1, slot)


func _advance_to_round(run: RunLoop, target: int) -> void:
	var guard := 0
	while int(run.snapshot().get("round_index", 0)) < target and guard < 32:
		guard += 1
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			_place(run, "hamster_cheek", Board.Slot.FRONT_LEFT, 3)
		_skip_event(run)
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
			run.go_to_lineup()
		if int(run.snapshot()["phase"]) == RunLoop.Phase.LINEUP:
			run.begin_battle()
		if int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
			run.return_to_shop()


func _battle_demo() -> Control:
	## 固定 seed 推到第 2 回合：我方 午睡 2 档；敌方预定敌阵 午睡 / 毛茸茸 / 天命人 各已激活。
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	_skip_event(run)
	_advance_to_round(run, 2)
	_place(run, "snore_cotton", Board.Slot.BACK_LEFT)
	_place(run, "owl_tilt", Board.Slot.BACK_MIDDLE)
	_skip_event(run)
	run.go_to_lineup()
	run.begin_battle()
	demo._refresh_phase()
	await process_frame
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


func _capture_pair(locale_id: String, suffix: String) -> void:
	I18n.reset()
	I18n.set_locale(locale_id)
	var demo := await _battle_demo()
	var strip: BattleSynergyStrip = demo._battle_synergy
	## 稳态取帧：清掉 2.8s 叙事短条，并把「首次凑成」横幅快进播完（它是临时浮条）。
	if demo._story_beat_toast != null:
		demo._story_beat_toast.clear()
	var bar: SynergyBar = demo._synergy_bar
	var guard := 0
	while bar.is_banner_active() and guard < 20:
		bar._process(SynergyBar.BANNER_HOLD_SEC + 0.1)
		guard += 1
	await _shot(demo, "strip_%s.png" % suffix)
	strip.open_detail(Battle.Side.ENEMY, "nap")
	await process_frame
	await process_frame
	strip._sync_detail_size()
	await _shot(demo, "strip_panel_%s.png" % suffix)
	demo.queue_free()
	await process_frame
	I18n.reset()
