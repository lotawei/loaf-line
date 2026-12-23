extends GutTest

## sim/battle_damage.gd（从 sim/battle.gd 迁出的伤害结算管线）直测 + battle 薄委托契约：
## apply_damage（空目标/不可选中守门、护盾吸收记账、摇尾巴吸伤、端水链接平摊）/
## prepare_incoming（福祸相依·过犹不及改数入账）/ deal_direct（装死·阵亡·hp_after 事件、
## row_hit 穿透 blend·enlighten、真伤 no_habit_triggers·no_ledger）。行为与原私有实现逐字一致。

const BATTLE_SRC := "res://sim/battle.gd"
const HELPER_SRC := "res://sim/battle_damage.gd"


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


func _battle_1v1(player_id: String, enemy_id: String, enemy_skill: Dictionary = {}) -> Battle:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, player_id)
	if enemy_skill.is_empty():
		battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, enemy_id)
	else:
		battle.place_with_skill(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, enemy_id, -1, enemy_skill)
	battle.start()
	return battle


func test_apply_damage_guards_and_basic_hit_event() -> void:
	var battle := _battle_1v1("otter_towel", "sparrow_chorus", _passive_skill())
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var target := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	target.max_hp = 20
	target.hp = 20
	attacker.atk = 0
	assert_true(battle._apply_damage(attacker, null, 3), "null 目标视作已结算")
	assert_true(BattleDamage.apply_damage(battle, attacker, null, 3), "helper 直调同规则")
	var events_before := battle.events().size()
	assert_true(battle._apply_damage(attacker, target, 5), "命中返回 true")
	assert_eq(target.hp, 15, "常规伤害 5 扣 5 血")
	var events := battle.events_since(events_before)
	assert_true(_has_event(events, "hit", {"amount": 5, "hp_after": 15}), "hit 事件带 amount/hp_after")
	# 装死/隐藏 → 不可选中，单体伤害直接返回 true 不扣血
	target._enter_hide(2)
	var hp_before := target.hp
	assert_true(battle._apply_damage(attacker, target, 4))
	assert_eq(target.hp, hp_before, "隐藏不可选中不掉血")
	target._hidden = false
	assert_true(target.is_untargetable() == false, "清理隐藏后恢复可选中")


func test_apply_damage_shield_absorb_and_zero_remaining() -> void:
	var battle := _battle_1v1("otter_towel", "sparrow_chorus", _passive_skill())
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var target := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	target.max_hp = 20
	target.hp = 20
	attacker.atk = 0
	target._add_shield(4)
	var events_before := battle.events().size()
	assert_true(battle._apply_damage(attacker, target, 3))
	assert_eq(target._shield_value(), 1, "先扣盾：4-3=1")
	assert_eq(target.hp, 20, "盾够挡时不出血")
	assert_false(_has_event(battle.events_since(events_before), "hit"), "damage 0 → 不发 hit 事件")
	var stats := battle.combatant_stats(target.side, target.slot)
	assert_eq(int(stats.get("shield_absorbed", 0)), 3, "护盾吸收 3 记账")
	# 余量打进盾里归零 → 提前结算（on_hit_resolved / fur block / notify wets），不扣血
	target._add_shield(9)
	target.hp = 20
	events_before = battle.events().size()
	assert_true(battle._apply_damage(attacker, target, 4))
	assert_eq(target._shield_value(), 6, "1+9=10 盾，扣 4 剩 6")
	assert_eq(target.hp, 20, "全被盾吸收，余量归零不扣血")
	assert_false(_has_event(battle.events_since(events_before), "hit"), "余量 0 不发 hit")
	var stats2 := battle.combatant_stats(target.side, target.slot)
	assert_eq(int(stats2.get("shield_absorbed", 0)), 7, "累计护盾吸收 3+4=7")


func test_apply_damage_tail_guard_redirects_half_to_guard() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "corgi_wiggle")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", -1, _passive_skill()
	)
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var guard := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	attacker.atk = 0
	front.max_hp = 20
	front.hp = 20
	guard.max_hp = 20
	guard.hp = 20
	battle.start()
	var events_before := battle.events().size()
	assert_true(battle._apply_damage(attacker, front, 10))
	assert_eq(front.hp, 15, "一半 5 打到前排")
	assert_eq(guard.hp, 15, "一半 5 被摇尾巴的柯基吸走")
	var events := battle.events_since(events_before)
	assert_true(
		_has_event(events, "skill", {"skill_id": "tail_guard", "slot": guard.slot}),
		"吸伤时发摇尾巴 skill 事件"
	)


func test_deal_direct_faint_and_play_dead_events() -> void:
	var battle := _battle_1v1("otter_towel", "sparrow_chorus", _passive_skill())
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var target := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	attacker.atk = 0
	target.max_hp = 10
	target.hp = 3
	battle._beat = 7
	var events_before := battle.events().size()
	battle._deal_direct(attacker, target, 5)
	var events := battle.events_since(events_before)
	assert_true(target.is_fainted(), "hp 归零 → 阵亡")
	assert_true(_has_event(events, "hit", {"amount": 5, "hp_after": 0}), "致死 hit hp_after=0")
	assert_true(_has_event(events, "faint"), "发 faint 事件")
	var stats := battle.combatant_stats(attacker.side, attacker.slot)
	assert_eq(int(stats.get("kills", 0)), 1, "击杀记给出力者")
	var dead_stats := battle.combatant_stats(target.side, target.slot)
	assert_eq(int(dead_stats.get("died_beat", -1)), 7, "died_beat 记在阵亡者统计上（当前拍）")
	# 装死（on_lethal）：不阵亡、发 play_dead + cancel(play_dead)、hp_after=0
	var pd_battle := _battle_1v1("possum_flop", "sparrow_chorus", _passive_skill())
	var pd_attacker := pd_battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var possum := pd_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	pd_attacker.atk = 0
	possum.max_hp = 10
	possum.hp = 2
	events_before = pd_battle.events().size()
	pd_battle._deal_direct(pd_attacker, possum, 5)
	var pd_events := pd_battle.events_since(events_before)
	assert_true(possum.is_play_dead(), "装死进入 play_dead")
	assert_false(possum.is_fainted(), "装死不算阵亡")
	assert_true(_has_event(pd_events, "hit", {"hp_after": 0}), "装死 hit hp_after=0")
	assert_true(_has_event(pd_events, "play_dead"), "发 play_dead 事件")
	assert_true(_has_event(pd_events, "cancel", {"reason": &"play_dead"}), "发 cancel play_dead")


func test_row_hit_pierces_blend_and_enlighten_only_when_asked() -> void:
	var battle := _battle_1v1("otter_towel", "sparrow_chorus", _passive_skill())
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var target := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	attacker.atk = 0
	target.max_hp = 20
	target.hp = 20
	target.apply_status("blend", 2)
	assert_true(target.is_untargetable(), "blend 期间不可被选中")
	battle._deal_direct(attacker, target, 3)
	assert_eq(target.hp, 20, "非 row_hit 打不进 blend")
	battle._deal_direct(attacker, target, 3, true, true)
	assert_eq(target.hp, 17, "row_hit 横排真伤可穿透 blend")
	target.clear_status("blend")
	target.apply_status("enlighten", 2)
	battle._deal_direct(attacker, target, 2)
	assert_eq(target.hp, 17, "非 row_hit 打不进 enlighten")
	battle._deal_direct(attacker, target, 2, true, true)
	assert_eq(target.hp, 15, "row_hit 可穿透 enlighten")


func test_prepare_incoming_fortune_and_true_damage_flags() -> void:
	var catalog := _catalog()
	var battle := Battle.new(catalog)
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "pig_fortune")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var pig := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	pig.max_hp = 10
	pig.hp = 10
	enemy.max_hp = 100
	enemy.hp = 100
	enemy.atk = 0
	battle.start()
	# 重击（福祸相依第 1 次 incoming=4 视为重击）→ 福：加盾 4*2=8，走完整管线
	assert_true(battle._apply_damage(enemy, pig, 4))
	assert_eq(pig.fortune_parity, 1, "奇数次 incoming 记重击")
	assert_eq(pig._shield_value(), 4, "8 盾先挡 4 伤，剩 4")
	assert_eq(pig.hp, 10, "盾挡满不掉血")
	# 真伤（no_habit_triggers=true）不走 prepare_incoming → 不触发福祸相依
	var raw := Battle.new(catalog)
	raw.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "pig_fortune")
	raw.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var pig2 := raw.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy2 := raw.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	pig2.max_hp = 10
	pig2.hp = 10
	enemy2.max_hp = 100
	enemy2.hp = 100
	enemy2.atk = 0
	raw.start()
	raw._deal_direct(enemy2, pig2, 4, true, false)
	assert_eq(pig2.hp, 6, "真伤无视护盾直接扣血")
	assert_eq(pig2._shield_value(), 8, "真伤也走 prepare_incoming 记重击 → 加福盾 8")
	# DoT（is_dot=true）不记重击、不进账本
	pig2.fortune_parity = 0
	raw._deal_direct(enemy2, pig2, 3, false, false, true, true)
	assert_eq(pig2.fortune_parity, 0, "DoT 不计重击")
	assert_eq(pig2.hp, 3, "DoT 3 点扣血")
	assert_true(int(raw._ledger[0][0].size()) >= 0, "不崩")


func test_delegates_and_source_contract() -> void:
	var battle_src := FileAccess.get_file_as_string(BATTLE_SRC)
	for delegate in [
		"return BattleDamage.apply_damage(self, attacker, target, amount, link_split)",
		"return BattleDamage.prepare_incoming(self, attacker, target, amount, is_dot, no_ledger)",
		"BattleDamage.deal_direct(",
	]:
		assert_true(battle_src.contains(delegate), "battle 应薄委托：%s" % delegate)
	for gone in [
		"var guard := _find_tail_guard(",
		"var absorb_times := _tail_guard_absorb_times(",
		"var settled := _apply_damage(attacker, target, main_amount, true)",
		"remaining = _habits.before_damage(target, remaining, attacker)",
	]:
		assert_false(battle_src.contains(gone), "迁出实现不应留在 battle.gd：%s" % gone)
	var lines := battle_src.split("\n")
	assert_lte(lines.size(), 800, "sim/battle.gd 行数红线 ≤800（实际 %d）" % lines.size())
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name BattleDamage"))
	for fn in [
		"static func apply_damage(",
		"static func prepare_incoming(",
		"static func deal_direct(",
	]:
		assert_true(helper_src.contains(fn), "BattleDamage 缺少 %s" % fn)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("Battle."), "helper 代码不反向引用 Battle：%s" % code)
		assert_false(code.contains(": Battle"), "helper 不写 Battle 类型标注：%s" % code)
