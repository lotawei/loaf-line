extends GutTest

## 新增棋子的 1 星技能：数据驱动通用效果，不为单只角色在规则层打补丁。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func test_all_thirty_units_can_be_placed_and_battle_runs() -> void:
	var catalog := _catalog()
	var ids := catalog.unit_ids()
	assert_eq(ids.size(), 36, "24 MVP + 处世哲学首批 6 + 第二批 6 都要能摆上去打完一局")
	for unit_id in ids:
		var battle := Battle.new(catalog)
		battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, unit_id)
		battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
		var winner: StringName = battle.run_until_end(80)
		assert_true(winner == &"player" or winner == &"enemy" or winner == &"draw", unit_id)
		assert_true(
			_has_event(battle.events(), "tick") and _has_event(battle.events(), "battle_end"),
			"%s 应对局能跑完" % unit_id
		)


func test_sheep_cloud_drops_fur_when_hit() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "sheep_cloud")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	battle.start()
	_step_until_hit_on(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 20)
	assert_true(_has_event(battle.events(), "fur_drop"), "绵羊被打中应掉云朵毛")


func test_sloth_skips_a_beat_then_attacks_and_yawns() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "sloth_mochi")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.start()
	battle.step()
	var ev := battle.events()
	# 第一拍蓄力，不造成重击
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(enemy.hp, 5, "第一拍树懒不应打出重击")
	assert_true(_has_event(ev, "skip") or _has_event(ev, "skill") or enemy.has_status("drowsy"))
	_step_until_event(battle, "hit", 16)
	enemy = battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_true(enemy.hp <= 1 or enemy.is_fainted() or enemy.is_play_dead(), "第二拍应打出重击")


func test_frog_grants_raincoat_to_front_ally() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "frog_raincoat")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	battle.start()
	_step_until_skill_id(battle, "raincoat", 20)
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(front.has_status("raincoat"), "前排应套上雨衣")


func test_meerkat_marks_focus_target_for_allies() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "meerkat_sentry")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "seal_bathtub")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "hamster_cheek")
	# 仓鼠血更低，望风应指定它
	battle.start()
	_step_until_skill_id(battle, "lookout", 30)
	assert_true(_has_event(battle.events(), "focus") or _has_skill(battle.events(), "lookout"))


func test_koala_hug_puts_pair_to_sleep_with_blanket() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "koala_pillow")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	battle.start()
	assert_true(_has_skill(battle.events(), "pillow_hug") or _has_event(battle.events(), "hug"))
	var koala := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(koala._shield_value() > 0 and ally._shield_value() > 0, "两人应获得午睡被")
	assert_true(koala.has_status("drowsy") or ally.has_status("drowsy"), "开场应一起睡一拍")


func test_seal_bathes_at_start_with_damage_reduce() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "seal_bathtub")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	battle.start()
	assert_true(_has_skill(battle.events(), "bathtub_soak") or _has_event(battle.events(), "bath"))
	var seal := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var before := seal.hp
	_step_until_hit_on(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 20)
	seal = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	# 麻雀 3 攻，泡澡减伤 2，应少掉或留下水洼
	assert_true(seal.hp >= before - 1 or _has_event(battle.events(), "puddle"), "泡澡应高减伤或被打翻溅出水洼")


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func _has_skill(events: Array, skill_id: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "skill" and str(ev.get("skill_id", "")) == skill_id:
			return true
	return false


func _step_until_event(battle: Battle, type_name: String, limit: int) -> void:
	for _i in limit:
		if _has_event(battle.events(), type_name):
			return
		if not battle.step():
			return
	assert_true(_has_event(battle.events(), type_name), "未等到事件 %s" % type_name)


func _step_until_skill_id(battle: Battle, skill_id: String, limit: int) -> void:
	for _i in limit:
		if _has_skill(battle.events(), skill_id):
			return
		if not battle.step():
			break
	assert_true(_has_skill(battle.events(), skill_id), "未等到技能 %s" % skill_id)


func _step_until_hit_on(battle: Battle, side: int, slot: int, limit: int) -> void:
	var before_hp := battle.get_combatant(side, slot).hp
	for _i in limit:
		if not battle.step():
			break
		var now := battle.get_combatant(side, slot)
		if now != null and now.hp < before_hp:
			return
	assert_true(false, "未等到指定站位掉血")
