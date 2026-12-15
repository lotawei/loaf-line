extends SceneTree

## 探针：战斗 → 结算 → 回商店 / 回布阵（含自动补位）后，逐一打印双方卡片的姿态残留。
## 覆盖：阵亡过（90°/0.84/alpha 0.55）、受击中（jitter 位移/歪斜 + 压扁）、攻击前冲、
## 商店相位不重建卡片 / auto_place 重新上阵。
## 用法：godot --headless --path . -s scripts/probe_post_battle_pose.gd

const RUN_DEMO := preload("res://view/run_demo.tscn")
const PLAYER_IDS := ["snore_cotton", "corgi_wiggle", "hamster_cheek"]
const PLAYER_SLOTS := [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1560)
	root.add_child(sv)
	await process_frame
	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(demo)
	await process_frame
	await _scenario(demo)
	demo.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame
	quit(0)


func _scenario(demo: Control) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for i in PLAYER_IDS.size():
		run.debug("add_bench", {"unit_id": PLAYER_IDS[i], "star": 1})
		run.place_from_bench(0, int(PLAYER_SLOTS[i]))
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	## 真打：推进若干拍，让攻击/受击/阵亡都真实发生
	for _i in 3:
		demo._playback.step_once()
		await process_frame
	## 保底：确保至少一只阵亡（并真的播到摊平终值）+ 存活者/敌方身上有活跃受击链
	var battle: Battle = run.battle()
	var alive_slot := -1
	for slot in Board.SLOT_COUNT:
		var c: Combatant = battle.get_combatant(Battle.Side.PLAYER, slot)
		if c == null:
			continue
		if c.is_fainted():
			continue
		if slot == int(PLAYER_SLOTS[0]):
			c.mark_fainted()
		else:
			alive_slot = slot
	if alive_slot < 0:
		alive_slot = int(PLAYER_SLOTS[1])
	var dead_slot := int(PLAYER_SLOTS[0])
	## 阵亡卡：播到摊平终值（90° / scale.y 0.84 / alpha 0.55）
	demo._fx.play(Battle.Side.PLAYER, dead_slot, &"faint")
	var dead_panel: PanelContainer = demo._player_slots[dead_slot]
	var dead_sprite: TextureRect = dead_panel.get_node("VBoxContainer/Sprite")
	var dead_motion := UnitMotion.of(dead_sprite)
	if dead_motion != null:
		dead_motion.advance(1.0)
	## 活跃受击：我方存活 + 敌方各一张，立刻结算不让链播完
	for hit_slot_pair in [[Battle.Side.PLAYER, alive_slot], [Battle.Side.ENEMY, 0]]:
		(
			demo
			. _present_event(
				{
					"type": "hit",
					"side": int(hit_slot_pair[0]),
					"slot": int(hit_slot_pair[1]),
					"amount": 3,
					"target_side": int(hit_slot_pair[0]),
					"target_slot": int(hit_slot_pair[1]),
				}
			)
		)
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	_dump(demo, "SETTLE (刚结束，受击链仍在飞)", false)
	await process_frame
	RunEndChrome.handle_settle_pressed(demo)
	await process_frame
	await process_frame
	_dump(demo, "SHOP (auto_place 后，立即)", false)
	## 让残余受击链/特效全部跑完，暴露「收尾写回旧基准」造成的永久偏移
	await create_timer(1.6).timeout
	_dump(demo, "SHOP (等 1.6s 残余链收尾后)", true)
	run.go_to_lineup()
	demo._refresh_phase()
	await process_frame
	_dump(demo, "LINEUP", false)
	await create_timer(1.6).timeout
	_dump(demo, "LINEUP (等 1.6s 后)", true)


func _dump(demo: Control, label: String, only_residual: bool) -> void:
	print("\n================ %s ================" % label)
	var run: RunLoop = demo._run
	var stage := demo.find_child("ArenaStage", true, false) as Control
	print(
		(
			"phase=%d stage_size=%s battle=%s lunge_tweens=%d vfx_children=%d"
			% [
				int(run.snapshot()["phase"]),
				str(stage.size),
				str(run.battle() != null),
				demo._lunge._tweens.size(),
				demo._vfx.get_child_count(),
			]
		)
	)
	for side_pair in [["player", demo._player_slots], ["enemy", demo._enemy_slots]]:
		var side_name: String = side_pair[0]
		var slots: Dictionary = side_pair[1]
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
			var motion := UnitMotion.of(sprite)
			var expect_pos: Vector2 = ArenaBoard.hot_rect_px(side_name, slot, stage.size).position
			var pos_dev := panel.position - expect_pos
			var k := UnitCard.arena_scale(panel)
			var expect_sprite: Vector2 = expect_pos + UnitCard.arena_sprite_rect(panel, k).position
			var sprite_dev := sprite.global_position - stage.global_position - expect_sprite
			var meta_pos: Variant = (
				panel.get_meta(VfxHitFeedback.BASE_META, null)
				if panel.has_meta(VfxHitFeedback.BASE_META)
				else null
			)
			var dirty := (
				sprite.rotation_degrees != 0.0
				or not sprite.scale.is_equal_approx(Vector2.ONE)
				or sprite.modulate != Color(1, 1, 1, 1)
				or not panel.position.is_equal_approx(expect_pos)
				or panel.rotation != 0.0
				or not panel.scale.is_equal_approx(Vector2.ONE)
				or meta_pos != null
				or (
					motion != null
					and (motion.state() != UnitMotion.STATE_IDLE or motion.is_settled())
				)
			)
			if only_residual and not dirty:
				continue
			print(
				(
					(
						"%s:%-2d unit=%s%s | sprite rot=%.4f scale=(%.4f,%.4f) mod.a=%.3f pivot=(%.1f,%.1f) pos_dev=(%.2f,%.2f)"
						+ " | panel pos=%s pos_dev=(%.2f,%.2f) rot=%.4f scale=(%.4f,%.4f) mod.a=%.2f meta=%s"
						+ " | motion=%s settled=%s"
					)
					% [
						side_name,
						slot,
						str(run.field_unit_id(slot)) if side_name == "player" else "-",
						(
							" [DEAD]"
							if side_name == "player" and str(run.field_unit_id(slot)) == ""
							else ""
						),
						sprite.rotation_degrees,
						sprite.scale.x,
						sprite.scale.y,
						sprite.modulate.a,
						sprite.pivot_offset.x,
						sprite.pivot_offset.y,
						sprite_dev.x,
						sprite_dev.y,
						str(panel.position),
						pos_dev.x,
						pos_dev.y,
						panel.rotation,
						panel.scale.x,
						panel.scale.y,
						panel.modulate.a,
						str(meta_pos),
						str(motion.state()) if motion != null else "none",
						str(motion.is_settled()) if motion != null else "-",
					]
				)
			)
