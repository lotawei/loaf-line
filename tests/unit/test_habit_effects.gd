extends GutTest

## sim/habit_effects.gd（从 sim/habit_runtime.gd 迁出的受击 / 跳过 / 连携触发块）直测 +
## habit_runtime 薄委托 / 字段契约。规则与原实现一致：不新开 public 入口、事件字段逐字不变、不碰 RNG。

const EFFECTS_SCRIPT := preload("res://sim/habit_effects.gd")

var _events: Array = []
var _deals: Array = []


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


func _runtime(battle: Battle) -> HabitRuntime:
	## 挂在战斗真实棋子上的独立 HabitRuntime：事件与伤害回调进本测数组（不干扰 Battle 自身状态）。
	_events = []
	_deals = []
	var habits := HabitRuntime.new()
	habits.setup(
		_catalog(),
		battle._lines,
		func(ev): _events.append(ev),
		func(att, tgt, dmg, _a = false, _b = false):
			_deals.append({"attacker": att, "target": tgt, "dmg": dmg}),
	)
	habits.recompute()
	return habits


func _grant(unit: Combatant, habit_id: String) -> void:
	if not unit.has_habit(habit_id):
		unit.habits.append(habit_id)


func _count(events: Array, type_name: String, effect: String = "") -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		if effect != "" and str(ev.get("effect", "")) != effect:
			continue
		n += 1
	return n


func _last(events: Array, type_name: String, effect: String = "") -> Dictionary:
	for i in range(events.size() - 1, -1, -1):
		var ev: Dictionary = events[i]
		if str(ev.get("type", "")) != type_name:
			continue
		if effect != "" and str(ev.get("effect", "")) != effect:
			continue
		return ev
	return {}


func test_on_hit_resolved_fluffy_drop_fur_and_sneeze_gated_by_allow_fur_drop() -> void:
	## 毛茸茸 2 档受击掉毛 + allow_fur_drop=false（被挡掉）不触发。
	var battle := _battle(
		[[Board.Slot.BACK_RIGHT, "snore_cotton"], [Board.Slot.FRONT_RIGHT, "corgi_wiggle"]],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "fluffy"), 2)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	habits.on_hit_resolved(hamster, corgi, 1)
	assert_eq(habits._fur_balls.size(), 1, "受击掉 1 团毛")
	assert_eq(_count(_events, "habit", "drop_fur_on_hit"), 1)
	habits.on_hit_resolved(hamster, corgi, 1, false)
	assert_eq(habits._fur_balls.size(), 1, "allow_fur_drop=false 不掉毛")
	assert_eq(_count(_events, "habit", "drop_fur_on_hit"), 1)
	# null target 安全早退
	habits.on_hit_resolved(hamster, null, 1)
	assert_eq(_events.size(), 2)


func test_on_hit_resolved_fluffy_tier4_sneeze_skipped_when_hit_absorbed() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "corgi_wiggle"],
			[Board.Slot.BACK_LEFT, "snore_cotton"],
			[Board.Slot.BACK_MIDDLE, "squirrel_hoard"],
			[Board.Slot.BACK_RIGHT, "badger_grit"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "fluffy"), 4)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	# 原实现：打喷嚏不受 allow_fur_drop 门控（被挡掉也照触发）
	habits.on_hit_resolved(hamster, corgi, 1, false)
	assert_true(hamster.has_status("miss_prone"))
	assert_eq(_count(_events, "habit", "attacker_sneeze"), 1)
	habits.on_hit_resolved(hamster, corgi, 1)
	assert_true(hamster.has_status("miss_prone"))
	assert_eq(hamster._status_beats("miss_prone"), 1)
	var sneeze := _last(_events, "habit", "attacker_sneeze")
	assert_eq(int(sneeze.get("side", -1)), Battle.Side.ENEMY)
	assert_eq(int(sneeze.get("slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(str(sneeze.get("status", "")), "miss_prone")


func test_on_hit_resolved_soggy_leaves_puddle_and_slips_attacker() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.BACK_LEFT, "whale_float"],
			[Board.Slot.BACK_RIGHT, "frog_raincoat"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_true(habits.active_tier(Battle.Side.PLAYER, "soggy") >= 2)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	habits.on_hit_resolved(hamster, otter, 1)
	assert_true(habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT))
	assert_true(hamster.has_status("drowsy") and hamster.has_status("wet"), "攻击者踩水洼滑倒")


func test_laoyoutiao_tier4_pass_buck_via_on_hit_resolved_and_cooldown() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "owl_tilt"],
			[Board.Slot.FRONT_RIGHT, "fox_envy"],
			[Board.Slot.BACK_LEFT, "snore_cotton"],
			[Board.Slot.BACK_MIDDLE, "otter_towel"],
		],
		[[Board.Slot.BACK_RIGHT, "sparrow_chorus"]]
	)
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT), "laoyoutiao")
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "laoyoutiao")
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "laoyoutiao"), 4)
	var owl := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	habits.set_beat(10)
	habits.on_hit_resolved(enemy, owl, 1)
	assert_true(enemy.has_status("hesitate"))
	assert_eq(enemy._status_beats("hesitate"), 1)
	assert_eq(_count(_events, "habit", "pass_buck_on_hit"), 1)
	assert_eq(_count(_events, "status_applied"), 1)
	assert_eq(str(_last(_events, "status_applied").get("source", "")), "pass_buck_on_hit")
	habits.on_hit_resolved(enemy, owl, 1, false)
	assert_eq(_count(_events, "habit", "pass_buck_on_hit"), 1, "被挡掉不甩锅")
	habits.set_beat(11)
	habits.on_hit_resolved(enemy, owl, 1)
	assert_eq(_count(_events, "habit", "pass_buck_on_hit"), 1, "2 拍冷却内不再触发")
	habits.set_beat(12)
	habits.on_hit_resolved(enemy, owl, 1)
	assert_eq(_count(_events, "habit", "pass_buck_on_hit"), 2, "冷却 2 拍后再次触发")


func test_before_damage_thick_skin_wet_cushion_and_shield_absorb_chain() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.FRONT_RIGHT, "squirrel_hoard"],
			[Board.Slot.BACK_LEFT, "whale_float"],
			[Board.Slot.BACK_MIDDLE, "snakehead_guard"],
			[Board.Slot.BACK_RIGHT, "corgi_wiggle"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "soggy"), 3, "湿毛垫减伤档")
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "fluffy"), 2)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	# 湿毛垫 −1（湿 + 毛茸茸 + soggy 3 档）→ 4；护盾吸 2 → 2
	corgi.apply_status("wet", 2)
	corgi._add_shield(2)
	assert_eq(habits.before_damage(corgi, 5, hamster), 2)
	# 不湿：湿毛垫不生效，只剩护盾吸 1 → 4
	corgi.clear_status("wet")
	corgi._add_shield(1)
	assert_eq(habits.before_damage(corgi, 5, hamster), 4, "不湿只吸护盾 1")
	# null target 原样返回
	assert_eq(habits.before_damage(null, 4, hamster), 4)
	# 老油条 2 档（另一场）逐次减
	var battle2 := _battle(
		[
			[Board.Slot.BACK_LEFT, "owl_tilt"],
			[Board.Slot.BACK_RIGHT, "fox_envy"],
			[Board.Slot.BACK_MIDDLE, "otter_towel"],
		],
		[[Board.Slot.FRONT_LEFT, "sparrow_chorus"]]
	)
	var habits2 := _runtime(battle2)
	var owl := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var foe := battle2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(habits2.before_damage(owl, 3, foe), 2)
	assert_eq(_count(_events, "habit", "thick_skin_first_hits"), 1)
	assert_eq(habits2.before_damage(owl, 3, foe), 2)
	assert_eq(habits2.before_damage(owl, 3, foe), 3, "2 次用尽")


func test_on_faint_share_treat_heals_lowest_ally_behind_glutton() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.BACK_LEFT, "hamster_cheek"],
			[Board.Slot.BACK_RIGHT, "shiba_sigh"],
		],
		[]
	)
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "glutton"), 2)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	otter.hp = maxi(1, otter.max_hp - 3)
	var before := otter.hp
	habits.on_faint(null)
	assert_eq(otter.hp, before + 1, "贪吃 2 档：有人阵亡时最残血友军回 1")
	var ev := _last(_events, "habit", "share_treat_on_faint")
	assert_eq(int(ev.get("amount", -1)), 1)
	assert_eq(int(ev.get("source_slot", -1)), Board.Slot.BACK_LEFT)
	assert_eq(_count(_events, "heal"), 1, "无 heal_cb 时走 heal + heal 事件")
	assert_eq(hamster.hp, hamster.max_hp, "满血不选")
	# 没有贪吃单位 → 不触发
	var battle2 := _battle([[Board.Slot.FRONT_LEFT, "otter_towel"]], [])
	var habits2 := _runtime(battle2)
	habits2.on_faint(null)
	assert_eq(_events.size(), 0)


func test_try_cheat_death_tier2_and_tier4_blessing_via_helper() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "capybara_drift"],
			[Board.Slot.FRONT_RIGHT, "snakehead_guard"],
			[Board.Slot.BACK_LEFT, "weasel_karma"],
			[Board.Slot.BACK_MIDDLE, "pony_misstep"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "tianmingren"), 4)
	var capy := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var snake := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var weasel := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	capy.hp = 1
	assert_true(habits.try_cheat_death(capy), "首次致命 → 命硬免死")
	assert_eq(capy.hp, 1)
	assert_eq(_count(_events, "habit", "death_cheat_once"), 1)
	assert_eq(_count(_events, "hp_shift"), 1)
	assert_true(capy._stretch_ready, "4 档附赠伸懒腰")
	assert_eq(snake._shield_value(), 1, "相邻天命人 +1 护盾")
	assert_eq(weasel._shield_value(), 1)
	assert_eq(_count(_events, "habit", "blessing_after_cheat"), 1)
	capy.hp = 1
	assert_false(habits.try_cheat_death(capy), "同一单位第二次不再免死")
	snake.hp = 1
	assert_true(habits.try_cheat_death(snake), "另一只天命人各有一次")
	assert_eq(_count(_events, "habit", "blessing_after_cheat"), 1, "全队仅 1 次后福")
	# null / 无该习性早退
	assert_false(habits.try_cheat_death(null))
	var no_habit := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_false(habits.try_cheat_death(no_habit))


func test_on_unit_skipped_shield_cap_reason_filter_and_front_true_damage() -> void:
	var battle := _battle(
		[
			[Board.Slot.BACK_LEFT, "whale_float"],
			[Board.Slot.BACK_RIGHT, "shiba_sigh"],
			[Board.Slot.BACK_MIDDLE, "otter_towel"],
		],
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.FRONT_RIGHT, "snore_cotton"],
			[Board.Slot.BACK_LEFT, "sparrow_chorus"],
		]
	)
	_grant(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "tangpingxue")
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "tangpingxue"), 3)
	var whale := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var front_l := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var front_r := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	front_l._add_shield(5)
	var fl_hp := front_l.hp
	var fr_hp := front_r.hp
	for _i in 5:
		habits.on_unit_skipped(whale, "drowsy")
	assert_eq(whale._shield_value(), 3, "2 档护盾每场封顶 3 次")
	assert_eq(fl_hp, front_l.hp, "测试回调不真扣血（记录伤害）")
	assert_eq(fr_hp, front_r.hp)
	assert_eq(front_l._shield_value(), 5, "护盾未被测试回调动")
	assert_eq(_count(_events, "habit", "lay_flat_shield"), 3)
	assert_eq(_count(_events, "habit", "lay_flat_front_damage"), 2)
	assert_eq(_deals.size(), 4, "每次真伤打前排两格（2 次封顶）")
	for deal in _deals:
		assert_eq(int(deal.get("dmg", 0)), 1)
		assert_eq(deal.get("attacker"), whale)
		assert_true(deal.get("target") == front_l or deal.get("target") == front_r, "只打敌方前排")
	# hide / bath 不计入
	var before := whale._shield_value()
	habits.on_unit_skipped(whale, "hide")
	habits.on_unit_skipped(whale, "bath")
	assert_eq(whale._shield_value(), before)
	# 无习性 / null 早退
	var event_count := _events.size()
	habits.on_unit_skipped(null, "drowsy")
	habits.on_unit_skipped(front_l, "drowsy")
	assert_eq(_events.size(), event_count, "无习性 / null 不发事件")


func test_try_join_attack_lively_tier2_adjacent_and_bell_collar_scans_field() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "corgi_wiggle"],
			[Board.Slot.FRONT_RIGHT, "sparrow_chorus"],
			[Board.Slot.BACK_RIGHT, "snake_extra"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "lively"), 2)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var sparrow := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var snake := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	# FRONT_LEFT 相邻含 FRONT_RIGHT（sparrow）；BACK_RIGHT 不相邻不拉
	var joiners := habits.try_join_attack(corgi, hamster)
	assert_eq(joiners.size(), 1)
	assert_eq(joiners[0], sparrow)
	# 铃铛项圈：多拉一个，邻格不够时扫全场（BACK_RIGHT 也被拉进来）
	corgi.set_item_id("bell_collar")
	var with_bell := habits.try_join_attack(corgi, hamster)
	assert_eq(with_bell.size(), 2)
	assert_true(with_bell.has(sparrow) and with_bell.has(snake))
	# 非凑热闹 / null 早退
	var solo := _battle([[Board.Slot.FRONT_LEFT, "otter_towel"]], [])
	var solo_habits := _runtime(solo)
	var otter := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(solo_habits.try_join_attack(otter, hamster), [])
	assert_eq(solo_habits.try_join_attack(null, hamster), [])


func test_note_target_hit_improv_party_stuns_on_three_distinct_slots_in_window() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "corgi_wiggle"],
			[Board.Slot.FRONT_RIGHT, "sparrow_chorus"],
			[Board.Slot.BACK_LEFT, "fox_envy"],
			[Board.Slot.BACK_MIDDLE, "snake_extra"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_eq(habits.active_tier(Battle.Side.PLAYER, "lively"), 4)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var sparrow := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var fox := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	habits.note_target_hit(corgi, hamster, 5)
	habits.note_target_hit(sparrow, hamster, 5)
	assert_false(hamster.has_status("drowsy"), "2 个不同棋子还不够")
	# 窗口外（>3 拍）的旧记录被清掉
	habits.note_target_hit(corgi, hamster, 10)
	habits.note_target_hit(sparrow, hamster, 10)
	habits.note_target_hit(fox, hamster, 10)
	assert_true(hamster.has_status("drowsy"), "窗口内 3 个不同棋子 → 犯困")
	assert_eq(hamster._status_beats("drowsy"), 1)
	var ev := _last(_events, "habit", "improv_party")
	assert_eq(int(ev.get("side", -1)), Battle.Side.ENEMY)
	assert_eq(int(ev.get("source_side", -1)), Battle.Side.PLAYER)
	assert_true(
		habits._target_hits["%d:%d" % [Battle.Side.ENEMY, Board.Slot.FRONT_LEFT]].is_empty()
	)
	# null 早退
	habits.note_target_hit(null, hamster, 11)
	habits.note_target_hit(corgi, null, 11)


func test_habit_runtime_keeps_thin_delegates_and_moved_impls_gone() -> void:
	var battle := _battle([[Board.Slot.FRONT_LEFT, "otter_towel"]], [])
	var habits := battle._habits
	for name_kept in [
		"on_hit_resolved",
		"before_damage",
		"on_faint",
		"try_cheat_death",
		"on_unit_skipped",
		"_try_pass_buck",
		"try_join_attack",
		"_side_has_item",
		"note_target_hit",
	]:
		assert_true(habits.has_method(name_kept), "HabitRuntime.%s 保留薄委托" % name_kept)
	for pub in [
		"on_hit_resolved",
		"before_damage",
		"on_faint",
		"try_cheat_death",
		"on_unit_skipped",
		"try_pass_buck",
		"try_join_attack",
		"side_has_item",
		"note_target_hit",
	]:
		assert_true(_effects_has_method(pub), "HabitEffects.%s 为迁出实现" % pub)
	assert_eq(HabitRuntime.LAY_FLAT_SKIP_REASONS, HabitEffects.LAY_FLAT_SKIP_REASONS, "常量别名同源")
	var runtime_path := ProjectSettings.globalize_path("res://sim/habit_runtime.gd")
	var src := FileAccess.get_file_as_string(runtime_path)
	assert_ne(src, "", "读到 sim/habit_runtime.gd 源码")
	assert_true(
		src.split("\n").size() <= 520, "habit_runtime.gd 应 ≤520 行（现 %d）" % src.split("\n").size()
	)
	for gone in [
		"thick_skin_first_hits",
		"lay_flat_front_damage",
		"death_cheat_once",
		"improv_party",
		"pass_buck_on_hit",
		"bell_collar",
		"attacker_sneeze",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 habit_runtime.gd：%s" % gone)
	for delegate in [
		"HabitEffects.on_hit_resolved(self",
		"HabitEffects.before_damage(self",
		"HabitEffects.on_faint(self",
		"HabitEffects.try_cheat_death(self",
		"HabitEffects.on_unit_skipped(self",
		"HabitEffects.try_pass_buck(self",
		"HabitEffects.try_join_attack(self",
		"HabitEffects.side_has_item(self",
		"HabitEffects.note_target_hit(self",
	]:
		assert_true(src.contains(delegate), "habit_runtime.gd 应委托：%s" % delegate)
	var effects_path := ProjectSettings.globalize_path("res://sim/habit_effects.gd")
	var effects_src := FileAccess.get_file_as_string(effects_path)
	assert_false(effects_src.contains("HabitRuntime"), "habit_effects.gd 不反向引用 HabitRuntime")
	assert_true(habits._target_hits.is_empty(), "记点字段仍在 host 上（setup 清空）")


func _effects_has_method(method_name: String) -> bool:
	var effects_script: Script = EFFECTS_SCRIPT
	for m in effects_script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false
