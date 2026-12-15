extends SceneTree

## 战后「脑袋被切」截图：真打一场（含普攻冲刺）→ 结算 → 回商店（auto_place）→ 回布阵，
## 每个相位拍整屏 + 放大 3× 的后排三格局部（左右负鼠 + 中间柯基，复刻真机截图）。
## 用法：godot --path . -s scripts/capture_head_clip.gd -- --out=DIR --tag=before

const RUN_DEMO := preload("res://view/run_demo.tscn")
## 后排三格：左右两只负鼠（躺姿画风）+ 中间柯基；前排再放两只，保证双方都有攻击
const BACK_UNITS := ["possum_flop", "corgi_wiggle", "possum_flop"]
const BACK_SLOTS := [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]
const FRONT_UNITS := ["hamster_cheek", "otter_towel"]
const FRONT_SLOTS := [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]

var _out := "/Users/work/loaf-line-artifacts/head-clip"
var _tag := "before"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr("--out=".length())
		elif arg.begins_with("--tag="):
			_tag = arg.substr("--tag=".length())
	DirAccess.make_dir_recursive_absolute(_out)
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1560)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	await process_frame
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for i in FRONT_UNITS.size():
		run.debug("add_bench", {"unit_id": FRONT_UNITS[i], "star": 1})
		run.place_from_bench(run.bench_count() - 1, int(FRONT_SLOTS[i]))
	for i in BACK_UNITS.size():
		run.debug("add_bench", {"unit_id": BACK_UNITS[i], "star": 1})
		run.place_from_bench(run.bench_count() - 1, int(BACK_SLOTS[i]))
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	## 真推进：让普攻/受击/阵亡真实发生（AttackLunge 在这些拍里改过卡片的 clip_contents）
	for _i in 4:
		if run.battle() == null or run.battle().is_finished():
			break
		demo._playback.step_once()
		await process_frame
	## 保底：让中间后排那只（真机被切头的那只）一定普攻过，且冲刺播完 settle
	(
		demo
		. _present_event(
			{
				"type": "basic_attack",
				"side": Battle.Side.PLAYER,
				"slot": int(Board.Slot.BACK_MIDDLE),
				"target_side": Battle.Side.ENEMY,
				"target_slot": 0,
			}
		)
	)
	await create_timer(0.9).timeout
	if run.battle() != null and not run.battle().is_finished():
		run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	await process_frame
	RunEndChrome.handle_settle_pressed(demo)
	await process_frame
	await process_frame
	Engine.time_scale = 0.0
	await _shot(sv, demo, "shop")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.go_to_lineup()
	demo._refresh_phase()
	await _shot(sv, demo, "lineup")
	quit(0)


func _shot(sv: SubViewport, demo: Control, phase_name: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = sv.get_texture().get_image()
	var path := "%s/%s_%s.png" % [_out, _tag, phase_name]
	img.save_png(path)
	print("saved ", path, " size=", img.get_width(), "x", img.get_height())
	## 放大图：后排三格在 stage 上的 y 区间（stage 顶 351 / 紧凑 106，各相位不同）
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var compact := phase_name == "shop"
	var top := 900.0 if not compact else 530.0
	var bottom := 1070.0 if not compact else 650.0
	if stage != null:
		top = stage.global_position.y + stage.size.y * 0.70
		bottom = stage.global_position.y + stage.size.y * 0.89
	var region := Rect2i(60, int(top), 600, int(bottom - top))
	var crop := img.get_region(region)
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	var zoom_path := "%s/%s_%s_zoom.png" % [_out, _tag, phase_name]
	crop.save_png(zoom_path)
	print("saved ", zoom_path, " region=", region)
