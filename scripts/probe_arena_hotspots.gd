extends SceneTree

## 探针：打印竞技场热区中心 vs 草垫中心（误差须 ≤ 8px），以及棋子部件位置（立绘/投影/血条/名字）。
## 用法：godot --headless --path . -s scripts/probe_arena_hotspots.gd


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
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_MIDDLE)
	run.go_to_lineup()
	demo._refresh_phase()
	for _i in 4:
		await process_frame
	var stage: Control = demo.find_child("ArenaStage", true, false) as Control
	var sr: Rect2 = stage.get_global_rect()
	print(
		(
			"STAGE rect=%s (aspect %.3f, band aspect %.3f)"
			% [
				str(sr),
				sr.size.x / sr.size.y,
				float(ArenaBoard.band().size.x) / float(ArenaBoard.band().size.y)
			]
		)
	)
	var worst := 0.0
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var r: Rect2 = panel.get_global_rect()
			var want: Vector2 = sr.position + ArenaBoard.pad_center_uv(side, slot) * sr.size
			var err: float = r.get_center().distance_to(want)
			worst = maxf(worst, err)
			print(
				(
					"HOT %s:%-2d center=(%6.1f,%6.1f) pad=(%6.1f,%6.1f) err=%.2fpx size=%.0fx%.0f"
					% [
						side,
						slot,
						r.get_center().x,
						r.get_center().y,
						want.x,
						want.y,
						err,
						r.size.x,
						r.size.y
					]
				)
			)
	print("WORST ALIGN ERROR: %.2fpx" % worst)
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
			var name_l := panel.get_node("VBoxContainer/Name") as Label
			var bar := panel.get_node("VBoxContainer/Bar") as ProgressBar
			var ped := panel.get_node_or_null("VBoxContainer/Sprite/Pedestal") as TextureRect
			print(
				(
					"PART %s:%-2d sprite=%s vis=%s tex=%s | name=%s vis=%s rect=%s | bar_vis=%s bar_rect=%s | ped_vis=%s"
					% [
						side,
						slot,
						str(sprite.get_global_rect()),
						str(sprite.is_visible_in_tree()),
						"yes" if sprite.texture != null else "no",
						name_l.text,
						str(name_l.is_visible_in_tree()),
						str(name_l.get_global_rect()),
						str(bar.visible),
						str(bar.get_global_rect()),
						str(ped != null and ped.visible)
					]
				)
			)
	demo.queue_free()
	await process_frame
	quit(0)
