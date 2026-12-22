extends SceneTree

## 羁绊顶条视觉验收截图（真渲染 720×1560）：
##   1) 4 条 = 2 已激活 + 2 差 1（商店 / 布阵）
##   2) 7 条 = 溢出出现可点「+3」
##   3) 点「+3」展开全部羁绊
##   4) 详情弹窗：已激活 / 差 1 的「当前队伍」横条
## 用法：godot --path . -s scripts/capture_synergy_bar.gd -- --out=DIR

const CaptureWindow := preload("res://scripts/capture_window.gd")
const RUN_DEMO := preload("res://view/run_demo.tscn")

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
	Engine.time_scale = 0.0
	await _capture_four()
	await _capture_overflow()
	await _capture_detail(true)
	await _capture_detail(false)
	await _capture_lineup()
	quit(0)


func _new_demo() -> Control:
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	return demo


func _place(demo: Control, unit_id: String, slot: int) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": unit_id, "star": 1})
	run.place_from_bench(run.bench_count() - 1, slot)


func _drain_banner(bar: SynergyBar) -> void:
	var guard := 0
	while bar.is_banner_active() and guard < 20:
		bar._process(SynergyBar.BANNER_HOLD_SEC + 0.1)
		guard += 1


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


func _four_entries(demo: Control) -> void:
	## 老油条 2 / 午睡俱乐部 2 已激活；爱凑热闹 1/2、天命人 1/2 差 1。
	_place(demo, "owl_tilt", Board.Slot.FRONT_LEFT)
	_place(demo, "fox_envy", Board.Slot.FRONT_RIGHT)
	_place(demo, "capybara_drift", Board.Slot.BACK_LEFT)
	demo._refresh_phase()
	_drain_banner(demo._synergy_bar as SynergyBar)


func _capture_four() -> void:
	var demo := _new_demo()
	await process_frame
	_four_entries(demo)
	await _shot(demo, "07-bar-2active-2near-shop.png")
	demo.queue_free()
	await process_frame


func _capture_lineup() -> void:
	var demo := _new_demo()
	await process_frame
	_four_entries(demo)
	demo._run.go_to_lineup()
	demo._refresh_phase()
	_drain_banner(demo._synergy_bar as SynergyBar)
	await _shot(demo, "12-bar-2active-2near-lineup.png")
	demo.queue_free()
	await process_frame


func _seven_entries(demo: Control) -> void:
	_four_entries(demo)
	_place(demo, "otter_towel", Board.Slot.BACK_MIDDLE)
	_place(demo, "shiba_sigh", Board.Slot.BACK_RIGHT)
	demo._refresh_phase()
	_drain_banner(demo._synergy_bar as SynergyBar)


func _capture_overflow() -> void:
	var demo := _new_demo()
	await process_frame
	_seven_entries(demo)
	await _shot(demo, "08-bar-overflow-more-shop.png")
	(demo._synergy_bar as SynergyBar).open_all()
	await _shot(demo, "09-bar-all-expanded-shop.png")
	demo.queue_free()
	await process_frame


func _capture_detail(active: bool) -> void:
	var demo := _new_demo()
	await process_frame
	_four_entries(demo)
	(demo._synergy_bar as SynergyBar).open_detail("laoyoutiao" if active else "lively")
	await _shot(demo, "10-bar-detail-active-shop.png" if active else "11-bar-detail-near-shop.png")
	demo.queue_free()
	await process_frame
