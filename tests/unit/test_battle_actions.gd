extends GutTest

## sim/battle_actions.gd（从 sim/battle.gd 迁出的出手与连携/治疗动作块）直测 + battle 薄委托契约：
## 普攻出手（basic_attack 事件 / 伤害落血 / actions 记账）/ as_action 技能出手 /
## 连携（lively 两只见习得性凑热闹补打、无羁绊不触发）/ 开局与受击治疗（heal_lowest_ally）/
## 技能伤害（_deal_skill_damage 设 _turn_attack）/ _join_one / _spill_bath 水洼 / _notify_wets 湿毛垫。
## 行为与原 sim/battle.gd 私有实现逐字一致。

const BATTLE_SRC := "res://sim/battle.gd"
const HELPER_SRC := "res://sim/battle_actions.gd"


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _passive_skill() -> Dictionary:
	## 测试用被动壳：走普攻，避免主动技能干扰断言。
	return {"id": "", "name": "测试被动", "trigger": "passive", "effects": []}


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


func _count_events(events: Array, type_name: String, extra: Dictionary = {}) -> int:
	var count := 0
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		var ok := true
		for k in extra:
			if ev.get(k) != extra[k]:
				ok = false
				break
		if ok:
			count += 1
	return count


func _battle_1v1(player_id: String = "otter_towel", enemy_id: String = "sparrow_chorus") -> Battle:
	var battle := Battle.new(_catalog())
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, player_id, -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, enemy_id, -1, _passive_skill()
	)
	battle.start()
	return battle


func test_perform_basic_attack_and_delegate_parity() -> void:
	var battle := _battle_1v1()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	actor.atk = 3
	enemy.max_hp = 20
	enemy.hp = 20
	var before := battle.events().size()
	battle._perform_action(actor)
	var events := battle.events_since(before)
	assert_true(
		_has_event(
			events,
			"basic_attack",
			{"side": Battle.Side.PLAYER, "damage": 3, "unit_id": actor.unit_id}
		),
		"被动棋子 _perform_action 走普攻并带伤害"
	)
	assert_eq(enemy.hp, 17, "普攻 3 伤落到敌方前排")
	assert_true(battle._turn_attack, "普攻置 _turn_attack（习得性无助按攻击计数）")
	assert_eq(
		int(battle.combatant_stats(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).get("actions", 0)),
		1,
		"actions 记账走 helper"
	)
	# 薄委托与 helper 直调事件逐字段一致
	var b2 := _battle_1v1()
	var a2 := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e2 := b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	a2.atk = 3
	e2.max_hp = 20
	e2.hp = 20
	var before2 := b2.events().size()
	b2._perform_basic_attack(a2)
	var via_delegate := b2.events_since(before2)
	var b3 := _battle_1v1()
	var a3 := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e3 := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	a3.atk = 3
	e3.max_hp = 20
	e3.hp = 20
	var before3 := b3.events().size()
	BattleActions.perform_basic_attack(b3, a3)
	assert_eq(
		via_delegate, b3.events_since(before3), "薄委托与 BattleActions.perform_basic_attack 事件一致"
	)
	assert_eq(e2.hp, e3.hp, "两条路径血量一致")


func test_perform_action_as_action_skill() -> void:
	var battle := Battle.new(_catalog())
	var skill := {
		"id": "test_as",
		"name": "测试主动",
		"trigger": "as_action",
		"effects": [{"type": "damage_attack_target", "amount": 2}],
	}
	battle.place_with_skill(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", -1, skill)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", -1, _passive_skill()
	)
	battle.start()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 20
	enemy.hp = 20
	actor.atk = 5
	var before := battle.events().size()
	battle._perform_action(actor)
	var events := battle.events_since(before)
	assert_true(_has_event(events, "skill", {"unit_id": actor.unit_id}), "as_action 技能出手发 skill 事件")
	assert_false(_has_event(events, "basic_attack"), "as_action 不走普攻")
	assert_eq(enemy.hp, 18, "技能 effects 伤害 2（不是普攻 atk 5）")
	# 薄委托 / helper 直调同源
	var b2 := Battle.new(_catalog())
	b2.place_with_skill(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", -1, skill)
	b2.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", -1, _passive_skill()
	)
	b2.start()
	var a2 := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e2 := b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	e2.max_hp = 20
	e2.hp = 20
	a2.atk = 5
	var before2 := b2.events().size()
	BattleActions.perform_as_action_skill(b2, a2)
	assert_eq(b2.events_since(before2), events, "perform_as_action_skill 薄委托同源")


func test_trigger_lively_join_with_two_lively_units() -> void:
	var battle := Battle.new(_catalog())
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "corgi_wiggle", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "sparrow_chorus", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.start()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	actor.atk = 2
	enemy.max_hp = 30
	enemy.hp = 30
	var before := battle.events().size()
	battle._trigger_lively_join(actor, enemy)
	var events := battle.events_since(before)
	assert_true(
		_has_event(
			events,
			"habit_join",
			{
				"side": Battle.Side.PLAYER,
				"slot": Board.Slot.FRONT_RIGHT,
				"source_slot": Board.Slot.FRONT_LEFT,
				"target_slot": Board.Slot.FRONT_LEFT,
			}
		),
		"两只爱凑热闹相邻 → 补打 habit_join 事件"
	)
	var mate := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	assert_eq(enemy.hp, 30 - mate.atk, "补打按队友 atk 落血")
	# 无凑热闹羁绊时不触发
	var b2 := _battle_1v1()
	var a2 := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e2 := b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var before2 := b2.events().size()
	b2._trigger_lively_join(a2, e2)
	assert_eq(_count_events(b2.events_since(before2), "habit_join"), 0, "无羁绊不补打")
	# null / 已阵亡目标守门
	var before3 := b2.events().size()
	BattleActions.trigger_lively_join(b2, a2, null)
	assert_eq(b2.events_since(before3).size(), 0, "null 目标早退不发事件")


func test_do_heal_lowest_ally_and_battle_start_heals() -> void:
	var battle := Battle.new(_catalog())
	var heal_skill := {
		"id": "test_heal",
		"name": "测试治疗",
		"trigger": "on_battle_start_or_ally_hurt",
		"effects": [{"type": "heal_lowest_ally", "amount": 2}],
	}
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", -1, heal_skill
	)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", -1, _passive_skill()
	)
	battle.start()
	var healer := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	ally.max_hp = 10
	ally.hp = 4
	var before := battle.events().size()
	battle._do_heal_lowest_ally(healer)
	var events := battle.events_since(before)
	assert_eq(ally.hp, 6, "最低血友军回 2 血")
	assert_true(_has_event(events, "heal", {"amount": 2}), "heal 事件 amount=2")
	assert_true(healer.hp == healer.max_hp, "满血治疗者不被治疗（最低血 = 受伤友军）")
	# 开局治疗块：只对 trigger == on_battle_start_or_ally_hurt 的治疗者触发
	battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT).hp = 1
	var before2 := battle.events().size()
	battle._trigger_battle_start_heals()
	assert_eq(
		battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT).hp,
		3,
		"_trigger_battle_start_heals 给最低血友军回 2"
	)
	assert_true(_has_event(battle.events_since(before2), "heal", {"amount": 2}), "开局治疗发 heal 事件")
	# 无 heal_lowest_ally 效果列表 → 回退单奶最低，amount 默认 1
	var b3 := _battle_1v1()
	var a3 := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally3 := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	ally3.max_hp = 10
	ally3.hp = 3
	var before3 := b3.events().size()
	b3._do_heal_lowest_ally(a3)
	assert_eq(ally3.hp, 4, "无 effects 时回退默认 amount 1 奶最低血友军")
	assert_true(_has_event(b3.events_since(before3), "heal", {"amount": 1}), "默认治疗发 heal 事件")


func test_deal_skill_damage_sets_turn_attack_and_join_one() -> void:
	var battle := _battle_1v1()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 20
	enemy.hp = 20
	battle._current_actor = actor
	battle._turn_attack = false
	var before := battle.events().size()
	var settled := battle._deal_skill_damage(actor, enemy, 4)
	assert_true(settled, "技能伤害命中返回 true")
	assert_eq(enemy.hp, 16, "4 点技能伤害落血")
	assert_true(battle._turn_attack, "当前行动者的伤害型 as_action 技能置 _turn_attack")
	battle._current_actor = null
	battle._turn_attack = false
	battle._deal_skill_damage(actor, enemy, 1)
	assert_false(battle._turn_attack, "非当前行动者不置 _turn_attack")
	assert_true(battle.events_since(before).size() > 0, "伤害事件已记")
	# _join_one：habit_join 事件 + 按 mate.atk 落血
	var before2 := battle.events().size()
	var mate := actor
	mate.atk = 3
	BattleActions.join_one(battle, mate, enemy, Board.Slot.BACK_MIDDLE)
	var events := battle.events_since(before2)
	assert_true(
		_has_event(
			events,
			"habit_join",
			{
				"side": mate.side,
				"slot": mate.slot,
				"source_slot": Board.Slot.BACK_MIDDLE,
				"unit_id": mate.unit_id,
			}
		),
		"_join_one 发 habit_join 事件带 source_slot"
	)
	assert_eq(enemy.hp, 12, "_join_one 按 mate.atk 落血")
	# 守门
	var before3 := battle.events().size()
	battle._join_one(null, enemy, 0)
	assert_eq(battle.events_since(before3).size(), 0, "null mate 早退")


func test_on_ally_hurt_triggers_healer() -> void:
	var battle := Battle.new(_catalog())
	var heal_skill := {
		"id": "test_heal",
		"name": "测试治疗",
		"trigger": "on_battle_start_or_ally_hurt",
		"effects": [{"type": "heal_lowest_ally", "amount": 1}],
	}
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", -1, heal_skill
	)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", -1, _passive_skill()
	)
	battle.start()
	var healer := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	ally.max_hp = 10
	ally.hp = 3
	var before := battle.events().size()
	battle._on_ally_hurt(Battle.Side.PLAYER, ally)
	var events := battle.events_since(before)
	assert_eq(ally.hp, 4, "友军受击触发治疗者回 1 血")
	assert_true(_has_event(events, "heal", {"amount": 1, "side": Battle.Side.PLAYER}))
	# 治疗者自己受击不给自己奶（unit == hurt 跳过）
	healer.max_hp = 10
	healer.hp = 3
	var before2 := battle.events().size()
	battle._on_ally_hurt(Battle.Side.PLAYER, healer)
	assert_eq(healer.hp, 3, "hurt == 自己时跳过治疗者")


func test_spill_bath_and_notify_wets() -> void:
	var battle := _battle_1v1("corgi_wiggle", "sparrow_chorus")
	var bather := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var before := battle.events().size()
	battle._spill_bath(bather)
	var events := battle.events_since(before)
	assert_true(
		_has_event(events, "puddle", {"side": Battle.Side.ENEMY, "slot": Board.Slot.FRONT_LEFT}),
		"洗澡溢出给敌方前左留水洼"
	)
	assert_true(
		_has_event(events, "puddle", {"side": Battle.Side.ENEMY, "slot": Board.Slot.FRONT_RIGHT}),
		"洗澡溢出给敌方前右留水洼"
	)
	# _notify_wets：湿毛 + 毛茸茸 + 甩干完成 → wet_sponge 组合
	var b2 := _battle_1v1("corgi_wiggle", "sparrow_chorus")
	var fuzzy := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	fuzzy.apply_status("wet", 2)
	b2._habits._shake_dry_done[Battle.Side.PLAYER] = true
	var before2 := b2.events().size()
	b2._notify_wets()
	assert_true(
		_has_event(b2.events_since(before2), "combo", {"combo_id": "wet_sponge"}),
		"湿毛茸茸触发 wet_sponge 组合"
	)
	assert_true(fuzzy._shield_value() >= 1, "wet_sponge 给湿毛茸茸加护盾")
	# 未湿不触发
	var b3 := _battle_1v1("corgi_wiggle", "sparrow_chorus")
	b3._habits._shake_dry_done[Battle.Side.PLAYER] = true
	var before3 := b3.events().size()
	b3._notify_wets()
	assert_eq(_count_events(b3.events_since(before3), "combo"), 0, "不湿不触发组合")


func test_delegates_and_source_contract() -> void:
	var battle_src := FileAccess.get_file_as_string(BATTLE_SRC)
	for delegate in [
		"BattleActions.perform_action(self, actor)",
		"BattleActions.perform_basic_attack(self, actor)",
		"BattleActions.perform_as_action_skill(self, actor)",
		"BattleActions.trigger_lively_join(self, actor, target)",
		"BattleActions.trigger_after_basic_attack(self, actor, target)",
		"BattleActions.trigger_battle_start_heals(self)",
		"BattleActions.do_heal_lowest_ally(self, healer)",
		"BattleActions.on_ally_hurt(self, side, hurt)",
		"return BattleActions.deal_skill_damage(self, actor, target, amount)",
		"BattleActions.join_one(self, mate, target, source_slot)",
		"BattleActions.spill_bath(self, bather)",
		"BattleActions.notify_wets(self)",
	]:
		assert_true(battle_src.contains(delegate), "battle 应薄委托：%s" % delegate)
	for gone in [
		'if actor.has_status("miss_prone"):',
		"var joiners: Array = _habits.try_join_attack(actor, target)",
		'if str(unit.skill.get("trigger", "")) != "on_battle_start_or_ally_hurt":',
		"var settled := _apply_damage(actor, target, amount)",
	]:
		assert_false(battle_src.contains(gone), "迁出实现不应留在 battle.gd：%s" % gone)
	var lines := battle_src.split("\n")
	assert_lte(lines.size(), 431, "sim/battle.gd 行数红线 ≤430（实际 %d）" % lines.size())
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name BattleActions"))
	for fn in [
		"static func perform_action(",
		"static func perform_basic_attack(",
		"static func perform_as_action_skill(",
		"static func trigger_lively_join(",
		"static func trigger_after_basic_attack(",
		"static func trigger_battle_start_heals(",
		"static func do_heal_lowest_ally(",
		"static func on_ally_hurt(",
		"static func deal_skill_damage(",
		"static func join_one(",
		"static func spill_bath(",
		"static func notify_wets(",
	]:
		assert_true(helper_src.contains(fn), "BattleActions 缺少 %s" % fn)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("Battle."), "helper 代码不反向引用 Battle：%s" % code)
		assert_false(code.contains(": Battle"), "helper 不写 Battle 类型标注：%s" % code)
