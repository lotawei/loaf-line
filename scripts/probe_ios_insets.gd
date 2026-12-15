extends SceneTree

## 探针：iOS 真机安全区（刘海 108 / 底部横条 62 逻辑像素）下，星级★与底部操作栏到底落在哪。
## 视口 1170×2532，逐相位（shop / lineup / battle）打印：
##   - 星级★节点 / 立绘 / 面板 / 草墩中心的 global rect、以及★中心相对立绘本体（arena_star_rect）
##     的偏差、★是否与立绘包围框相交；
##   - 底部操作栏（LineupDock / LineupActions / 回商店 / 一键上阵 / 开战）与战斗条：
##     visible、global rect、是否在视口内、是否被父级 clip_contents 或视口裁切；
##   - 不带安全区 vs 带安全区（top=108.1, bottom=62.3）对照。
## 用法：godot --headless --path . -s scripts/probe_ios_insets.gd

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
const VIEWPORT := Vector2i(1170, 2532)
const PHASES := ["shop", "lineup", "battle"]
## 与 tests/unit/test_display_safe_area.gd 同一组：iPhone 15 真实安全区 → 设计坐标内缩。
const IOS_SAFE_AREA := Rect2i(0, 177, 1179, 2277)
const IOS_WINDOW := Vector2i(1179, 2556)
const ZERO_INSETS := {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var insets: Dictionary = DisplayLayout.safe_insets(IOS_WINDOW, IOS_SAFE_AREA)
	print("insets(top/bottom/left/right) = %s" % str(insets))
	var modes := [
		{"name": "no-insets", "insets": ZERO_INSETS},
		{"name": "ios-insets", "insets": insets},
	]
	for mode in modes:
		var sv := SubViewport.new()
		sv.size = VIEWPORT
		root.add_child(sv)
		await process_frame
		var demo: Control = await _boot(sv)
		demo._apply_safe_insets(mode["insets"])
		await process_frame
		for phase in PHASES:
			await _enter_phase(demo, str(phase))
			demo._apply_safe_insets(mode["insets"])
			await process_frame
			_report(demo, str(phase), str(mode["name"]), mode["insets"])
		demo.queue_free()
		await process_frame
		sv.queue_free()
		await process_frame
	quit(0)


func _boot(sv: SubViewport) -> Control:
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for i in UNITS.size():
		run.debug("add_bench", {"unit_id": UNITS[i], "star": 1 + (i % 2)})
	run.auto_place_best()
	for _i in 4:
		await process_frame
	return demo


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
				demo._playing = false
	demo._refresh_phase()
	for _i in 4:
		await process_frame


func _logical_rect(c: Control, canvas: LogicalCanvas) -> Rect2:
	## 换算到 720×1560 逻辑画布的坐标（与设计稿同单位）。
	var k := canvas.scale.x
	var origin := canvas.global_position
	var gr := c.get_global_rect()
	return Rect2((gr.position - origin) / k, gr.size / k)


func _in_viewport(c: Control) -> bool:
	var gr := c.get_global_rect()
	return Rect2(Vector2.ZERO, Vector2(VIEWPORT)).encloses(gr)


func _vp_visible_part(c: Control) -> Rect2:
	return c.get_global_rect().intersection(Rect2(Vector2.ZERO, Vector2(VIEWPORT)))


func _clip_state(c: Control, canvas: LogicalCanvas) -> String:
	## 从本节点往上找 clip_contents=true 的祖先，逐层求交；再看视口。
	var gr := c.get_global_rect()
	var hits: Array = []
	var clip_rect := gr
	var node: Node = c
	while node != null:
		if node is Control and (node as Control).clip_contents:
			var pr := (node as Control).get_global_rect()
			clip_rect = clip_rect.intersection(pr)
			hits.append("%s %s" % [str(node.name), str(pr)])
		node = node.get_parent()
	var visible_part := gr.intersection(Rect2(Vector2.ZERO, Vector2(VIEWPORT)))
	var state := "ok"
	if visible_part.size.x < gr.size.x - 0.5 or visible_part.size.y < gr.size.y - 0.5:
		state = "clipped-by-viewport"
	if not hits.is_empty():
		state = "clip-ancestors=%s" % str(hits)
		var after_canvas := clip_rect.intersection(canvas.get_global_rect())
		if after_canvas.size.x < gr.size.x - 0.5 or after_canvas.size.y < gr.size.y - 0.5:
			state += " CLIPPED"
	return state


func _report(demo: Control, phase: String, mode: String, insets: Dictionary) -> void:
	var canvas := demo.find_child("LogicalCanvas", true, false) as LogicalCanvas
	var root_c := demo._root as Control
	var root_rect := _logical_rect(root_c, canvas)
	print(
		(
			"\n=== mode=%s | phase=%s | vp=%dx%d | insets(t/b/l/r)=%.1f/%.1f/%.1f/%.1f | canvas_k=%.4f canvas_pos=%s canvas_rect=%s | root_logical_rect=%s root_size=%s ==="
			% [
				mode,
				phase,
				VIEWPORT.x,
				VIEWPORT.y,
				float(insets.get("top", 0.0)),
				float(insets.get("bottom", 0.0)),
				float(insets.get("left", 0.0)),
				float(insets.get("right", 0.0)),
				canvas.scale.x,
				str(canvas.position),
				str(canvas.get_global_rect()),
				str(root_rect),
				str(root_c.size),
			]
		)
	)
	_report_stars(demo, canvas, phase)
	_report_controls(demo, canvas, phase)


func _report_stars(demo: Control, canvas: LogicalCanvas, phase: String) -> void:
	var pads: ArenaPadsDraw = demo.find_child("ArenaPadsDraw", true, false) as ArenaPadsDraw
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var stage_size: Vector2 = pads.stage_size
	print("  -- stars (logical coords in 720x1560 canvas) --")
	var shown := 0
	var max_dev := 0.0
	var total := 0
	for side in ArenaBoard.SIDES:
		if side == "enemy" and not demo._enemy_wrap.visible:
			continue
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			if not panel.is_visible_in_tree():
				continue
			var star_l := panel.get_node_or_null("VBoxContainer/Star") as Label
			var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
			var spec := ArenaLayout.pad_spec_for(str(side), int(slot), stage_size)
			if star_l == null:
				continue
			var star_r := _logical_rect(star_l, canvas)
			var spr_r := _logical_rect(sprite, canvas)
			var pan_r := _logical_rect(panel, canvas)
			var stage_r := _logical_rect(stage, canvas)
			var pad_c: Vector2 = stage_r.position + (spec.get("center", Vector2.ZERO) as Vector2)
			## 期望锚点：与立绘同源的 arena_star_rect → panel 全局变换
			var k_piece := UnitCard.arena_scale(panel)
			var want_local := UnitCard.arena_star_rect(panel, k_piece)
			var want_g := panel.get_global_transform() * want_local
			var want_logical := Rect2(
				(want_g.position - canvas.global_position) / canvas.scale.x,
				want_g.size / canvas.scale.x
			)
			var dev := star_r.get_center() - want_logical.get_center()
			max_dev = maxf(max_dev, maxf(absf(dev.x), absf(dev.y)))
			if star_l.is_visible_in_tree():
				total += 1
				shown += 1
				if shown <= 4:
					print(
						(
							"    %s:%d star(vis=%s text=%s) rect=%s | sprite_rect=%s center=%s | panel_rect=%s | pad_center=%s | star-vs-anchor=(%.2f,%.2f) overlaps_sprite=%s in_vp=%s"
							% [
								side,
								slot,
								str(star_l.is_visible_in_tree()),
								star_l.text,
								str(star_r),
								str(spr_r),
								str(spr_r.get_center()),
								str(pan_r),
								str(pad_c),
								dev.x,
								dev.y,
								str(star_r.intersects(spr_r)),
								str(_in_viewport(star_l)),
							]
						)
					)
	print(
		"    (visible stars: %d, printed 4, max |star-anchor| deviation = %.3f logical px)"
		% [total, max_dev]
	)


func _report_controls(demo: Control, canvas: LogicalCanvas, phase: String) -> void:
	print("  -- controls --")
	var items: Array = [
		["LineupDock", demo._bench_dock],
		["BenchBlock", demo._bench_block],
		["LineupActions", demo._lineup_actions],
		["LineupHintPanel", demo._lineup_panel],
		["BattleDock", demo._battle_dock],
		["BattleBar", demo._battle_bar],
		["ShopCard", demo._shop_card],
	]
	if demo._lineup_actions != null:
		var idx := 0
		for child in demo._lineup_actions.get_children():
			items.append(["LineupAction[%d]:%s" % [idx, str((child as Button).text)], child])
			idx += 1
	items.append(["BtnFight", demo._btn_fight])
	for pair in items:
		var c: Control = pair[1]
		if c == null:
			continue
		print(
			(
				"    %-32s visible=%s global_rect=%s logical_rect=%s in_viewport=%s vp_part=%s clip=%s"
				% [
					str(pair[0]),
					str(c.is_visible_in_tree()),
					str(c.get_global_rect()),
					str(_logical_rect(c, canvas)),
					str(_in_viewport(c)),
					str(_vp_visible_part(c)),
					_clip_state(c, canvas),
				]
			)
		)
