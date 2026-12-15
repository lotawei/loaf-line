extends SceneTree

## 探针：第 1/2/3 回合的竞技场几何（容器 rect / 底图绘制 rect / 热区中心误差 / 比例）。
## 用法：godot --headless --path . -s scripts/probe_arena_rounds.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(720, 1560)
	for round_target in [1, 2, 3]:
		var demo: Control = load("res://view/run_demo.tscn").instantiate()
		demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(demo)
		await process_frame
		var run: RunLoop = demo._run
		for r in round_target - 1:
			_skip_event(run)
			_give_units(run, r)
			run.go_to_lineup()
			run.begin_battle()
			run.debug("finish_battle", {"won": true})
			run.return_to_shop()
		_skip_event(run)
		_give_units(run, round_target)
		run.go_to_lineup()
		demo._refresh_phase()
		for _i in 5:
			await process_frame
		_report(demo, round_target)
		demo.queue_free()
		await process_frame
	quit(0)


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _give_units(run: RunLoop, seed_i: int) -> void:
	var ids := ["corgi_wiggle", "otter_towel", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
	var uid: String = ids[seed_i % ids.size()]
	var n := mini(2 + seed_i, 5)
	for i in n:
		if run.bench_count() < RunEconomy.bench_slot_count():
			run.debug("add_bench", {"unit_id": uid, "star": 1 + (i % 2)})
	for i in n:
		for slot in Board.SLOT_COUNT:
			if run.field_unit_id(slot) == "" and run.bench_count() > 0:
				run.place_from_bench(0, slot)
				break


func _report(demo: Control, round_idx: int) -> void:
	var snap: Dictionary = demo._run.snapshot()
	print("\n===== ROUND %d (snap round_index=%d) =====" % [round_idx, int(snap["round_index"])])
	var plate: Control = demo._board_block.get_parent() as Control
	var rootc: Control = demo._root
	print("ROOT rect=%s" % str(rootc.get_global_rect()))
	print(
		(
			"BOARD_PLATE rect=%s min=%s"
			% [str(plate.get_global_rect()), str(plate.get_combined_minimum_size())]
		)
	)
	print(
		(
			"BOARD_BLOCK rect=%s min=%s"
			% [
				str(demo._board_block.get_global_rect()),
				str(demo._board_block.get_combined_minimum_size())
			]
		)
	)
	for child in demo._board_block.get_children():
		var cc := child as Control
		if cc != null and cc.visible:
			print(
				(
					"  BLOCK_CHILD %s rect=%s min=%s"
					% [cc.name, str(cc.get_global_rect()), str(cc.get_combined_minimum_size())]
				)
			)
	var host := demo.find_child("ArenaRatio", true, false) as Control
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var bg := demo.find_child("ArenaBg", true, false) as TextureRect
	var sr := stage.get_global_rect()
	var br := bg.get_global_rect()
	var band := ArenaBoard.band()
	var k := ArenaBoard.stage_scale(sr.size)
	print(
		(
			"STAGE host=%s rect=%s aspect=%.4f band=%.4f k=%.4f"
			% [
				str(host.get_global_rect()),
				str(sr),
				sr.size.x / maxf(sr.size.y, 0.001),
				float(band.size.x) / float(band.size.y),
				k
			]
		)
	)
	print(
		(
			"BG rect=%s region=%s material=%s"
			% [
				str(br),
				str((bg.texture as AtlasTexture).region),
				"feather" if bg.material is ShaderMaterial else "none"
			]
		)
	)
	var worst := 0.0
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var r: Rect2 = panel.get_global_rect()
			var want_c: Vector2 = sr.position + ArenaBoard.pad_center_uv(side, slot) * sr.size
			var want_sz: Vector2 = ArenaBoard.hot_rect_uv(side, slot).size * sr.size
			var err: float = r.get_center().distance_to(want_c)
			worst = maxf(worst, err)
			var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
			print(
				(
					"  HOT %s:%-2d center=(%6.1f,%6.1f) want=(%6.1f,%6.1f) err=%.2f size=%.1fx%.1f want=%.1fx%.1f min=%s sprite=%s"
					% [
						side,
						slot,
						r.get_center().x,
						r.get_center().y,
						want_c.x,
						want_c.y,
						err,
						r.size.x,
						r.size.y,
						want_sz.x,
						want_sz.y,
						str(panel.get_combined_minimum_size()),
						str(sprite.get_global_rect().size)
					]
				)
			)
	print("WORST_ALIGN_ERROR=%.2f" % worst)
	for special in [
		"_lineup_panel", "_lineup_actions", "_shop_card", "_log_card", "_battle_bar", "_bench_block"
	]:
		var c := demo.get(special) as Control
		if c != null:
			print(
				(
					"  UI %s visible=%s rect=%s min=%s"
					% [
						special,
						str(c.visible),
						str(c.get_global_rect()),
						str(c.get_combined_minimum_size())
					]
				)
			)
