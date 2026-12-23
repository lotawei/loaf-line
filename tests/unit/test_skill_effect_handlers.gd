extends GutTest

## sim/skill_effect_handlers.gd（从 sim/skill_runtime.gd 迁出的通用效果 handler 块）直测 +
## skill_runtime 薄委托契约：damage / puddle / yawn / heal_lowest / heal_habits / throw_yarn /
## sunbathe / lend / slide / roll / wet + 选择·治疗 helper + 命中·交互 handler
## （on_attacker_missed / reduce_incoming / maybe_hang_play_dead / apply_lemon_on_lick /
## apply_drowsy_with_items / friendly_interact）。行为与原私有实现逐字一致，不改 view/data。

const RUNTIME_SRC := "res://sim/skill_runtime.gd"
const HELPER_SRC := "res://sim/skill_effect_handlers.gd"


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _battle(player: Array, enemy: Array) -> Battle:
	var battle := Battle.new(_catalog())
	for entry in player:
		battle.place(Battle.Side.PLAYER, int(entry[0]), str(entry[1]))
	for entry in enemy:
		battle.place(Battle.Side.ENEMY, int(entry[0]), str(entry[1]))
	battle.start()
	return battle


func _has_event(events: Array, type_name: String, extra: Dictionary = {}) -> bool:
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		var ok := true
		for k in extra:
			if ev.get(k) != extra[k]:
				ok = false
				break
		if ok:
			return true
	return false


func test_effect_damage_front_back_and_context_target() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]],
		[[Board.Slot.FRONT_LEFT, "tanuki_teahouse"], [Board.Slot.BACK_LEFT, "shiba_sigh"]]
	)
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	front.hp = front.max_hp
	back.hp = back.max_hp
	assert_eq(
		SkillEffectHandlers.effect_damage(skills, actor, {"amount": 2}, "damage_enemy_front", null),
		front
	)
	assert_eq(front.hp, front.max_hp - 2, "damage_enemy_front 打敌方前排")
	assert_eq(
		SkillEffectHandlers.effect_damage(skills, actor, {"amount": 1}, "damage_enemy_back", null),
		back
	)
	assert_eq(back.hp, back.max_hp - 1, "damage_enemy_back 打敌方后排")
	var front_hp := front.hp
	assert_eq(
		SkillEffectHandlers.effect_damage(
			skills, actor, {"amount": 1}, "damage_attack_target", back
		),
		back,
		"damage_attack_target 优先打活着的 context_target"
	)
	assert_eq(back.hp, back.max_hp - 2, "context_target 掉血")
	assert_eq(front.hp, front_hp, "context_target 活着时不回落前排")
	assert_eq(
		SkillEffectHandlers.effect_damage(
			skills, actor, {"amount": 1}, "damage_attack_target", null
		),
		front,
		"无 context_target 时回落 select_attack_target"
	)
	assert_eq(front.hp, front_hp - 1)


func test_effect_puddle_and_wet_apply_status() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "duck_boots"]],
		[[Board.Slot.FRONT_LEFT, "koala_pillow"], [Board.Slot.BACK_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(SkillEffectHandlers.effect_puddle(skills, actor, {"target": "enemy_front"}), front)
	assert_true(battle._habits._cell_has_puddle(front.side, front.slot), "leave_puddle 在目标格登记水洼")
	assert_eq(
		SkillEffectHandlers.effect_wet(skills, actor, {"target": "enemy_front", "beats": 3}), front
	)
	assert_true(front.has_status("wet"))
	assert_eq(front._status_beats("wet"), 3)
	# 没有敌方目标时返回 null 且不报错
	for slot in range(Board.SLOT_COUNT):
		var enemy := battle.get_combatant(Battle.Side.ENEMY, slot)
		if enemy != null:
			enemy.hp = 0
	assert_eq(SkillEffectHandlers.effect_wet(skills, actor, {"beats": 2}), null)


func test_effect_yawn_row_and_single_column() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "sloth_mochi"]],
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.FRONT_RIGHT, "hamster_cheek"]]
	)
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var front_l := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var front_r := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	# 同列：只命中前排同列那只
	assert_eq(
		SkillEffectHandlers.effect_yawn(
			skills, actor, {"target": "enemy_front_same_column", "beats": 2}, null
		),
		front_l
	)
	assert_true(front_l.has_status("drowsy"))
	assert_eq(front_l._status_beats("drowsy"), 2)
	assert_false(front_r.has_status("drowsy"), "同列不波及另一列")
	assert_true(actor._has_just_yawned(), "哈欠标记 just_yawned")
	# 整排：两只前排都困，返回最后一只
	front_l.clear_status("drowsy")
	var ret := SkillEffectHandlers.effect_yawn(
		skills, actor, {"target": "enemy_front_row", "beats": 1}, null
	)
	assert_eq(ret, front_r)
	assert_true(front_l.has_status("drowsy"))
	assert_true(front_r.has_status("drowsy"))
	# context_target 兜底
	for slot in range(Board.SLOT_COUNT):
		var enemy := battle.get_combatant(Battle.Side.ENEMY, slot)
		if enemy != null:
			enemy.hp = 0
	var backup := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var battle2 := _battle(
		[[Board.Slot.FRONT_LEFT, "sloth_mochi"]], [[Board.Slot.BACK_LEFT, "panda_dumpling"]]
	)
	var actor2 := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var panda := battle2.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	var fallback := SkillEffectHandlers.effect_yawn(
		battle2._skills, actor2, {"target": "enemy_back", "beats": 1}, panda
	)
	assert_eq(fallback, panda)
	assert_true(backup != null)


func test_effect_heal_lowest_and_heal_habits() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "redpanda_bamboo")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "shiba_sigh")
	battle.start()
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var redpanda := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	hamster.hp = 1
	redpanda.hp = 2
	actor.hp = actor.max_hp
	assert_eq(SkillEffectHandlers.effect_heal_lowest(skills, actor, 1), hamster, "治疗血量最低友军")
	assert_eq(hamster.hp, 2, "最低友军 +1 血")
	assert_eq(redpanda.hp, 2, "非最低不治")
	assert_eq(actor.hp, actor.max_hp, "不治自己")
	# heal_allies_with_habits：只治带指定习性的友军（hamster glutton / redpanda glutton/nap）
	hamster.hp = 1
	redpanda.hp = 2
	SkillEffectHandlers.effect_heal_habits(skills, actor, {"habits": ["nap"], "amount": 2})
	assert_eq(hamster.hp, 1, "无 nap 习性不治")
	assert_eq(redpanda.hp, 4, "带 nap 习性 +2 血")
	assert_eq(actor.hp, actor.max_hp, "actor 自己没 nap 不治")


func test_effect_throw_yarn_damages_drowses_and_grown_spreads() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "hedgehog_yarn"]],
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "shiba_sigh"]]
	)
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	# 清掉 yarn_tangle start_effects 的开场毛线团与开场状态，从「未长大」起步
	battle._habits._tokens.clear()
	front.clear_status("drowsy")
	front.hp = front.max_hp
	back.hp = back.max_hp
	assert_false(back.has_status("drowsy"))
	# 毛线团未长大：只打后排 + 困 2 拍
	var ret := SkillEffectHandlers.effect_throw_yarn(
		skills, actor, {"tangle_beats": 2, "amount": 3}
	)
	assert_eq(ret, back)
	assert_eq(back.hp, back.max_hp - 3)
	assert_true(back.has_status("drowsy"))
	assert_eq(back._status_beats("drowsy"), 2)
	assert_false(front.has_status("drowsy"), "未长大不波及其它敌人")
	# 毛线团长大（size 2）：其它敌人也困
	battle._habits._register_token("yarn", actor.side, actor.slot, 2)
	var back_hp := back.hp
	SkillEffectHandlers.effect_throw_yarn(skills, actor, {"tangle_beats": 1, "amount": 1})
	assert_eq(back.hp, back_hp - 1)
	assert_true(front.has_status("drowsy"), "长大毛线团波及其它敌人")
	assert_eq(front._status_beats("drowsy"), 1)


func test_effect_sunbathe_wet_shields_nap_adjacent_else_heals() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "lizard_sun"], [Board.Slot.FRONT_RIGHT, "koala_pillow"]],
		[[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var koala := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	# 湿身：相邻带 nap 的友军 +护盾 + 午睡被
	actor.apply_status("wet", 2)
	var before := koala._shield_value()
	SkillEffectHandlers.effect_sunbathe(skills, actor, {"nearby_nap_shield": 2, "heal": 1})
	assert_eq(koala._shield_value(), before + 2)
	assert_eq(koala._status_beats("nap_blanket"), 1)
	assert_eq(actor.hp, actor.max_hp, "湿身走护盾分支不回血")
	# 不湿：给自己回血
	actor.clear_status("wet")
	actor.hp = actor.max_hp - 2
	SkillEffectHandlers.effect_sunbathe(skills, actor, {"heal": 2, "nearby_nap_shield": 2})
	assert_eq(actor.hp, actor.max_hp, "不湿时自愈 heal 点")


func test_effect_lend_needy_adjacent_and_friendly_lick() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "alpaca_scarf")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek", 1)
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "koala_pillow")
	battle.start()
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var before := hamster._shield_value()
	assert_eq(
		SkillEffectHandlers.effect_lend(skills, actor, {"amount": 2, "friendly_lick": true}),
		hamster
	)
	assert_eq(hamster._shield_value(), before + 2, "缺护盾/最低血相邻友军 +2 护盾")
	assert_false(hamster.is_play_dead(), "正常友军舔不触发装死反击")
	assert_eq(enemy.hp, enemy.max_hp)
	# 相邻装死友军：lend 选它 + friendly_lick 把它舔醒并反击
	hamster.enter_play_dead(1, 1)
	var hp_before := enemy.hp
	assert_eq(
		SkillEffectHandlers.effect_lend(skills, actor, {"amount": 1, "friendly_lick": true}),
		hamster
	)
	assert_false(hamster.is_play_dead(), "friendly_interact 把装死友军叫醒")
	assert_eq(hamster.hp, 1)
	assert_eq(enemy.hp, hp_before - (hamster.atk + 1), "装死反击按 atk+1 打最近攻击者/前排")


func test_effect_slide_puddle_bonus_and_roll_consumes_tokens() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "penguin_slide"]], [[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var panda := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var base := actor.atk
	assert_eq(SkillEffectHandlers.effect_slide(skills, actor, {"puddle_bonus": 2}), panda)
	assert_eq(panda.hp, panda.max_hp - base, "无积水只有基础伤害")
	panda.hp = panda.max_hp
	battle._habits.register_puddle(panda.side, panda.slot, actor.side, actor.slot)
	SkillEffectHandlers.effect_slide(skills, actor, {"puddle_bonus": 2})
	assert_eq(panda.hp, panda.max_hp - (base + 2), "目标格有积水加 puddle_bonus")
	# roll_and_eat：吃掉指定 token 每个 +bonus_per_eat
	var battle2 := _battle(
		[[Board.Slot.FRONT_LEFT, "panda_dumpling"]], [[Board.Slot.FRONT_LEFT, "koala_pillow"]]
	)
	var actor2 := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var koala := battle2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle2._habits._register_token("crumbs", actor2.side, actor2.slot, 1)
	var target := SkillEffectHandlers.effect_roll(
		battle2._skills, actor2, {"eat_kinds": ["crumbs"], "bonus_per_eat": 2, "amount": 1}
	)
	assert_eq(target, koala)
	assert_eq(koala.hp, koala.max_hp - 3, "基础 1 + 吃掉 1 个 crumbs * 2")
	assert_eq(battle2._habits._token_max_size("crumbs"), 0, "token 已消耗")


func test_select_by_key_amount_lowest_needy_and_heal_count() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek", 1)
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "koala_pillow", 5)
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "panda_dumpling")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "tanuki_teahouse")
	battle.start()
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var koala := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var enemy_back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	assert_eq(SkillEffectHandlers.select_by_key(skills, actor, "self", true), actor)
	assert_eq(SkillEffectHandlers.select_by_key(skills, actor, "enemy_back", false), enemy_back)
	assert_eq(SkillEffectHandlers.select_by_key(skills, actor, "ally_front", true), actor)
	assert_eq(
		SkillEffectHandlers.select_by_key(skills, actor, "unknown_key", true),
		battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT),
		"未知 key 回落敌方前排"
	)
	assert_eq(SkillEffectHandlers.amount(skills, actor, {"amount": 5}), 5)
	assert_eq(
		SkillEffectHandlers.amount(skills, actor, {"amount_from": "atk", "amount": 5}), actor.atk
	)
	assert_eq(SkillEffectHandlers.lowest_ally(skills, actor, false), hamster, "不包含自己取最低血")
	assert_eq(SkillEffectHandlers.lowest_ally(skills, actor, true), hamster)
	# needy_adjacent：相邻里血最少的是 hamster（front_right 相邻）
	assert_eq(SkillEffectHandlers.needy_adjacent(skills, actor), hamster)
	# effect_heal_count：count=1 给最低血非自己友军；include_self 额外治自己
	actor.hp = 2
	hamster.hp = 2
	koala.hp = 5
	SkillEffectHandlers.effect_heal_count(
		skills, actor, {"amount": 1, "count": 1, "include_self": true}
	)
	assert_eq(hamster.hp, 3, "最低血非自己友军 +1")
	assert_eq(actor.hp, 3, "include_self 自身 +1")
	assert_eq(koala.hp, 5, "count=1 不治第二名")


func test_on_attacker_missed_scare_wakes_play_dead_and_hesitates() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]], [[Board.Slot.FRONT_LEFT, "possum_flop"]]
	)
	var attacker := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var possum := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	possum.skill = {
		"id": "test_scare",
		"trigger": "on_lethal",
		"effects":
		[
			{"type": "play_dead", "beats": 1, "revive_hp": 1},
			{"type": "scare_on_miss_while_play_dead", "hesitate_beats": 2},
		],
	}
	possum.enter_play_dead(1, 1)
	var mark := battle.events().size()
	battle._skills.on_attacker_missed(attacker)
	assert_false(possum.is_play_dead(), "打空装死单位会把它吓醒")
	assert_true(
		_has_event(battle.events_since(mark), "revive", {"source": "scare"}),
		"发 revive(source=scare)"
	)
	assert_true(attacker.has_status("hesitate"))
	assert_eq(attacker._status_beats("hesitate"), 2, "打空者犹豫 hesitate_beats 拍")


func test_reduce_incoming_raincoat_and_slipper_flop() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.FRONT_RIGHT, "bunny_slipper"]],
		[[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var bunny := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	otter.apply_status("raincoat", 2)
	assert_eq(skills.reduce_incoming(otter, attacker, 5), 5, "雨衣不直接减伤")
	assert_true(attacker.has_status("wet"), "雨衣反击让攻击者湿身")
	assert_eq(attacker._status_beats("wet"), 2)
	var mark := battle.events().size()
	assert_eq(skills.reduce_incoming(bunny, attacker, 5), 4, "拖鞋躺平受击减 1 伤")
	assert_true(bunny._is_slipper())
	assert_true(_has_event(battle.events_since(mark), "slipper"), "发 slipper 事件")
	assert_eq(skills.reduce_incoming(bunny, attacker, 1), 1, "再打不重复触发")


func test_maybe_hang_play_dead_and_lemon_on_lick() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "sugar_glider_mail"]],
		[[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var mailer := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_false(skills.maybe_hang_play_dead(otter), "没挂着的单位不装死")
	SkillStatusEffects.mail(battle, mailer, {"shield": 1, "hang": true})
	assert_true(mailer._is_hanging())
	assert_true(skills.maybe_hang_play_dead(mailer), "送信挂着被打装死一拍")
	assert_true(mailer.is_play_dead())
	# 柠檬片：被舔醒时清 drowsy
	var battle2 := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]], [[Board.Slot.FRONT_LEFT, "bunny_slipper"]]
	)
	var source := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var target := battle2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	source.set_item_id("lemon_slice")
	target.apply_status("drowsy", 2)
	source.apply_status("drowsy", 2)
	battle2._skills.apply_lemon_on_lick(source, target)
	assert_false(target.has_status("drowsy"), "柠檬片被舔到清目标 drowsy")
	assert_false(source.has_status("drowsy"), "也清自己 drowsy")


func test_thin_delegates_and_source_contract() -> void:
	var runtime_src := FileAccess.get_file_as_string(RUNTIME_SRC)
	var runtime_lines := runtime_src.split("\n")
	var line_count := runtime_lines.size()
	if runtime_lines.size() > 0 and runtime_lines[runtime_lines.size() - 1] == "":
		line_count -= 1
	assert_true(line_count <= 500, "skill_runtime.gd ≤500 行（实际 %d）" % line_count)
	for delegate in [
		"return SkillEffectHandlers.effect_damage(self, actor, effect, etype, context_target)",
		"return SkillEffectHandlers.effect_puddle(self, actor, effect)",
		"return SkillEffectHandlers.effect_yawn(self, actor, effect, context_target)",
		"return SkillEffectHandlers.effect_heal_lowest(self, actor, amount)",
		"SkillEffectHandlers.effect_heal_habits(self, actor, effect)",
		"return SkillEffectHandlers.effect_throw_yarn(self, actor, effect)",
		"SkillEffectHandlers.effect_sunbathe(self, actor, effect)",
		"return SkillEffectHandlers.effect_lend(self, actor, effect)",
		"return SkillEffectHandlers.effect_slide(self, actor, effect)",
		"return SkillEffectHandlers.effect_roll(self, actor, effect)",
		"return SkillEffectHandlers.effect_wet(self, actor, effect)",
		"SkillEffectHandlers.pounce_with_squeezers(self, cat, target)",
		"return SkillEffectHandlers.select_by_key(self, actor, key, include_play_dead)",
		"return SkillEffectHandlers.amount(self, actor, effect)",
		"SkillEffectHandlers.heal_unit(self, source, target, amount)",
		"return SkillEffectHandlers.lowest_ally(self, actor, include_self)",
		"SkillEffectHandlers.invite_lively(self, actor, target)",
		"return SkillEffectHandlers.needy_adjacent(self, actor)",
		"SkillEffectHandlers.effect_heal_count(self, actor, effect)",
		"SkillEffectHandlers.on_attacker_missed(self, attacker)",
		"return SkillEffectHandlers.reduce_incoming(self, target, attacker, amount)",
		"return SkillEffectHandlers.maybe_hang_play_dead(self, target)",
		"SkillEffectHandlers.apply_lemon_on_lick(self, source, target)",
		"SkillEffectHandlers.apply_drowsy_with_items(self, unit, beats)",
		"return SkillEffectHandlers.friendly_interact(self, source, target)",
	]:
		assert_true(runtime_src.contains(delegate), "runtime 应薄委托：%s" % delegate)
	for gone in [
		"var grown := _battle._habits._token_max_size",
		"var eaten: int = _battle._habits._consume_tokens",
		"var lowest := _lowest_ally(actor, false)",
		"_battle._habits.register_puddle(target.side",
		'target.apply_status("wet", int(effect.get("beats", 2)))',
	]:
		assert_false(runtime_src.contains(gone), "迁出实现不应留在 runtime：%s" % gone)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name SkillEffectHandlers"))
	for fn in [
		"static func effect_damage(",
		"static func effect_puddle(host",
		"static func effect_yawn(",
		"static func effect_heal_lowest(host",
		"static func effect_heal_habits(host",
		"static func effect_throw_yarn(host",
		"static func effect_sunbathe(host",
		"static func effect_lend(host",
		"static func effect_slide(host",
		"static func effect_roll(host",
		"static func effect_wet(host",
		"static func pounce_with_squeezers(host",
		"static func select_by_key(",
		"static func amount(_host",
		"static func heal_unit(host",
		"static func lowest_ally(host",
		"static func invite_lively(host",
		"static func needy_adjacent(host",
		"static func effect_heal_count(host",
		"static func on_attacker_missed(host",
		"static func reduce_incoming(host",
		"static func maybe_hang_play_dead(host",
		"static func apply_lemon_on_lick(host",
		"static func apply_drowsy_with_items(host",
		"static func friendly_interact(host",
	]:
		assert_true(helper_src.contains(fn), "SkillEffectHandlers 缺少 %s" % fn)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("SkillRuntime"), "helper 代码不反向引用 SkillRuntime：%s" % code)
