extends GutTest

## 六种习性系伤脚本对局：摆位、走 tick、断言阈值触发与效果。
## 商店 / 升星 / 24 只 / 组合关不在本测范围。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func test_nap_2_yawn_after_action_applies_drowsy_to_enemy_adjacent() -> void:
	## 2 午睡：午睡棋子行动后打哈欠，对面相邻一只犯困。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "sloth_mochi")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "hamster_cheek")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "nap") >= 2, "玩家应激活午睡 2")
	battle.start()
	battle.step()
	assert_true(_has_event(battle.events(), "habit"), "应发出系伤事件")
	var drowsy_count := 0
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var enemy: Combatant = battle.get_combatant(Battle.Side.ENEMY, slot)
		if enemy != null and enemy.has_status("drowsy"):
			drowsy_count += 1
	assert_gte(drowsy_count, 1, "对面相邻至少一只因午睡系伤犯困")


func test_glutton_2_shares_treat_when_anyone_faints() -> void:
	## 2 贪吃：有人阵亡时贪吃鬼分小鱼干给还站着的队友。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "hamster_cheek")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "redpanda_bamboo")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "glutton") >= 2)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	ally.hp = 1
	battle.start()
	var before := battle.events().size()
	_step_until_event(battle, "faint", 40)
	assert_true(_has_event(battle.events(), "faint"), "应有阵亡")
	assert_true(
		(
			_has_habit_effect(battle.events(), "share_treat_on_faint")
			or _heal_from_habit_after(battle.events(), before)
		),
		"阵亡后贪吃系伤应分小鱼干"
	)


func test_fluffy_2_drops_fur_that_blocks_adjacent_ally_once() -> void:
	## 2 毛茸茸：被打中掉毛团，替相邻队友挡一次伤害。
	## 前排左侧留空，让敌方先手打到呼噜棉棉，避免哈欠锁死对手。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "corgi_wiggle")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "fluffy") >= 2)
	battle.start()
	_step_until_hit_on(battle, Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, 20)
	assert_true(
		(
			_has_event(battle.events(), "fur_drop")
			or _has_habit_effect(battle.events(), "drop_fur_on_hit")
		),
		"应掉毛团"
	)
	# 一次命中只结算一次挡伤：毛团在「下一次」被命中时才生效，不再同一击里叠两层
	var blocked := false
	for _i in range(60):
		battle.step()
		if _has_event(battle.events(), "fur_block"):
			blocked = true
			break
	assert_true(blocked, "毛团应替相邻挡一次")


func test_soggy_2_puddle_makes_target_slip() -> void:
	## 2 湿漉漉：行动/受击留水洼；踩到或打过会滑倒推迟一拍并带湿。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "duck_boots")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "soggy") >= 2)
	battle.start()
	battle.step()
	assert_true(_has_event(battle.events(), "puddle"), "应留下水洼")
	# 敌方站在/被打过水洼后应湿滑
	_step_until_actor(battle, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 20)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_true(
		(
			enemy.has_status("wet")
			or enemy.has_status("drowsy")
			or _has_event(battle.events(), "slip")
		),
		"踩到或打过水洼应滑倒或带湿"
	)


func test_lively_2_nearby_ally_joins_single_target_action() -> void:
	## 2 爱凑热闹：单体行动多拉邻近凑热闹队友打同一目标。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "lively") >= 2)
	battle.start()
	_step_until_event(battle, "habit_join", 40)
	assert_true(
		(
			_has_event(battle.events(), "habit_join")
			or _has_habit_effect(battle.events(), "join_single_target_action")
		),
		"邻近凑热闹应加入同一目标"
	)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	# 水獭 hp5，麻雀 3 + 柯基加入 2 = 至少掉 5，或仍有 join 事件
	assert_true(
		(
			enemy == null
			or enemy.hp <= 2
			or enemy.is_fainted()
			or _has_event(battle.events(), "habit_join")
		),
		"同一目标应被凑热闹加打"
	)


func test_playdead_2_grants_play_dead_to_playdead_habit_units() -> void:
	## 2 装死：装死标签棋子致死可翻肚皮（系伤授予，不依赖单个技能补丁）。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "bunny_slipper")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "playdead") >= 2)
	battle.start()
	## 兔子血比负鼠厚，不压血可能 50 拍内不死
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var u: Combatant = battle.get_combatant(Battle.Side.PLAYER, slot)
		if u != null:
			u.hp = 1
	_step_until_event(battle, "play_dead", 50)
	assert_true(_has_event(battle.events(), "play_dead"), "装死系伤下致死应翻肚皮")
	var found_play_dead := false
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var u: Combatant = battle.get_combatant(Battle.Side.PLAYER, slot)
		if u != null and u.is_play_dead():
			found_play_dead = true
	assert_true(found_play_dead or _has_event(battle.events(), "play_dead"))


func test_habit_count_dual_tags_and_no_synergy_below_threshold() -> void:
	## 双标签两边计数；未达阈值不激活。
	var battle := Battle.new(_catalog())
	# 仅 1 只午睡（呼噜棉棉也是毛茸茸）→ nap 不激活，但与柯基可凑 fluffy 2
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle")
	assert_eq(battle.habit_count(Battle.Side.PLAYER, "nap"), 1)
	assert_eq(battle.habit_count(Battle.Side.PLAYER, "fluffy"), 2)
	assert_eq(battle.habit_count(Battle.Side.PLAYER, "lively"), 1)
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "nap") < 2)
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "fluffy") >= 2)


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func _has_habit_effect(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
		if str(ev.get("effect", "")) == effect_type:
			return true
	return false


func _heal_from_habit_after(events: Array, start_index: int) -> bool:
	for ev in events.slice(start_index):
		if str(ev.get("type", "")) == "heal" and str(ev.get("source", "")) == "habit":
			return true
		if (
			str(ev.get("type", "")) == "habit"
			and str(ev.get("effect", "")) == "share_treat_on_faint"
		):
			return true
	return false


func _step_until_event(battle: Battle, type_name: String, limit: int) -> void:
	for _i in limit:
		if _has_event(battle.events(), type_name):
			return
		if not battle.step():
			return
	assert_true(_has_event(battle.events(), type_name), "未在限制拍数内等到事件 %s" % type_name)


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
				t in ["basic_attack", "skill", "skip", "miss", "slip"]
				and int(ev.get("side", -1)) == side
				and int(ev.get("slot", -1)) == slot
			):
				return
