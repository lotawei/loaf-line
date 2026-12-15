extends SceneTree

## 真渲染截屏：饰品「代价」三处表现（货架/备战席小字、买入提示条、战内副作用提示）。
## 用法：godot --headless --path . -s scripts/capture_item_tradeoff.gd

const OUT := "/Users/work/loaf-line-artifacts/item-tradeoff"
const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(720, 1560)
	await _capture_shelf()
	await _capture_buy_toast()
	await _capture_battle_cost()
	quit(0)


func _shot(control: Control, name: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % name)
		return
	img.save_png("%s/%s" % [OUT, name])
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


func _capture_shelf() -> void:
	## ① 货架与备战席散件卡上的代价小字（同时放一件无代价的小鱼干作对照）。
	var demo: Node = await _open_demo()
	var run: RunLoop = demo._run
	run.debug("set_gold", {"amount": 20})
	var ids := ["mini_boots", "lemon_slice", "warm_pad", "old_box", "dried_fish"]
	for i in ids.size():
		run._shop[i] = run._memory.make_item_offer(ids[i])
	run._memory.ensure_shop_frozen_flags()
	run._memory.receive_item("lemon_slice")
	run._memory.receive_item("mini_boots")
	demo._refresh_phase()
	await _shot(demo, "01-shelf-cost.png")
	demo.queue_free()
	await process_frame


func _capture_buy_toast() -> void:
	## ② 买入暖垫：提示条两行「暖垫 → 水獭毛巾 / 代价：开场更慢」。
	var demo: Node = await _open_demo()
	var run: RunLoop = demo._run
	run.debug("set_gold", {"amount": 20})
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run._shop[0] = run._memory.make_item_offer("warm_pad")
	run._memory.ensure_shop_frozen_flags()
	demo._refresh_phase()
	await process_frame
	var btn: Button = demo._shop_row.get_child(0) as Button
	btn.pressed.emit()
	await process_frame
	print("buy toast → ", demo._toast.line_text(), " / ", demo._toast.cost_line_text())
	await _shot(demo, "02-buy-toast-cost.png")
	demo.queue_free()
	await process_frame


func _capture_battle_cost() -> void:
	## ③ 迷你雨靴穿在水獭身上，湿漉漉行动后留水洼：战内代价提示弹出。
	var demo: Node = await _open_demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "mini_boots"})
	run.go_to_lineup()
	demo._refresh_phase()
	await process_frame
	run.begin_battle()
	demo._refresh_phase()
	await process_frame
	demo._playing = false
	var battle: Battle = run.battle()
	var mover: Combatant = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	mover.apply_status("wet", 3)
	var guard := 0
	while not demo._toast.is_active() and guard < 20 and not battle.is_finished():
		guard += 1
		if not run.step_battle():
			demo._playback.drain_events()
			break
		demo._playback.drain_events()
	print("battle cost toast → ", demo._toast.line_text())
	await _shot(demo, "03-battle-cost-toast.png")
	demo.queue_free()
	await process_frame
