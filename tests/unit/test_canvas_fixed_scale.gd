extends GutTest

## 回归：固定逻辑画布 + 代码生成草墩。
## 1) 不同视口尺寸（含非 720×1560 宽高比）下：画布只做整体等比缩放并居中，棋盘内容相对画布的
##    缩放系数恒为 1；草墩/棋子逻辑坐标与相对位置比例不变（偏差 < 0.5 逻辑像素）。
## 2) 第 1/2/3 回合同一站位中心完全相等（逻辑像素零漂移）。
## 3) 草墩数量 = 我方 5 个（敌方复用同一生成器），站位/半径/配色/seed 全部来自 arena_layout.json。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
const TOL := 0.5
const VIEWPORTS := [
	Vector2i(720, 1560),
	Vector2i(1170, 2532),
	Vector2i(1080, 1920),
	Vector2i(750, 1334),
	Vector2i(1536, 2048),
]


func _boot(res: Vector2i) -> Array:
	var sv := SubViewport.new()
	sv.size = res
	sv.handle_input_locally = true
	add_child_autofree(sv)
	var demo: Control = RUN_DEMO.instantiate()
	sv.add_child(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	for i in UNITS.size():
		run.debug("add_bench", {"unit_id": UNITS[i], "star": 1 + (i % 2)})
	run.auto_place_best()
	demo._refresh_phase()
	for _i in 5:
		await get_tree().process_frame
	return [sv, demo]


func _measure(demo: Control) -> Dictionary:
	var canvas := demo.find_child("LogicalCanvas", true, false) as LogicalCanvas
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var bg := demo.find_child("ArenaBg", true, false) as TextureRect
	var pads := demo.find_child("ArenaPadsDraw", true, false) as ArenaPadsDraw
	var k := canvas.scale.x
	var origin := canvas.global_position
	var sr := stage.get_global_rect()
	var out := {
		"canvas": canvas,
		"canvas_scale": k,
		"canvas_pos": canvas.position,
		"canvas_size": canvas.size,
		"stage_logical_pos": (sr.position - origin) / k,
		"stage_logical_size": sr.size / k,
		"stage_phys_size": sr.size,
		"bg_logical_size": bg.get_global_rect().size / k,
		"centers": {},
		"piece_offsets": {},
		"piece_ratios": {},
		"pads": pads,
		"player_pads": pads.pad_count("player"),
		"enemy_pads": pads.pad_count("enemy"),
	}
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			if not panel.is_visible_in_tree():
				continue
			var pr: Rect2 = panel.get_global_rect()
			var logical_size := pr.size / k
			var logical_center := (pr.get_center() - origin) / k
			var key := "%s:%d" % [side, slot]
			out["centers"][key] = logical_center
			var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
			if sprite.texture != null and logical_size.x > 1.0:
				var spr_c := (sprite.get_global_rect().get_center() - origin) / k
				out["piece_offsets"][key] = spr_c - logical_center
				out["piece_ratios"][key] = (spr_c - logical_center) / logical_size.x
	return out


func _lose_round(demo: Control) -> void:
	var run: RunLoop = demo._run
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "开战应进入战斗")
	demo._pre_battle_field = LineupCards.snapshot_field(run)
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
	demo._refresh_phase()
	for _i in 4:
		await get_tree().process_frame


func test_board_content_scale_and_ratios_invariant_across_viewports() -> void:
	var base := {}
	var base_res := Vector2i.ZERO
	for res in VIEWPORTS:
		var boot := await _boot(res)
		var demo: Control = boot[1]
		var m := _measure(demo)
		var canvas: LogicalCanvas = m["canvas"]
		var view := Vector2(res)
		var want_k := minf(view.x / 720.0, view.y / 1560.0)
		assert_almost_eq(float(m["canvas_scale"]), want_k, 0.001, "%s 画布等比缩放系数" % str(res))
		assert_almost_eq(float(m["canvas_size"].x), 720.0, 0.001, "%s 逻辑画布宽" % str(res))
		assert_almost_eq(float(m["canvas_size"].y), 1560.0, 0.001, "%s 逻辑画布高" % str(res))
		assert_almost_eq(
			float(m["canvas_pos"].x), (view.x - 720.0 * want_k) * 0.5, 0.01, "%s 画布水平居中" % str(res)
		)
		assert_almost_eq(
			float(m["canvas_pos"].y), (view.y - 1560.0 * want_k) * 0.5, 0.01, "%s 画布垂直居中" % str(res)
		)
		## L0 森林背景铺满整个视口（cover，不随逻辑画布 letterbox）
		var paper: TextureRect = demo.find_child("PaperBg", true, false) as TextureRect
		assert_not_null(paper)
		assert_eq(paper.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_COVERED, "背景 cover 不变形")
		assert_eq(paper.get_global_rect().size, view, "%s 森林背景铺满视口" % str(res))
		## 棋盘内容相对逻辑画布的缩放系数恒为 1（随画布整体缩放，不单独拉伸）
		var stage_w := float(m["stage_logical_size"].x)
		var stage_h := float(m["stage_logical_size"].y)
		assert_almost_eq(stage_w / 702.0, 1.0, 0.001, "%s 棋盘内容逻辑缩放系数恒为 1" % str(res))
		var phys_stage: Vector2 = m["stage_phys_size"]
		assert_almost_eq(
			phys_stage.x / 702.0 / want_k, 1.0, 0.001, "%s 棋盘物理缩放系数 == 画布等比缩放系数（无二次拉伸）" % str(res)
		)
		assert_almost_eq(stage_w, 702.0, 0.01, "%s 棋盘逻辑宽恒为 702" % str(res))
		assert_almost_eq(stage_h, 806.0, 0.01, "%s 棋盘逻辑高恒为 806" % str(res))
		assert_eq(m["player_pads"], 5, "%s 我方 5 个草墩" % str(res))
		assert_eq(m["enemy_pads"], 5, "%s 敌方复用同一生成器 5 个草墩" % str(res))
		## 每个站位中心 = JSON 归一化坐标 × 固定逻辑舞台尺寸（误差 < 0.5 逻辑像素）
		var stage_r := ArenaLayout.stage_rect(true)
		for key in m["centers"].keys():
			var parts := str(key).split(":")
			var side := str(parts[0])
			var slot := int(str(parts[1]))
			var want := stage_r.position + ArenaBoard.pad_center_uv(side, slot) * stage_r.size
			var got: Vector2 = m["centers"][key]
			assert_lte(got.distance_to(want), TOL, "%s %s 热区中心对齐草墩中心" % [str(res), str(key)])
		if base.is_empty():
			base = m
			base_res = res
			demo.queue_free()
			await get_tree().process_frame
			continue
		## 跨视口比对：逻辑坐标 / 站位 / 棋子-草墩相对偏移完全一致
		for key in base["centers"].keys():
			var a: Vector2 = base["centers"][key]
			var b: Vector2 = m["centers"][key]
			assert_lte(
				a.distance_to(b),
				TOL,
				(
					"%s vs %s 站位 %s 逻辑坐标偏差 < 0.5px（实为 %.4f）"
					% [str(res), str(base_res), str(key), a.distance_to(b)]
				)
			)
		for key in base["piece_offsets"].keys():
			var a2: Vector2 = base["piece_offsets"][key]
			var b2: Vector2 = m["piece_offsets"][key]
			assert_lte(
				a2.distance_to(b2),
				TOL,
				"%s 棋子 %s 相对草墩中心偏移一致（偏差 %.4f 逻辑像素）" % [str(res), str(key), a2.distance_to(b2)]
			)
			var ra: Vector2 = base["piece_ratios"][key]
			var rb: Vector2 = m["piece_ratios"][key]
			assert_lte(
				ra.distance_to(rb),
				0.01,
				"%s 棋子 %s 与草墩相对比例不变（偏差 %.4f）" % [str(res), str(key), ra.distance_to(rb)]
			)
		demo.queue_free()
		await get_tree().process_frame


func test_rounds_1_2_3_keep_identical_station_centers() -> void:
	var boot := await _boot(Vector2i(720, 1560))
	var demo: Control = boot[1]
	var r1 := _measure(demo)
	var stage1: Vector2 = r1["stage_logical_pos"]
	var size1: Vector2 = r1["stage_logical_size"]
	for round_idx in [2, 3]:
		await _lose_round(demo)
		assert_eq(int(demo._run.snapshot()["round_index"]), round_idx, "确实进入第 %d 回合" % round_idx)
		var cur := _measure(demo)
		assert_lte(
			(cur["stage_logical_pos"] as Vector2).distance_to(stage1),
			0.01,
			"R%d 舞台位置不变" % round_idx
		)
		assert_lte(
			(cur["stage_logical_size"] as Vector2).distance_to(size1),
			0.01,
			"R%d 舞台尺寸不变" % round_idx
		)
		for key in r1["centers"].keys():
			var a: Vector2 = r1["centers"][key]
			var b: Vector2 = cur["centers"][key]
			assert_lte(
				a.distance_to(b),
				0.01,
				"R%d 站位 %s 中心完全相等（漂移 %.4f 逻辑像素）" % [round_idx, str(key), a.distance_to(b)]
			)
		assert_eq(cur["player_pads"], 5, "R%d 我方草墩仍为 5 个" % round_idx)
	demo.queue_free()


func test_pads_are_code_drawn_from_arena_layout_json() -> void:
	var boot := await _boot(Vector2i(720, 1560))
	var demo: Control = boot[1]
	## JSON 单一数据源：逻辑画布、5 个站位中心/半径、草墩配色/层次/随机种子
	var cfg := ArenaLayout.config()
	assert_eq(int(cfg["canvas"]["width"]), 720, "逻辑画布宽 720")
	assert_eq(int(cfg["canvas"]["height"]), 1560, "逻辑画布高 1560")
	assert_true(FileAccess.file_exists(ArenaLayout.PATH), "布局来自 data/ui/arena_layout.json")
	var art: Dictionary = ArenaLayout.pad_art()
	assert_true(art.has("seed"), "草墩随机种子入 JSON")
	for key in ["noise_samples", "noise_amplitude", "wall_px", "rim_px", "shadow_offset"]:
		assert_true(art.has(key), "草墩层次参数 %s 入 JSON" % key)
	for side in ArenaBoard.SIDES:
		assert_eq((cfg["pads"][side] as Dictionary).size(), 5, "%s 侧 5 个站位" % side)
		var colors: Dictionary = (art["colors"] as Dictionary).get(side, {})
		for layer in ["shadow", "wall", "wall_dark", "rim", "top", "top_hi", "top_dark", "blade"]:
			assert_true(colors.has(layer), "%s 侧草墩颜色层 %s 入 JSON" % [side, layer])
	## 草墩由 ArenaPadsDraw 纯代码画：扁平矢量贴图线性采样；数量 = 我方 5 个，敌我复用同一生成器
	var pads := demo.find_child("ArenaPadsDraw", true, false) as ArenaPadsDraw
	var stage := demo.find_child("ArenaStage", true, false) as Control
	assert_not_null(pads, "棋盘必须有代码草墩绘制节点")
	assert_true(pads is ArenaPadsDraw)
	assert_string_contains(
		pads.get_script().resource_path, "arena_pads_draw.gd", "草墩由 arena_pads_draw.gd 画"
	)
	assert_eq(pads.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR, "线性采样（平滑矢量，不是 NEAREST）")
	assert_eq(pads.pad_count("player"), 5, "我方草墩数量 = 5")
	assert_eq(pads.pad_count("enemy"), 5, "敌方复用同一生成器 = 5")
	assert_eq(pads.pad_count(), 10, "双方共 10 个草墩")
	var stage_size := stage.size
	for side in ArenaBoard.SIDES:
		var specs := pads.pad_specs(side)
		assert_eq(specs.size(), 5, "%s 侧 5 个草墩规格" % side)
		for spec in specs:
			var slot := int(spec["slot"])
			var want_center := ArenaBoard.pad_center_uv(side, slot) * stage_size
			var want_half := ArenaBoard.pad_half_uv(side, slot) * stage_size
			assert_lte((spec["center"] as Vector2).distance_to(want_center), 0.01, "草墩中心来自 JSON")
			assert_lte((spec["half"] as Vector2).distance_to(want_half), 0.01, "草墩半径来自 JSON")
	## 底图仍是纯草地裁切带（草墩不再烘焙在底图里：与 ArenaBg 为两个独立节点）
	var arena_bg := demo.find_child("ArenaBg", true, false) as TextureRect
	assert_not_null(arena_bg)
	assert_true(arena_bg.get_parent() == pads.get_parent(), "底图与草墩层同在 ArenaStage")
	assert_true(arena_bg.texture is AtlasTexture, "底图仍按裁切带取图")
	assert_eq(Rect2i((arena_bg.texture as AtlasTexture).region), ArenaLayout.band_rect())
	demo.queue_free()


func test_rows_params_anchor_on_pad_lower_edge_and_no_neighbor_pad_overlap() -> void:
	## 选 A（正交布局）：10 个草墩等大、四行等距；每行参数（center/rx/ry/piece_scale/anchor_y）
	## 全部入 arena_layout.json。棋子脚底锚在草墩中心下方 center.y+ry*0.55；包围盒底边不越过
	## 草墩下沿（+2px 容差），也不与任何相邻草墩相交（敌我同规则）。
	var cfg := ArenaLayout.config()
	var rows: Dictionary = cfg.get("rows", {})
	assert_eq(rows.size(), 4, "四行（敌后/敌前/我前/我后）都有行参数")
	for row_key in ["enemy_back", "enemy_front", "player_front", "player_back"]:
		assert_true(rows.has(row_key), "缺少行参数 %s" % row_key)
		var row: Dictionary = rows[row_key]
		for field in ["center", "rx", "ry", "piece_scale", "anchor_y"]:
			assert_true(row.has(field), "%s 缺字段 %s" % [row_key, field])
		var center: Array = row["center"]
		var want_anchor := float(center[1]) + float(row["ry"]) * 0.55
		assert_almost_eq(
			float(row["anchor_y"]), want_anchor, 0.001, "%s anchor_y = center.y + ry*0.55" % row_key
		)
		assert_almost_eq(float(row["rx"]), 0.078, 0.0001, "%s 草墩正交等大 rx" % row_key)
		assert_almost_eq(float(row["ry"]), 0.055, 0.0001, "%s 草墩正交等大 ry" % row_key)
	var enemy_scale := float((rows["enemy_back"] as Dictionary)["piece_scale"])
	var player_scale := float((rows["player_back"] as Dictionary)["piece_scale"])
	assert_almost_eq(enemy_scale, player_scale, 0.0001, "正交布局：敌我行 piece_scale 相同")
	assert_almost_eq(
		float((rows["enemy_front"] as Dictionary)["piece_scale"]),
		enemy_scale,
		0.0001,
		"敌前/敌后 piece_scale 相同"
	)
	var boot := await _boot(Vector2i(720, 1560))
	var demo: Control = boot[1]
	var canvas := demo.find_child("LogicalCanvas", true, false) as LogicalCanvas
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var k := canvas.scale.x
	var cpos := canvas.global_position
	var stage_rect := stage.get_global_rect()
	var stage_origin := (stage_rect.position - cpos) / k
	var stage_size := stage_rect.size / k
	var all_pads: Array = []
	for side in ArenaBoard.SIDES:
		for spec in ArenaLayout.pad_specs(side, stage_size):
			all_pads.append(spec)
	for side in ArenaBoard.SIDES:
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var sprite := panel.get_node("VBoxContainer/Sprite") as Control
			assert_not_null(sprite, "%s:%d 有立绘包围盒" % [side, slot])
			## 立绘布局框（舞台局部，不含 UnitMotion 呼吸的瞬时缩放）：方块 = 面板相对面板的位置
			var sr := Rect2(panel.position + sprite.position, sprite.size)
			var spec_center := ArenaBoard.pad_center_uv(side, slot) * stage_size
			var spec_half := ArenaBoard.pad_half_uv(side, slot) * stage_size
			var ratio := ArenaLayout.anchor_ratio_for(side, slot)
			var anchor_y := spec_center.y + spec_half.y * ratio
			var pad_lower := spec_center.y + spec_half.y
			## 底边 = 脚底锚点 + 图内实际像素最低点（parts.json bbox 底）到画布底的空边：
			## 每只棋子的透明留白不同（负鼠躺姿只到 238、水獭到 251），按真实底边画出来的脚才踩在锚点上
			var unit_id := str(panel.get_meta("arena_unit_id", ""))
			var ink_gap := (
				(UnitArtFlat.UNIT_SPACE - UnitArtFlat.ground_bottom(unit_id))
				/ UnitArtFlat.UNIT_SPACE
			)
			var ink_pad := 104.0 * ArenaLayout.piece_scale_for(side, slot) * ink_gap
			assert_almost_eq(
				sr.end.y,
				anchor_y + ink_pad,
				1.0,
				"%s:%d 立绘底边 = 脚底锚点 + 图内基线空边（脚底踩在锚点上）" % [side, slot]
			)
			assert_lte(sr.end.y, pad_lower + 2.0, "%s:%d 棋子包围盒底边 ≤ 该行草墩下沿 + 2px" % [side, slot])
			## 包围盒按 piece_scale 缩放
			var ps := ArenaLayout.piece_scale_for(side, slot)
			assert_almost_eq(sr.size.x, 104.0 * ps, 1.0, "%s:%d 立绘宽按 piece_scale 缩放" % [side, slot])
			## 不与任何相邻草墩相交（草墩包围椭圆 = center ± half）
			for spec in all_pads:
				if str(spec["side"]) == side and int(spec["slot"]) == slot:
					continue
				var c: Vector2 = spec["center"]
				var h: Vector2 = spec["half"]
				var pad_rect := Rect2(c - h, h * 2.0)
				assert_false(
					sr.intersects(pad_rect),
					(
						"%s:%d 棋子包围盒 %s 不得相交相邻草墩 %s:%d %s"
						% [side, slot, str(sr), str(spec["side"]), int(spec["slot"]), str(pad_rect)]
					)
				)
	demo.queue_free()


func test_modal_dim_bleeds_to_cover_host_letterbox() -> void:
	## 宽屏 letterbox：ModalDim 必须外扩到宿主四边，不能只盖 720×1560 逻辑画布。
	var boot := await _boot(Vector2i(1920, 1080))
	var demo: Control = boot[1]
	var canvas: LogicalCanvas = demo.find_child("LogicalCanvas", true, false) as LogicalCanvas
	var dim: ColorRect = demo.find_child("ModalDim", true, false) as ColorRect
	assert_not_null(canvas)
	assert_not_null(dim)
	if canvas == null or dim == null:
		return
	var host := canvas.host_size()
	var k := canvas.scale.x
	assert_gt(host.x / k - 720.0, 1.0, "本用例需要水平 letterbox")
	assert_lt(dim.offset_left, -0.5, "左缘外扩进 letterbox")
	assert_gt(dim.offset_right, 0.5, "右缘外扩进 letterbox")
	var dim_host := Rect2(
		canvas.position + Vector2(dim.offset_left, dim.offset_top) * k,
		(
			(
				LogicalCanvas.DESIGN_SIZE
				+ Vector2(dim.offset_right - dim.offset_left, dim.offset_bottom - dim.offset_top)
			)
			* k
		)
	)
	assert_lte(dim_host.position.x, 0.5, "遮罩左缘顶到宿主")
	assert_lte(dim_host.position.y, 0.5, "遮罩上缘顶到宿主")
	assert_gte(dim_host.end.x, host.x - 0.5, "遮罩右缘顶到宿主")
	assert_gte(dim_host.end.y, host.y - 0.5, "遮罩下缘顶到宿主")
