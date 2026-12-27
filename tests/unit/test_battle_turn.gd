extends GutTest

## sim/battle_turn.gd（从 sim/battle.gd 迁出的回合解析块）直测 + battle 薄委托契约：
## resolve_actor_turn（正常出手、_current_actor 清理、委托与 helper 事件一致）/
## resolve_play_dead_turn（装死跳过 + 复活事件）/ resolve_skip_turn（隐藏 hide_pounces 门控、
## drowsy 消耗）/ skip 事件与统计 / tick_envy_curse（DoT、犹豫 tick、到期清除、死亡清算）/
## tick_turn_end_statuses（blend 跳拍与恢复 atk、enlighten 到期结算）。行为与原私有实现逐字一致。

const BATTLE_SRC := "res://sim/battle.gd"
const HELPER_SRC := "res://sim/battle_turn.gd"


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


func test_resolve_actor_turn_normal_action() -> void:
	var battle := _battle_1v1()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	actor.atk = 3
	enemy.max_hp = 20
	enemy.hp = 20
	var before := battle.events().size()
	battle._resolve_actor_turn(actor)
	var events := battle.events_since(before)
	assert_true(
		_has_event(events, "basic_attack", {"damage": 3, "side": Battle.Side.PLAYER}), "被动棋子正常出手走普攻"
	)
	assert_eq(enemy.hp, 17, "普攻 3 伤落到敌方前排")
	assert_null(battle._current_actor, "行动结算后清空 _current_actor")
	assert_true(battle._turn_attack, "攻击行动标记保留到下一拍开始")
	# 薄委托与 helper 直调事件逐字段一致
	var b2 := _battle_1v1()
	var a2 := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e2 := b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	a2.atk = 3
	e2.max_hp = 20
	e2.hp = 20
	var before2 := b2.events().size()
	b2._resolve_actor_turn_inner(a2)
	var via_delegate := b2.events_since(before2)
	var b3 := _battle_1v1()
	var a3 := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e3 := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	a3.atk = 3
	e3.max_hp = 20
	e3.hp = 20
	var before3 := b3.events().size()
	BattleTurn.resolve_actor_turn_inner(b3, a3)
	var via_helper := b3.events_since(before3)
	assert_eq(via_delegate, via_helper, "薄委托与 BattleTurn.resolve_actor_turn_inner 事件一致")


func test_resolve_play_dead_turn_skips_then_revives() -> void:
	var battle := _battle_1v1()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	actor.enter_play_dead(1, 4)
	var before := battle.events().size()
	battle._resolve_actor_turn(actor)
	var events := battle.events_since(before)
	assert_true(
		_has_event(
			events, "skip", {"reason": "play_dead", "unit_id": actor.unit_id, "slot": actor.slot}
		),
		"装死拍走 skip(play_dead)"
	)
	assert_true(
		_has_event(events, "revive", {"side": Battle.Side.PLAYER, "hp": 4}), "装死拍耗尽发 revive 事件带复活血"
	)
	assert_true(actor.is_alive(), "复活后回到可行动")
	assert_eq(actor.hp, 4, "复活血 = revive_hp")
	assert_false(_has_event(events, "basic_attack"), "装死拍不普攻")


func test_skip_and_resolve_skip_turn_paths() -> void:
	# 旧纸箱式隐藏：只躲不扑（hide_pounces=false）→ 无 pounce 事件
	var battle := _battle_1v1()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	actor._enter_hide(1, false)
	var before := battle.events().size()
	assert_true(battle._resolve_skip_turn(actor), "隐藏拍算跳过行动")
	var events := battle.events_since(before)
	assert_true(_has_event(events, "skip", {"reason": "hide"}))
	assert_false(_has_event(events, "pounce"), "旧纸箱只躲不扑")
	assert_false(actor._is_hidden(), "1 拍隐藏已结束")
	# 技能躲藏：耗尽现身即扑击
	var b2 := _battle_1v1()
	var a2 := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	a2._enter_hide(1, true)
	var before2 := b2.events().size()
	assert_true(b2._resolve_skip_turn(a2))
	var ev2 := b2.events_since(before2)
	assert_true(_has_event(ev2, "skip", {"reason": "hide"}))
	assert_true(
		_has_event(ev2, "pounce", {"side": Battle.Side.PLAYER, "slot": Board.Slot.FRONT_LEFT}),
		"hide_pounces=true 时现身即扑击"
	)
	# drowsy：消费 1 拍并跳过
	var b3 := _battle_1v1()
	var a3 := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	a3.apply_status("drowsy", 1)
	var before3 := b3.events().size()
	assert_true(b3._resolve_skip_turn(a3))
	assert_true(_has_event(b3.events_since(before3), "skip", {"reason": "drowsy"}))
	assert_false(a3.has_status("drowsy"), "drowsy 1 拍被消费掉")
	# _skip 直调：skip 事件 + 统计 skips +1
	var b4 := _battle_1v1()
	var a4 := b4.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var before4 := b4.events().size()
	b4._skip(a4, "test_reason")
	assert_true(_has_event(b4.events_since(before4), "skip", {"reason": "test_reason"}))
	assert_eq(
		int(b4.combatant_stats(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).get("skips", 0)),
		1,
		"skip 事件计入 skips"
	)


func test_tick_envy_curse_dot_and_hesitate() -> void:
	var battle := _battle_1v1()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	actor.max_hp = 10
	actor.hp = 10
	actor._envy_beats = 3
	actor._envy_beats_total = 3
	actor._envy_pct = 0.2
	actor._envy_hesitate_ticks = []
	actor._envy_hesitate_on_tick = 2
	actor._envy_hesitate_beats = 1
	# 第 1 次目标行动：掉 2 血，不犹豫
	var before := battle.events().size()
	battle._resolve_actor_turn_inner(actor)
	var ev1 := battle.events_since(before)
	assert_eq(actor.hp, 8, "第 1 拍掉 max(1, floor(10*0.2))=2")
	assert_eq(actor._envy_beats, 2, "剩余目标行动次数 -1")
	assert_eq(_count_events(ev1, "status_applied", {"source": "envy_curse"}), 0, "第 1 拍不犹豫")
	# 第 2 次目标行动：掉血 + 施加 hesitate（本拍被犹豫跳过，不再普攻）
	var before2 := battle.events().size()
	BattleTurn.tick_envy_curse(battle, actor)
	var ev2 := battle.events_since(before2)
	assert_eq(actor.hp, 6)
	assert_true(
		_has_event(
			ev2, "status_applied", {"status": "hesitate", "source": "envy_curse", "beats": 1}
		),
		"第 2 拍施加 1 拍犹豫"
	)
	# 第 3 次目标行动：掉血后诅咒到期清除
	var before3 := battle.events().size()
	BattleTurn.tick_envy_curse(battle, actor)
	var ev3 := battle.events_since(before3)
	assert_eq(actor.hp, 4)
	assert_eq(actor._envy_beats, 0)
	assert_true(_has_event(ev3, "status_cleared", {"status": "envy_curse"}), "末次掉落清诅咒")
	assert_false(actor.has_status("envy_curse"))
	assert_false(_has_event(ev3, "status_applied", {"source": "envy_curse"}), "第 3 拍不犹豫")
	# 多人犹豫 tick 序号表
	actor._envy_hesitate_ticks = [1, 3]
	assert_true(BattleTurn.envy_hesitate_on(actor, 1))
	assert_false(BattleTurn.envy_hesitate_on(actor, 2))
	assert_true(BattleTurn.envy_hesitate_on(actor, 3))
	# 掉血致死：清诅咒并早退（不发犹豫）
	var b2 := _battle_1v1()
	var a2 := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	a2.max_hp = 10
	a2.hp = 10
	a2._envy_beats = 2
	a2._envy_beats_total = 2
	a2._envy_pct = 1.0
	a2._envy_hesitate_ticks = []
	a2._envy_hesitate_on_tick = 1
	var before4 := b2.events().size()
	BattleTurn.tick_envy_curse(b2, a2)
	var ev4 := b2.events_since(before4)
	assert_eq(a2.hp, 0, "100% DoT 直接扣空")
	assert_false(a2.is_alive())
	assert_eq(a2._envy_beats, 0, "死亡即清剩余拍数")
	assert_false(a2.has_status("envy_curse"), "死亡即清诅咒")
	assert_eq(_count_events(ev4, "status_applied", {"source": "envy_curse"}), 0, "死亡不施加犹豫")


func test_tick_turn_end_statuses_blend_and_enlighten() -> void:
	var battle := _battle_1v1()
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	actor.atk = 3
	actor._blend_orig_atk = 5
	actor.apply_status("blend", 2)
	actor._blend_skip_tick = true
	# 施放拍本身不 tick
	BattleTurn.tick_turn_end_statuses(battle, actor)
	assert_eq(actor._status_beats("blend"), 2, "施放拍 skip tick 不扣 blend 拍数")
	assert_false(actor._blend_skip_tick, "skip 标记被消费")
	# 第 1 拍扣到 1
	BattleTurn.tick_turn_end_statuses(battle, actor)
	assert_eq(actor._status_beats("blend"), 1, "blend 2 → 1")
	# 第 2 拍到 0 → 清除并恢复原 atk + blend_end 事件
	var before := battle.events().size()
	BattleTurn.tick_turn_end_statuses(battle, actor)
	var events := battle.events_since(before)
	assert_false(actor.has_status("blend"), "blend 到期清除")
	assert_eq(actor.atk, 5, "恢复施放前 atk")
	assert_true(
		_has_event(events, "blend_end", {"side": Battle.Side.PLAYER, "atk": 5}),
		"blend_end 事件带恢复后的 atk"
	)
	# enlighten 1 拍到期：status_cleared(source=enlighten) + 敌方前排掉 1 真伤 + 自回 1 血
	actor.max_hp = 20
	actor.hp = 10
	enemy.max_hp = 20
	enemy.hp = 20
	actor.apply_status("enlighten", 1)
	var before2 := battle.events().size()
	BattleTurn.tick_turn_end_statuses(battle, actor)
	var ev2 := battle.events_since(before2)
	assert_false(actor.has_status("enlighten"), "enlighten 到期清除")
	assert_true(
		_has_event(ev2, "status_cleared", {"status": "enlighten", "source": "enlighten"}),
		"enlighten 到期事件"
	)
	assert_eq(enemy.hp, 19, "悟道结算敌方前排 1 点真伤")
	assert_eq(actor.hp, 11, "悟道自回 1 血")
	BattleTurn.tick_turn_end_statuses(battle, null)
	assert_eq(actor.hp, 11, "null 行动者早退不崩、不动状态")


func test_delegates_and_source_contract() -> void:
	var battle_src := FileAccess.get_file_as_string(BATTLE_SRC)
	for delegate in [
		"BattleTurn.resolve_actor_turn(self, actor)",
		"BattleTurn.resolve_actor_turn_inner(self, actor)",
		"BattleTurn.resolve_play_dead_turn(self, actor)",
		"return BattleTurn.resolve_skip_turn(self, actor)",
		"BattleTurn.skip(self, actor, reason)",
	]:
		assert_true(battle_src.contains(delegate), "battle 应薄委托：%s" % delegate)
	assert_true(battle_src.contains("return BattleLoop.step(self)"), "step 仍薄委托 BattleLoop.step")
	assert_true(
		FileAccess.get_file_as_string("res://sim/battle_loop.gd").contains(
			"host._resolve_actor_turn(actor)"
		),
		"step 仍调 _resolve_actor_turn（已随 step 迁入 BattleLoop）"
	)
	for gone in [
		"var faints_before := _faint_serial",
		"if actor._is_slipper():",
		'if actor.has_status("wuwei_lay"):',
		"actor._envy_beats_total - actor._envy_beats + 1",
		"func _envy_hesitate_on",
		"func _tick_envy_curse",
	]:
		assert_false(battle_src.contains(gone), "迁出实现不应留在 battle.gd：%s" % gone)
	var lines := battle_src.split("\n")
	assert_lte(lines.size(), 600, "sim/battle.gd 行数红线 ≤600（实际 %d）" % lines.size())
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name BattleTurn"))
	for fn in [
		"static func resolve_actor_turn(",
		"static func resolve_actor_turn_inner(",
		"static func resolve_play_dead_turn(",
		"static func resolve_skip_turn(",
		"static func skip(",
		"static func tick_envy_curse(",
		"static func envy_hesitate_on(",
		"static func apply_envy_hesitate(",
		"static func tick_turn_end_statuses(",
	]:
		assert_true(helper_src.contains(fn), "BattleTurn 缺少 %s" % fn)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("Battle."), "helper 代码不反向引用 Battle：%s" % code)
		assert_false(code.contains(": Battle"), "helper 不写 Battle 类型标注：%s" % code)
