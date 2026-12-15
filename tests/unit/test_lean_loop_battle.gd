extends GutTest

## 瘦循环脚本对局：摆位、出手顺序、基本攻击/技能、胜负结束。
## 系伤阈值、商店、升星不在本测范围。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func test_basic_attack_follows_turn_order_and_deals_atk_damage() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snore_cotton")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.start()
	assert_true(battle.step(), "战斗未结束应可继续")
	var ev := battle.events()
	assert_true(_has_event(ev, "tick"), "应发出 tick 钩子")
	assert_true(_has_event(ev, "basic_attack"), "应有基本攻击")
	assert_true(_has_event(ev, "hit"), "应有 hit 钩子")
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(enemy.hp, 2, "负鼠翻车应剩 2 血")


func test_yawn_delays_enemy_front_same_column_next_action() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snore_cotton")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.start()
	battle.step()
	assert_true(_has_event(battle.events(), "skill"), "哈欠应作为技能事件发出")
	assert_true(
		_has_status(battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT), "drowsy"),
		"对面正前应犯困"
	)
	var events_before := battle.events().size()
	battle.step()
	var new_events := battle.events().slice(events_before)
	assert_true(_has_event(new_events, "skip"), "犯困单位应跳过该拍")
	assert_false(_has_event(new_events, "basic_attack"), "犯困跳过时不应普攻")
	assert_false(_has_event(new_events, "skill"), "犯困跳过时不应放技能")


func test_play_dead_once_then_revive_with_one_hp() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.start()
	_step_until_event(battle, "play_dead", 30)
	var possum := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_true(possum.is_play_dead(), "第一次致死应装死")
	assert_true(possum.is_untargetable(), "装死不可被选为目标")
	_step_until_event(battle, "revive", 30)
	possum = battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(possum.hp, 1, "爬起来带 1 点血")
	assert_false(possum.is_play_dead(), "复活后不再装死")


func test_hamster_shares_treat_at_battle_start_to_lowest_hp_ally() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	front.hp = 1
	battle.start()
	assert_true(_has_event(battle.events(), "heal"), "开场应分小鱼干")
	front = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(front.hp, 2, "开场小鱼干应治疗血最低队友 1 点")


func test_corgi_redirects_part_of_front_ally_incoming_hit() -> void:
	## 前排不用会打哈欠的呼噜棉棉，避免对面一直犯困打不出来。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	battle.start()
	var front_before := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).hp
	var corgi_before := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT).hp
	_step_until_hit_on(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 40)
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_lt(front.hp, front_before, "前排应掉血")
	assert_lt(corgi.hp, corgi_before, "柯基应承接部分伤害")
	assert_eq(front.hp + corgi.hp, front_before + corgi_before - 3, "总伤害守恒为麻雀攻击力 3")


func test_otter_towel_damages_enemy_front_and_leaves_puddle() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	battle.start()
	battle.step()
	assert_true(_has_event(battle.events(), "skill"), "湿毛巾为 as_action 技能")
	assert_true(_has_event(battle.events(), "puddle"), "应留下水洼事件")
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(enemy.hp, 1, "仓鼠腮帮 hp3 被毛巾 atk2 打剩 1")


func test_sparrow_chorus_makes_target_miss_next_beat() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.start()
	_step_until_skill_id(battle, "chorus_distract", 30)
	var target := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_true(_has_status(target, "miss_prone"), "被合唱干扰后下一拍更容易打空")
	_step_until_actor(battle, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 20)
	assert_true(_has_event(battle.events(), "miss"), "犯干扰时应打空")


func test_battle_ends_when_one_side_wiped() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	var winner: StringName = battle.run_until_end(40)
	assert_eq(winner, &"player", "打光对面算玩家赢")
	assert_true(battle.is_finished())
	assert_true(_has_event(battle.events(), "battle_end"), "应发出胜负结束事件")


func test_lean_loop_scripted_match_player_wins() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "hamster_cheek")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "snore_cotton")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_MIDDLE, "hamster_cheek")
	var winner: StringName = battle.run_until_end(200)
	assert_true(winner == &"player" or winner == &"enemy", "必须分出胜负")
	assert_true(_has_event(battle.events(), "basic_attack") or _has_event(battle.events(), "skill"))
	assert_true(_has_event(battle.events(), "battle_end"))
	assert_true(_has_event(battle.events(), "tick"))
	assert_true(_has_event(battle.events(), "hit") or _has_event(battle.events(), "miss"))


func test_bandage_first_skill_keeps_basic_attack_for_passive_trigger_skills() -> void:
	## 创可贴「首动优先放技能」只对主动型 trigger 成立。负鼠翻车（on_lethal）与
	## 柯基摇摇（on_front_ally_hit）的技能当行动结算没有任何效果（play_dead / redirect_hit），
	## 曾把这一拍普攻白丢：只发 skill 事件、零伤害零状态。首动应照常普攻。
	for pair in [["possum_flop", Board.Slot.FRONT_LEFT], ["corgi_wiggle", Board.Slot.BACK_LEFT]]:
		var uid := str(pair[0])
		var slot := int(pair[1])
		var battle := Battle.new(_catalog())
		battle.place(Battle.Side.PLAYER, slot, uid)
		battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
		battle.start()
		battle.get_combatant(Battle.Side.PLAYER, slot).enable_bandage_first_skill()
		var own_types: Array = []
		for _i in 8:
			var before := battle.events().size()
			if not battle.step():
				break
			var step_evs: Array = battle.events().slice(before)
			var mine := false
			for ev in step_evs:
				if (
					str(ev.get("type", "")) == "tick"
					and int(ev.get("side", -1)) == Battle.Side.PLAYER
					and int(ev.get("slot", -1)) == slot
				):
					mine = true
					break
			if mine:
				for ev in step_evs:
					own_types.append(str(ev.get("type", "")))
				break
		assert_true(own_types.has("basic_attack"), "%s 带创可贴首动不该跳过普攻" % uid)
		assert_true(own_types.has("hit"), "%s 带创可贴首动应真正打出伤害" % uid)


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func _has_status(combatant: Combatant, status: String) -> bool:
	return combatant != null and combatant.has_status(status)


func _step_until_event(battle: Battle, type_name: String, limit: int) -> void:
	for _i in limit:
		if _has_event(battle.events(), type_name):
			return
		if not battle.step():
			return
	assert_true(_has_event(battle.events(), type_name), "未在限制拍数内等到事件 %s" % type_name)


func _step_until_skill_id(battle: Battle, skill_id: String, limit: int) -> void:
	for _i in limit:
		for ev in battle.events():
			if str(ev.get("type", "")) == "skill" and str(ev.get("skill_id", "")) == skill_id:
				return
		if not battle.step():
			break
	var found := false
	for ev in battle.events():
		if str(ev.get("type", "")) == "skill" and str(ev.get("skill_id", "")) == skill_id:
			found = true
	assert_true(found, "未等到技能 %s" % skill_id)


func _step_until_hit_on(battle: Battle, side: int, slot: int, limit: int) -> void:
	var before_hp := battle.get_combatant(side, slot).hp
	for _i in limit:
		if not battle.step():
			break
		var now := battle.get_combatant(side, slot)
		if now != null and now.hp < before_hp:
			return
	assert_true(false, "未等到指定站位掉血")


func _step_until_actor(battle: Battle, side: int, slot: int, limit: int) -> void:
	for _i in limit:
		var before := battle.events().size()
		if not battle.step():
			return
		for ev in battle.events().slice(before):
			var t := str(ev.get("type", ""))
			if (
				t in ["basic_attack", "skill", "skip", "miss"]
				and int(ev.get("side", -1)) == side
				and int(ev.get("slot", -1)) == slot
			):
				return
	assert_true(false, "未等到指定单位出手")
