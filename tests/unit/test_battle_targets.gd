extends GutTest

## sim/battle_targets.gd（从 sim/battle.gd 迁出的目标选择）直测 + battle 薄委托契约。
## 选敌规则与原实现一致（前排可选中优先 → 集火 → 诱导 → 出手顺序；不改 RNG）。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _battle_with_enemies() -> Battle:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	battle.start()
	return battle


func test_other_side_and_is_front_pure_rules() -> void:
	assert_eq(BattleTargets.other_side(Battle.Side.PLAYER), Battle.Side.ENEMY)
	assert_eq(BattleTargets.other_side(Battle.Side.ENEMY), Battle.Side.PLAYER)
	assert_true(BattleTargets.is_front(Board.Slot.FRONT_LEFT))
	assert_true(BattleTargets.is_front(Board.Slot.FRONT_RIGHT))
	for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
		assert_false(BattleTargets.is_front(slot))
	var battle := _battle_with_enemies()
	assert_true(battle._is_front(Board.Slot.FRONT_RIGHT), "battle._is_front 薄委托")
	assert_eq(battle._other_side(Battle.Side.ENEMY), Battle.Side.PLAYER)


func test_select_attack_target_prefers_front_and_delegates() -> void:
	var battle := _battle_with_enemies()
	var front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var helper_pick := BattleTargets.select_attack_target(battle, Battle.Side.PLAYER)
	var battle_pick := battle._select_attack_target(Battle.Side.PLAYER)
	assert_eq(helper_pick, battle_pick, "battle 薄委托与 helper 同一结果")
	assert_eq(helper_pick, front, "有前排先打前排（出手顺序前左优先）")


func test_select_enemy_front_includes_play_dead_only_when_asked() -> void:
	var battle := _battle_with_enemies()
	var front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	front._play_dead = true
	assert_ne(
		BattleTargets.select_enemy_front(battle, Battle.Side.PLAYER, false), front, "装死前排默认不可选"
	)
	assert_eq(
		BattleTargets.select_enemy_front(battle, Battle.Side.PLAYER, true),
		front,
		"include_play_dead 才把装死前排当目标"
	)
	front._play_dead = false
	assert_eq(BattleTargets.select_enemy_front(battle, Battle.Side.PLAYER, false), front)
	assert_eq(battle._select_enemy_front(Battle.Side.PLAYER, false), front, "battle 薄委托")


func test_select_enemy_front_same_column_prefers_actor_column() -> void:
	var battle := _battle_with_enemies()
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "corgi_wiggle")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "corgi_wiggle")
	var left_actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var right_actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	assert_eq(
		BattleTargets.select_enemy_front_same_column(battle, left_actor, false),
		battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT),
		"左列单位优先打敌方前左"
	)
	assert_eq(
		BattleTargets.select_enemy_front_same_column(battle, right_actor, false),
		battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT),
		"右列单位优先打敌方前右"
	)
	assert_eq(
		battle._select_enemy_front_same_column(left_actor, false),
		battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT),
		"battle 薄委托"
	)


func test_select_ally_front_and_enemy_back_skip_unavailable_rows() -> void:
	var battle := _battle_with_enemies()
	var ally_front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "sparrow_chorus")
	var ally_back := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	ally_front._play_dead = true
	assert_eq(BattleTargets.select_ally_front(battle, Battle.Side.PLAYER), ally_back, "前排装死退到后备存活")
	ally_front._play_dead = false
	ally_front._enter_hide(2)
	assert_eq(
		BattleTargets.select_ally_front(battle, Battle.Side.PLAYER),
		ally_front,
		"首轮只排隐藏的前排、兜底轮仍按在场存活（原行为：隐藏不挡兜底）"
	)
	assert_eq(battle._select_ally_front(Battle.Side.PLAYER), ally_front, "battle 薄委托")
	var enemy_back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	assert_eq(
		BattleTargets.select_enemy_back(battle, Battle.Side.PLAYER), enemy_back, "敌方仅后右存活 → 选后右"
	)
	assert_eq(battle._select_enemy_back(Battle.Side.PLAYER), enemy_back, "battle 薄委托")


func test_set_focus_and_focus_target_fall_back_when_focus_gone() -> void:
	var battle := _battle_with_enemies()
	var back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	battle._set_focus(Battle.Side.PLAYER, Battle.Side.ENEMY, back.slot, 1)
	assert_eq(BattleTargets.focus_target(battle, Battle.Side.PLAYER), back, "集火目标优先")
	assert_eq(battle._select_attack_target(Battle.Side.PLAYER), back, "集火期间普攻选它")
	back._play_dead = true
	assert_eq(BattleTargets.focus_target(battle, Battle.Side.PLAYER), null, "集火目标不可选中即失效")
	assert_ne(battle._select_attack_target(Battle.Side.PLAYER), back, "退回正常选敌")
	assert_eq(BattleTargets.focus_target(battle, Battle.Side.ENEMY), null, "未设集火返回 null")


func test_is_selectable_rules_and_alive_count() -> void:
	var battle := _battle_with_enemies()
	var front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	assert_true(BattleTargets.is_selectable(front, false))
	assert_false(BattleTargets.is_selectable(null, false))
	front._play_dead = true
	assert_false(BattleTargets.is_selectable(front, false), "装死默认不可选")
	assert_true(BattleTargets.is_selectable(front, true), "include_play_dead 可选")
	front._play_dead = false
	front.apply_status("blend", 2)
	assert_false(BattleTargets.is_selectable(front, false), "blend 不可选")
	front.clear_status("blend")
	assert_true(BattleTargets.is_selectable(front, false))
	assert_eq(BattleTargets.alive_count(battle, Battle.Side.ENEMY), 2)
	back.mark_fainted()
	assert_eq(BattleTargets.alive_count(battle, Battle.Side.ENEMY), 1)
	assert_false(BattleTargets.is_selectable(back, true), "阵亡不可选")
	assert_eq(BattleTargets.alive_count(battle, Battle.Side.PLAYER), 1)
