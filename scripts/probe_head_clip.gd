extends SceneTree

## 探针：真打一场（有普攻冲刺 / 受击 / 阵亡）→ 结算 → 回商店（auto_place）→ 回布阵，
## 逐槽打印战后「脑袋被切/被遮」的直接证据：
## - 卡片 clip_contents 与所有祖先的 clip 矩形（谁在裁立绘）
## - 立绘 global AABB（含 scale/rotation 后的真实包围盒）、rotation / scale / modulate
## - UnitMotion 状态、z 序 / 绘制顺序、立绘 AABB 是否超出舞台/卡片、是否被邻行草墩压住
## 用法：godot --headless --path . -s scripts/probe_head_clip.gd

const RUN_DEMO := preload("res://view/run_demo.tscn")
## 复刻截图：后排三格，左右两只负鼠（躺姿画风）+ 中间一只柯基
const UNITS := ["possum_flop", "corgi_wiggle", "possum_flop"]
const SLOTS := [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]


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
	for i in UNITS.size():
		run.debug("add_bench", {"unit_id": UNITS[i], "star": 1})
		run.place_from_bench(run.bench_count() - 1, int(SLOTS[i]))
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	var battle: Battle = run.battle()
	## 真打：逐拍推进，记录哪些槽位真的起过冲刺（AttackLunge 只在这时改 clip_contents）
	var attacked: Dictionary = {}
	var steps := 0
	while (
		battle != null
		and not battle.is_finished()
		and int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE
		and steps < 60
	):
		demo._playback.step_once()
		for key in demo._lunge._cards.keys():
			attacked[str(key)] = true
		await process_frame
		steps += 1
	print("\n[battle] steps=%d attacked_keys=%s" % [steps, str(attacked.keys())])
	_dump(demo, "BATTLE-END（刚打完，冲刺已 settle 过）", false)
	## 保底：确认至少一只阵亡（播到摊平终值），并把仍在飞的受击链挂上
	if battle != null:
		var fainted := 0
		for slot in Board.SLOT_COUNT:
			var c: Combatant = battle.get_combatant(Battle.Side.PLAYER, slot)
			if c != null and c.is_fainted():
				fainted += 1
		if fainted == 0:
			battle.get_combatant(Battle.Side.PLAYER, int(SLOTS[1])).mark_fainted()
			demo._refresh_battle_cards()
			demo._fx.play(Battle.Side.PLAYER, int(SLOTS[1]), &"faint")
			var dead_sprite: TextureRect = demo._player_slots[int(SLOTS[1])].get_node(
				"VBoxContainer/Sprite"
			)
			var dead_motion := UnitMotion.of(dead_sprite)
			if dead_motion != null:
				dead_motion.advance(1.0)
			print("[battle] 没打到阵亡，手动补一只阵亡（slot %d）" % int(SLOTS[1]))
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	_dump(demo, "SETTLE", false)
	await process_frame
	RunEndChrome.handle_settle_pressed(demo)
	await process_frame
	await process_frame
	_dump(demo, "SHOP（auto_place 后）", false)
	await create_timer(0.8).timeout
	_dump(demo, "SHOP（等 0.8s 残余链收尾后）", true)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.go_to_lineup()
	demo._refresh_phase()
	await process_frame
	_dump(demo, "LINEUP", false)
	await create_timer(0.8).timeout
	_dump(demo, "LINEUP（等 0.8s 后）", true)


func _draw_order(stage: Control) -> Dictionary:
	## 前序遍历 = Godot 同层/跨层的实际绘制顺序（索引小的先画 = 在下面）。
	var order: Dictionary = {}
	var idx := [0]
	_walk(stage, order, idx)
	return order


func _walk(node: Node, order: Dictionary, idx: Array) -> void:
	order[node] = int(idx[0])
	idx[0] = int(idx[0]) + 1
	for child in node.get_children():
		_walk(child, order, idx)


func _aabb(node: Control) -> Rect2:
	## 含 scale/rotation 的真实包围盒（global 坐标）：四角变换后取 min/max。
	var xf := node.get_global_transform()
	var r := Rect2(Vector2.ZERO, node.size)
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var out := Rect2(xf * pts[0], Vector2.ZERO)
	for i in range(1, pts.size()):
		var p: Vector2 = xf * pts[i]
		out = out.expand(p)
	return out


func _pad_rect(side: String, slot: int, stage_global: Rect2) -> Rect2:
	var c := ArenaBoard.pad_center_uv(side, slot)
	var h := ArenaBoard.pad_half_uv(side, slot)
	var center := stage_global.position + c * stage_global.size
	var half := h * stage_global.size
	return Rect2(center - half, half * 2.0)


func _dump(demo: Control, label: String, only_dirty: bool) -> void:
	print("\n================ %s ================" % label)
	var run: RunLoop = demo._run
	var stage := demo.find_child("ArenaStage", true, false) as Control
	var pads := demo.find_child("ArenaPadsDraw", true, false) as Node2D
	var stage_rect := stage.get_global_rect()
	var order := _draw_order(stage)
	print(
		(
			"phase=%d stage=%s stage_global=%s pads_draw#=%d pads_node2d=%s"
			% [
				int(run.snapshot()["phase"]),
				str(stage.size),
				str(stage_rect),
				int(order.get(pads, -1)),
				str(pads != null),
			]
		)
	)
	for side_pair in [["player", demo._player_slots], ["enemy", demo._enemy_slots]]:
		var side_name: String = side_pair[0]
		var slots: Dictionary = side_pair[1]
		var stage_size: Vector2 = ArenaLayout.stage_rect(false).size
		for slot in Board.SLOT_COUNT:
			var panel: PanelContainer = slots[slot]
			var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
			var motion := UnitMotion.of(sprite)
			var aabb := _aabb(sprite)
			## 祖先 clip 链：从卡片往上走到舞台
			var clipped_by: PackedStringArray = []
			var clip_chain: PackedStringArray = []
			var node: Node = panel
			while node != null and node is Control:
				var c := node as Control
				if c.clip_contents:
					clip_chain.append(c.name)
					if not c.get_global_rect().encloses(aabb):
						clipped_by.append(c.name)
				node = node.get_parent()
			var out_of_stage := not stage_rect.encloses(aabb)
			var out_of_card := not panel.get_global_rect().encloses(aabb)
			var unit_id := str(panel.get_meta("arena_unit_id", ""))
			var dirty := (
				panel.clip_contents
				or sprite.rotation_degrees != 0.0
				or not sprite.scale.is_equal_approx(Vector2.ONE)
				or sprite.modulate != Color(1, 1, 1, 1)
				or (motion != null and motion.state() != UnitMotion.STATE_IDLE)
			)
			if only_dirty and not dirty:
				continue
			## 邻行草墩遮挡：立绘顶 < 邻行草墩顶 → 该墩必须在立绘下面（绘制序号更小）
			var cross_block: PackedStringArray = []
			for other in Board.SLOT_COUNT:
				for other_side in ["player", "enemy"]:
					var same_row: bool = _row_of(side_name, slot) == _row_of(other_side, other)
					var same_side: bool = other_side == side_name
					if same_side and same_row:
						continue
					var pr := _pad_rect(other_side, other, stage_rect)
					var overlaps := pr.intersects(aabb)
					var pad_above := pr.position.y < aabb.position.y
					var pad_drawn_over := int(order.get(pads, -1)) > int(order.get(panel, -1))
					if overlaps and (pad_above or pad_drawn_over):
						cross_block.append(
							(
								"%s:%d pad=%s drawn_over=%s"
								% [other_side, other, str(pr), str(pad_drawn_over)]
							)
						)
			print(
				(
					(
						"%s:%-2d unit=%-14s clip=%s clip_chain=%s CLIPPED_BY=%s"
						+ " | sprite aabb=%s (w=%.1f h=%.1f) top=%.1f bottom=%.1f"
						+ " rot=%.2f scale=(%.3f,%.3f) mod.a=%.2f self.a=%.2f motion=%s settled=%s"
						+ " | card_rect=%s out_of_card=%s out_of_stage=%s"
						+ " | draw#=%d card_idx=%d pads_draw#=%d cross_block=%s"
					)
					% [
						side_name,
						slot,
						unit_id if unit_id != "" else "-",
						str(panel.clip_contents),
						str(clip_chain),
						str(clipped_by),
						str(aabb),
						aabb.size.x,
						aabb.size.y,
						aabb.position.y,
						aabb.end.y,
						sprite.rotation_degrees,
						sprite.scale.x,
						sprite.scale.y,
						sprite.modulate.a,
						sprite.self_modulate.a,
						str(motion.state()) if motion != null else "none",
						str(motion.is_settled()) if motion != null else "-",
						str(panel.get_global_rect()),
						str(out_of_card),
						str(out_of_stage),
						int(order.get(panel, -1)),
						panel.get_index(),
						int(order.get(pads, -1)),
						str(cross_block),
					]
				)
			)


func _row_of(side: String, slot: int) -> String:
	var e := ArenaBoard.pad_entry(side, slot)
	return "%s:%s" % [side, str(e.get("row", "?"))]
