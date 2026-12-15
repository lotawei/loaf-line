extends GutTest

## 回归：竞技场棋盘尺度与回合无关。
## 第 1/2/3 回合（含结算自动补位提示出现后）arena 绘制 rect 与热区中心偏移必须完全一致（±0.5px），
## 底图 rect == 舞台 rect、整数像素对齐、长宽比 == 裁切带；棋子部件按草垫同比例缩放（不脱版/不穿模）。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
const TOL := 0.5


func _boot() -> Array:
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1560)
	add_child_autofree(sv)
	var demo: Control = RUN_DEMO.instantiate()
	sv.add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	for i in UNITS.size():
		demo._run.debug("add_bench", {"unit_id": UNITS[i], "star": 1 + (i % 2)})
	demo._run.auto_place_best()
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	for _i in 4:
		await get_tree().process_frame
	return [sv, demo]


func _measure(demo: Control) -> Dictionary:
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var bg := demo.find_child("ArenaBg", true, false) as TextureRect
	var sr := stage.get_global_rect()
	var out := {
		"stage": sr,
		"bg": bg.get_global_rect(),
		"offsets": {},
		"ratios": {},
		"bg_material": bg.material,
	}
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			if not panel.is_visible_in_tree():
				continue
			var r: Rect2 = panel.get_global_rect()
			var key := "%s:%d" % [side, slot]
			out["offsets"][key] = r.get_center() - sr.position
			var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
			if sprite.texture != null and r.size.x > 1.0:
				out["ratios"][key] = sprite.size.x / r.size.x
	return out


func _lose_round(demo: Control) -> void:
	## 真实流程：开战 → 我方全灭 → 结算 → 自动补位（第 2/3 回合会冒出补位提示条）→ 回上阵页。
	var run: RunLoop = demo._run
	assert_true(run.begin_battle())
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._refresh_phase()
	await get_tree().process_frame
	for slot in Board.SLOT_COUNT:
		var c: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, slot)
		if c != null:
			c.mark_fainted()
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	demo._on_settle_pressed()
	await get_tree().process_frame
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	assert_true(run.go_to_lineup())
	demo._refresh_phase()
	for _i in 4:
		await get_tree().process_frame


func test_arena_rect_and_hotspot_offsets_identical_across_rounds() -> void:
	var boot := await _boot()
	var demo: Control = boot[1]
	var base := _measure(demo)
	var sr: Rect2 = base["stage"]
	assert_gt(sr.size.x, 300.0, "舞台须真实渲染出来")
	var notices: Array = []
	for round_idx in [2, 3]:
		await _lose_round(demo)
		notices.append(demo._lineup_notice.visible)
		var cur := _measure(demo)
		var cur_sr: Rect2 = cur["stage"]
		assert_eq(int(demo._run.snapshot()["round_index"]), round_idx, "确实进入第 %d 回合" % round_idx)
		assert_almost_eq(cur_sr.position.x, sr.position.x, TOL, "R%d 舞台 x 不准变" % round_idx)
		assert_almost_eq(cur_sr.position.y, sr.position.y, TOL, "R%d 舞台 y 不准变" % round_idx)
		assert_almost_eq(cur_sr.size.x, sr.size.x, TOL, "R%d 舞台宽 不准变" % round_idx)
		assert_almost_eq(cur_sr.size.y, sr.size.y, TOL, "R%d 舞台高 不准变" % round_idx)
		for key in base["offsets"].keys():
			var a: Vector2 = base["offsets"][key]
			var b: Vector2 = cur["offsets"][key]
			assert_almost_eq(b.x, a.x, TOL, "R%d 热区 %s x 偏移不准变" % [round_idx, str(key)])
			assert_almost_eq(b.y, a.y, TOL, "R%d 热区 %s y 偏移不准变" % [round_idx, str(key)])
		assert_almost_eq(
			float(cur["ratios"].get("player:0", 0.0)),
			float(base["ratios"].get("player:0", 0.0)),
			0.02,
			"R%d 立绘/草垫比例与 R1 一致（棋子随舞台等比缩放）" % round_idx
		)
	assert_true(notices.has(true), "第 2/3 回合补位提示条须出现（这正是过去把棋盘顶歪的触发条件）")
	demo.queue_free()


func test_stage_is_integer_pixel_fixed_aspect_and_bg_matches() -> void:
	var boot := await _boot()
	var demo: Control = boot[1]
	var m := _measure(demo)
	var sr: Rect2 = m["stage"]
	var bg: Rect2 = m["bg"]
	assert_eq(sr, Rect2(sr.position.round(), sr.size.round()), "舞台 rect 须整数像素对齐")
	assert_eq(bg, sr, "底图绘制 rect == 舞台 rect（同一套缩放）")
	var band := ArenaBoard.band()
	var want_aspect := float(band.size.x) / float(band.size.y)
	assert_almost_eq(sr.size.x / sr.size.y, want_aspect, 0.002, "舞台长宽比 == 底图裁切带，不拉伸")
	assert_eq(sr.size, Vector2(ArenaBoard.STAGE_W, ArenaBoard.STAGE_H), "布阵页固定设计尺度 702×806")
	var mat := m["bg_material"] as ShaderMaterial
	assert_not_null(mat, "底图须挂四侧羽化材质（森林接缝不硬）")
	assert_string_contains(mat.shader.resource_path, "arena_feather", "羽化着色器")
	## 热区中心相对草垫中心仍然零误差
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var want: Vector2 = sr.position + ArenaBoard.pad_center_uv(side, slot) * sr.size
			var err := panel.get_global_rect().get_center().distance_to(want)
			assert_lte(err, TOL, "%s:%d 热区中心须对齐草垫中心" % [side, slot])
	demo.queue_free()


func test_shop_phase_scales_pieces_with_pads_and_never_distorts() -> void:
	## 商店相位棋盘被商店浮层挤小：底图仍等比（不拉伸），棋子按草垫同比例缩放（不穿模）。
	var boot := await _boot()
	var demo: Control = boot[1]
	var base := _measure(demo)
	var run: RunLoop = demo._run
	assert_true(run.return_to_shop_from_lineup())
	demo._refresh_phase()
	for _i in 4:
		await get_tree().process_frame
	var m := _measure(demo)
	var sr: Rect2 = m["stage"]
	var band := ArenaBoard.band()
	assert_almost_eq(
		sr.size.x / sr.size.y, float(band.size.x) / float(band.size.y), 0.002, "商店相位舞台不拉伸"
	)
	assert_eq(m["bg"], sr, "商店相位底图 rect == 舞台 rect")
	assert_eq(sr, Rect2(sr.position.round(), sr.size.round()), "商店相位舞台也整数对齐")
	for key in m["offsets"].keys():
		var side := str(key).split(":")[0]
		var slot := int(str(key).split(":")[1])
		var want: Vector2 = sr.position + ArenaBoard.pad_center_uv(side, slot) * sr.size
		var err := (sr.position + (m["offsets"][key] as Vector2)).distance_to(want)
		assert_lte(err, TOL, "商店相位 %s 热区仍对齐草垫" % str(key))
		if base["ratios"].has(key) and m["ratios"].has(key):
			assert_almost_eq(
				float(m["ratios"][key]),
				float(base["ratios"][key]),
				0.02,
				"商店相位 %s 立绘/草垫比例不变（棋子随舞台等比缩放）" % str(key)
			)
	demo.queue_free()
