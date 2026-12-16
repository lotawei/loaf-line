extends SceneTree

## 真渲染截屏：结算弹窗「本场之最」胜利 / 失败两屏（720×1560）。
## 用法：godot --path . -s scripts/capture_battle_awards.gd -- --out=DIR
## 全局暂停冻结动画相位（与 scripts/visual_capture.gd 同一套），保证两次跑出来一致。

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
	root.size = Vector2i(720, 1560)
	Engine.time_scale = 0.0
	paused = true
	await _capture("victory", true)
	await _capture("defeat", false)
	quit(0)


func _new_demo() -> Control:
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	return demo


func _free_final_settle_frame(demo: Control) -> void:
	for tw in get_processed_tweens():
		tw.kill()
	var card: Control = demo._settle_card
	card.scale = Vector2.ONE
	card.modulate = Color(1, 1, 1, 1)
	var title: Control = demo._settle_title
	title.scale = Vector2.ONE
	demo._hud_bar.finish_heart_decay()


func _setup_lineup(run: RunLoop) -> void:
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


func _capture(name: String, victory: bool) -> void:
	var demo := _new_demo()
	await process_frame
	var run: RunLoop = demo._run
	_setup_lineup(run)
	if victory:
		var guard := 0
		while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 300:
			run.step_battle()
			guard += 1
	else:
		## 失败结算：打到第 6 拍（已有伤害 / 治疗 / 铁壁数据）后放弃本场，掉 1 心落败。
		for _i in 6:
			if int(run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
				break
			run.step_battle()
		if int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
			run.forfeit_battle()
	demo._refresh_phase()
	_free_final_settle_frame(demo)
	for _i in 8:
		await process_frame
	var img: Image = demo.get_viewport().get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	var path := "%s/%s.png" % [_out_dir, name]
	print(
		"saved ",
		path,
		" err=",
		img.save_png(path),
		" size=",
		img.get_width(),
		"x",
		img.get_height()
	)
	demo.queue_free()
	await process_frame
