extends GutTest

## 棋盘 / 备战席的扁平矢量接入（真起 run_demo）：
##   1) 棋盘立绘 = 512 合成图 + LINEAR_WITH_MIPMAPS + Motion 子节点；
##   2) 呼吸真的在动（推进 0.6s 比例到 +2%），且绕脚底枢轴；
##   3) 战斗里扁平棋子不建逐帧播放器（slot_anims 空），五态由 BattleFx → UnitMotion 接手；
##   4) 备战席按钮图标（矢量 512）也用平滑过滤；回待机（重画）能把动效收干净。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _boot() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})))
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})))
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	return demo


func test_board_sprite_is_flat_composite_with_motion_and_smooth_filter() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var panel: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
	assert_not_null(sprite.texture, "待机卡有立绘")
	if sprite.texture != null:
		assert_eq(sprite.texture.get_width(), UnitArtFlat.SIZE, "棋盘立绘 = 512 扁平矢量合成图")
	assert_eq(
		sprite.texture_filter,
		CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"矢量棋子线性 + mipmap 平滑缩放（不是 NEAREST）"
	)
	var motion := UnitMotion.of(sprite)
	assert_not_null(motion, "棋盘立绘挂 UnitMotion（五态代码动效）")
	assert_eq(sprite.get_node_or_null("Motion"), motion, "动效是 Sprite 的子节点，路径契约不变")
	demo.queue_free()


func test_board_piece_breathes_and_resets_cleanly_on_repaint() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var panel: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
	var motion := UnitMotion.of(sprite)
	if motion == null:
		fail_test("缺 Motion 节点")
		demo.queue_free()
		return
	motion.set_process(false)
	motion.reset()
	motion.advance(0.6)
	assert_almost_eq(sprite.scale.x, 1.02, 0.001, "待机呼吸推进 0.6s 到 +2%")
	assert_almost_eq(sprite.pivot_offset.y, sprite.size.y, 0.5, "呼吸绕立绘框底（脚底）")
	## 重画（回商店 / 刷新）必须把动效收干净：scale / rotation / modulate 全部写回原值
	motion.play(UnitMotion.STATE_FAINT)
	motion.advance(1.0)
	demo._refresh_lineup_field_cards()
	assert_eq(motion.state(), UnitMotion.STATE_IDLE, "重画后回待机")
	assert_almost_eq(sprite.scale.x, 1.0, 0.001, "重画后缩放归 1")
	assert_almost_eq(sprite.rotation_degrees, 0.0, 0.01, "重画后旋转归 0")
	assert_almost_eq(sprite.modulate.a, 1.0, 0.001, "重画后透明度归 1")
	demo.queue_free()


func test_bench_icon_uses_smooth_filter_for_vector_art() -> void:
	var demo := _boot()
	await get_tree().process_frame
	var btn := demo._shop_bench_row.get_child(0) as Button
	assert_not_null(btn, "备战席第一格应有棋")
	if btn == null:
		demo.queue_free()
		return
	assert_not_null(btn.icon, "备战席图标 = 棋子立绘")
	assert_eq(
		btn.texture_filter,
		CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"512 矢量棋子图标平滑缩放（像素物品图标仍是 NEAREST）"
	)
	demo.queue_free()


func test_battle_uses_motion_instead_of_frame_players() -> void:
	var demo := _boot()
	await get_tree().process_frame
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT), "放第一只上场")
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_RIGHT), "放第二只上场")
	demo._refresh_phase()
	demo._on_fight()
	await get_tree().process_frame
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "进入战斗相位")
	assert_true(demo._fx.slot_anims.is_empty(), "扁平矢量棋子不建 64×64 逐帧播放器（五态改代码动效）")
	var key := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_LEFT]
	var panel: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	var sprite := panel.get_node("VBoxContainer/Sprite") as TextureRect
	var rig: UnitRig = demo._fx.rigs.get(key, null)
	assert_not_null(rig, "水獭毛巾战斗卡片走分件 rig（%s）" % key)
	if rig != null:
		demo._fx.play(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, &"attack")
		assert_eq(rig.state(), UnitRig.STATE_ATTACK, "basic_attack → rig 攻击")
		assert_eq(sprite.texture.get_width(), UnitArtFlat.SIZE, "战斗里仍是 512 合成图")
		demo._fx.play(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, &"faint")
		rig.advance(1000.0)
		assert_true(rig.is_holding(), "faint → rig 末帧保持")
		var root: Dictionary = (rig.snapshot()["parts"] as Dictionary)["root"]
		assert_almost_eq(float(root["alpha"]), 0.58, 0.001, "faint 末帧淡出 0.58")
		demo._fx.cancel(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
		assert_eq(rig.state(), UnitRig.STATE_IDLE, "cancel 回待机")
	## 其余扁平棋子（无 anim 数据）继续走 UnitMotion 旧路径
	var key2 := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT]
	var motion: UnitMotion = demo._fx.motions.get(key2, null)
	assert_null(demo._fx.rigs.get(key2, null), "无 anim 的扁平棋子不挂 rig")
	assert_not_null(motion, "战斗卡片的 Motion 已登记到 BattleFx（%s）" % key2)
	if motion != null:
		demo._fx.play(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, &"attack")
		assert_eq(motion.state(), UnitMotion.STATE_ATTACK, "basic_attack → 旧 UnitMotion 攻击")
		demo._fx.play(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, &"faint")
		motion.set_process(false)
		motion.advance(1.0)
		var sprite2 := (
			(demo._player_slots[Board.Slot.FRONT_RIGHT] as PanelContainer).get_node(
				"VBoxContainer/Sprite"
			)
			as TextureRect
		)
		assert_almost_eq(sprite2.rotation_degrees, 90.0, 0.01, "faint → 旧路径旋转摊平")
		demo._fx.cancel(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
		assert_eq(motion.state(), UnitMotion.STATE_IDLE, "cancel 回待机")
	demo.queue_free()
