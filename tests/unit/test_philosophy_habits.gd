extends GutTest

## 处世哲学首批 3 条新羁绊（老油条 / 天命人 / 躺平学）契约测试：
## 阈值表、按不重复 unit_id 计数、2/4 或 2/3 档的具体数值与次数上限。
## 首批数据每条羁绊只有 2 只棋，测 4 档时用 `unit.habits.append()` 补标签凑不同 id（不改数据）。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _grant(unit: Combatant, habit_id: String) -> void:
	if not unit.has_habit(habit_id):
		unit.habits.append(habit_id)


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func _has_habit(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
	return false


func _count_habit(events: Array, effect_type: String) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			n += 1
	return n


func _tier_counts(catalog: UnitCatalog, habit_id: String) -> Array:
	var out: Array = []
	for tier in catalog.get_habit(habit_id).get("tiers", []):
		out.append(int(tier["count"]))
	out.sort()
	return out


func test_three_philosophy_habits_loaded_with_design_thresholds() -> void:
	var catalog := _catalog()
	assert_eq(catalog.habit_ids().size(), 9, "6 条旧习性 + 3 条处世哲学羁绊")
	var names := {"laoyoutiao": "老油条", "tianmingren": "天命人", "tangpingxue": "躺平学"}
	for habit_id in names.keys():
		assert_true(catalog.has_habit(habit_id), "缺少羁绊 %s" % habit_id)
		assert_eq(str(catalog.get_habit(habit_id).get("name", "")), names[habit_id])
	assert_eq(_tier_counts(catalog, "laoyoutiao"), [2, 4])
	assert_eq(_tier_counts(catalog, "tianmingren"), [2, 4])
	assert_eq(_tier_counts(catalog, "tangpingxue"), [2, 3])
	var laoyoutiao: Array = catalog.get_habit("laoyoutiao")["tiers"]
	assert_eq(str(laoyoutiao[0]["effects"][0]["type"]), "thick_skin_first_hits")
	assert_eq(int(laoyoutiao[0]["effects"][0]["charges"]), 2)
	assert_eq(int(laoyoutiao[0]["effects"][0]["damage_reduce"]), 1)
	assert_eq(str(laoyoutiao[1]["effects"][0]["type"]), "pass_buck_on_hit")
	assert_eq(int(laoyoutiao[1]["effects"][0]["hesitate_beats"]), 1)
	assert_eq(int(laoyoutiao[1]["effects"][0]["cooldown_beats"]), 2)
	var tianming: Array = catalog.get_habit("tianmingren")["tiers"]
	assert_eq(str(tianming[0]["effects"][0]["type"]), "death_cheat_once")
	assert_eq(int(tianming[0]["effects"][0]["survive_hp"]), 1)
	assert_eq(str(tianming[1]["effects"][0]["type"]), "blessing_after_cheat")
	assert_eq(int(tianming[1]["effects"][0]["shield"]), 1)
	var tangping: Array = catalog.get_habit("tangpingxue")["tiers"]
	assert_eq(str(tangping[0]["effects"][0]["type"]), "lay_flat_shield")
	assert_eq(int(tangping[0]["effects"][0]["max_triggers"]), 3)
	assert_eq(str(tangping[1]["effects"][0]["type"]), "lay_flat_front_damage")
	assert_eq(int(tangping[1]["effects"][0]["max_triggers"]), 2)


func test_new_habits_count_unique_unit_ids_only() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "owl_tilt")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "owl_tilt")
	assert_eq(battle.habit_count(Battle.Side.PLAYER, "laoyoutiao"), 1, "同名两只只算 1 点")
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "laoyoutiao"), 0, "同名凑不出 2 档")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "fox_envy")
	assert_eq(battle.habit_count(Battle.Side.PLAYER, "laoyoutiao"), 2)
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "laoyoutiao"), 2)
	# 4 档需要 4 只不同 id
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "otter_towel")
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "laoyoutiao")
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT), "laoyoutiao")
	assert_eq(battle.habit_count(Battle.Side.PLAYER, "laoyoutiao"), 4)
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "laoyoutiao"), 4, "4 只不同 id 才到 4 档")
	# 天命人 / 躺平学同样按不重复 id 计数
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "capybara_drift")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "capybara_drift")
	assert_eq(battle.habit_count(Battle.Side.ENEMY, "tianmingren"), 1)
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "whale_float")
	assert_eq(battle.habit_count(Battle.Side.ENEMY, "tangpingxue"), 1)


func test_laoyoutiao_tier2_thick_skin_reduces_first_two_hits_only() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "owl_tilt")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "fox_envy")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "laoyoutiao"), 2)
	var owl := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var fox := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var other := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle.start()
	assert_eq(battle._habits.before_damage(owl, 3, enemy), 2, "第 1 次受伤 −1")
	assert_eq(battle._habits.before_damage(owl, 3, enemy), 2, "第 2 次受伤 −1")
	assert_eq(battle._habits.before_damage(owl, 3, enemy), 3, "第 3 次不再减")
	assert_eq(battle._habits.before_damage(fox, 1, enemy), 0, "可减到 0 伤害")
	assert_eq(battle._habits.before_damage(other, 3, enemy), 3, "非老油条单位不减伤")
	assert_eq(_count_habit(battle.events(), "thick_skin_first_hits"), 3, "只有前 2+1 次实际减伤")


func test_laoyoutiao_tier4_pass_buck_hesitates_attacker_with_two_beat_cooldown() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "owl_tilt")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "fox_envy")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "otter_towel")
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT), "laoyoutiao")
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "laoyoutiao")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "laoyoutiao"), 4)
	var owl := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	battle.start()
	# 直接驱动受击钩子锁定冷却数值（真实节奏下同一攻击者 5 拍才再动一次）
	battle._habits.set_beat(10)
	battle._habits.on_hit_resolved(enemy, owl, 1)
	assert_true(enemy.has_status("hesitate"), "老油条 4 档：受击后攻击者犹豫")
	assert_eq(enemy._status_beats("hesitate"), 1, "犹豫 1 拍")
	assert_eq(_count_habit(battle.events(), "pass_buck_on_hit"), 1)
	battle._habits.on_hit_resolved(enemy, owl, 1)
	assert_eq(_count_habit(battle.events(), "pass_buck_on_hit"), 1, "同一拍只触发一次")
	battle._habits.set_beat(11)
	battle._habits.on_hit_resolved(enemy, owl, 1)
	assert_eq(_count_habit(battle.events(), "pass_buck_on_hit"), 1, "2 拍冷却内不再触发")
	battle._habits.set_beat(12)
	battle._habits.on_hit_resolved(enemy, owl, 1)
	assert_eq(_count_habit(battle.events(), "pass_buck_on_hit"), 2, "冷却 2 拍后再次触发")
	assert_eq(enemy._status_beats("hesitate"), 1, "hesitate 取 max，不叠成 2 拍")


func test_tianmingren_tier2_death_cheat_once_at_one_hp() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "snakehead_guard")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "tianmingren"), 2)
	var capy := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var snake := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	battle.start()
	battle._deal_direct(enemy, capy, 99)
	assert_eq(capy.hp, 1, "命硬：首次致命伤害保留 1 点生命")
	assert_true(capy.is_alive(), "不死")
	assert_false(capy.is_fainted(), "不阵亡")
	assert_false(capy.is_play_dead(), "不进装死、不跳过行动")
	assert_true(_has_habit(battle.events(), "death_cheat_once"))
	# 每单位每场只免死一次；另一只天命人各有一次
	battle._deal_direct(enemy, capy, 99)
	assert_true(capy.is_fainted(), "同一单位第二次致命伤害不再免死")
	assert_true(_has_event(battle.events(), "faint"))
	battle._deal_direct(enemy, snake, 99)
	assert_eq(snake.hp, 1, "每只天命人单位各一次免死")
	assert_false(snake.is_fainted())


func test_tianmingren_tier4_blessing_stretch_and_adjacent_shield_once_per_battle() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "snakehead_guard")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "otter_towel")
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT), "tianmingren")
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "tianmingren")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "tianmingren"), 4)
	var capy := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var snake := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var snore := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	battle.start()
	battle._deal_direct(enemy, capy, 99)
	assert_eq(capy.hp, 1)
	assert_true(capy._stretch_ready, "命硬触发：该单位获得 1 次伸懒腰")
	assert_eq(snake._shield_value(), 1, "相邻天命人（前右）各 +1 护盾")
	assert_eq(snore._shield_value(), 1, "相邻天命人（后左）各 +1 护盾")
	assert_eq(otter._shield_value(), 1, "相邻天命人（后中）各 +1 护盾")
	assert_true(_has_habit(battle.events(), "blessing_after_cheat"))
	# 每场全队仅触发 1 次：另一只天命人再次命硬不再给福
	battle._deal_direct(enemy, snake, 99)
	assert_eq(snake.hp, 1)
	assert_false(snake._stretch_ready, "全队仅 1 次后福")
	assert_eq(capy._shield_value(), 0, "第二次触发不再给相邻护盾")
	assert_eq(_count_habit(battle.events(), "blessing_after_cheat"), 1)


func test_tangpingxue_tier2_shield_on_skip_capped_at_three() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "whale_float")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "shiba_sigh")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "tangpingxue"), 2)
	var whale := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	battle.start()
	var before := whale._shield_value()
	for _i in 4:
		battle._skip(whale, "drowsy")
	assert_eq(whale._shield_value(), before + 3, "每单位每场最多 3 次 +1 护盾")
	assert_eq(_count_habit(battle.events(), "lay_flat_shield"), 3)
	# 藏起（hide）不算「跳过行动」集合，不给盾
	var shiba := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var shiba_before := shiba._shield_value()
	battle._skip(shiba, "hide")
	battle._skip(shiba, "bath")
	assert_eq(shiba._shield_value(), shiba_before, "hide / bath 不触发越躺越硬")
	battle._skip(shiba, "play_dead")
	assert_eq(shiba._shield_value(), shiba_before + 1, "play_dead / slipper 等跳过算数")


func test_tangpingxue_tier3_front_true_damage_capped_at_two_per_unit() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "whale_float")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "shiba_sigh")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "otter_towel")
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "tangpingxue")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "snore_cotton")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "sparrow_chorus")
	assert_eq(battle.active_habit_tier(Battle.Side.PLAYER, "tangpingxue"), 3)
	var whale := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var front_left := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var front_right := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	var back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	battle.start()
	front_left._add_shield(5)
	front_right._add_shield(5)
	var left_hp := front_left.hp
	var right_hp := front_right.hp
	var back_hp := back.hp
	battle._skip(whale, "drowsy")
	assert_eq(front_left.hp, left_hp - 1, "敌方前排左各吃 1 点真伤")
	assert_eq(front_right.hp, right_hp - 1, "敌方前排右各吃 1 点真伤")
	assert_eq(front_left._shield_value(), 5, "真伤无视护盾")
	assert_eq(front_right._shield_value(), 5)
	assert_eq(back.hp, back_hp, "后排不受影响")
	battle._skip(whale, "slipper")
	assert_eq(front_left.hp, left_hp - 2, "第 2 次跳过再 1 点真伤")
	battle._skip(whale, "drowsy")
	assert_eq(front_left.hp, left_hp - 2, "每单位每场最多 2 次真伤")
	assert_eq(_count_habit(battle.events(), "lay_flat_front_damage"), 2)
	assert_true(_has_habit(battle.events(), "lay_flat_shield"), "3 档累计包含 2 档效果")
