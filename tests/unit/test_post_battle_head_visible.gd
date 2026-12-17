extends GutTest

## 战后「棋子脑袋被切」回归：
## 普攻冲刺（AttackLunge）期间会临时放开卡片裁切，收尾时曾一律写回 clip_contents = true ——
## 棋盘卡（竞技场）待机本就不裁切，立绘框比热区高（头顶探出卡片上沿），于是「只要战后打过人，
## 脑袋就被自己的卡片切掉一截」。这里钉死：战斗里攻击 / 受击 / 阵亡过的棋子，回商店（含
## auto_place）与回布阵后，立绘必须完整可见：不被任何 clip_contents 祖先裁切、AABB 完整落在
## 舞台可视矩形内、rotation=0 / scale=(1,1) / alpha=1、不被邻行草墩盖住头部。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const BACK_UNITS := ["possum_flop", "corgi_wiggle", "possum_flop"]
const BACK_SLOTS := [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]
const FRONT_UNITS := ["hamster_cheek", "otter_towel"]
const FRONT_SLOTS := [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
const BREATH_SLACK := 0.03


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _place_five(demo: Node) -> void:
	var run: RunLoop = demo._run
	for i in FRONT_UNITS.size():
		run.debug("add_bench", {"unit_id": FRONT_UNITS[i], "star": 1})
		run.place_from_bench(0, int(FRONT_SLOTS[i]))
	for i in BACK_UNITS.size():
		run.debug("add_bench", {"unit_id": BACK_UNITS[i], "star": 1})
		run.place_from_bench(0, int(BACK_SLOTS[i]))
	run.go_to_lineup()
	demo._refresh_phase()


func _present_attack(demo: Node, side: int, slot: int) -> void:
	(
		demo
		. _present_event(
			{
				"type": "basic_attack",
				"side": side,
				"slot": slot,
				"target_side":
				Battle.Side.ENEMY if side == Battle.Side.PLAYER else Battle.Side.PLAYER,
				"target_slot": 0,
			}
		)
	)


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


func _sprite_aabb(sprite: Control) -> Rect2:
	## 立绘真实包围盒（global）：四角按当前全局变换（含 scale / rotation）变换后取 min/max。
	var xf := sprite.get_global_transform()
	var r := Rect2(Vector2.ZERO, sprite.size)
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var out := Rect2(xf * pts[0], Vector2.ZERO)
	for i in range(1, pts.size()):
		out = out.expand(xf * pts[i])
	return out


func _clipping_ancestors(sprite: Control, aabb: Rect2) -> Array:
	## 从立绘往上走：任何 clip_contents=true 且矩形包不住立绘 AABB 的祖先 = 正在切脑袋。
	var out: Array = []
	var node: Node = sprite
	while node != null:
		if node is Control:
			var c := node as Control
			if c.clip_contents and not c.get_global_rect().encloses(aabb):
				out.append(c.name)
		node = node.get_parent()
	return out


func _draw_order(node: Node) -> Dictionary:
	## 前序遍历 = 绘制顺序（序号小的先画，压在下面）。
	var out: Dictionary = {}
	var idx := [0]
	_walk(node, out, idx)
	return out


func _walk(node: Node, out: Dictionary, idx: Array) -> void:
	out[node] = int(idx[0])
	idx[0] = int(idx[0]) + 1
	for child in node.get_children():
		_walk(child, out, idx)


func _pad_global_rect(side: String, slot: int, stage_rect: Rect2) -> Rect2:
	var c := ArenaBoard.pad_center_uv(side, slot)
	var h := ArenaBoard.pad_half_uv(side, slot)
	var center := stage_rect.position + c * stage_rect.size
	var half := h * stage_rect.size
	return Rect2(center - half, half * 2.0)


func _row_key(side: String, slot: int) -> String:
	return "%s:%s" % [side, str(ArenaBoard.pad_entry(side, slot).get("row", "?"))]


func _assert_heads_visible(demo: Node, where: String, exact_scale: bool) -> void:
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var pads := demo.find_child("ArenaPadsDraw", true, false) as Node
	assert_not_null(stage, "%s 舞台存在" % where)
	assert_not_null(pads, "%s 草墩绘制节点存在" % where)
	var stage_rect := stage.get_global_rect()
	var order := _draw_order(stage)
	for side_pair in [["player", demo._player_slots], ["enemy", demo._enemy_slots]]:
		var side_name: String = side_pair[0]
		var slots: Dictionary = side_pair[1]
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
			var tag := "%s %s:%d" % [where, side_name, slot]
			var aabb := _sprite_aabb(sprite)
			## 1) 不被自己的卡片或任何祖先裁切
			assert_false(panel.clip_contents, "%s 棋盘卡不得 clip_contents（会切掉探出卡片上沿的头顶）" % tag)
			assert_eq(
				_clipping_ancestors(sprite, aabb),
				[],
				"%s 立绘不得被任何 clip_contents 祖先裁切 aabb=%s" % [tag, str(aabb)]
			)
			## 2) 立绘 AABB 完整落在舞台可视矩形内
			assert_true(
				stage_rect.encloses(aabb),
				"%s 立绘 AABB %s 必须完整落在舞台 %s 内" % [tag, str(aabb), str(stage_rect)]
			)
			## 3) 姿态归零：rotation==0、scale==(1,1)、alpha==1
			assert_almost_eq(sprite.rotation_degrees, 0.0, 0.001, "%s 立绘角度归零" % tag)
			assert_almost_eq(panel.rotation, 0.0, 0.001, "%s 卡片角度归零" % tag)
			assert_almost_eq(sprite.modulate.a, 1.0, 0.001, "%s 立绘 alpha 归 1" % tag)
			assert_almost_eq(panel.modulate.a, 1.0, 0.001, "%s 卡片 alpha 归 1" % tag)
			if not bool(panel.get_meta(IdleCardPainter.GHOST_META, false)):
				assert_almost_eq(sprite.self_modulate.a, 1.0, 0.001, "%s 立绘不得残留倒地压暗/淡出" % tag)
			if exact_scale:
				assert_eq(sprite.scale, Vector2.ONE, "%s 立绘缩放归零" % tag)
			else:
				assert_between(
					sprite.scale.x, 1.0 - BREATH_SLACK, 1.0 + BREATH_SLACK, "%s 只允许待机呼吸幅度" % tag
				)
				assert_between(
					sprite.scale.y, 1.0 - BREATH_SLACK, 1.0 + BREATH_SLACK, "%s 只允许待机呼吸幅度" % tag
				)
			## 4) 邻行草墩不遮挡头部：草墩顶在立绘顶之上（更靠近观众）且两者相交时，该墩必须画在立绘下面
			var pads_below := int(order.get(pads, -1)) < int(order.get(panel, -1))
			assert_true(pads_below, "%s 所有草墩都画在棋子下面" % tag)
			var my_row := _row_key(side_name, slot)
			for other_side in ["player", "enemy"]:
				for other in Board.SLOT_COUNT:
					if _row_key(other_side, other) == my_row:
						continue
					var pad_rect := _pad_global_rect(other_side, other, stage_rect)
					if pad_rect.position.y < aabb.position.y and pad_rect.intersects(aabb):
						assert_true(
							pads_below,
							"%s 邻行草墩 %s:%d 压在立绘顶上方时必须 z 在立绘之下" % [tag, other_side, other]
						)
			var motion := UnitMotion.of(sprite)
			assert_not_null(motion, "%s 棋盘立绘应挂 UnitMotion" % tag)
			if motion != null:
				assert_eq(motion.state(), UnitMotion.STATE_IDLE, "%s 动效状态回待机" % tag)
				assert_false(motion.is_settled(), "%s 死亡摊平 settled 必须清掉" % tag)


func test_attacked_hit_fainted_cards_keep_head_visible_after_battle() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	_place_five(demo)
	demo._on_fight()
	## 关掉自动推进：本测试手动播事件，保证攻击/受击/阵亡确实发生在断言之前
	demo._playing = false
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "开战进入战场")

	## 1) 让五只我方棋子都真的普攻冲刺一遍（AttackLunge 会在冲刺期间放开 clip、收尾还原）
	for slot in Board.SLOT_COUNT:
		_present_attack(demo, Battle.Side.PLAYER, slot)
		var attacker_panel: PanelContainer = demo._player_slots[slot]
		assert_true(demo._lunge._tweens.has("0:%d" % slot), "前提：我方 slot %d 的冲刺 tween 已起" % slot)
		assert_false(attacker_panel.clip_contents, "前提：冲刺期间卡片临时放开裁切")
	## 等冲刺全部播完 settle（收尾就是 bug 落点：旧实现此处写 clip_contents = true）
	for _i in 90:
		await get_tree().process_frame
		var pending := false
		for slot in Board.SLOT_COUNT:
			if demo._lunge._tweens.has("0:%d" % slot):
				pending = true
		if not pending:
			break
	for slot in Board.SLOT_COUNT:
		assert_false(demo._lunge._tweens.has("0:%d" % slot), "前提：我方 slot %d 的冲刺已 settle" % slot)
		assert_false(demo._lunge._cards.has("0:%d" % slot), "前提：slot %d 的冲刺卡片记录已消费" % slot)
		assert_false(
			(demo._player_slots[slot] as PanelContainer).clip_contents,
			"冲刺收尾不得把棋盘卡改回 clip（slot %d）" % slot
		)

	## 2) 受击 / 阵亡都真实发生过：一只阵亡并播到摊平终值，存活者与敌方各留一条活跃受击链
	var battle: Battle = run.battle()
	var dead_slot := int(FRONT_SLOTS[0])
	battle.get_combatant(Battle.Side.PLAYER, dead_slot).mark_fainted()
	demo._refresh_battle_cards()
	demo._fx.play(Battle.Side.PLAYER, dead_slot, &"faint")
	var dead_sprite: TextureRect = demo._player_slots[dead_slot].get_node("VBoxContainer/Sprite")
	var dead_rig := UnitRig.of(dead_sprite)
	if dead_rig != null:
		dead_rig.advance(2000.0)
		assert_true(dead_rig.is_holding(), "前提：阵亡卡分件 rig 停在 faint 终值")
		var dead_root: Dictionary = (dead_rig.snapshot()["parts"] as Dictionary)["root"]
		assert_almost_eq(float(dead_root["alpha"]), 0.58, 0.001, "前提：阵亡卡已淡出")
	else:
		var dead_motion := UnitMotion.of(dead_sprite)
		dead_motion.advance(1.0)
		assert_almost_eq(dead_sprite.rotation_degrees, 90.0, 0.01, "前提：阵亡卡已摊平 90°")
		assert_almost_eq(dead_sprite.modulate.a, 0.55, 0.001, "前提：阵亡卡已淡出")
		assert_true(dead_motion.is_settled(), "前提：阵亡卡停在终值")
	_present_hit(demo, Battle.Side.PLAYER, int(FRONT_SLOTS[1]))
	_present_hit(demo, Battle.Side.ENEMY, 0)
	await get_tree().process_frame

	## 3) 结算 → 回商店（含 auto_place 把阵亡那只补回棋盘）
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	RunEndChrome.handle_settle_pressed(demo)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "结算后回到商店")
	_assert_heads_visible(demo, "SHOP", true)
	await get_tree().create_timer(0.8).timeout
	_assert_heads_visible(demo, "SHOP(late)", false)

	## 4) 回布阵：仍然完整可见
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event(), "前提：新回合商店事件可跳过")
	assert_true(run.go_to_lineup(), "结算后应能正常去上阵")
	demo._refresh_phase()
	_assert_heads_visible(demo, "LINEUP", true)
	await get_tree().create_timer(0.8).timeout
	_assert_heads_visible(demo, "LINEUP(late)", false)
	demo.queue_free()


func test_attack_lunge_restores_prior_clip_state() -> void:
	## 冲刺只临时放开裁切，收尾必须还原成「原来是什么」：
	## 棋盘卡（原本不裁切）→ 仍不裁切；名单卡（原本裁切）→ 恢复裁切。
	var root := Control.new()
	add_child(root)
	var arena_card := _lunge_card(root, false)
	var bench_card := _lunge_card(root, true)
	var lunge := AttackLunge.new()

	var arena_sprite: TextureRect = arena_card.get_node("Box/Sprite")
	lunge.play(arena_sprite, arena_sprite.global_position + Vector2(0, 80), 1.0, "arena")
	assert_false(arena_card.clip_contents, "冲刺期间棋盘卡放开裁切（不被卡片框切头）")
	lunge.cancel("arena")
	assert_false(arena_card.clip_contents, "棋盘卡收尾后不得被写成裁切")

	var bench_sprite: TextureRect = bench_card.get_node("Box/Sprite")
	lunge.play(bench_sprite, bench_sprite.global_position + Vector2(0, 80), 1.0, "bench")
	assert_false(bench_card.clip_contents, "冲刺期间名单卡也放开裁切")
	lunge.cancel("bench")
	assert_true(bench_card.clip_contents, "原本裁切的名单卡收尾后恢复裁切")
	assert_true(lunge._cards.is_empty(), "冲刺卡片记录随收尾清空")
	root.queue_free()


func _lunge_card(parent: Control, clip: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.clip_contents = clip
	card.position = Vector2.ZERO
	card.size = Vector2(116, 94)
	parent.add_child(card)
	var box := Control.new()
	box.name = "Box"
	box.size = Vector2(116, 94)
	card.add_child(box)
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.position = Vector2(6, -26)
	sprite.size = Vector2(104, 104)
	box.add_child(sprite)
	return card
