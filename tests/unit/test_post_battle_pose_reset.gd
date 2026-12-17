extends GutTest

## 战斗后「棋子放歪/偏移」回归：
## 受击链（VfxHitFeedback 抖动/歪斜 + VfxEffect 压扁）活着跨相位时，收尾会把战斗相位的
## 旧布局位置写回卡片；商店用的是紧凑舞台（stage_compact），于是棋子永久偏出草墩。
## 这里钉死：打完一场（含阵亡摊平、受击链在飞、auto_place 重新上阵）回商店/布阵后，
## 双方 10 张卡片的卡片层与立绘层都必须精确回到中性待机，且再打一场仍正常。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const PLAYER_IDS := ["snore_cotton", "corgi_wiggle", "hamster_cheek"]
const PLAYER_SLOTS := [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _place_three(demo: Node) -> void:
	var run: RunLoop = demo._run
	for i in PLAYER_IDS.size():
		run.debug("add_bench", {"unit_id": PLAYER_IDS[i], "star": 1})
		run.place_from_bench(0, int(PLAYER_SLOTS[i]))
	run.go_to_lineup()
	demo._refresh_phase()


func _present_hit(demo: Node, side: int, slot: int) -> void:
	(
		demo
		. _present_event(
			{
				"type": "hit",
				"side": side,
				"slot": slot,
				"amount": 3,
				"target_side": side,
				"target_slot": slot,
			}
		)
	)


func _wait_until_hit_chain(panel: PanelContainer) -> bool:
	for _i in 24:
		await get_tree().process_frame
		if panel.has_meta(VfxHitFeedback.BASE_META):
			return true
	return false


func _drive_hit_chain_to_mid(demo: Node, panel: PanelContainer) -> void:
	## 把正在飞的受击链按固定 30ms 推进再断言：不靠真实帧率，免得全套一起跑时帧间隔抖动。
	for node in demo.find_children("HitChain", "", true, false):
		var fb := node as VfxHitFeedback
		if fb != null and fb._target == panel:
			fb._age_ms = 0.0
			fb.advance(30.0)
			return


func _assert_all_cards_clean(demo: Node, where: String) -> void:
	for side_pair in [["player", demo._player_slots], ["enemy", demo._enemy_slots]]:
		var side_name: String = side_pair[0]
		var slots: Dictionary = side_pair[1]
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
			var motion := UnitMotion.of(sprite)
			var tag := "%s %s:%d" % [where, side_name, slot]
			assert_eq(panel.rotation, 0.0, "%s 卡片角度归零" % tag)
			assert_eq(panel.scale, Vector2.ONE, "%s 卡片缩放归零" % tag)
			assert_eq(panel.pivot_offset, Vector2.ZERO, "%s 卡片轴心归零" % tag)
			assert_eq(panel.modulate, Color(1, 1, 1, 1), "%s 卡片透明度归零" % tag)
			assert_false(panel.has_meta(VfxHitFeedback.BASE_META), "%s 不许留受击链基准 meta" % tag)
			var stage_size: Vector2 = panel.get_meta(
				"stage_size", ArenaLayout.stage_rect(false).size
			)
			var expect_pos := ArenaBoard.hot_rect_px(side_name, slot, stage_size).position
			assert_eq(panel.position, expect_pos, "%s 必须落在当前相位的草墩位置" % tag)
			assert_eq(sprite.rotation_degrees, 0.0, "%s 立绘角度归零" % tag)
			assert_eq(sprite.scale, Vector2.ONE, "%s 立绘缩放归零" % tag)
			assert_eq(sprite.modulate, Color(1, 1, 1, 1), "%s 立绘透明度归零" % tag)
			assert_not_null(motion, "%s 棋盘立绘应挂 UnitMotion" % tag)
			if motion != null:
				assert_eq(motion.state(), UnitMotion.STATE_IDLE, "%s 动效状态回待机" % tag)
				assert_false(motion.is_settled(), "%s 死亡摊平 settled 必须清掉" % tag)


func _assert_no_late_drift(demo: Node, where: String) -> void:
	## 残余受击链/特效若还活着，会在之后几帧把卡片写歪或写回旧位置；等半秒再验一次。
	await get_tree().create_timer(0.6).timeout
	for side_pair in [["player", demo._player_slots], ["enemy", demo._enemy_slots]]:
		var side_name: String = side_pair[0]
		var slots: Dictionary = side_pair[1]
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
			var motion := UnitMotion.of(sprite)
			var tag := "%s(late) %s:%d" % [where, side_name, slot]
			assert_eq(panel.rotation, 0.0, "%s 卡片角度不许被残余链带歪" % tag)
			assert_eq(panel.scale, Vector2.ONE, "%s 卡片缩放不许被残余特效带偏" % tag)
			assert_eq(panel.modulate, Color(1, 1, 1, 1), "%s 卡片透明度不许残留" % tag)
			assert_false(panel.has_meta(VfxHitFeedback.BASE_META), "%s 不许残留基准 meta" % tag)
			var stage_size: Vector2 = panel.get_meta(
				"stage_size", ArenaLayout.stage_rect(false).size
			)
			var expect_pos := ArenaBoard.hot_rect_px(side_name, slot, stage_size).position
			assert_eq(panel.position, expect_pos, "%s 卡片位置不许被写回战斗旧基准" % tag)
			assert_eq(sprite.rotation_degrees, 0.0, "%s 立绘角度归零" % tag)
			assert_eq(sprite.modulate, Color(1, 1, 1, 1), "%s 立绘透明度归零" % tag)
			assert_between(sprite.scale.x, 0.97, 1.03, "%s 只允许待机呼吸幅度" % tag)
			if motion != null:
				assert_eq(motion.state(), UnitMotion.STATE_IDLE, "%s 动效状态回待机" % tag)
				assert_false(motion.is_settled(), "%s settled 必须清掉" % tag)


func test_post_battle_settle_shop_lineup_reset_dead_and_hit_cards() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	_place_three(demo)
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "开战进入战场")
	var battle: Battle = run.battle()
	var dead_slot := int(PLAYER_SLOTS[0])
	var alive_slot := int(PLAYER_SLOTS[1])
	var dead_unit := str(run.field_unit_id(dead_slot))
	## 阵亡一只并真的播到终值（有 rig 的走分件 faint hold；其余走旧 UnitMotion 90° 摊平）
	battle.get_combatant(Battle.Side.PLAYER, dead_slot).mark_fainted()
	demo._refresh_battle_cards()
	demo._fx.play(Battle.Side.PLAYER, dead_slot, &"faint")
	var dead_panel: PanelContainer = demo._player_slots[dead_slot]
	var dead_sprite: TextureRect = dead_panel.get_node("VBoxContainer/Sprite") as TextureRect
	var dead_motion := UnitMotion.of(dead_sprite)
	var dead_rig := UnitRig.of(dead_sprite)
	if dead_rig != null:
		dead_rig.advance(2000.0)
		assert_true(dead_rig.is_holding(), "前提：阵亡卡分件 rig 停在 faint 终值")
		var dead_root: Dictionary = (dead_rig.snapshot()["parts"] as Dictionary)["root"]
		assert_almost_eq(float(dead_root["alpha"]), 0.58, 0.001, "前提：阵亡卡已淡出")
	else:
		dead_motion.advance(1.0)
		assert_almost_eq(dead_sprite.rotation_degrees, 90.0, 0.01, "前提：阵亡卡已摊平 90°")
		assert_almost_eq(dead_sprite.modulate.a, 0.55, 0.001, "前提：阵亡卡已淡出")
		assert_true(dead_motion.is_settled(), "前提：阵亡卡停在终值")

	## 存活我方 + 敌方各挂一条活跃受击链（抖动/歪斜/压扁都在半路）
	var hit_player_panel: PanelContainer = demo._player_slots[alive_slot]
	var hit_enemy_panel: PanelContainer = demo._enemy_slots[0]
	_present_hit(demo, Battle.Side.PLAYER, alive_slot)
	assert_true(await _wait_until_hit_chain(hit_player_panel), "前提：我方受击链已起跑")
	_present_hit(demo, Battle.Side.ENEMY, 0)
	assert_true(await _wait_until_hit_chain(hit_enemy_panel), "前提：敌方受击链已起跑")
	_drive_hit_chain_to_mid(demo, hit_enemy_panel)
	assert_true(
		absf(hit_enemy_panel.rotation) > 0.0001 or hit_enemy_panel.scale != Vector2.ONE,
		"前提：受击卡此刻确实带歪斜/压扁"
	)

	## 立刻结算（受击链还在飞）→ 回商店（含 auto_place 重新上阵）
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	RunEndChrome.handle_settle_pressed(demo)
	_assert_all_cards_clean(demo, "SHOP")
	## 阵亡的棋子已被 auto_place 补回棋盘，且作为正常卡片（不是幽灵/摊平）
	var placed := 0
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) != "":
			placed += 1
	assert_eq(placed, PLAYER_IDS.size(), "阵亡棋子应被 auto_place 重新上阵")
	var dead_slot_now := -1
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) == dead_unit:
			dead_slot_now = slot
			break
	assert_gte(dead_slot_now, 0, "阵亡那只必须在棋盘上重新找到")
	var reborn_panel: PanelContainer = demo._player_slots[dead_slot_now]
	var reborn_sprite: TextureRect = reborn_panel.get_node("VBoxContainer/Sprite")
	assert_almost_eq(reborn_sprite.self_modulate.a, 1.0, 0.001, "重新上阵的卡不透明")
	assert_almost_eq(reborn_sprite.modulate.a, 1.0, 0.001, "重新上阵的卡不受死亡 0.55 淡出残留")

	await _assert_no_late_drift(demo, "SHOP")

	## 回布阵：仍然全部干净（新回合商店事件须先跳过才能去上阵）
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event(), "前提：新回合商店事件可跳过")
	assert_true(run.go_to_lineup(), "结算后应能正常去上阵")
	demo._refresh_phase()
	_assert_all_cards_clean(demo, "LINEUP")
	await _assert_no_late_drift(demo, "LINEUP")

	## 再打一场仍正常：能开战、能推进拍、能结算
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "第二场应能正常开战")
	demo._playback.step_once()
	await get_tree().process_frame
	assert_true(run.battle() != null, "第二场战斗对象仍有效")
	_present_hit(demo, Battle.Side.PLAYER, int(PLAYER_SLOTS[1]))
	await get_tree().process_frame
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE, "第二场应正常进结算")
	demo.queue_free()


func test_shop_refresh_cancels_live_hit_chain_before_relayout() -> void:
	## 不经结算刷新直接进商店（如放弃本场/脚本直切）：商店刷新自己必须先收链，
	## 否则收尾写回的「战斗舞台基准位置」会把紧凑商店里的棋子永久放歪。
	var demo := _demo()
	var run: RunLoop = demo._run
	_place_three(demo)
	demo._on_fight()
	var enemy_panel: PanelContainer = demo._enemy_slots[0]
	var enemy_sprite: TextureRect = enemy_panel.get_node("VBoxContainer/Sprite")
	_present_hit(demo, Battle.Side.ENEMY, 0)
	assert_true(await _wait_until_hit_chain(enemy_panel), "前提：敌方受击链正在飞")
	var battle_global := enemy_panel.global_position
	assert_true(enemy_panel.has_meta(VfxHitFeedback.BASE_META), "前提：卡片带着战斗基准 meta")

	run.debug("finish_battle", {"won": false})
	assert_true(run.return_to_shop(), "落败结算应能直接回商店")
	demo._refresh_phase()
	_assert_all_cards_clean(demo, "SHOP-direct")
	assert_ne(battle_global, enemy_panel.global_position, "前提：商店与战斗的棋盘落位不同（才能抓出旧基准写回）")
	await _assert_no_late_drift(demo, "SHOP-direct")
	## 立绘姿态回到当前相位锚点（此时待机呼吸已恢复，只验姿态/幅度）
	assert_eq(enemy_sprite.rotation_degrees, 0.0, "敌方立绘不再歪")
	assert_between(enemy_sprite.scale.x, 0.97, 1.03, "敌方立绘只保留待机呼吸，不是受击压扁")
	demo.queue_free()
