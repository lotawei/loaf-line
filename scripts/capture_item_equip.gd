extends SceneTree

## 真渲染截屏：买入饰品自动穿戴的三种状态（提示条 / 待装角标 / 手点到满槽的说明）。
## 用法：godot --headless --path . -s scripts/capture_item_equip.gd

const OUT := "/Users/work/loaf-line-artifacts/items-equip"
const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(720, 1560)
	await _capture_auto_equip()
	await _capture_waiting_badge()
	await _capture_manual_full()
	quit(0)


func _shot(control: Control, name: String) -> void:
	for _i in 8:
		await process_frame
	var tex: ViewportTexture = control.get_viewport().get_texture()
	var img: Image = tex.get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	img.save_png("%s/%s.png" % [OUT, name])
	print("saved ", name)


func _open_demo() -> Node:
	var demo: Node = RUN_DEMO_SCENE.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	await process_frame
	return demo


func _buy_offer(demo: Node, item_id: String) -> void:
	var run: RunLoop = demo._run
	run.debug("set_gold", {"amount": 20})
	run._shop[0] = run._memory.make_item_offer(item_id)
	run._memory.ensure_shop_frozen_flags()
	demo._refresh_phase()
	await process_frame
	var btn: Button = demo._shop_row.get_child(0) as Button
	btn.pressed.emit()
	await process_frame


func _bench_button(demo: Node, index: int) -> Button:
	var live: Array = []
	for child in demo._shop_bench_row.get_children():
		if child is Button and not child.is_queued_for_deletion():
			live.append(child)
	return live[index] if index < live.size() else null


func _field_button(demo: Node, slot: int) -> Button:
	for child in demo._player_slots[slot].get_children():
		if child is Button:
			return child
	return null


func _loose_index(run: RunLoop) -> int:
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "":
			return i
	return -1


func _capture_auto_equip() -> void:
	## ① 场上有一只空槽的水獭 → 买到暖垫当场穿上，提示条「暖垫 → 水獭毛巾」。
	var demo: Node = await _open_demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2, "skip_merge": true})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	demo._refresh_phase()
	await process_frame
	await _buy_offer(demo, "warm_pad")
	print(
		"auto equip → ",
		demo._toast.line_text(),
		" / field item ",
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", ""))
	)
	await _shot(demo, "01-auto-equip-toast")
	demo.queue_free()
	await process_frame


func _capture_waiting_badge() -> void:
	## ② 场上棋子都戴满了 → 买到的蝴蝶结只能留备战席，格子挂「待装」角标。
	var demo: Node = await _open_demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1, "skip_merge": true})
	run.debug("equip_bench_item", {"index": 0, "item_id": "old_box"})
	demo._refresh_phase()
	await process_frame
	await _buy_offer(demo, "bow")
	var loose := _loose_index(run)
	var btn := _bench_button(demo, loose)
	print(
		"loose at ", loose, " / badge ", str(btn.find_child("WaitingBadge", false, false) != null)
	)
	await _shot(demo, "02-waiting-badge")
	var badge: Label = btn.find_child("WaitingBadge", false, false) as Label
	if badge != null:
		print("badge text ", badge.text, " rect ", badge.get_global_rect())
	demo.queue_free()
	await process_frame


func _capture_manual_full() -> void:
	## ③ 手动点散件再点已经戴满的棋 → 明说「先换下旧的」，不静默失败。
	var demo: Node = await _open_demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1, "skip_merge": true})
	run.debug("equip_bench_item", {"index": 0, "item_id": "old_box"})
	demo._refresh_phase()
	await process_frame
	await _buy_offer(demo, "bow")
	var loose := _loose_index(run)
	run.go_to_lineup()  ## 上阵屏更干净：只有棋盘 + 备战席
	demo._refresh_phase()
	await process_frame
	var bench_btn: Button = null
	var live: Array = []
	for child in demo._bench_row.get_children():
		if child is Button and not child.is_queued_for_deletion():
			live.append(child)
	if loose < live.size():
		bench_btn = live[loose]
	if bench_btn != null:
		bench_btn.pressed.emit()
		await process_frame
	var field_btn := _field_button(demo, Board.Slot.FRONT_LEFT)
	if field_btn != null:
		field_btn.pressed.emit()
		await process_frame
	demo._skill_info.close_panel()  ## 关掉说明浮层，别挡住提示条
	print("manual full hint → ", demo._toast.line_text())
	print("toast pill rect ", demo._toast._panel.get_global_rect())
	print("lineup panel rect ", demo._lineup_panel.get_global_rect())
	print("skill stage rect ", demo._skill_stage.get_global_rect())
	await _shot(demo, "03-manual-full-hint")
	demo.queue_free()
	await process_frame
