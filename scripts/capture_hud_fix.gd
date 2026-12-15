extends SceneTree

## 真渲染截屏：第 1/2/3 回合布阵页 + 战斗页（验证棋盘固定尺度 / HUD 图标化 / 森林接缝）。
## 用法："$GODOT_BIN" --path . -s scripts/capture_hud_fix.gd -- --out=DIR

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
	root.size = Vector2i(720, 1560)
	Engine.time_scale = 0.0
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	_skip_event(run)
	var ids := [
		"otter_towel",
		"corgi_wiggle",
		"hamster_cheek",
		"snore_cotton",
		"sparrow_chorus",
		"corgi_wiggle"
	]
	for i in ids.size():
		run.debug("add_bench", {"unit_id": ids[i], "star": 1 + (i % 2)})
	run.auto_place_best()
	run.go_to_lineup()
	demo._refresh_phase()
	await _shot(demo, "round1_lineup.png")
	for round_idx in [2, 3]:
		await _fight_and_lose(demo, run, round_idx)
		demo._refresh_phase()
		await _shot(demo, "round%d_lineup.png" % round_idx)
	run.begin_battle()
	demo._refresh_phase()
	await _shot(demo, "battle.png")
	demo.queue_free()
	await process_frame
	quit(0)


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _fight_and_lose(demo: Control, run: RunLoop, round_idx: int) -> void:
	run.begin_battle()
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._refresh_phase()
	await process_frame
	for slot in Board.SLOT_COUNT:
		var c: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, slot)
		if c != null:
			c.mark_fainted()
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	demo._on_settle_pressed()
	await process_frame
	_skip_event(run)
	run.go_to_lineup()
	print("round %d notice=%s" % [round_idx, str(demo._lineup_notice.visible)])


func _shot(demo: Control, name: String) -> void:
	for _i in 6:
		await process_frame
	var img: Image = demo.get_viewport().get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	var path := "%s/%s" % [_out_dir, name]
	img.save_png(path)
	print("saved ", path)
