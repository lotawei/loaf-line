extends SceneTree

## 探针：棋子脚底锚点 / 可见立绘 vs 草墩理论锚点 对齐实测。
## 覆盖：三个相位（商店 / 布阵 / 战斗）× 回合 1/2/3 × 两种视口（720×1560 与 1170×2532），
## 逐槽位打印：草墩中心/半径（ArenaLayout.pad_specs(side, pads.stage_size)，即草墩实际绘制用的）、
## 棋子脚底锚点（panel 布局 meta）、立绘可见像素底边（读 512 合成图真实 alpha 包围盒）、
## 立绘包围盒、panel.size、stage_k、piece_scale、stage rect，以及偏差占该槽 rx/ry 的百分比。
## 用法：godot --headless --path . -s scripts/probe_piece_pad_align.gd

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["corgi_wiggle", "otter_towel", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
const VIEWPORTS := [Vector2i(720, 1560), Vector2i(1170, 2532)]
const PHASES := ["shop", "lineup", "battle"]

static var _ink_cache: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for vp in VIEWPORTS:
		var sv := SubViewport.new()
		sv.size = vp
		root.add_child(sv)
		await process_frame
		for round_target in [1, 2, 3]:
			var demo: Control = await _boot_round(sv, round_target)
			for phase in PHASES:
				await _enter_phase(demo, str(phase))
				await process_frame
				_report(demo, str(phase), round_target, vp)
			demo.queue_free()
			await process_frame
		sv.queue_free()
		await process_frame
	quit(0)


func _boot_round(sv: SubViewport, round_target: int) -> Control:
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	for r in round_target - 1:
		_skip_event(run)
		_fill_field(run)
		run.go_to_lineup()
		run.begin_battle()
		run.debug("finish_battle", {"won": true})
		run.return_to_shop()
	_skip_event(run)
	_fill_field(run)
	return demo


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()


func _fill_field(run: RunLoop) -> void:
	## 尽量把 5 个我方槽位都放上棋，覆盖前排/后排两类行参数。
	for i in 5:
		if run.bench_count() >= RunEconomy.bench_slot_count():
			break
		run.debug("add_bench", {"unit_id": UNITS[i % UNITS.size()], "star": 1 + (i % 2)})
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) != "":
			continue
		if run.bench_count() > 0:
			run.place_from_bench(0, int(slot))


func _enter_phase(demo: Control, phase: String) -> void:
	var run: RunLoop = demo._run
	match phase:
		"shop":
			if int(run.snapshot()["phase"]) == RunLoop.Phase.LINEUP:
				run.return_to_shop_from_lineup()
		"lineup":
			run.go_to_lineup()
		"battle":
			if int(run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
				if int(run.snapshot()["phase"]) != RunLoop.Phase.LINEUP:
					run.go_to_lineup()
				demo._on_fight()
				## 冻结战斗播放，量的是静止布局而不是冲刺/受击的瞬时位移
				demo._playing = false
	demo._refresh_phase()
	for _i in 4:
		await process_frame


func _tex_ink(tex: Texture2D) -> Rect2i:
	## 合成图真实 alpha 包围盒（512 空间），不信任任何元数据。
	var id := tex.get_instance_id()
	if _ink_cache.has(id):
		return _ink_cache[id]
	var img := tex.get_image()
	var r := Rect2i(0, 0, tex.get_width(), tex.get_height())
	if img != null:
		r = img.get_used_rect()
	_ink_cache[id] = r
	return r


func _report(demo: Control, phase: String, round_idx: int, vp: Vector2i) -> void:
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var pads := demo.find_child("ArenaPadsDraw", true, false) as ArenaPadsDraw
	var stage_xf := stage.get_global_transform()
	var stage_size := stage.size
	var pads_size: Vector2 = pads.stage_size
	var canvas_k := stage_xf.get_scale().x
	var phase_int := int(demo._run.snapshot()["phase"])
	print(
		(
			"\n=== VP %dx%d | R%d | phase=%s(%d) | stage_rect=%s size=%s pads_size=%s canvas_k=%.4f stage_k=%.4f ==="
			% [
				vp.x,
				vp.y,
				round_idx,
				phase,
				phase_int,
				str(stage.get_global_rect()),
				str(stage_size),
				str(pads_size),
				canvas_k,
				ArenaBoard.stage_scale(stage_size),
			]
		)
	)
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var spec := ArenaLayout.pad_spec_for(str(side), slot, pads_size)
			var panel: PanelContainer = slots[slot]
			var size := panel.size
			var k := UnitCard.arena_scale(panel)
			var foot_ratio := float(panel.get_meta("foot_ratio", 0.5))
			var center_local: Vector2 = spec["center"]
			var half_local: Vector2 = spec["half"]
			var anchor_local: Vector2 = spec["anchor"]
			## 棋子脚底锚点：panel 布局 meta（面板局部）→ 舞台局部
			var piece_foot: Vector2 = panel.position + UnitCard.arena_foot_local(panel)
			var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
			## 立绘框（舞台局部，布局值，不含动效瞬时缩放）
			var art_rect := Rect2(panel.position + sprite.position, sprite.size)
			var tex := sprite.texture
			var ink_bottom := art_rect.end.y
			var art_pivot := art_rect.position + art_rect.size * 0.5
			var ink_note := "no-tex"
			if tex != null:
				var ink := _tex_ink(tex)
				var drawn := minf(art_rect.size.x, art_rect.size.y)
				var img_origin := (
					art_rect.position
					+ Vector2((art_rect.size.x - drawn) * 0.5, (art_rect.size.y - drawn) * 0.5)
				)
				var unit_id := str(panel.get_meta("arena_unit_id", ""))
				var pivot := UnitArtFlat.pivot_feet(unit_id)
				ink_bottom = img_origin.y + drawn * float(ink.end.y) / float(tex.get_height())
				art_pivot = (
					img_origin
					+ Vector2(
						drawn * pivot.x / UnitArtFlat.UNIT_SPACE,
						drawn * pivot.y / UnitArtFlat.UNIT_SPACE
					)
				)
				ink_note = "%s used_y=[%d..%d]" % [unit_id, ink.position.y, ink.end.y]
			var dev_foot := piece_foot - anchor_local
			var dev_ink_y := ink_bottom - anchor_local.y
			var dev_pivot_x := art_pivot.x - center_local.x
			var pad_lower := center_local.y + half_local.y
			var fmt_pad := (
				"%s:%-2d occ=%s vis=%s rect=%s panel_size=%s stage_k=%.4f piece_scale=%.2f foot_ratio=%.4f"
				+ " | pad=(c=(%.1f,%.1f) half=(%.1f,%.1f) anchor=(%.1f,%.1f) lower=%.1f)"
			)
			print(
				(
					fmt_pad
					% [
						side,
						slot,
						"yes" if tex != null else "no",
						"yes" if panel.is_visible_in_tree() else "no",
						str(Rect2(panel.position, size)),
						str(size),
						k,
						float(panel.get_meta("piece_scale", 1.0)),
						foot_ratio,
						center_local.x,
						center_local.y,
						half_local.x,
						half_local.y,
						anchor_local.x,
						anchor_local.y,
						pad_lower,
					]
				)
			)
			var fmt_piece := (
				"    piece_foot=(%.2f,%.2f) art_bbox=%s ink_bottom_y=%.2f art_pivot=(%.2f,%.2f) [%s]"
				+ " | dev_foot=(%.2f,%.2f) pct_rx=%.2f%% pct_ry=%.2f%%"
				+ " | dev_ink_y=%.2f (%.2f%% ry) dev_pivot_x=%.2f (%.2f%% rx) bottom_vs_lower=%.2f"
			)
			print(
				(
					fmt_piece
					% [
						piece_foot.x,
						piece_foot.y,
						str(art_rect),
						ink_bottom,
						art_pivot.x,
						art_pivot.y,
						ink_note,
						dev_foot.x,
						dev_foot.y,
						dev_foot.x / maxf(half_local.x, 0.001) * 100.0,
						dev_foot.y / maxf(half_local.y, 0.001) * 100.0,
						dev_ink_y,
						dev_ink_y / maxf(half_local.y, 0.001) * 100.0,
						dev_pivot_x,
						dev_pivot_x / maxf(half_local.x, 0.001) * 100.0,
						art_rect.end.y - pad_lower,
					]
				)
			)
