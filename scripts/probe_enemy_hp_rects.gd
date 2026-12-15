extends SceneTree

## 探针：战斗相位打印敌方每个槽位血条/HP/星级/状态 global rect 与所有祖先 clip 矩形。
## 用法：godot --path . -s scripts/probe_enemy_hp_rects.gd

const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(720, 1560)
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for i in UNITS.size():
		run.debug("add_bench", {"unit_id": UNITS[i], "star": 1 + (i % 2)})
	run.auto_place_best()
	run.go_to_lineup()
	demo._refresh_phase()
	for _r in 2:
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
		await process_frame
	run.begin_battle()
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._refresh_phase()
	for _i in 4:
		await process_frame
	var stage := demo.find_child("ArenaStage", true, false) as Control
	print("stage rect=", stage.get_global_rect(), " clip=", stage.clip_contents)
	for slot in Board.SLOT_COUNT:
		var panel: PanelContainer = demo._enemy_slots[slot]
		print("enemy slot ", slot, " panel=", panel.get_global_rect())
		for key in ["Bar", "Hp", "Star", "Status"]:
			var node := panel.get_node_or_null("VBoxContainer/" + key) as Control
			if node == null:
				continue
			print("  ", key, " rect=", node.get_global_rect(), " vis=", node.is_visible_in_tree())
		var anc: Node = panel
		while anc != null and anc is Control:
			var ctrl := anc as Control
			print(
				"  anc ", ctrl.name, " clip=", ctrl.clip_contents, " rect=", ctrl.get_global_rect()
			)
			anc = ctrl.get_parent()
	quit(0)
