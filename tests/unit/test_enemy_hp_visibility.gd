extends GutTest

## 回归：战斗相位敌方 5 个槽位（含上排后排）的血条 / HP 数字 / 星级 / 状态都在竞技场可视矩形内，
## 不被任何祖先 clip_contents 裁切，且血条不压在顶部木栅栏带（舞台顶部 72 逻辑像素内）。
## 背景：敌方后排脚底锚点贴近舞台上沿，旧锚点把血条顶到栅栏上（未裁剪但对比度丢失、肉眼不可见），
## 修法为 arena_layout.json 的行参数 info_offset_y 把整条信息带内移。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
const FENCE_BAND_PX := 72.0
const EPS := 0.5


func _boot() -> Array:
	var demo: Control = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for i in UNITS.size():
		run.debug("add_bench", {"unit_id": UNITS[i], "star": 1 + (i % 2)})
	run.auto_place_best()
	assert_true(run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	return [demo, run]


func _lose_round(demo: Control, run: RunLoop) -> void:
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


func _enter_round3_battle() -> Array:
	var boot := await _boot()
	var demo: Control = boot[0]
	var run: RunLoop = boot[1]
	await _lose_round(demo, run)
	await _lose_round(demo, run)
	assert_eq(int(run.snapshot()["round_index"]), 3, "进入第 3 回合（敌阵 5 格全满）")
	assert_true(run.begin_battle())
	demo._pre_battle_field = LineupCards.snapshot_field(run)
	demo._refresh_phase()
	for _i in 4:
		await get_tree().process_frame
	return [demo, run]


func _assert_not_clipped(rect: Rect2, node: Control, label: String) -> void:
	var cur: Node = node.get_parent()
	while cur != null:
		if cur is Control:
			var ctrl := cur as Control
			if ctrl.clip_contents:
				assert_true(
					ctrl.get_global_rect().encloses(rect),
					"%s 被祖先 %s clip 裁切：%s vs %s" % [label, ctrl.name, rect, ctrl.get_global_rect()]
				)
		cur = cur.get_parent()


func _info_nodes(panel: Control) -> Dictionary:
	return {
		"Bar": panel.get_node_or_null("VBoxContainer/Bar") as Control,
		"Hp": panel.get_node_or_null("VBoxContainer/Hp") as Control,
		"Star": panel.get_node_or_null("VBoxContainer/Star") as Control,
		"Status": panel.get_node_or_null("VBoxContainer/Status") as Control,
	}


func test_enemy_back_row_info_offset_comes_from_layout_json() -> void:
	assert_gt(ArenaLayout.info_offset_y_for("enemy", 3), 0.0, "敌方后排 info_offset_y 来自 JSON 且为正")
	assert_almost_eq(ArenaLayout.info_offset_y_for("enemy", 0), 0.0, 0.001, "敌方前排不需要内移")
	assert_almost_eq(ArenaLayout.info_offset_y_for("player", 0), 0.0, 0.001, "我方信息带保持原位")


func test_all_five_enemy_slots_hp_info_inside_arena_and_unclipped_in_battle() -> void:
	var pair := await _enter_round3_battle()
	var demo: Control = pair[0]
	var run: RunLoop = pair[1]
	var stage := demo.find_child("ArenaStage", true, false) as Control
	assert_not_null(stage)
	if stage == null:
		return
	var stage_rect := stage.get_global_rect()
	var battle: Battle = run.battle()
	assert_not_null(battle)
	for slot in Board.SLOT_COUNT:
		assert_not_null(battle.get_combatant(Battle.Side.ENEMY, slot), "第 3 回合敌方槽位 %d 应有棋子" % slot)
		var panel: PanelContainer = demo._enemy_slots[slot]
		assert_true(panel.is_visible_in_tree(), "敌方槽位 %d 可见" % slot)
		var nodes := _info_nodes(panel)
		var st := nodes["Status"] as Label
		if st != null:
			st.text = "状态"
			st.visible = true
		await get_tree().process_frame
		for key in ["Bar", "Hp", "Star", "Status"]:
			var node: Control = nodes[key]
			assert_not_null(node, "敌方槽位 %d 缺少 %s" % [slot, key])
			if node == null:
				continue
			assert_true(node.is_visible_in_tree(), "敌方槽位 %d 的 %s 战斗中可见" % [slot, key])
			var rect := node.get_global_rect()
			assert_true(
				stage_rect.grow(EPS).encloses(rect),
				"敌方槽位 %d 的 %s 须完全在竞技场可视矩形内：%s vs %s" % [slot, key, rect, stage_rect]
			)
			_assert_not_clipped(rect, node, "敌方槽位 %d %s" % [slot, key])
			if key == "Bar":
				var top_in_stage := rect.position.y - stage_rect.position.y
				assert_gte(
					top_in_stage,
					FENCE_BAND_PX,
					"敌方槽位 %d 血条不得压在顶部栅栏带（距舞台顶 %.1fpx）" % [slot, top_in_stage]
				)
