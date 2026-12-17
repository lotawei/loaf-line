extends GutTest

## 落败后「上阵的棋子看不到」：
##   1) 创可贴规则会在结算时把阵亡棋子从站位上摘下来送回备战席（sim/run_memory.gd），
##      表现层必须把摘空的格子画成「回备战席」幽灵格，而不是普通空位——否则玩家在棋盘上
##      一个棋都看不见，只能从备战席 / 一键上阵反推「其实棋子还在」。
##   2) 受击链中途被打断、或者两条链同时压在同一个数字上，都不许把残留 scale / position /
##      rotation 留在卡片上（重叠链会把对方的中间态当成基准，越叠越大）。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const GHOST_META := "bench_return_ghost"


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


## 摆两只上场 → 全部阵亡 → 落败结算。
func _field_two_and_lose(demo: Node) -> Dictionary:
	var run: RunLoop = demo._run
	var ids := ["snore_cotton", "corgi_wiggle"]
	var slots := [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE]
	for i in ids.size():
		run.debug("add_bench", {"unit_id": ids[i], "star": 1})
		run.place_from_bench(0, slots[i])
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "开战应进入战场")
	for slot in Board.SLOT_COUNT:
		var c: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, slot)
		if c != null:
			c.mark_fainted()
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	return {"slots": slots, "ids": ids}


func _back_to_lineup(demo: Node) -> void:
	var run: RunLoop = demo._run
	assert_true(run.return_to_shop(), "落败结算应能回商店")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	assert_true(run.go_to_lineup(), "商店应能再去上阵")
	demo._refresh_phase()


## 场景：落败 → 回商店 → 再上阵，原来上阵的棋子必须还在棋盘上看得到。
func test_bandaged_pieces_stay_visible_on_the_lineup_board() -> void:
	var demo := _demo()
	var info := _field_two_and_lose(demo)
	var run: RunLoop = demo._run
	## 前提：规则确实把阵亡棋子摘走了（这是创可贴规则，不是我们要改的）
	assert_eq(run.field_unit_id(int(info["slots"][0])), "", "前提：阵亡棋子不再占原位")
	assert_true(run.bench_count() >= 2, "前提：阵亡棋子回备战席")
	_back_to_lineup(demo)
	await get_tree().process_frame

	for i in (info["slots"] as Array).size():
		var slot := int((info["slots"] as Array)[i])
		var unit_id := str((info["ids"] as Array)[i])
		var panel: PanelContainer = demo._player_slots[slot]
		var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
		var name_l: Label = panel.find_child("Name", true, false)
		var star_l: Label = panel.find_child("Star", true, false)
		var status: Label = panel.find_child("Status", true, false)
		assert_true(panel.visible, "槽 %d 的卡片必须可见" % slot)
		assert_almost_eq(panel.modulate.a, 1.0, 0.001, "槽 %d 卡片不许带残留 alpha" % slot)
		assert_eq(panel.scale, Vector2.ONE, "槽 %d 卡片不许带残留缩放" % slot)
		assert_eq(panel.rotation, 0.0, "槽 %d 卡片不许带残留旋转" % slot)
		assert_not_null(sprite.texture, "%s 回备战席后棋盘上也要看得见立绘" % unit_id)
		assert_true(sprite.visible, "槽 %d 立绘必须可见" % slot)
		assert_between(sprite.self_modulate.a, 0.35, 1.0, "槽 %d 立绘要看得见（幽灵格是淡影，不是隐形）" % slot)
		assert_false(name_l.visible, "槽 %d 棋盘不显示棋子名" % slot)
		assert_eq(name_l.text, "", "槽 %d 名字标签清空" % slot)
		assert_not_null(star_l, "槽 %d 保留星级标签" % slot)
		assert_true(star_l.visible, "槽 %d 幽灵格仍标出星级" % slot)
		assert_gt(star_l.text.length(), 0, "槽 %d 应写出星级" % slot)
		assert_string_contains(status.text, "备战席", "槽 %d 必须写明它回备战席了，实为「%s」" % [slot, status.text])
		assert_true(bool(panel.get_meta(GHOST_META, false)), "槽 %d 应标记为回备战席幽灵格" % slot)
		var mark := EmptySlotMark.of(panel)
		if mark != null:
			assert_false(mark.visible, "幽灵格不许再画空位站位记号")
	demo.queue_free()


## 一键上阵必须能把这些幽灵格换成真棋子，并且幽灵标记消失。
func test_auto_place_turns_ghosts_back_into_real_cards() -> void:
	var demo := _demo()
	var info := _field_two_and_lose(demo)
	_back_to_lineup(demo)
	await get_tree().process_frame
	demo._on_auto_place()
	await get_tree().process_frame
	var run: RunLoop = demo._run
	var placed := 0
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) == "":
			continue
		placed += 1
		var panel: PanelContainer = demo._player_slots[slot]
		var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
		assert_false(bool(panel.get_meta(GHOST_META, false)), "重新上阵的格子不许再是幽灵格")
		assert_almost_eq(sprite.self_modulate.a, 1.0, 0.001, "真棋子立绘必须满不透明")
	assert_eq(placed, (info["ids"] as Array).size(), "一键上阵应把两只都摆回去")
	demo.queue_free()


## 上阵页提示条必须告诉玩家棋子去哪儿了，而不是让棋盘空着不解释。
func test_lineup_hint_explains_the_bandaged_pieces() -> void:
	var demo := _demo()
	_field_two_and_lose(demo)
	_back_to_lineup(demo)
	await get_tree().process_frame
	## LINEUP 中间页取消后，棋盘幽灵格自己写出「备战席」去向（不再靠顶部提示行）。
	var ghost_status: Label = demo._player_slots[Board.Slot.FRONT_LEFT].find_child(
		"Status", true, false
	)
	assert_not_null(ghost_status)
	assert_string_contains(ghost_status.text, "备战席", "幽灵格应写明棋子回备战席了，实为「%s」" % ghost_status.text)
	demo.queue_free()


## 存活棋子回上阵页：立绘、alpha、缩放、位置全都要是干净的待机态。
func test_survivors_reset_to_clean_idle_cards() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_RIGHT)
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	## 前排阵亡、后排存活，并让受击特效真的压在存活那张卡上
	run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).mark_fainted()
	(
		demo
		. _present_event(
			{
				"type": "hit",
				"side": Battle.Side.PLAYER,
				"slot": Board.Slot.BACK_RIGHT,
				"amount": 3,
				"target_side": Battle.Side.PLAYER,
				"target_slot": Board.Slot.BACK_RIGHT,
			}
		)
	)
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	_back_to_lineup(demo)
	## 让还在飞的受击链走到收尾（它必须自己还卡，不许留下压扁）
	await wait_process_frames(40)
	var panel: PanelContainer = demo._player_slots[Board.Slot.BACK_RIGHT]
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	assert_eq(run.field_unit_id(Board.Slot.BACK_RIGHT), "sparrow_chorus", "存活棋子留在原位")
	assert_true(panel.visible)
	assert_almost_eq(panel.modulate.a, 1.0, 0.001, "存活卡片不许卡在压暗/淡出")
	assert_eq(panel.scale, Vector2.ONE, "存活卡片不许卡在压扁")
	assert_eq(panel.rotation, 0.0, "存活卡片不许卡在歪斜")
	assert_almost_eq(sprite.self_modulate.a, 1.0, 0.001, "存活棋子立绘必须完全不透明（不是倒地灰）")
	assert_not_null(sprite.texture, "存活棋子立绘必须换成待机帧")
	assert_false(bool(panel.get_meta(GHOST_META, false)), "存活棋子不是幽灵格")
	demo.queue_free()


## —— 受击链残留：重叠 / 中途打断 ——
func _card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(120, 120)
	var col := VBoxContainer.new()
	col.name = "VBoxContainer"
	panel.add_child(col)
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.custom_minimum_size = Vector2(100, 100)
	sprite.size = Vector2(100, 100)
	col.add_child(sprite)
	var flo := Label.new()
	flo.name = "Float"
	flo.text = "-12"
	flo.size = Vector2(100, 100)
	sprite.add_child(flo)
	panel.size = Vector2(120, 120)
	return panel


func _impact() -> Dictionary:
	return VfxRecipe.load_recipe("impact_burst").get("impact", {})


func test_overlapping_hit_chains_do_not_compound_card_state() -> void:
	var panel := _card()
	add_child_autofree(panel)
	await wait_process_frames(1)
	panel.position = Vector2(40, 60)
	var base := panel.position
	var flo: Label = panel.find_child("Float", true, false)

	var first := VfxHitFeedback.new()
	add_child_autofree(first)
	first.start(_impact(), panel)
	first.advance(60.0)

	## 第二条链在第一条还在抖的时候起跑：它必须沿用同一个基准，不许把中间态当基准
	var second := VfxHitFeedback.new()
	add_child_autofree(second)
	second.start(_impact(), panel)
	for step in 14:
		first.advance(12.0)
		second.advance(12.0)
	first.release()
	second.release()

	assert_eq(panel.position, base, "两条链叠完之后卡片位置必须精确回到布局位")
	assert_eq(panel.rotation, 0.0, "两条链叠完之后卡片角度必须精确回正")
	assert_eq(flo.scale, Vector2.ONE, "两条链叠完之后数字缩放必须精确是 1（不许 1.38 的幂次累加）")
	assert_eq(flo.modulate, Color(1, 1, 1, 1), "两条链叠完之后数字颜色必须复原")


func test_interrupted_hit_chain_leaves_no_residue_while_another_runs() -> void:
	var panel := _card()
	add_child_autofree(panel)
	await wait_process_frames(1)
	panel.position = Vector2(40, 60)
	var base := panel.position
	var flo: Label = panel.find_child("Float", true, false)

	var first := VfxHitFeedback.new()
	add_child_autofree(first)
	first.start(_impact(), panel)
	first.advance(50.0)

	## 第二条链在第一条抖到一半时插进来，中途被回收（特效播完 / 被 MAX_LIVE 顶掉）。
	## 它绝不能把第一条的中间态当成「原值」写回去 —— 真机上这就是卡片永久歪着的那一下。
	var brief := VfxHitFeedback.new()
	add_child_autofree(brief)
	brief.start(_impact(), panel)
	brief.advance(20.0)

	first.advance(400.0)
	first.release()
	brief.advance(20.0)
	brief.release()

	assert_eq(panel.position, base, "被打断的链不许把卡片位置留在偏移上")
	assert_eq(panel.rotation, 0.0, "被打断的链不许把卡片留在歪斜上")
	assert_eq(flo.scale, Vector2.ONE, "被打断的链不许把数字留在放大态")
	assert_eq(flo.modulate, Color(1, 1, 1, 1), "被打断的链不许把数字留在半透明态")
