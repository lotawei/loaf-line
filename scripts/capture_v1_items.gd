extends SceneTree

## 真渲染截屏：带队人选择页、商店新饰品、相关战斗效果。

const OUT := "/workspace/v1-items-check"
const REVIEW_DIR := "/workspace/loaf-line/docs/review"
const APP_SHELL_SCENE := preload("res://view/app_shell.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DirAccess.make_dir_recursive_absolute(REVIEW_DIR)
	root.size = Vector2i(720, 1560)
	await _capture_leader()
	await _capture_shop_items()
	await _capture_battle_effects()
	await _capture_replay_leader()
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
	img.save_png("%s/%s.png" % [REVIEW_DIR, name])
	print("saved ", name)


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev


func _capture_leader() -> void:
	var shell: Control = APP_SHELL_SCENE.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	await _shot(shell, "01-leader-select")
	var card: Control = shell.find_child("LeaderCard_park_ranger", true, false) as Control
	if card != null:
		card.gui_input.emit(_fake_click())
		await process_frame
		await _shot(shell, "01b-leader-selected")
	## 自检：不要占位文案
	var blob := _labels(shell)
	assert(blob.find("剪影") < 0)
	assert(blob.find("预留") < 0)
	shell.queue_free()
	await process_frame


func _capture_shop_items() -> void:
	var shell: Control = APP_SHELL_SCENE.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await process_frame
	var card: Control = shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control
	card.gui_input.emit(_fake_click())
	await process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	var demo: Node = shell.find_child("RunDemo", true, false)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	var ids := ["yarn_ball", "lemon_slice", "bow", "bandage", "warm_pad"]
	for i in mini(ids.size(), run._shop.size()):
		run._shop[i] = run._memory.make_item_offer(str(ids[i]))
	run._memory.ensure_shop_frozen_flags()
	demo._refresh_phase()
	await _shot(shell, "02-shop-new-items")
	shell.queue_free()
	await process_frame


func _capture_battle_effects() -> void:
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	demo.pending_leader_id = "bath_lifeguard"
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "mini_boots"})
	## 后中留空，开场水洼不被棋子挡住，截图里能直接看到现有 puddle 贴花。
	run.debug("equip_item", {"slot": Board.Slot.BACK_LEFT, "item_id": "warm_pad"})
	run.go_to_lineup()
	run.begin_battle()
	demo._refresh_phase()
	await _shot(demo, "03-battle-puddle-and-items")
	demo.queue_free()
	await process_frame


func _labels(node: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	_walk(node, parts)
	return "\n".join(parts)


func _walk(node: Node, parts: PackedStringArray) -> void:
	if node is Label:
		parts.append((node as Label).text)
	elif node is Button:
		parts.append((node as Button).text)
	for child in node.get_children():
		_walk(child, parts)


func _capture_replay_leader() -> void:
	## 整趟结束后「再来一局」回到选择页：不应保留上次选中，「出发」应禁用。
	var shell: Control = APP_SHELL_SCENE.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	(shell.find_child("BtnStartAdventure", true, false) as Button).pressed.emit()
	await process_frame
	var card: Control = shell.find_child("LeaderCard_bath_lifeguard", true, false) as Control
	card.gui_input.emit(_fake_click())
	await process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	var demo: Node = shell.find_child("RunDemo", true, false)
	var run: RunLoop = demo._run
	var guard := 0
	while int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR and guard < 80:
		guard += 1
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			run.go_to_lineup()
		elif phase == RunLoop.Phase.LINEUP:
			run.begin_battle()
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		elif phase == RunLoop.Phase.SETTLE:
			run.return_to_shop()
		else:
			break
	demo._refresh_phase()
	await process_frame
	(demo.find_child("SettlePrimaryBtn", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	await _shot(shell, "01c-leader-after-replay")
	var go: Button = shell.find_child("BtnLeaderGo", true, false) as Button
	print("replay on leader ", shell.is_on_leader(), " go disabled ", go.disabled)
	shell.queue_free()
	await process_frame
