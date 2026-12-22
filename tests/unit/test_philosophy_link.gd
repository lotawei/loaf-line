extends GutTest

## sim/philosophy_link.gd（从 sim/philosophy_runtime.gd 迁出的端水大师链接块 + 治疗平摊）直测 +
## philosophy_runtime 薄委托契约。规则与原实现一致：取己方存活 hp 最高/最低成 1 对链接、双向记录、
## 3★ open_shield 双方开场护盾与 split_round_up 两半向上取整、活死/装死/隐藏校验断链、
## 每场重置账本/链接/上阵数；不改 RNG。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _passive_skill() -> Dictionary:
	return {"id": "", "name": "测试被动", "trigger": "passive", "effects": []}


func _battle(entries: Array) -> Battle:
	var battle := Battle.new(_catalog())
	for e in entries:
		battle.place_with_skill(int(e[0]), int(e[1]), str(e[2]), -1, _passive_skill())
	return battle


func _link_battle() -> Battle:
	## 我方三只：浣熊 10 血（最高）、水獭 6 血、仓鼠 4 血（最低）；敌方 1 只木桩。
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "raccoon_balance"],
			[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel"],
			[Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "hamster_cheek"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton"],
		]
	)
	var raccoon := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	for unit in [raccoon, otter, hamster]:
		unit.max_hp = 20
	raccoon.hp = 10
	otter.hp = 6
	hamster.hp = 4
	enemy.max_hp = 40
	enemy.hp = 40
	enemy.atk = 0
	battle.start()
	return battle


func _has_event(events: Array, type_name: String, key: String = "", value: Variant = null) -> bool:
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		if key != "" and ev.get(key) != value:
			continue
		return true
	return false


func _count_event_where(events: Array, type_name: String, key: String, value: Variant) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) == type_name and ev.get(key) == value:
			n += 1
	return n


func test_effect_link_water_links_highest_and_lowest_once() -> void:
	var battle := _link_battle()
	var host: RefCounted = battle._skills._philosophy
	var raccoon := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var effect := {"type": "link_water"}
	PhilosophyLink.effect_link_water(host, raccoon, effect)
	var key_high := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_LEFT]
	var key_low := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.BACK_RIGHT]
	assert_eq(int(battle._links[key_high]), Board.Slot.BACK_RIGHT, "最高血链接最低血")
	assert_eq(int(battle._links[key_low]), Board.Slot.FRONT_LEFT, "双向记录")
	assert_eq(battle._link_side, Battle.Side.PLAYER)
	assert_eq(battle._link_a, Board.Slot.FRONT_LEFT)
	assert_eq(battle._link_b, Board.Slot.BACK_RIGHT)
	assert_false(battle._link_round_up, "1★ 默认两半 floor")
	assert_true(_has_event(battle.events(), "link"), "发 link 事件")
	# 每场仅 1 对：再触发不覆盖、不发第二个 link
	PhilosophyLink.effect_link_water(host, raccoon, effect)
	assert_eq(battle._links.size(), 2, "每场仅 1 对链接")
	assert_eq(_count_event_where(battle.events(), "link", "type", "link"), 1)
	# 全员同血 → 不链接
	var same := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "raccoon_balance"],
			[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton"],
		]
	)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT]:
		var unit := same.get_combatant(Battle.Side.PLAYER, slot)
		unit.max_hp = 10
		unit.hp = 10
	same.start()
	var same_raccoon := same.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	PhilosophyLink.effect_link_water(same._skills._philosophy, same_raccoon, effect)
	assert_true(same._links.is_empty(), "全员同血不链接")
	# 仅 1 只存活 → 不链接
	var solo := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "raccoon_balance"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton"],
		]
	)
	solo.start()
	var solo_raccoon := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	PhilosophyLink.effect_link_water(solo._skills._philosophy, solo_raccoon, effect)
	assert_true(solo._links.is_empty(), "仅 1 只存活不链接")


func test_create_link_star3_open_shield_and_heal_split_round_up() -> void:
	var battle := _link_battle()
	var host: RefCounted = battle._skills._philosophy
	var raccoon := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	PhilosophyLink.create_link(
		host,
		Battle.Side.PLAYER,
		Board.Slot.FRONT_LEFT,
		Board.Slot.BACK_RIGHT,
		{"open_shield": 1, "split_round_up": true}
	)
	assert_true(battle._link_round_up, "3★ split_round_up 落 Battle")
	assert_eq(raccoon._shield_value(), 1, "3★ 主目标开场 +1 护盾")
	assert_eq(hamster._shield_value(), 1, "3★ 伙伴开场 +1 护盾")
	var gains := _count_event_where(battle.events(), "shield_gain", "source", "link_water")
	assert_eq(gains, 2, "两次 shield_gain(source=link_water)")
	raccoon._absorb_with_shield(raccoon._shield_value())
	hamster._absorb_with_shield(hamster._shield_value())
	# split_round_up：治疗 5 → 主 ceil 3 / 伙伴也 ceil 3
	raccoon.hp = 5
	hamster.hp = 2
	battle._heal_unit(raccoon, 5, {"source": "test"})
	assert_eq(raccoon.hp, 8, "向上取整：主目标 ceil(5/2)=3")
	assert_eq(hamster.hp, 5, "向上取整：伙伴 ceil(5/2)=3")
	# 默认 1★：主 ceil / 伙伴 floor，且奇数 1 不打伙伴
	var plain := _link_battle()
	var p_raccoon := plain.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var p_hamster := plain.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	PhilosophyLink.create_link(
		plain._skills._philosophy,
		Battle.Side.PLAYER,
		Board.Slot.FRONT_LEFT,
		Board.Slot.BACK_RIGHT,
		{}
	)
	assert_eq(p_raccoon._shield_value(), 0, "1★ 无开场护盾")
	p_raccoon.hp = 5
	p_hamster.hp = 2
	plain._heal_unit(p_raccoon, 5, {"source": "test"})
	assert_eq(p_raccoon.hp, 8, "默认：主 ceil(5/2)=3")
	assert_eq(p_hamster.hp, 4, "默认：伙伴 floor(5/2)=2")
	p_raccoon.hp = 5
	p_hamster.hp = 2
	plain._heal_unit(p_raccoon, 1, {"source": "test"})
	assert_eq(p_raccoon.hp, 6, "治疗 1：主 1")
	assert_eq(p_hamster.hp, 2, "治疗 1：伙伴 0 不涨血")
	# no_relink 防递归：全额给主目标不平摊
	p_raccoon.hp = 5
	p_hamster.hp = 2
	plain._heal_unit(p_raccoon, 4, {"source": "test"}, true)
	assert_eq(p_raccoon.hp, 9, "no_relink 全额 4")
	assert_eq(p_hamster.hp, 2, "no_relink 不再分给伙伴")


func test_validate_break_and_partner_cleanup_events() -> void:
	var battle := _link_battle()
	var host: RefCounted = battle._skills._philosophy
	var raccoon := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	PhilosophyLink.create_link(
		host, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, {}
	)
	assert_eq(PhilosophyLink.link_partner(host, raccoon), hamster, "活伙伴可查")
	assert_eq(
		PhilosophyLink.link_partner(
			host, battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
		),
		null,
		"无链接槽位返 null"
	)
	# 装死 → validate_link 断链并带 reason
	hamster.enter_play_dead(1, 1)
	PhilosophyLink.validate_link(host)
	assert_true(battle._links.is_empty(), "装死 → 链接解除")
	assert_eq(battle._link_side, -1)
	assert_eq(battle._link_a, -1)
	assert_eq(battle._link_b, -1)
	assert_false(battle._link_round_up)
	assert_true(
		_has_event(battle.events(), "link_broken", "reason", "play_dead"), "reason=play_dead"
	)
	assert_eq(PhilosophyLink.link_partner(host, raccoon), null, "断链后无伙伴")
	# 阵亡 → reason=faint；直接 break_link 事件字段
	var faint := _link_battle()
	var f_raccoon := faint.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var f_hamster := faint.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	PhilosophyLink.create_link(
		faint._skills._philosophy,
		Battle.Side.PLAYER,
		Board.Slot.FRONT_LEFT,
		Board.Slot.BACK_RIGHT,
		{}
	)
	f_hamster.hp = 0
	PhilosophyLink.validate_link(faint._skills._philosophy)
	assert_true(faint._links.is_empty(), "阵亡 → 断链")
	var broken_event: Dictionary = {}
	for ev in faint.events():
		if str(ev.get("type", "")) == "link_broken":
			broken_event = ev
			break
	assert_eq(int(broken_event.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(broken_event.get("slot_a", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(int(broken_event.get("slot_b", -1)), Board.Slot.BACK_RIGHT)
	assert_eq(str(broken_event.get("reason", "")), "faint")
	# 直接 break_link（unavailable）清空并记事件
	var manual := _link_battle()
	var m_raccoon := manual.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	PhilosophyLink.create_link(
		manual._skills._philosophy,
		Battle.Side.PLAYER,
		Board.Slot.FRONT_LEFT,
		Board.Slot.BACK_RIGHT,
		{}
	)
	PhilosophyLink.break_link(manual._skills._philosophy, "unavailable")
	assert_true(manual._links.is_empty())
	assert_true(_has_event(manual.events(), "link_broken", "reason", "unavailable"))
	assert_eq(PhilosophyLink.link_partner(manual._skills._philosophy, m_raccoon), null)


func test_reset_battle_state_clears_ledger_links_and_counts_deployed() -> void:
	var battle := _link_battle()
	var host: RefCounted = battle._skills._philosophy
	battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT] = {"dealt": 5, "taken": 2}
	PhilosophyLink.create_link(
		host,
		Battle.Side.PLAYER,
		Board.Slot.FRONT_LEFT,
		Board.Slot.BACK_RIGHT,
		{"split_round_up": true}
	)
	PhilosophyLink.reset_battle_state(host)
	assert_eq(
		battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT], {"dealt": 0, "taken": 0}, "账本清零"
	)
	assert_true(battle._links.is_empty(), "链接清空")
	assert_eq(battle._link_side, -1)
	assert_eq(battle._link_a, -1)
	assert_eq(battle._link_b, -1)
	assert_false(battle._link_round_up)
	assert_eq(battle._deployed_counts[Battle.Side.PLAYER], 3, "我方上阵 3 只")
	assert_eq(battle._deployed_counts[Battle.Side.ENEMY], 1, "敌方上阵 1 只")
	# 薄委托：PhilosophyRuntime.heal_unit 走链接平摊
	var raccoon := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	PhilosophyLink.create_link(
		host, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, {}
	)
	raccoon.hp = 5
	battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT).hp = 2
	var healed: int = host.heal_unit(raccoon, 5, {"source": "delegate"})
	assert_eq(healed, 3, "heal_unit 薄委托返回主目标治疗量")
	assert_eq(raccoon.hp, 8)
	assert_eq(battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT).hp, 4)


func test_runtime_thin_delegates_and_source_contract() -> void:
	var battle := _link_battle()
	var host: RefCounted = battle._skills._philosophy
	for kept in ["_effect_link_water", "link_partner", "validate_link", "heal_unit"]:
		assert_true(host.has_method(kept), "PhilosophyRuntime.%s 保留薄委托" % kept)
	for moved in ["_create_link", "break_link", "_reset_battle_state", "_heal_single"]:
		assert_false(host.has_method(moved), "%s 已迁到 PhilosophyLink" % moved)
	var runtime_src := FileAccess.get_file_as_string("res://sim/philosophy_runtime.gd")
	assert_ne(runtime_src, "", "读到 sim/philosophy_runtime.gd 源码")
	var runtime_lines := runtime_src.strip_edges().split("\n").size()
	assert_true(runtime_lines <= 850, "philosophy_runtime.gd ≤850 行（实际 %d）" % runtime_lines)
	for delegate in [
		"PhilosophyLink.reset_battle_state(self)",
		"PhilosophyLink.effect_link_water(self, actor, effect)",
		"PhilosophyLink.link_partner(self, unit)",
		"PhilosophyLink.validate_link(self)",
		"PhilosophyLink.heal_unit(self, target, amount, meta, no_relink)",
	]:
		assert_true(runtime_src.contains(delegate), "runtime 应委托：%s" % delegate)
	for gone in [
		"_link_round_up = bool(effect.get(",
		'"link_broken"',
		"main_amount := (amount + 1) / 2",
		"func _create_link",
		"func break_link",
		"func _reset_battle_state",
		"func _heal_single",
	]:
		assert_false(runtime_src.contains(gone), "迁出实现不应留在 runtime：%s" % gone)
	var link_src := FileAccess.get_file_as_string("res://sim/philosophy_link.gd")
	assert_true(link_src.contains("class_name PhilosophyLink"))
	assert_true(link_src.contains("const SIDE_PLAYER := 0"), "独立声明 SIDE 常量避免循环引用")
	for fn in [
		"static func effect_link_water(host",
		"static func create_link(",
		"static func reset_battle_state(host)",
		"static func link_partner(host",
		"static func validate_link(host)",
		"static func break_link(host",
		"static func heal_unit(",
	]:
		assert_true(link_src.contains(fn), "PhilosophyLink.%s 为迁出实现" % fn)
	for raw in link_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(
			code.contains("PhilosophyRuntime"), "helper 代码不反向引用 PhilosophyRuntime：%s" % code
		)
	assert_eq(PhilosophyLink.SIDE_PLAYER, Battle.Side.PLAYER)
	assert_eq(PhilosophyLink.SIDE_ENEMY, Battle.Side.ENEMY)
