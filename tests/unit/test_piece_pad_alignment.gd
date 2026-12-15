extends GutTest

## 回归：棋子脚底锚点 ↔ 草墩锚点对齐（龙伟报的「精灵和格子错位」）。
## 三个相位（商店 / 布阵 / 战斗）× 回合 1/2/3 × 两种视口（720×1560 与 1170×2532）下，逐槽位断言：
##   1) 草墩绘制、热区、棋子缩放/锚点同一个 stage_size 源：pads.stage_size == stage.size，
##      热区 rect == hot_rect_px(side, slot, stage.size)，棋子缩放 == stage_scale × piece_scale；
##   2) 有棋子的槽位：棋子脚底锚点（panel 布局）vs 草墩理论锚点（center.y + ry*anchor_ratio）≤ 1px；
##   3) 立绘真实像素底边（读 512 合成图 alpha 包围盒）同样落在锚点 ±1px，脚底枢轴 x 对草垫中轴 ±1px；
##   4) 立绘包围盒底边 ≤ 该行草墩下沿 + 2px，且不与任何相邻草墩相交。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["corgi_wiggle", "otter_towel", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
const VIEWPORTS := [Vector2i(720, 1560), Vector2i(1170, 2532)]
const PHASES := ["shop", "lineup", "battle"]
const TOL := 1.0


func _boot(sv: SubViewport) -> Control:
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	_fill_field(run)
	return demo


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
				assert_true(run.return_to_shop_from_lineup())
		"lineup":
			assert_true(run.go_to_lineup())
		"battle":
			if int(run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
				if int(run.snapshot()["phase"]) != RunLoop.Phase.LINEUP:
					assert_true(run.go_to_lineup())
				demo._on_fight()
				## 冻结战斗播放：量静止布局，不量冲刺/受击的瞬时位移
				demo._playing = false
	demo._refresh_phase()
	for _i in 4:
		await get_tree().process_frame


func _tex_used_rect(tex: Texture2D) -> Rect2i:
	var img := tex.get_image()
	if img == null:
		return Rect2i(0, 0, tex.get_width(), tex.get_height())
	return img.get_used_rect()


func _current_unit_id(run: RunLoop, side: String, slot: int) -> String:
	if side == "player":
		return run.field_unit_id(slot)
	return str(run.enemy_field_piece(slot).get("unit_id", ""))


func _assert_hot_rect(demo: Control, tag: String, stage_size: Vector2) -> void:
	## 热区与草墩同一个 stage_size：rect == hot_rect_px，且棋子 meta 里拿的是同一个舞台 rect。
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var key := "%s %s:%d" % [tag, side, slot]
			var want_rect := ArenaBoard.hot_rect_px(str(side), slot, stage_size)
			var got_rect := Rect2(panel.position, panel.size)
			assert_lte(got_rect.position.distance_to(want_rect.position), 0.01, "%s 热区位置" % key)
			assert_lte(got_rect.size.distance_to(want_rect.size), 0.01, "%s 热区尺寸" % key)
			var meta_size: Vector2 = panel.get_meta("stage_size", Vector2.ZERO)
			assert_lte(meta_size.distance_to(stage_size), 0.01, "%s 棋子拿到同一舞台 rect" % key)
			## 棋子缩放 = 舞台等比缩放 × 行 piece_scale（不从 panel 尺寸反推、没有 clamp）
			var spec := ArenaLayout.pad_spec_for(str(side), slot, stage_size)
			var want_k := ArenaBoard.stage_scale(stage_size) * float(spec["piece_scale"])
			assert_almost_eq(UnitCard.arena_scale(panel), want_k, 0.0001, "%s 棋子缩放与草墩同源" % key)


func _assert_piece_on_pad(
	demo: Control, tag: String, side: String, slot: int, spec: Dictionary, stage_size: Vector2
) -> void:
	var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
	var panel: PanelContainer = slots[slot]
	var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
	if not panel.is_visible_in_tree() or sprite.texture == null:
		return
	var key := "%s %s:%d" % [tag, side, slot]
	var center: Vector2 = spec["center"]
	var half: Vector2 = spec["half"]
	var anchor: Vector2 = spec["anchor"]
	## 1) 棋子脚底锚点（panel 布局）↔ 草墩理论锚点
	var foot: Vector2 = panel.position + UnitCard.arena_foot_local(panel)
	assert_lte(
		foot.distance_to(anchor), TOL, "%s 脚底锚点 %s vs 草墩锚点 %s" % [key, str(foot), str(anchor)]
	)
	## 2) 立绘布局框（舞台局部，不含 UnitMotion 呼吸缩放）：方形 s×s
	var art := Rect2(panel.position + sprite.position, sprite.size)
	var want_s := UnitCard.ARENA_SPRITE * UnitCard.arena_scale(panel)
	assert_almost_eq(art.size.x, want_s, 0.05, "%s 立绘宽 = 104×k" % key)
	assert_almost_eq(art.size.y, art.size.x, 0.05, "%s 立绘框为方形" % key)
	var tex := sprite.texture
	var drawn := minf(art.size.x, art.size.y)
	var img_origin := art.position + Vector2((art.size.x - drawn) * 0.5, (art.size.y - drawn) * 0.5)
	## 3) 真实像素：alpha 包围盒底边落在草墩锚点 ±1px（不被透明留白/躺姿骗过）
	var used := _tex_used_rect(tex)
	var ink_bottom := img_origin.y + drawn * float(used.end.y) / float(tex.get_height())
	assert_almost_eq(
		ink_bottom, anchor.y, TOL, "%s 立绘可见底边 %.2f vs 锚点 %.2f" % [key, ink_bottom, anchor.y]
	)
	## 3b) 脚底枢轴（parts.json pivot_feet）x 对草垫中轴 ±1px（有尾巴的柯基/水獭也不偏）
	var unit_id := str(panel.get_meta("arena_unit_id", ""))
	assert_eq(unit_id, _current_unit_id(demo._run, side, slot), "%s 面板记住当前棋子" % key)
	var pivot := UnitArtFlat.pivot_feet(unit_id)
	var pivot_x := img_origin.x + drawn * pivot.x / UnitArtFlat.UNIT_SPACE
	assert_almost_eq(
		pivot_x, center.x, TOL, "%s 脚底枢轴 x %.2f vs 草垫中轴 %.2f" % [key, pivot_x, center.x]
	)
	## 4) 包围盒底边 ≤ 该行草墩下沿 + 2px；立绘框也兜住脚底锚点（不悬空）
	var pad_lower := center.y + half.y
	assert_lte(
		art.end.y, pad_lower + 2.0, "%s 立绘底边 %.2f ≤ 草墩下沿 %.2f + 2" % [key, art.end.y, pad_lower]
	)
	assert_gte(art.end.y, anchor.y - 0.01, "%s 立绘框底不高于脚底锚点（不悬空）" % key)
	## 5) 不与任何相邻草墩相交
	for other_side in ArenaBoard.SIDES:
		for other in ArenaLayout.pad_specs(str(other_side), stage_size):
			if str(other["side"]) == side and int(other["slot"]) == slot:
				continue
			var oc: Vector2 = other["center"]
			var oh: Vector2 = other["half"]
			var msg := (
				"%s 立绘 %s 不相交邻墩 %s:%d" % [key, str(art), str(other["side"]), int(other["slot"])]
			)
			assert_false(art.intersects(Rect2(oc - oh, oh * 2.0)), msg)


func _assert_alignment(demo: Control, tag: String) -> int:
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var pads := demo.find_child("ArenaPadsDraw", true, false) as ArenaPadsDraw
	assert_not_null(stage, "%s 缺 ArenaStage" % tag)
	assert_not_null(pads, "%s 缺 ArenaPadsDraw" % tag)
	if stage == null or pads == null:
		return 0
	var stage_size := stage.size
	assert_eq(pads.stage_size, stage_size, "%s 草墩绘制舞台 == 热区舞台（同一个 stage_size）" % tag)
	_assert_hot_rect(demo, tag, stage_size)
	var checked := 0
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
			if not panel.is_visible_in_tree() or sprite.texture == null:
				continue
			checked += 1
			var spec := ArenaLayout.pad_spec_for(str(side), slot, stage_size)
			_assert_piece_on_pad(demo, tag, str(side), slot, spec, stage_size)
	return checked


func test_piece_foot_matches_pad_anchor_in_all_phases_rounds_and_viewports() -> void:
	for vp in VIEWPORTS:
		var sv := SubViewport.new()
		sv.size = vp
		add_child_autofree(sv)
		await get_tree().process_frame
		var demo: Control = await _boot(sv)
		var run: RunLoop = demo._run
		for round_idx in [1, 2, 3]:
			assert_eq(
				int(run.snapshot()["round_index"]),
				round_idx,
				"VP %s 确实在第 %d 回合" % [str(vp), round_idx]
			)
			_fill_field(run)
			demo._refresh_phase()
			for phase in PHASES:
				await _enter_phase(demo, str(phase))
				var tag := "VP %s R%d %s" % [str(vp), round_idx, str(phase)]
				assert_gt(_assert_alignment(demo, tag), 0, "%s 至少量到一个有棋子的槽位" % tag)
				if str(phase) != "battle":
					continue
				run.debug("finish_battle", {"won": true})
				demo._refresh_phase()
				assert_true(run.return_to_shop(), "%s 战斗结束后回商店" % tag)
				if str(run.shop_event().get("state", "")) == "pending":
					assert_true(run.skip_shop_event())
				demo._refresh_phase()
				await get_tree().process_frame
		demo.queue_free()
		await get_tree().process_frame
