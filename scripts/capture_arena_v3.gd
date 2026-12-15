extends SceneTree

## 真渲染截屏：固定逻辑画布 / 动态草墩验收（720×1560 与 1170×2532，回合 1/2/3 + 战斗相位）。
## 用法：godot --path . -s scripts/capture_arena_v3.gd -- --out=DIR

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]

var _out := "/Users/work/loaf-line-artifacts/arena-v3"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out)
	Engine.time_scale = 0.0
	for res in [Vector2i(720, 1560), Vector2i(1170, 2532)]:
		await _capture_res(res)
	quit(0)


func _capture_res(res: Vector2i) -> void:
	var tag := "%dx%d" % [res.x, res.y]
	await _capture_rounds(res, tag)
	await _capture_battle(res, tag)
	await _capture_shop(res, tag)


func _new_demo(res: Vector2i) -> Array:
	var sv := SubViewport.new()
	sv.size = res
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.handle_input_locally = true
	root.add_child(sv)
	var demo: Control = RUN_DEMO.instantiate()
	sv.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	return [sv, demo]


func _place_units(demo: Control, count: int) -> void:
	var run: RunLoop = demo._run
	for i in count:
		run.debug("add_bench", {"unit_id": UNITS[i % UNITS.size()], "star": 1 + (i % 2)})
	run.auto_place_best()
	run.go_to_lineup()
	demo._refresh_phase()


func _lose_round(demo: Control) -> void:
	var run: RunLoop = demo._run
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
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.go_to_lineup()
	demo._refresh_phase()


func _shot(sv: SubViewport, name: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = sv.get_texture().get_image()
	var path := "%s/%s.png" % [_out, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _capture_rounds(res: Vector2i, tag: String) -> void:
	var a := await _new_demo(res)
	var sv: SubViewport = a[0]
	var demo: Control = a[1]
	_place_units(demo, 5)
	await _shot(sv, "%s_round1_lineup" % tag)
	await _lose_round(demo)
	await _shot(sv, "%s_round2_lineup" % tag)
	await _lose_round(demo)
	await _shot(sv, "%s_round3_lineup" % tag)
	demo.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame


func _capture_battle(res: Vector2i, tag: String) -> void:
	var a := await _new_demo(res)
	var sv: SubViewport = a[0]
	var demo: Control = a[1]
	_place_units(demo, 5)
	var run: RunLoop = demo._run
	run.begin_battle()
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._refresh_phase()
	demo._playing = false
	await _shot(sv, "%s_battle" % tag)
	demo.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame


func _capture_shop(res: Vector2i, tag: String) -> void:
	var a := await _new_demo(res)
	var sv: SubViewport = a[0]
	var demo: Control = a[1]
	demo._refresh_phase()
	await _shot(sv, "%s_shop" % tag)
	demo.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame
