extends GutTest

## sim/habit_start_effects.gd（从 sim/habit_runtime.gd 迁出的开战 / 打哈欠 / 阵亡分零食效果块）
## 直测 + habit_runtime 薄委托 / 源码契约。规则与原实现逐字一致：事件字段不变、不碰 RNG、
## 不新开 public 入口。

const START_SCRIPT := preload("res://sim/habit_start_effects.gd")

var _events: Array = []
var _heals: Array = []


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _battle(player: Array, enemy: Array) -> Battle:
	## 只摆棋不 start()（start() 会跑一遍 on_battle_start，直测会重复结算）。
	var battle := Battle.new(_catalog())
	for entry in player:
		battle.place(Battle.Side.PLAYER, int(entry[0]), str(entry[1]))
	for entry in enemy:
		battle.place(Battle.Side.ENEMY, int(entry[0]), str(entry[1]))
	return battle


func _runtime(battle: Battle, with_heal: bool = false) -> HabitRuntime:
	## 独立 HabitRuntime：事件回调进 _events；with_heal 时 _heal_cb 走 _heals 记账（返回 amount）。
	_events = []
	_heals = []
	var habits := HabitRuntime.new()
	if with_heal:
		habits.setup(
			_catalog(),
			battle._lines,
			func(ev): _events.append(ev),
			Callable(),
			func(unit, amount, opts):
				_heals.append({"unit": unit, "amount": amount, "opts": opts})
				return amount,
		)
	else:
		habits.setup(
			_catalog(),
			battle._lines,
			func(ev): _events.append(ev),
			Callable(),
		)
	habits.recompute()
	return habits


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


func test_on_battle_start_grants_play_dead_to_playdead_habit_units() -> void:
	## 2 只装死专家（possum_flop + ostrich_cover）→ 开战给每只挂上「首次倒下翻肚皮」。
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "possum_flop"], [Board.Slot.FRONT_RIGHT, "ostrich_cover"]],
		[[Board.Slot.FRONT_LEFT, "corgi_wiggle"]]
	)
	var habits := _runtime(battle)
	habits.on_battle_start()
	var possum := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ostrich := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	assert_true(possum._habit_play_dead, "装死专家 1 获得习性装死")
	assert_true(ostrich._habit_play_dead, "装死专家 2 获得习性装死")
	assert_false(battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)._habit_play_dead)
	assert_eq(_count(_events, "habit", "grant_play_dead"), 2)
	var first := _last(_events, "habit", "grant_play_dead")
	assert_eq(int(first.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(first.get("slot", -1)), Board.Slot.FRONT_RIGHT)
	assert_eq(str(first.get("unit_id", "")), "ostrich_cover")


func test_on_battle_start_nap_tier4_blanket_and_stretch() -> void:
	## 4 只午睡俱乐部 → 全队 +1 护盾 + nap_blanket 状态，并挂「下次攻击 +1」伸懒腰。
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "snore_cotton"],
			[Board.Slot.FRONT_RIGHT, "owl_tilt"],
			[Board.Slot.BACK_LEFT, "capybara_drift"],
			[Board.Slot.BACK_MIDDLE, "mole_blur"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	habits.on_battle_start()
	for slot in [
		Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE
	]:
		var unit := battle.get_combatant(Battle.Side.PLAYER, slot)
		assert_eq(unit._shield_value(), 1, "slot %d +1 护盾" % slot)
		assert_true(unit.has_status("nap_blanket"), "slot %d nap_blanket" % slot)
		assert_eq(unit.consume_stretch_bonus(), 1, "slot %d 伸懒腰 +1 就绪" % slot)
	assert_eq(_count(_events, "habit", "team_nap_blanket"), 1)
	var ev := _last(_events, "habit", "team_nap_blanket")
	assert_eq(int(ev.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(ev.get("shield", -1)), 1)
	# 敌方只有 1 只贪吃鬼，不触发午睡毯
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(enemy._shield_value(), 0)
	assert_false(enemy.has_status("nap_blanket"))


func test_on_battle_start_steal_snack_picks_highest_slot_glutton() -> void:
	## 3 只贪吃鬼 → 开战最高格那只先偷吃回 1 血（无 heal_cb 走 Combatant.heal）。
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "hamster_cheek"],
			[Board.Slot.FRONT_RIGHT, "pig_fortune"],
			[Board.Slot.BACK_LEFT, "raccoon_balance"],
		],
		[[Board.Slot.FRONT_LEFT, "corgi_wiggle"]]
	)
	var raccoon := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	raccoon.hp = raccoon.max_hp - 2
	hamster.hp = 1
	var habits := _runtime(battle)
	habits.on_battle_start()
	assert_eq(raccoon.hp, raccoon.max_hp - 1, "最高格贪吃鬼回 1 血")
	assert_eq(hamster.hp, 1, "低格贪吃鬼不回血")
	assert_eq(_count(_events, "habit", "steal_snack_at_start"), 1)
	var ev := _last(_events, "habit", "steal_snack_at_start")
	assert_eq(int(ev.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(ev.get("slot", -1)), Board.Slot.BACK_LEFT)
	assert_eq(int(ev.get("amount", -1)), 1)
	assert_eq(str(ev.get("unit_id", "")), "raccoon_balance")


func test_on_battle_start_steal_snack_uses_heal_cb_when_valid() -> void:
	## 有 _heal_cb 时走回调（opts source=habit / silent=true），事件 amount 取回调返回值。
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "hamster_cheek"],
			[Board.Slot.FRONT_RIGHT, "pig_fortune"],
			[Board.Slot.BACK_LEFT, "raccoon_balance"],
		],
		[[Board.Slot.FRONT_LEFT, "corgi_wiggle"]]
	)
	var raccoon := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	raccoon.hp = 2
	var habits := _runtime(battle, true)
	habits.on_battle_start()
	assert_eq(_heals.size(), 1, "偷吃走 _heal_cb 一次")
	assert_eq(_heals[0]["unit"], raccoon)
	assert_eq(int(_heals[0]["amount"]), 1)
	assert_eq(str(_heals[0]["opts"].get("source", "")), "habit")
	assert_true(bool(_heals[0]["opts"].get("silent", false)))
	assert_eq(raccoon.hp, 2, "回调负责回血，本块不再直接改 hp")
	var ev := _last(_events, "habit", "steal_snack_at_start")
	assert_eq(int(ev.get("amount", -1)), 1)
	assert_eq(str(ev.get("unit_id", "")), "raccoon_balance")


func test_on_battle_start_shake_dry_spray_wets_enemy_front_only() -> void:
	## 3 只湿漉漉 → 开场抖水：只喷对面两只前排（湿 2 拍 + 犯困 1 拍），后排不受影响。
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "beaver_grind"],
			[Board.Slot.FRONT_RIGHT, "otter_towel"],
			[Board.Slot.BACK_LEFT, "frog_raincoat"],
		],
		[
			[Board.Slot.FRONT_LEFT, "hamster_cheek"],
			[Board.Slot.FRONT_RIGHT, "corgi_wiggle"],
			[Board.Slot.BACK_LEFT, "pig_fortune"],
		]
	)
	var habits := _runtime(battle)
	habits.on_battle_start()
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit := battle.get_combatant(Battle.Side.ENEMY, slot)
		assert_true(unit.has_status("wet"), "敌前排 %d 湿" % slot)
		assert_eq(unit._status_beats("wet"), 2)
		assert_eq(unit._status_beats("drowsy"), 1)
	var back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	assert_false(back.has_status("wet"), "敌后排不被喷")
	assert_false(back.has_status("drowsy"))
	assert_true(habits._is_shake_dry_done(Battle.Side.PLAYER))
	assert_false(habits._is_shake_dry_done(Battle.Side.ENEMY), "对面没凑出抖水")
	assert_eq(_count(_events, "habit", "shake_dry_spray"), 2)
	var ev := _last(_events, "habit", "shake_dry_spray")
	assert_eq(int(ev.get("side", -1)), Battle.Side.ENEMY)
	assert_eq(int(ev.get("slot", -1)), Board.Slot.FRONT_RIGHT)
	assert_eq(int(ev.get("source_side", -1)), Battle.Side.PLAYER)


func test_nap_yawn_preferred_target_and_deep_sleep_beats() -> void:
	## 4 只午睡（含 yawn_deep_sleep）：前排左行动后打哈欠，优先打对面左路相邻，
	## 犯困 2 拍（1 + extra_beats 1），双方都记 just_yawned。
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "snore_cotton"],
			[Board.Slot.FRONT_RIGHT, "owl_tilt"],
			[Board.Slot.BACK_LEFT, "capybara_drift"],
			[Board.Slot.BACK_MIDDLE, "mole_blur"],
		],
		[[Board.Slot.BACK_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var target := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	habits._nap_yawn(actor)
	assert_eq(target._status_beats("drowsy"), 2, "午睡 4 档哈欠多困 1 拍")
	assert_true(target._has_just_yawned())
	assert_true(actor._has_just_yawned())
	assert_eq(_count(_events, "habit", "yawn_after_action"), 1)
	var ev := _last(_events, "habit", "yawn_after_action")
	assert_eq(int(ev.get("side", -1)), Battle.Side.ENEMY)
	assert_eq(int(ev.get("slot", -1)), Board.Slot.BACK_LEFT)
	assert_eq(int(ev.get("source_side", -1)), Battle.Side.PLAYER)
	assert_eq(int(ev.get("source_slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(int(ev.get("beats", -1)), 2)
	assert_eq(str(ev.get("status", "")), "drowsy")


func test_select_enemy_adjacent_preference_untargetable_and_fallback() -> void:
	## 邻格目标：按站位偏好顺序取第一个存活可选敌人；不可选跳过；偏好全空回退全格扫。
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "corgi_wiggle"]],
		[
			[Board.Slot.FRONT_LEFT, "hamster_cheek"],
			[Board.Slot.FRONT_RIGHT, "pig_fortune"],
			[Board.Slot.BACK_LEFT, "raccoon_balance"],
		]
	)
	var habits := _runtime(battle)
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var front_left := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var front_right := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	assert_eq(habits._select_enemy_adjacent(actor), front_left, "左路优先对面左前")
	front_left.apply_status("blend", 1)
	assert_eq(habits._select_enemy_adjacent(actor), front_right, "左前不可选跳过取右前")
	actor.slot = Board.Slot.BACK_RIGHT
	assert_eq(habits._select_enemy_adjacent(actor), front_right, "右路优先对面右前")
	actor.slot = Board.Slot.BACK_MIDDLE
	assert_eq(habits._select_enemy_adjacent(actor), front_right, "中格优先前排")
	habits._lines[Battle.Side.ENEMY][Board.Slot.FRONT_RIGHT] = null
	habits._lines[Battle.Side.ENEMY][Board.Slot.FRONT_LEFT] = null
	var back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	assert_eq(habits._select_enemy_adjacent(actor), back, "前排全空回退全格扫到后排")
	habits._lines[Battle.Side.ENEMY][Board.Slot.BACK_LEFT] = null
	assert_eq(habits._select_enemy_adjacent(actor), null, "无敌人返回 null")


func test_share_treat_on_faint_heals_lowest_with_heal_cb() -> void:
	## 2 只贪吃鬼阵亡触发：走 _heal_cb 给最残血友军回 1 血（本块不发 heal 事件，由回调发）。
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"], [Board.Slot.FRONT_RIGHT, "pig_fortune"]], []
	)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var pig := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	hamster.hp = 1
	pig.hp = pig.max_hp
	var habits := _runtime(battle, true)
	habits._share_treat_on_faint(Battle.Side.PLAYER)
	assert_eq(_heals.size(), 1)
	assert_eq(_heals[0]["unit"], hamster, "最残血友军被奶")
	assert_eq(int(_heals[0]["amount"]), 1)
	assert_eq(str(_heals[0]["opts"].get("source", "")), "habit")
	assert_eq(str(_heals[0]["opts"].get("skill_id", "x")), "")
	assert_eq(int(_heals[0]["opts"].get("source_side", -1)), Battle.Side.PLAYER)
	assert_eq(int(_heals[0]["opts"].get("source_slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(_count(_events, "heal"), 0, "有 heal_cb 时本块不另发 heal 事件")
	assert_eq(_count(_events, "habit", "share_treat_on_faint"), 1)
	var ev := _last(_events, "habit", "share_treat_on_faint")
	assert_eq(int(ev.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(ev.get("slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(int(ev.get("amount", -1)), 1)
	assert_eq(int(ev.get("source_slot", -1)), Board.Slot.FRONT_LEFT)


func test_share_treat_on_faint_fallback_heal_and_event() -> void:
	## 无 heal_cb：直接 Combatant.heal 并自己补发 heal 事件（字段与原实现逐字一致）。
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"], [Board.Slot.FRONT_RIGHT, "pig_fortune"]], []
	)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	hamster.hp = 1
	var habits := _runtime(battle)
	habits._share_treat_on_faint(Battle.Side.PLAYER)
	assert_eq(hamster.hp, 2, "直接回 1 血")
	assert_eq(_count(_events, "heal"), 1)
	var heal_ev := _last(_events, "heal")
	assert_eq(str(heal_ev.get("type", "")), "heal")
	assert_eq(int(heal_ev.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(heal_ev.get("slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(int(heal_ev.get("amount", -1)), 1)
	assert_eq(int(heal_ev.get("source_side", -1)), Battle.Side.PLAYER)
	assert_eq(int(heal_ev.get("source_slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(str(heal_ev.get("source", "")), "habit")
	assert_eq(str(heal_ev.get("skill_id", "x")), "")
	assert_eq(_count(_events, "habit", "share_treat_on_faint"), 1)


func test_share_treat_on_faint_no_glutton_noop() -> void:
	## 侧上没有贪吃鬼（或空侧）：早退，不治疗不发事件。
	## （档位门控在 HabitEffects.on_faint 里，本块只管按贪吃鬼找目标。）
	var battle := _battle([[Board.Slot.FRONT_LEFT, "corgi_wiggle"]], [])
	var habits := _runtime(battle)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	corgi.hp = 1
	habits._share_treat_on_faint(Battle.Side.PLAYER)
	assert_eq(corgi.hp, 1)
	assert_eq(_events.size(), 0)
	habits._share_treat_on_faint(Battle.Side.ENEMY)
	assert_eq(_events.size(), 0, "空侧安全早退")


func test_habit_runtime_keeps_thin_delegates_and_moved_impls_gone() -> void:
	## 契约：9 个同名薄委托留在 HabitRuntime、迁出实现在 HabitStartEffects（全 static），
	## habit_runtime.gd ≤340 行、不留迁出函数体、不反向引用（helper 不含 HabitRuntime）。
	var battle := _battle([[Board.Slot.FRONT_LEFT, "otter_towel"]], [])
	var habits := battle._habits
	for name_kept in [
		"on_battle_start",
		"_grant_play_dead",
		"_team_nap_blanket",
		"_mark_stretch",
		"_steal_snack",
		"_shake_dry_spray",
		"_nap_yawn",
		"_select_enemy_adjacent",
		"_share_treat_on_faint",
	]:
		assert_true(habits.has_method(name_kept), "HabitRuntime.%s 保留薄委托" % name_kept)
	for pub in [
		"on_battle_start",
		"grant_play_dead",
		"team_nap_blanket",
		"mark_stretch",
		"steal_snack",
		"shake_dry_spray",
		"nap_yawn",
		"select_enemy_adjacent",
		"share_treat_on_faint",
	]:
		assert_true(_start_has_method(pub), "HabitStartEffects.%s 为迁出实现" % pub)
	var runtime_path := ProjectSettings.globalize_path("res://sim/habit_runtime.gd")
	var src := FileAccess.get_file_as_string(runtime_path)
	assert_ne(src, "", "读到 sim/habit_runtime.gd 源码")
	assert_true(
		src.split("\n").size() <= 340, "habit_runtime.gd 应 ≤340 行（现 %d）" % src.split("\n").size()
	)
	for gone in [
		"unit._enable_habit_play_dead()",
		"unit._add_shield(shield)",
		"unit._mark_stretch_ready()",
		"best.heal(amount)",
		'apply_status("wet", wet_beats)',
		"target._mark_just_yawned()",
		"for slot in preferred:",
		"glutton = unit",
		"_shake_dry_done[side] = true",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 habit_runtime.gd：%s" % gone)
	for delegate in [
		"HabitStartEffects.on_battle_start(self)",
		"HabitStartEffects.grant_play_dead(self, side)",
		"HabitStartEffects.team_nap_blanket(self, side)",
		"HabitStartEffects.mark_stretch(self, side)",
		"HabitStartEffects.steal_snack(self, side)",
		"HabitStartEffects.shake_dry_spray(self, side)",
		"HabitStartEffects.nap_yawn(self, actor)",
		"HabitStartEffects.select_enemy_adjacent(self, actor)",
		"HabitStartEffects.share_treat_on_faint(self, side)",
	]:
		assert_true(src.contains(delegate), "habit_runtime.gd 应委托：%s" % delegate)
	var start_path := ProjectSettings.globalize_path("res://sim/habit_start_effects.gd")
	var start_src := FileAccess.get_file_as_string(start_path)
	assert_false(start_src.contains("HabitRuntime"), "habit_start_effects.gd 不反向引用 HabitRuntime")
	assert_true(start_src.contains("static func on_battle_start(host)"), "全 static + 动态 host")
	assert_true(habits._shake_dry_done.size() == 2, "抖水记账字段仍在 host 上")


func _start_has_method(method_name: String) -> bool:
	var start_script: Script = START_SCRIPT
	for m in start_script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false
