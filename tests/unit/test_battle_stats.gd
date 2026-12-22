extends GutTest

## sim/battle_stats.gd（从 sim/battle.gd 迁出的统计记账）直测 + battle 薄委托契约。
## 记账规则与原 Battle._record_* 一致：纯函数式、显式传 `_stats` 字典、不改 RNG。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _two_unit_battle() -> Battle:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	battle.start()
	return battle


func test_blank_stats_defaults_and_reset_stats_seeds_only_occupied_slots() -> void:
	var blank := BattleStats.blank_stats()
	assert_eq(blank.size(), 11, "11 个统计字段")
	assert_eq(int(blank["died_beat"]), -1, "died_beat 默认 -1")
	for key in [
		"damage_dealt",
		"damage_taken",
		"shield_absorbed",
		"healed",
		"shielded",
		"skips",
		"misses",
		"actions",
		"skills_cast",
		"kills",
	]:
		assert_eq(int(blank[key]), 0, key)
	var lines := [[null, null, null, null, null], [null, null, null, null, null]]
	lines[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT] = "occupied"
	lines[Battle.Side.ENEMY][Board.Slot.BACK_RIGHT] = "occupied"
	var stats := {"stale": {"kills": 9}, "0:0": {"kills": 9}}
	BattleStats.reset_stats(stats, lines)
	assert_eq(stats.size(), 2, "只给上阵格建桶")
	assert_true(stats.has("0:0"), "我方前左")
	assert_true(stats.has("1:4"), "敌方后右")
	assert_eq(int(stats["0:0"]["kills"]), 0, "旧桶被重置")
	assert_false(stats.has("stale"), "旧 key 被清")
	assert_eq(BattleStats.stat_key(1, 4), "1:4")


func test_bump_increments_and_ignores_zero_and_invalid_targets() -> void:
	var stats := {}
	BattleStats.bump(stats, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "kills")
	BattleStats.bump(stats, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "kills", 2)
	assert_eq(int(stats["0:0"]["kills"]), 3)
	BattleStats.bump(stats, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "kills", 0)
	assert_eq(int(stats["0:0"]["kills"]), 3, "amount=0 不记")
	BattleStats.bump(stats, 5, 0, "kills")
	BattleStats.bump(stats, Battle.Side.ENEMY, 99, "kills")
	BattleStats.bump(stats, Battle.Side.ENEMY, -1, "kills")
	assert_eq(stats.size(), 1, "越界 side/slot 不建桶")
	assert_true(BattleStats.ensure_stat(stats, 2, 0).is_empty())
	assert_true(BattleStats.ensure_stat(stats, 0, 99).is_empty())


func test_record_stat_event_skip_miss_skill_and_heal_attribution() -> void:
	var stats := {}
	for kind in ["skip", "miss", "skill"]:
		BattleStats.record_stat_event(stats, {"type": kind, "side": 0, "slot": 1})
	assert_eq(int(stats["0:1"]["skips"]), 1)
	assert_eq(int(stats["0:1"]["misses"]), 1)
	assert_eq(int(stats["0:1"]["skills_cast"]), 1)
	var heal := {
		"type": "heal", "side": 1, "slot": 2, "amount": 4, "source_side": 0, "source_slot": 3
	}
	BattleStats.record_stat_event(stats, heal)
	assert_eq(int(stats["0:3"]["healed"]), 4, "他疗记给治疗来源")
	BattleStats.record_stat_event(stats, {"type": "heal", "side": 1, "slot": 2, "amount": 3})
	assert_eq(int(stats["1:2"]["healed"]), 3, "无来源/自愈记给被治疗者")
	BattleStats.record_stat_event(stats, {"type": "heal", "side": 1, "slot": 2, "amount": 0})
	assert_eq(int(stats["1:2"]["healed"]), 3, "amount<=0 不记")
	BattleStats.record_stat_event(stats, {"type": "battle_start"})
	BattleStats.record_stat_event(stats, {"type": "hit", "side": 0, "slot": 1, "amount": 5})
	assert_eq(stats.keys().size(), 3, "其它事件不建桶不记账")


func test_record_shield_absorb_hp_damage_and_kill_with_real_combatants() -> void:
	var battle := _two_unit_battle()
	var atk := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var tgt := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	battle._stats.clear()
	tgt._add_shield(2)
	BattleStats.record_shield_absorb(battle._stats, atk, tgt, 2)
	BattleStats.record_hp_damage(battle._stats, atk, tgt, 1)
	BattleStats.record_kill(battle._stats, atk, tgt, 5)
	BattleStats.record_kill(battle._stats, atk, tgt, 9)
	var ts := BattleStats.combatant_stats(
		battle._stats, tgt, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT
	)
	assert_eq(int(ts["shield_absorbed"]), 2)
	assert_eq(int(ts["damage_taken"]), 3, "承受 = 护盾吸收 2 + 实际掉血 1")
	assert_eq(int(ts["shielded"]), 2, "shielded 读 Combatant 记账")
	assert_eq(int(ts["died_beat"]), 5, "首次阵亡拍不被覆盖")
	var atk_stats := BattleStats.combatant_stats(
		battle._stats, atk, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT
	)
	assert_eq(int(atk_stats["damage_dealt"]), 3, "打出的伤害含被护盾吸收部分")
	assert_eq(int(atk_stats["kills"]), 2, "kill 字段累计")
	BattleStats.record_shield_absorb(battle._stats, atk, tgt, 0)
	BattleStats.record_hp_damage(battle._stats, atk, tgt, 0)
	var after := BattleStats.combatant_stats(
		battle._stats, tgt, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT
	)
	assert_eq(int(after["damage_taken"]), 3, "<=0 不记")


func test_start_reseeds_stats_via_helper_and_battle_delegates_combatant_stats() -> void:
	var battle := _two_unit_battle()
	assert_true(battle._stats.has("0:0"), "start() 走 BattleStats.reset_stats 建桶")
	assert_true(battle._stats.has("1:0"))
	var helper := BattleStats.combatant_stats(
		battle._stats,
		battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT),
		Battle.Side.PLAYER,
		Board.Slot.FRONT_LEFT
	)
	assert_eq(battle.combatant_stats(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT), helper)
	assert_eq(
		battle.combatant_stats(Battle.Side.PLAYER, Board.Slot.BACK_LEFT),
		BattleStats.blank_stats(),
		"未上阵格位返回默认桶"
	)


func test_run_records_actions_kills_and_skills_through_helper() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	assert_eq(battle.run_until_end(40), &"player")
	var sparrow := battle.combatant_stats(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	assert_eq(int(sparrow["actions"]), 3, "_perform_action 的 actions 记账走 helper")
	assert_eq(int(sparrow["kills"]), 1)
	assert_eq(int(sparrow["skills_cast"]), 3)
	var possum := battle.combatant_stats(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(int(possum["skips"]), 1, "装死跳过")
	assert_eq(int(possum["misses"]), 1, "打偏")
	assert_eq(int(possum["died_beat"]), 6, "_beat 传给 record_kill")
