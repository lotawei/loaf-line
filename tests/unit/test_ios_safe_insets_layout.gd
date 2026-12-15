extends GutTest

## 真机 iOS 安全区回归（1170×2532 视口 + iPhone 15 刘海/横条安全区 → top 108.1 / bottom 62.3 设计像素）：
## 1) 逻辑画布整体缩进安全区，画布内 720×1560 固定逻辑坐标不变（_root 不再被 offset 推走）；
## 2) 三相位（商店 / 布阵 / 战斗）：★ 与立绘同一坐标系、紧贴棋子本体，锚点偏差 ≤ 2px；
## 3) 布阵三个按钮（回商店 / 一键上阵 / 开战）与商店卡 / 战斗条完整落在安全区内、不被裁、可点；
## 4) 带队人屏也挂同一套逻辑画布安全区：标题/三张卡的文字与返回/出发按钮都在安全区内。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const APP_SHELL := preload("res://view/app_shell.tscn")
const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
const VIEWPORT := Vector2i(1170, 2532)
const IOS_WINDOW := Vector2i(1179, 2556)
const IOS_SAFE_AREA := Rect2i(0, 177, 1179, 2277)
const PHASES := ["shop", "lineup", "battle"]
const TOL_PX := 2.0
const EDGE_TOL := 0.75


func _mouse(pressed: bool, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	return e


func _settle() -> void:
	for _i in 4:
		await get_tree().process_frame


func _click(sv: SubViewport, pos: Vector2) -> void:
	sv.push_input(_mouse(true, pos), true)
	await get_tree().process_frame
	sv.push_input(_mouse(false, pos), true)
	await _settle()


func _ios_insets() -> Dictionary:
	return DisplayLayout.safe_insets(IOS_WINDOW, IOS_SAFE_AREA)


## 安全区在视口像素里的矩形：设计内缩 × 无安全区时的画布缩放（与 LogicalCanvas.fit_in_safe 同源换算）。
func _safe_px(insets: Dictionary) -> Rect2:
	var host := Vector2(VIEWPORT)
	var base := minf(host.x / LogicalCanvas.DESIGN_SIZE.x, host.y / LogicalCanvas.DESIGN_SIZE.y)
	return Rect2(
		float(insets.get("left", 0.0)) * base,
		float(insets.get("top", 0.0)) * base,
		host.x - (float(insets.get("left", 0.0)) + float(insets.get("right", 0.0))) * base,
		host.y - (float(insets.get("top", 0.0)) + float(insets.get("bottom", 0.0))) * base
	)


func _boot(insets: Dictionary = {}, units_in_bench: bool = false) -> Array:
	var sv := SubViewport.new()
	sv.size = VIEWPORT
	sv.handle_input_locally = true
	add_child_autofree(sv)
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	if units_in_bench:
		run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	else:
		for i in UNITS.size():
			run.debug("add_bench", {"unit_id": UNITS[i], "star": 1 + (i % 2)})
		run.auto_place_best()
	if not insets.is_empty():
		demo._apply_safe_insets(insets)
	demo._refresh_phase()
	await _settle()
	return [sv, demo]


func _enter_phase(demo: Control, phase: String, insets: Dictionary) -> void:
	var run: RunLoop = demo._run
	match phase:
		"shop":
			if int(run.snapshot()["phase"]) == RunLoop.Phase.LINEUP:
				assert_true(run.return_to_shop_from_lineup())
		"lineup":
			if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
				assert_true(run.go_to_lineup())
		"battle":
			if int(run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
				if int(run.snapshot()["phase"]) != RunLoop.Phase.LINEUP:
					assert_true(run.go_to_lineup())
				demo._on_fight()
				demo._playing = false  ## 冻结战斗播放，量的是静止布局
	if not insets.is_empty():
		demo._apply_safe_insets(insets)
	demo._refresh_phase()
	await _settle()


func _occupied_stars(demo: Control) -> Array:
	var out: Array = []
	for side in ArenaBoard.SIDES:
		if side == "enemy" and not demo._enemy_wrap.visible:
			continue
		var slots: Dictionary = demo._player_slots if side == "player" else demo._enemy_slots
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			if not panel.is_visible_in_tree():
				continue
			var star := panel.get_node_or_null("VBoxContainer/Star") as Label
			if star == null or not star.is_visible_in_tree():
				continue
			out.append({"key": "%s:%d" % [side, slot], "panel": panel, "star": star})
	return out


func _clip_ancestors(c: Control) -> Array:
	var out: Array = []
	var node: Node = c
	while node != null:
		if node is Control and (node as Control).clip_contents:
			out.append(node)
		node = node.get_parent()
	return out


func _assert_in_safe(c: Control, safe: Rect2, label: String) -> void:
	var gr := c.get_global_rect()
	assert_true(
		safe.grow(EDGE_TOL).encloses(gr),
		"%s 必须完整落在安全区内：rect=%s safe=%s" % [label, str(gr), str(safe)]
	)
	var in_vp := Rect2(Vector2.ZERO, Vector2(VIEWPORT))
	assert_true(
		in_vp.grow(EDGE_TOL).encloses(gr), "%s 必须完整落在视口内（不被视口裁切）：rect=%s" % [label, str(gr)]
	)
	var clipped := gr
	for anc in _clip_ancestors(c):
		clipped = clipped.intersection((anc as Control).get_global_rect())
	assert_almost_eq(clipped.size.x, gr.size.x, 1.0, "%s 不得被 clip_contents 祖先横向裁切" % label)
	assert_almost_eq(clipped.size.y, gr.size.y, 1.0, "%s 不得被 clip_contents 祖先纵向裁切" % label)


func test_canvas_fits_inside_ios_safe_area_and_root_keeps_logical_coords() -> void:
	var insets := _ios_insets()
	assert_gt(float(insets["top"]), 100.0, "模拟的刘海安全区 top ≈108 设计像素")
	assert_gt(float(insets["bottom"]), 60.0, "模拟的底部横条安全区 bottom ≈62 设计像素")
	var boot := await _boot(insets)
	var demo: Control = boot[1]
	var canvas := demo.find_child("LogicalCanvas", true, false) as LogicalCanvas
	var safe := _safe_px(insets)
	var cr := canvas.get_global_rect()
	assert_true(
		safe.grow(EDGE_TOL).encloses(cr), "整个逻辑画布缩进安全区内：canvas=%s safe=%s" % [str(cr), str(safe)]
	)
	var want_k := minf(safe.size.x / 720.0, safe.size.y / 1560.0)
	assert_almost_eq(canvas.scale.x, want_k, 0.001, "画布等比缩放 = 安全区可用尺寸 / 设计尺寸")
	assert_almost_eq(canvas.size.x, 720.0, 0.001, "画布逻辑宽仍是 720")
	assert_almost_eq(canvas.size.y, 1560.0, 0.001, "画布逻辑高仍是 1560")
	## 安全区上下内缩真的留出来了（内容不压刘海、不压横条）
	assert_true(cr.position.y >= safe.position.y - EDGE_TOL, "画布顶 ≥ 安全区顶")
	assert_true(cr.end.y <= safe.end.y + EDGE_TOL, "画布底 ≤ 安全区底")
	## _root 保持满画布 720×1560，不再被 offset 推下去
	var root_c: Control = demo._root
	assert_almost_eq(root_c.offset_top, 0.0, 0.01, "_root 不能被安全区 offset 推下去")
	assert_almost_eq(root_c.offset_bottom, 0.0, 0.01, "_root 不能被安全区 offset 顶上来")
	assert_almost_eq(root_c.size.y, 1560.0, 0.01, "_root 保持 1560 逻辑高")
	## 纯换算：fit_in_safe 与真机 726×1575 逻辑视口（1179×2556 ÷ 1.623）一致
	var device_host := Vector2(726.4, 1574.8)
	var fit := LogicalCanvas.fit_in_safe(device_host, insets)
	var top_px := float(insets["top"]) * minf(device_host.x / 720.0, device_host.y / 1560.0)
	var bottom_px := float(insets["bottom"]) * minf(device_host.x / 720.0, device_host.y / 1560.0)
	assert_almost_eq(float(fit["position"].y), top_px, 0.5, "真机视口：内容顶 = 刘海安全区")
	assert_almost_eq(
		float(fit["position"].y) + 1560.0 * float(fit["scale"]),
		device_host.y - bottom_px,
		0.5,
		"真机视口：内容底 = 视口底 - 横条安全区"
	)
	## 异常安全区（超出 25% 上限 / 巨大值）退回全屏，不把内容挤没
	var insane := LogicalCanvas.fit_in_safe(
		Vector2(720, 1560), {"top": 900.0, "bottom": 900.0, "left": 0.0, "right": 0.0}
	)
	assert_almost_eq(float(insane["scale"]), 1.0, 0.001, "异常安全区退回无内缩")
	var zero := LogicalCanvas.fit_in_safe(
		Vector2(1170, 2532), {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	)
	assert_almost_eq(float(zero["scale"]), 1170.0 / 720.0, 0.002, "桌面无安全区：保持原等比缩放")
	demo.queue_free()


func test_stars_hug_piece_body_in_all_phases_with_safe_area() -> void:
	var insets := _ios_insets()
	var safe := _safe_px(insets)
	var boot := await _boot(insets)
	var demo: Control = boot[1]
	for phase in PHASES:
		await _enter_phase(demo, str(phase), insets)
		var pairs := _occupied_stars(demo)
		assert_gte(pairs.size(), 5, "%s 相位至少 5 个可见★" % str(phase))
		for pair in pairs:
			var panel: PanelContainer = pair["panel"]
			var star: Label = pair["star"]
			var key := "%s/%s" % [str(phase), str(pair["key"])]
			var k := UnitCard.arena_scale(panel)
			var want_g := panel.get_global_transform() * UnitCard.arena_star_rect(panel, k)
			var got := star.get_global_rect()
			var dev := got.get_center() - want_g.get_center()
			assert_lte(
				maxf(absf(dev.x), absf(dev.y)),
				TOL_PX,
				(
					"%s ★ 必须锚在立绘本体上（偏差 %s px ≤ 2px）：got=%s want=%s"
					% [key, str(dev), str(got), str(want_g)]
				)
			)
			## ★ 必须压在立绘包围框内（紧贴棋子本体，不再飘到格子外/血条行左侧）
			var sprite := panel.get_node("VBoxContainer/Sprite") as Control
			var spr := sprite.get_global_rect()
			assert_true(
				got.intersects(spr), "%s ★ 与立绘包围框必须相交：star=%s sprite=%s" % [key, str(got), str(spr)]
			)
			assert_true(
				spr.grow(0.5).encloses(got),
				"%s ★ 必须完整落在立绘包围框内（贴着棋子）：star=%s sprite=%s" % [key, str(got), str(spr)]
			)
			## ★ 自己也在安全区 / 视口内
			_assert_in_safe(star, safe, "%s ★" % key)
	demo.queue_free()


func test_star_and_piece_shift_together_with_safe_area() -> void:
	## 同一逻辑构图：带安全区时★与立绘的相对关系（画布逻辑坐标）必须与不带安全区完全一致，
	## 且★的全局坐标 = 画布安全区 transform 作用于同一逻辑点（★与立绘共用同一坐标系、随安全区一起位移）。
	var insets := _ios_insets()
	var base_boot := await _boot()
	var base_demo: Control = base_boot[1]
	var base_canvas := base_demo.find_child("LogicalCanvas", true, false) as LogicalCanvas
	await _enter_phase(base_demo, "lineup", {})
	var base_pair := _logic_pair(base_demo, base_canvas)
	base_demo.queue_free()
	await get_tree().process_frame
	var boot := await _boot(insets)
	var demo: Control = boot[1]
	var canvas := demo.find_child("LogicalCanvas", true, false) as LogicalCanvas
	await _enter_phase(demo, "lineup", insets)
	var pair := _logic_pair(demo, canvas)
	assert_lte(
		(pair["star_center"] as Vector2).distance_to(base_pair["star_center"] as Vector2),
		0.5,
		"★ 在画布逻辑坐标里不随安全区变形（与立绘同坐标系）"
	)
	assert_lte(
		(pair["offset"] as Vector2).distance_to(base_pair["offset"] as Vector2),
		0.5,
		"★ 相对立绘（布局锚点）的偏移在带/不带安全区时完全一致"
	)
	assert_lte(
		(pair["sprite_anchor"] as Vector2).distance_to(base_pair["sprite_anchor"] as Vector2),
		0.5,
		"立绘布局锚点的画布逻辑坐标不随安全区变形"
	)
	assert_lt(absf((pair["offset"] as Vector2).length()), 60.0, "★ 与立绘中心距离 < 60px（紧贴本体）")
	## 带安全区时 ★ 的全局坐标 = 新的画布 transform × 原逻辑点（整体位移/缩放，无独立漂移）
	var want_global: Vector2 = canvas.get_global_transform() * (base_pair["star_center"] as Vector2)
	var got_global: Vector2 = pair["star_global"] as Vector2
	assert_gt((got_global - (base_pair["star_global"] as Vector2)).length(), 10.0, "★ 确实随安全区发生了位移")
	assert_lte(
		got_global.distance_to(want_global),
		1.0,
		"★ 的全局位移完全由画布安全区 transform 决定：got=%s want=%s" % [str(got_global), str(want_global)]
	)
	demo.queue_free()


func _logic_pair(demo: Control, canvas: LogicalCanvas) -> Dictionary:
	var panel: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	var star := panel.get_node("VBoxContainer/Star") as Label
	var inv := canvas.get_global_transform().affine_inverse()
	var star_g := star.get_global_rect().get_center()
	var star_c := inv * star_g
	## 立绘「布局锚点」（不含 UnitMotion 呼吸的瞬时缩放）：arena_sprite_rect → 全局
	var k := UnitCard.arena_scale(panel)
	var art_g := panel.get_global_transform() * UnitCard.arena_sprite_rect(panel, k)
	var art_c := inv * art_g.get_center()
	return {
		"star_center": star_c,
		"sprite_anchor": art_c,
		"offset": star_c - art_c,
		"star_global": star_g,
	}


func test_lineup_buttons_visible_unclipped_and_clickable_with_safe_area() -> void:
	var insets := _ios_insets()
	var safe := _safe_px(insets)
	var boot := await _boot(insets, true)
	var sv: SubViewport = boot[0]
	var demo: Control = boot[1]
	await _enter_phase(demo, "lineup", insets)
	assert_true(demo._bench_dock.is_visible_in_tree(), "布阵深色底 LineupDock 可见")
	assert_true(demo._bench_block.is_visible_in_tree(), "备战席 BenchBlock 可见")
	assert_true(demo._lineup_actions.is_visible_in_tree(), "底部操作栏 LineupActions 可见")
	_assert_in_safe(demo._bench_dock, safe, "LineupDock")
	_assert_in_safe(demo._bench_block, safe, "BenchBlock")
	_assert_in_safe(demo._lineup_actions, safe, "LineupActions")
	var buttons: Array = []
	for child in demo._lineup_actions.get_children():
		if child is Button:
			buttons.append(child)
	assert_eq(buttons.size(), 3, "布阵底部三个按钮：回商店 / 一键上阵 / 开战")
	var texts: Array = []
	for b in buttons:
		var btn := b as Button
		texts.append(btn.text)
		assert_true(btn.is_visible_in_tree(), "按钮「%s」可见" % btn.text)
		_assert_in_safe(btn, safe, "按钮「%s」" % btn.text)
		assert_true(
			btn.get_global_rect().grow(0.5).encloses(
				Rect2(btn.get_global_rect().position, btn.get_global_rect().size)
			),
			"按钮「%s」有可点矩形" % btn.text
		)
	assert_true(
		texts.has("回商店") and texts.has("一键上阵") and texts.has("开战"), "三按钮文案齐全：%s" % str(texts)
	)
	## 真实鼠标点击（走 GUI 命中，不直调处理函数）：一键上阵 → 回商店 → 再进布阵 → 开战
	await _click(sv, demo._lineup_actions.get_child(1).get_global_rect().get_center())
	assert_true(
		str(demo._shop_hint.text).find("一键上阵") >= 0, "点「一键上阵」真的生效：%s" % demo._shop_hint.text
	)
	assert_eq(demo._run.field_unit_id(Board.Slot.FRONT_LEFT), "corgi_wiggle", "一键上阵把备战席的棋放上场")
	await _click(sv, demo._lineup_actions.get_child(0).get_global_rect().get_center())
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "点「回商店」真的回到商店相位")
	await _enter_phase(demo, "lineup", insets)
	await _click(sv, demo._btn_fight.get_global_rect().get_center())
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "点「开战」真的进入战斗相位")
	demo.queue_free()


func test_battle_bar_and_shop_card_inside_safe_area() -> void:
	var insets := _ios_insets()
	var safe := _safe_px(insets)
	var boot := await _boot(insets)
	var demo: Control = boot[1]
	await _enter_phase(demo, "shop", insets)
	assert_true(demo._shop_card.is_visible_in_tree(), "商店卡可见")
	_assert_in_safe(demo._shop_card, safe, "ShopCard")
	assert_true(demo._btn_go_lineup.is_visible_in_tree(), "「去上阵」按钮可见")
	_assert_in_safe(demo._btn_go_lineup, safe, "「去上阵」")
	await _enter_phase(demo, "battle", insets)
	assert_true(demo._battle_dock.is_visible_in_tree(), "战斗深色底 BattleDock 可见")
	assert_true(demo._battle_bar.is_visible_in_tree(), "战斗条 BattleBar 可见")
	_assert_in_safe(demo._battle_dock, safe, "BattleDock")
	_assert_in_safe(demo._battle_bar, safe, "BattleBar")
	for child in demo._battle_bar.get_children():
		if child is Button and (child as Button).is_visible_in_tree():
			_assert_in_safe(child as Control, safe, "战斗条按钮「%s」" % (child as Button).text)
	demo.queue_free()


func _leader_controls(node: Node) -> Array:
	var out: Array = []
	for child in node.get_children():
		if child is Control:
			out.append(child)
		out.append_array(_leader_controls(child))
	return out


func test_leader_screen_texts_and_buttons_inside_safe_area_with_ios_insets() -> void:
	var insets := _ios_insets()
	var safe := _safe_px(insets)
	var sv := SubViewport.new()
	sv.size = VIEWPORT
	sv.handle_input_locally = true
	add_child_autofree(sv)
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(shell)
	await get_tree().process_frame
	shell._show_leader()
	shell._leader_screen.apply_safe_insets(insets)
	await _settle()
	var canvas := shell.find_child("LogicalCanvas", true, false) as LogicalCanvas
	assert_not_null(canvas, "带队人屏须走 LogicalCanvas 安全区画布")
	if canvas != null:
		assert_true(
			safe.grow(EDGE_TOL).encloses(canvas.get_global_rect()),
			"带队人画布整体缩进安全区内：canvas=%s safe=%s" % [str(canvas.get_global_rect()), str(safe)]
		)
		assert_almost_eq(canvas.size.x, 720.0, 0.001, "带队人画布逻辑宽仍是 720")
		assert_almost_eq(canvas.size.y, 1560.0, 0.001, "带队人画布逻辑高仍是 1560")
	var leader := shell.get_node("LeaderScreen") as Control
	assert_not_null(leader)
	var seen: Array = []
	for node in _leader_controls(leader):
		if not (node is Label or node is Button):
			continue
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		var text := ""
		if c is Label:
			text = (c as Label).text
		else:
			text = (c as Button).text
		seen.append(text)
		_assert_in_safe(c, safe, "带队人屏 %s「%s」" % [c.name, text])
		var gr := c.get_global_rect()
		assert_true(
			gr.position.y >= safe.position.y - EDGE_TOL,
			"「%s」顶部不得伸进刘海安全区：rect=%s safe=%s" % [text, str(gr), str(safe)]
		)
		assert_true(
			gr.end.y <= safe.end.y + EDGE_TOL,
			"「%s」底部不得伸进 Home Indicator 安全区：rect=%s safe=%s" % [text, str(gr), str(safe)]
		)
	for must in ["带队人", "暖垫店长", "公园巡查员", "浴场救生员", "返回", "出发"]:
		assert_true(seen.has(must), "带队人屏须检查到「%s」" % must)
	assert_gte(seen.size(), 10, "标题 + 三张卡 9 条文本 + 两个按钮都应落在安全区内：%d" % seen.size())
	var title := shell.find_child("LeaderTitle", true, false) as Control
	assert_not_null(title)
	if title != null:
		assert_true(_leader_controls(leader).has(title), "LeaderTitle 在带队人屏内")
		assert_gte(
			title.get_global_rect().position.y,
			safe.position.y - EDGE_TOL,
			"带队人标题在刘海下沿之下：rect=%s safe=%s" % [str(title.get_global_rect()), str(safe)]
		)
	for btn_name in ["BtnLeaderBack", "BtnLeaderGo"]:
		var btn := shell.find_child(btn_name, true, false) as Control
		assert_not_null(btn, "%s 存在" % btn_name)
		if btn != null:
			assert_lte(
				btn.get_global_rect().end.y, safe.end.y + EDGE_TOL, "%s 底部在横条安全区之上" % btn_name
			)
	shell.queue_free()
