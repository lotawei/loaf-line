extends GutTest

## 技能特效落点要避开空位：首选格没人、偏好顺序里后面的格子有人时，落到有人的格子。
## 占用只看画面：格子卡片的立绘贴图还在 = 有棋子（倒下、装死的卡片仍在，算占用）。
## 不改 sim，不给事件加字段。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _occupied(pairs: Array) -> Callable:
	## pairs: [[side, slot], ...] 视为画面上有卡片
	var keys := {}
	for pair in pairs:
		keys["%d:%d" % [int(pair[0]), int(pair[1])]] = true
	return func(side: int, slot: int) -> bool: return keys.has("%d:%d" % [side, slot])


func _skill(token: String) -> Dictionary:
	return {"id": "synthetic", "effects": [{"type": "synthetic_effect", "target": token}]}


func _land(actor_side: int, actor_slot: int, token: String, occupied_of: Callable) -> Dictionary:
	return VfxTargeting.presentation_target(actor_side, actor_slot, _skill(token), occupied_of)


func test_enemy_front_skips_empty_preferred_slot() -> void:
	var occ := _occupied([[1, Board.Slot.FRONT_RIGHT]])
	var got := _land(0, Board.Slot.FRONT_LEFT, "enemy_front", occ)
	assert_eq(int(got.get("side", -1)), 1)
	assert_eq(int(got.get("slot", -1)), Board.Slot.FRONT_RIGHT, "敌前左为空时落到敌前右")


func test_enemy_front_falls_back_to_back_row_in_turn_order() -> void:
	var occ := _occupied([[1, Board.Slot.BACK_MIDDLE], [1, Board.Slot.BACK_RIGHT]])
	var got := _land(0, Board.Slot.FRONT_LEFT, "enemy_front", occ)
	assert_eq(int(got.get("slot", -1)), Board.Slot.BACK_MIDDLE, "敌前排全空时按出手顺序退到后排")


func test_enemy_front_keeps_preferred_when_occupied() -> void:
	var occ := _occupied([[1, Board.Slot.FRONT_LEFT], [1, Board.Slot.FRONT_RIGHT]])
	var got := _land(0, Board.Slot.FRONT_LEFT, "enemy_front", occ)
	assert_eq(int(got.get("slot", -1)), Board.Slot.FRONT_LEFT, "首选格有人就不动")


func test_same_column_right_prefers_front_right_then_front_left() -> void:
	var occ := _occupied([[1, Board.Slot.FRONT_LEFT]])
	var got := _land(0, Board.Slot.BACK_RIGHT, "enemy_front_same_column", occ)
	assert_eq(int(got.get("slot", -1)), Board.Slot.FRONT_LEFT, "右列同列首选前右为空时换前左")


func test_same_column_left_prefers_front_left_then_front_right() -> void:
	var occ := _occupied([[1, Board.Slot.FRONT_RIGHT]])
	var got := _land(0, Board.Slot.FRONT_LEFT, "enemy_front_same_column", occ)
	assert_eq(int(got.get("slot", -1)), Board.Slot.FRONT_RIGHT, "左列同列首选前左为空时换前右")


func test_enemy_back_walks_back_row_then_front() -> void:
	var occ := _occupied([[1, Board.Slot.BACK_RIGHT]])
	var got := _land(0, Board.Slot.FRONT_LEFT, "enemy_back", occ)
	assert_eq(int(got.get("slot", -1)), Board.Slot.BACK_RIGHT, "后左、后中为空时落后右")
	var front_only := _occupied([[1, Board.Slot.FRONT_RIGHT]])
	var got2 := _land(0, Board.Slot.FRONT_LEFT, "enemy_back", front_only)
	assert_eq(int(got2.get("slot", -1)), Board.Slot.FRONT_RIGHT, "敌后排全空时退到普攻顺序")


func test_ally_front_uses_own_side_and_skips_empty() -> void:
	var occ := _occupied([[0, Board.Slot.FRONT_RIGHT], [1, Board.Slot.FRONT_LEFT]])
	var got := _land(0, Board.Slot.BACK_MIDDLE, "ally_front", occ)
	assert_eq(int(got.get("side", -1)), 0, "ally_front 在己方")
	assert_eq(int(got.get("slot", -1)), Board.Slot.FRONT_RIGHT, "己方前左为空时落前右")
	var back_only := _occupied([[0, Board.Slot.BACK_LEFT]])
	var got2 := _land(0, Board.Slot.BACK_MIDDLE, "ally_front", back_only)
	assert_eq(int(got2.get("slot", -1)), Board.Slot.BACK_LEFT, "己方前排全空时落到任意有人的友方格")


func test_adjacent_needy_skips_empty_neighbor() -> void:
	## 后中相邻顺序：后左、后右、前左、前右
	var occ := _occupied([[0, Board.Slot.BACK_RIGHT]])
	var got := _land(0, Board.Slot.BACK_MIDDLE, "adjacent_needy", occ)
	assert_eq(int(got.get("side", -1)), 0)
	assert_eq(int(got.get("slot", -1)), Board.Slot.BACK_RIGHT, "相邻首选后左为空时落到有人的相邻格")


func test_attack_target_token_skips_empty() -> void:
	var occ := _occupied([[1, Board.Slot.BACK_LEFT]])
	var got := _land(0, Board.Slot.FRONT_LEFT, "attack_target", occ)
	assert_eq(int(got.get("slot", -1)), Board.Slot.BACK_LEFT)


func test_all_empty_keeps_preferred_slot() -> void:
	var got := _land(0, Board.Slot.FRONT_LEFT, "enemy_front", _occupied([]))
	assert_eq(int(got.get("slot", -1)), Board.Slot.FRONT_LEFT, "全空时维持首选格，不崩")


func test_without_occupancy_keeps_previous_preferred_behavior() -> void:
	var got := VfxTargeting.presentation_target(0, Board.Slot.FRONT_RIGHT, _skill("enemy_front"))
	assert_eq(int(got.get("slot", -1)), Board.Slot.FRONT_LEFT, "没有占用信息时维持首选格")


func test_self_skill_still_returns_empty_hint() -> void:
	var play_dead := {"id": "pd", "effects": [{"type": "play_dead", "beats": 1}]}
	var got := VfxTargeting.presentation_target(0, 1, play_dead, _occupied([[0, 0]]))
	assert_true(got.is_empty(), "自身技能仍留在自己身上")


func _boot_battle() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	if str(demo._run.shop_event().get("state", "")) == "pending":
		assert_true(demo._run.skip_shop_event())
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(demo._run.place_from_bench(0, Board.Slot.FRONT_RIGHT))
	assert_true(demo._run.go_to_lineup())
	assert_true(demo._run.begin_battle())
	demo._refresh_phase()
	return demo


func _clear_card(panel: PanelContainer) -> void:
	## 模拟「这一格画面上没有棋子」：与 run_demo 画空位走同一条路径
	EmptySlotMark.paint_empty(panel)


func test_panel_occupancy_follows_visible_card_on_real_board() -> void:
	var demo := _boot_battle()
	await get_tree().process_frame
	demo._refresh_battle_cards()
	var player: int = Battle.Side.PLAYER
	var enemy: int = Battle.Side.ENEMY
	var mine: PanelContainer = demo._player_slots[Board.Slot.FRONT_RIGHT]
	var empty: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	assert_true(VfxTargeting.panel_occupied(mine), "有棋子的格子算占用")
	assert_false(VfxTargeting.panel_occupied(empty), "空位卡片存在，但要判为空")
	var battle: Battle = demo._run.battle()
	for slot in Board.SLOT_COUNT:
		var foe: Combatant = battle.get_combatant(enemy, slot)
		var panel: PanelContainer = demo._enemy_slots[slot]
		assert_eq(VfxTargeting.panel_occupied(panel), foe != null, "敌方格 %d 占用与是否有棋子一致" % slot)
	## 倒下的棋子仍留在格子上：画面上卡片还在，算占用
	var unit: Combatant = battle.get_combatant(player, Board.Slot.FRONT_RIGHT)
	unit.mark_fainted()
	demo._refresh_battle_cards()
	assert_true(VfxTargeting.panel_occupied(mine), "倒下的棋子仍算占用")
	demo.queue_free()


func test_player_skill_event_lands_on_occupied_enemy_slot() -> void:
	var demo := _boot_battle()
	await get_tree().process_frame
	var enemy: int = Battle.Side.ENEMY
	## 敌方前左画成空位，前右画成有棋子
	var donor_tex: Texture2D = null
	for slot in Board.SLOT_COUNT:
		var panel: PanelContainer = demo._enemy_slots[slot]
		if VfxTargeting.panel_occupied(panel):
			donor_tex = (panel.get_node("VBoxContainer/Sprite") as TextureRect).texture
			break
	assert_not_null(donor_tex, "敌方至少要有一只")
	var front_left: PanelContainer = demo._enemy_slots[Board.Slot.FRONT_LEFT]
	var front_right: PanelContainer = demo._enemy_slots[Board.Slot.FRONT_RIGHT]
	_clear_card(front_left)
	(front_right.get_node("VBoxContainer/Sprite") as TextureRect).texture = donor_tex
	assert_false(VfxTargeting.panel_occupied(front_left))
	assert_true(VfxTargeting.panel_occupied(front_right))

	var vfx: VfxPlayer = demo._vfx
	var effect := vfx.play_event(
		"skill",
		{"type": "skill", "side": Battle.Side.PLAYER, "slot": 1, "skill_id": "wet_towel"},
		demo._catalog
	)
	assert_not_null(effect)
	var want := (
		VfxPlayer.center_of(front_right)
		- vfx.global_position
		+ Vector2(0.0, VfxRecipe.impact_offset_y(VfxRecipe.load_recipe("skill_wet_towel")))
	)
	var avoid := VfxPlayer.center_of(front_left) - vfx.global_position
	assert_ne(want, avoid, "两格中心应不同")
	assert_eq(effect.to_pos, want, "湿毛巾特效应落到有人的敌前右，而不是空的敌前左")
	demo.queue_free()


func test_basic_attack_ring_is_centered_on_the_victim_card() -> void:
	## 缺陷回归：受击光圈曾经画在出手者卡片中心（看起来「光束朝下、爆炸在上方角色腹部」）。
	## 这一条走真实棋盘 + 真实事件：光圈圆心必须是受击卡片中心，且不等于出手点。
	var demo := _boot_battle()
	await get_tree().process_frame
	var vfx: VfxPlayer = demo._vfx
	var enemy: int = Battle.Side.ENEMY
	var foe_slot := -1
	for slot in Board.SLOT_COUNT:
		if demo._run.battle().get_combatant(enemy, slot) != null:
			foe_slot = slot
			break
	assert_ne(foe_slot, -1, "敌方至少要有一只")
	var ev := {
		"type": "basic_attack",
		"side": Battle.Side.PLAYER,
		"slot": Board.Slot.FRONT_RIGHT,
		"target_side": enemy,
		"target_slot": foe_slot,
		"damage": 1,
	}
	var effect := vfx.play_event("basic_attack", ev, demo._catalog)
	assert_not_null(effect)
	var victim: PanelContainer = demo._enemy_slots[foe_slot]
	var shift := Vector2(0.0, VfxRecipe.impact_offset_y(VfxRecipe.load_recipe("slash_arc")))
	var want := VfxPlayer.center_of(victim) - vfx.global_position + shift
	assert_eq(effect.hit_pos, want, "命中光圈圆心 = 受击卡片中心 + 配方偏移")
	assert_eq(effect.to_pos, want, "光束终点必须和圆心同一个偏移，保持同心")
	assert_ne(effect.hit_pos, effect.from_pos, "绝不在出手者身上画光圈")
	var ring_centers: Array[Vector2] = []
	for layer in effect.layers():
		if layer.kind == VfxLayer.KIND_FLASH and layer.anchor == "hit":
			ring_centers.append(layer._origin)
	assert_gte(ring_centers.size(), 1, "配方里至少一层命中光圈")
	for center in ring_centers:
		assert_eq(center, want, "光圈层圆心 = 受击卡片中心")
	demo.queue_free()
