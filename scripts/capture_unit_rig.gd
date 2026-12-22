extends SceneTree

## 实机抽帧：分件签名动作 4 只样板 × 五态关键时间点（真渲染 run_demo 战斗画面裁切）。
## 用法：godot --path . -s scripts/capture_unit_rig.gd -- --out=DIR
## 默认输出到 /Users/work/loaf-line-artifacts/motion-rig/（裁切 1:1 实机像素，含 bleed 余量 20px）。
## 时间轴手动冻结在指定 ms（不用 SceneTree.paused，因为 rig.advance 在 paused 时按契约不推进）。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const OUT_DEFAULT := "/Users/work/loaf-line-artifacts/motion-rig"
const CROP_MARGIN := 20.0

var _out_dir := OUT_DEFAULT


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	var lineup := [
		["otter_towel", Board.Slot.FRONT_LEFT],
		["corgi_wiggle", Board.Slot.FRONT_RIGHT],
		["snore_cotton", Board.Slot.BACK_LEFT],
		["whale_float", Board.Slot.BACK_MIDDLE],
	]
	for entry in lineup:
		run.debug("add_bench", {"unit_id": str(entry[0]), "star": 2})
	for i in lineup.size():
		run.place_from_bench(0, int(lineup[i][1]))
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	await process_frame
	demo._playing = false
	demo.set_process(false)
	await _save_full(demo, "battle_rest.png")
	var shots := [
		[
			"otter_towel",
			Board.Slot.FRONT_LEFT,
			[
				["idle", 650],
				["attack", 170],
				["skill", 280],
				["skill", 400],
				["skill", 520],
				["hit", 70],
				["faint", 520]
			],
		],
		[
			"corgi_wiggle",
			Board.Slot.FRONT_RIGHT,
			[
				["idle", 150],
				["idle", 450],
				["attack", 160],
				["skill", 220],
				["hit", 60],
				["faint", 560]
			],
		],
		[
			"snore_cotton",
			Board.Slot.BACK_LEFT,
			[
				["idle", 1500],
				["attack", 250],
				["skill", 340],
				["skill", 460],
				["skill", 560],
				["hit", 70],
				["faint", 680]
			],
		],
		[
			"whale_float",
			Board.Slot.BACK_MIDDLE,
			[
				["idle", 1800],
				["attack", 170],
				["attack", 300],
				["attack", 400],
				["skill", 420],
				["hit", 70],
				["faint", 760]
			],
		],
	]
	var all_slots: Array = []
	for spec in shots:
		var panel: PanelContainer = demo._player_slots[int(spec[1])]
		var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
		all_slots.append({"unit": str(spec[0]), "sprite": sprite, "rig": UnitRig.of(sprite)})
	for entry in all_slots:
		var rig: UnitRig = entry["rig"]
		if rig != null:
			rig.reset()
			rig.set_speed(1.0)
	await process_frame
	for spec in shots:
		var unit_id := str(spec[0])
		var panel: PanelContainer = demo._player_slots[int(spec[1])]
		var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
		var rig := UnitRig.of(sprite)
		if rig == null:
			push_error("缺 rig: %s" % unit_id)
			continue
		for shot in spec[2]:
			var state_name := str(shot[0])
			var t_ms := float(shot[1])
			rig.play(StringName(state_name), true)
			rig.advance(t_ms)
			await process_frame
			await process_frame
			var img: Image = demo.get_viewport().get_texture().get_image()
			var crop := _crop_around(img, sprite)
			if crop == null:
				continue
			var path := "%s/%s_%s_%04dms.png" % [_out_dir, unit_id, state_name, int(t_ms)]
			var err := crop.save_png(path)
			print("saved ", path, " err=", err, " size=", crop.get_width(), "x", crop.get_height())
	demo.queue_free()
	await process_frame
	quit(0)


func _save_full(demo: Control, name: String) -> void:
	await process_frame
	await process_frame
	var img: Image = demo.get_viewport().get_texture().get_image()
	if img == null:
		return
	var path := "%s/%s" % [_out_dir, name]
	img.save_png(path)
	print("saved ", path, " size=", img.get_width(), "x", img.get_height())


func _crop_around(img: Image, sprite: Control) -> Image:
	var xf := sprite.get_global_transform_with_canvas()
	var r := Rect2(xf * Vector2.ZERO, Vector2.ZERO)
	for corner in [Vector2(sprite.size.x, 0.0), sprite.size, Vector2(0.0, sprite.size.y)]:
		r = r.expand(xf * (corner as Vector2))
	var box := Rect2i(
		int(floor(r.position.x - CROP_MARGIN)),
		int(floor(r.position.y - CROP_MARGIN)),
		int(ceil(r.size.x + CROP_MARGIN * 2.0)),
		int(ceil(r.size.y + CROP_MARGIN * 2.0))
	)
	box = box.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if box.size.x <= 0 or box.size.y <= 0:
		return null
	return img.get_region(box)
