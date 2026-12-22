extends SceneTree

## 技能说明验收截图：商店「?」仓鼠、上阵选中水獭、战斗只读水獭。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const OUT := "/Users/work/loaf-line-artifacts/skill-info"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	await _shot_shop_hamster()
	await _shot_lineup_otter()
	await _shot_battle_otter()
	quit(0)


func _shot(control: Control, name: String) -> void:
	for _i in 10:
		await process_frame
	var tex: ViewportTexture = control.get_viewport().get_texture()
	var img: Image = tex.get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	var path := "%s/%s.png" % [OUT, name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _demo() -> Control:
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _ensure_offer(demo: Control, unit_id: String) -> int:
	var run: RunLoop = demo._run
	var offers: Array = run.shop_offers()
	for i in offers.size():
		var o: Dictionary = offers[i]
		if str(o.get("unit_id", "")) == unit_id and not bool(o.get("sold", false)):
			return i
	run._shop[0] = {
		"unit_id": unit_id,
		"item_id": "",
		"name": str(demo._catalog.get_unit(unit_id).get("name", unit_id)),
		"price": 1,
		"sold": false,
		"frozen": false,
	}
	demo._refresh_phase()
	return 0


func _live_shop(demo: Control) -> Array:
	var out: Array = []
	for c in demo._shop_row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _shot_shop_hamster() -> void:
	var demo := await _demo()
	var idx := _ensure_offer(demo, "hamster_cheek")
	await process_frame
	var chip: Button = (_live_shop(demo)[idx] as Button).get_node("InfoChip")
	chip.pressed.emit()
	await _shot(demo, "skill-info-01-shop-hamster")
	demo.queue_free()
	await process_frame


func _shot_lineup_otter() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	assert(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})))
	assert(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert(run.go_to_lineup())
	demo._refresh_phase()
	await process_frame
	demo._on_board_slot_long_press(true, Board.Slot.FRONT_LEFT)
	await _shot(demo, "skill-info-02-lineup-otter")
	demo.queue_free()
	await process_frame


func _shot_battle_otter() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	assert(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert(run.go_to_lineup())
	assert(run.begin_battle())
	demo._playing = false  ## 停住以便截图
	demo._refresh_phase()
	await process_frame
	demo._on_board_slot_long_press(true, Board.Slot.FRONT_LEFT)
	await _shot(demo, "skill-info-03-battle-otter")
	demo.queue_free()
	await process_frame
