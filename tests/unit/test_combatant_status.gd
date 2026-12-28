extends GutTest

## sim/combatant_status.gd（CombatantStatus：状态 / 装死块，从 sim/combatant_states.gd 迁出）直测契约：
## 薄委托 / 源码契约（全 static、不反向引用 Combatant / CombatantStates、行数锁）/
## apply_status（免疫事件·拍数取大·beats<=0 守门）/ clear·consume 消费顺序 /
## 装死进出·延长·tick·复活·守门·强醒（清躺平）/ helper 直调与 Combatant 薄委托同源 /
## 拆分前后行为逐字节探针基线。

const COMBATANT_SRC := "res://sim/combatant.gd"
const STATES_SRC := "res://sim/combatant_states.gd"
const STATUS_SRC := "res://sim/combatant_status.gd"
const PROBE_SHA := "18be2507b72b7529e38dd408a4c8ee2e8862ac0e318dcd23f2449bb1e6782739"
const MOVED := [
	"has_status",
	"_status_beats",
	"apply_status",
	"clear_status",
	"consume_status_for_action",
	"tick_play_dead",
	"_extend_play_dead",
	"can_trigger_play_dead",
	"_enable_habit_play_dead",
	"enter_play_dead",
	"_force_wake",
]


func _unit(skill: Dictionary = {}, events: Array = []) -> Combatant:
	var c := Combatant.new()
	var skill_def: Dictionary = skill
	if skill_def.is_empty():
		skill_def = {"id": "test_skill", "trigger": "passive", "effects": []}
	c.setup({"id": "otter_towel", "atk": 2, "hp": 5, "habits": []}, 0, 0, skill_def)
	c._emit_cb = func(ev: Dictionary) -> void: events.append(ev)
	return c


func _snap(c: Combatant) -> Dictionary:
	return {
		"statuses": c._statuses.duplicate(true),
		"play_dead": c._play_dead,
		"play_dead_used": c._play_dead_used,
		"play_dead_beats": c._play_dead_beats,
		"revive_hp": c._revive_hp,
		"habit_play_dead": c._habit_play_dead,
		"hp": c.hp,
		"lay_damage_reduce": c._lay_damage_reduce,
	}


func test_thin_delegates_and_source_contract() -> void:
	var status_src := FileAccess.get_file_as_string(STATUS_SRC)
	var states_src := FileAccess.get_file_as_string(STATES_SRC)
	assert_true(status_src.contains("class_name CombatantStatus"))
	for fn in MOVED:
		assert_true(
			status_src.contains("static func %s(" % fn), "CombatantStatus 缺少 static func %s" % fn
		)
		assert_true(
			states_src.contains("CombatantStatus.%s(host" % fn),
			"combatant_states.gd 缺少 %s 的薄委托" % fn
		)
	for gone in [
		"if host._immune_statuses.has(status):",
		"host._statuses[status] = max(",
		"if host._play_dead_beats > 0:",
		"host._play_dead_used = true",
		"host._revive_hp = maxi(1, p_revive_hp)",
	]:
		assert_false(states_src.contains(gone), "迁出实现不应留在 combatant_states.gd：%s" % gone)
	for kept in [
		"static func _enter_hide(",
		"static func _enter_bath(",
		"static func _enter_slipper(",
		"static func mark_fainted(",
		"static func reset_battle_state(",
		"static func reset_immunities(",
		"static func is_untargetable(",
		"static func can_act(",
		"static func has_fool_immunity(",
		"static func _mark_squeezed(",
	]:
		assert_true(states_src.contains(kept), "CombatantStates 应保留 %s" % kept)
	var lines := states_src.split("\n")
	assert_lte(lines.size(), 225, "sim/combatant_states.gd ≤225 行（实际 %d）" % lines.size())
	var status_lines := status_src.split("\n")
	assert_lte(
		status_lines.size(), 130, "sim/combatant_status.gd ≤130 行（实际 %d）" % status_lines.size()
	)
	for raw in status_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("CombatantStates"), "helper 不反向引用 CombatantStates：%s" % code)
		assert_false(code.contains("Combatant."), "helper 不反向引用 Combatant：%s" % code)
		assert_false(code.contains(": Combatant"), "helper 不写 Combatant 类型标注：%s" % code)
		if code.begins_with("func "):
			assert_true(false, "helper 只允许 static func：%s" % code)
	var combatant_src := FileAccess.get_file_as_string(COMBATANT_SRC)
	for fn in MOVED:
		assert_true(
			combatant_src.contains("CombatantStates.%s(self" % fn),
			"combatant.gd 保留 CombatantStates.%s 薄委托" % fn
		)


func test_apply_status_beats_immune_and_events() -> void:
	var events: Array = []
	var c := _unit({}, events)
	assert_false(c.has_status("drowsy"), "初始无状态")
	c.apply_status("drowsy", 2)
	assert_true(c.has_status("drowsy"))
	assert_eq(c._status_beats("drowsy"), 2)
	c.apply_status("drowsy", 1)
	assert_eq(c._status_beats("drowsy"), 2, "同状态取较大拍数不缩短")
	c.apply_status("drowsy", 0)
	assert_eq(c._status_beats("drowsy"), 2, "beats<=0 不写入")
	assert_eq(events.size(), 0, "正常写入不发事件")
	c.clear_status("drowsy")
	assert_false(c.has_status("drowsy"), "clear_status 直接清")
	assert_eq(c._status_beats("drowsy"), 0)
	# 免疫：不写状态表、发 status_immune
	var immune_events: Array = []
	var im := _unit({}, immune_events)
	im._immune_statuses.append("drowsy")
	im.apply_status("drowsy", 3)
	im.apply_status("hesitate", 1)
	assert_false(im.has_status("drowsy"), "免疫状态不写入状态表")
	assert_true(im.has_status("hesitate"), "非免疫名单照常写入")
	assert_eq(immune_events.size(), 1, "免疫只发一条 status_immune")
	var ev: Dictionary = immune_events[0]
	assert_eq(str(ev.get("type", "")), "status_immune")
	assert_eq(str(ev.get("status", "")), "drowsy")
	assert_eq(int(ev.get("side", -1)), 0)
	assert_eq(int(ev.get("slot", -1)), 0)
	assert_eq(str(ev.get("unit_id", "")), "otter_towel")


func test_consume_status_for_action_order_and_decrement() -> void:
	var c := _unit()
	c.apply_status("drowsy", 2)
	c.apply_status("hesitate", 1)
	assert_eq(c.consume_status_for_action(), "hesitate", "先 hesitate 后 drowsy")
	assert_false(c.has_status("hesitate"), "1 拍消费即清")
	assert_eq(c.consume_status_for_action(), "drowsy")
	assert_eq(c._status_beats("drowsy"), 1, "drowsy 只减 1 拍未清")
	assert_eq(c.consume_status_for_action(), "drowsy")
	assert_false(c.has_status("drowsy"), "耗尽后清除")
	assert_eq(c.consume_status_for_action(), "", "无状态可行动")
	# 跳过原因优先级
	c.enter_play_dead(1, 2)
	assert_eq(c.consume_status_for_action(), "play_dead", "装死优先")
	c._force_wake(0)
	c._enter_hide(1)
	assert_eq(c.consume_status_for_action(), "hide")
	c._tick_hide()
	c._enter_slipper(1)
	assert_eq(c.consume_status_for_action(), "slipper")
	c._tick_slipper()
	c._enter_bath(0, false)
	assert_eq(c.consume_status_for_action(), "bath")
	c._mark_bath_skipped()
	assert_eq(c.consume_status_for_action(), "", "洗澡已跳过则不再挡行动")
	c._end_bath()


func test_play_dead_gates_enter_extend_tick_revive_force_wake() -> void:
	var passive := _unit()
	assert_false(passive.can_trigger_play_dead(), "无 on_lethal 技能不可触发")
	passive._enable_habit_play_dead()
	assert_true(passive.can_trigger_play_dead(), "习性装死可触发")
	var on_lethal := _unit({"id": "s", "trigger": "on_lethal", "effects": []})
	assert_true(on_lethal.can_trigger_play_dead(), "on_lethal 技能可触发")
	assert_false(on_lethal.tick_play_dead(), "未装死 tick 返回 false")
	on_lethal.enter_play_dead(2, 3)
	assert_true(on_lethal.is_play_dead())
	assert_eq(on_lethal.hp, 0)
	assert_false(on_lethal.can_trigger_play_dead(), "已用过的本场不再触发")
	on_lethal._extend_play_dead(1)
	assert_false(on_lethal.tick_play_dead(), "剩余 2 拍")
	assert_false(on_lethal.tick_play_dead(), "剩余 1 拍")
	assert_true(on_lethal.tick_play_dead(), "拍数耗尽爬起返回 true")
	assert_false(on_lethal.is_play_dead())
	assert_eq(on_lethal.hp, 3, "复活血量取 revive_hp")
	on_lethal.enter_play_dead(3, 2)
	on_lethal._force_wake()
	assert_false(on_lethal.is_play_dead())
	assert_eq(on_lethal.hp, 2, "强醒未给血则回 revive_hp")
	on_lethal.enter_play_dead(1, 2)
	on_lethal._force_wake(4)
	assert_eq(on_lethal.hp, 4, "强醒给了血用给定值")
	on_lethal.enter_play_dead(1, 2)
	on_lethal.apply_status("wuwei_lay", 3)
	on_lethal._lay_damage_reduce = 2
	on_lethal.enter_play_dead(1, 2)
	assert_false(on_lethal.has_status("wuwei_lay"), "进装死清躺平状态")
	assert_eq(on_lethal._lay_damage_reduce, 0)
	assert_eq(on_lethal._revive_hp, 2, "re-enter 刷新 revive_hp")
	assert_eq(on_lethal._play_dead_beats, 1, "min 1 拍")
	on_lethal._extend_play_dead(0)
	assert_eq(on_lethal._play_dead_beats, 1, "extra<=0 不延长")


func test_helper_direct_calls_match_delegates() -> void:
	var a := _unit()
	var b := _unit()
	a.apply_status("drowsy", 2)
	CombatantStatus.apply_status(b, "drowsy", 2)
	assert_true(CombatantStatus.has_status(b, "drowsy"))
	assert_eq(CombatantStatus._status_beats(b, "drowsy"), a._status_beats("drowsy"))
	assert_eq(CombatantStatus.consume_status_for_action(b), a.consume_status_for_action())
	a.enter_play_dead(2, 3)
	CombatantStatus.enter_play_dead(b, 2, 3)
	assert_eq(b._play_dead, a._play_dead)
	assert_eq(b.hp, a.hp)
	a._extend_play_dead(1)
	CombatantStatus._extend_play_dead(b, 1)
	assert_eq(b._play_dead_beats, a._play_dead_beats)
	assert_eq(CombatantStatus.tick_play_dead(b), a.tick_play_dead())
	assert_eq(b.hp, a.hp)
	a._force_wake(5)
	CombatantStatus._force_wake(b, 5)
	assert_eq(b.hp, a.hp)
	assert_eq(CombatantStatus.can_trigger_play_dead(b), a.can_trigger_play_dead())
	var fresh := _unit()
	assert_false(CombatantStatus.can_trigger_play_dead(fresh), "无 on_lethal 不可触发")
	CombatantStatus._enable_habit_play_dead(fresh)
	assert_true(CombatantStatus.can_trigger_play_dead(fresh), "习性装死可触发")
	assert_false(CombatantStatus.can_trigger_play_dead(b), "已用过的本场不再触发")
	CombatantStatus.clear_status(b, "drowsy")
	assert_false(CombatantStatus.has_status(b, "drowsy"))


func test_probe_parity_baseline() -> void:
	var snaps: Array = []
	var events: Array = []
	var c1 := _unit({}, events)
	c1.apply_status("drowsy", 2)
	c1.apply_status("drowsy", 1)
	c1.apply_status("drowsy", 0)
	c1.apply_status("hesitate", 1)
	snaps.append(_snap(c1))
	snaps.append({"consume1": c1.consume_status_for_action(), "beats": c1._status_beats("drowsy")})
	snaps.append({"consume2": c1.consume_status_for_action(), "beats": c1._status_beats("drowsy")})
	snaps.append({"consume3": c1.consume_status_for_action(), "beats": c1._status_beats("drowsy")})
	c1.apply_status("towel_cover", 3)
	c1.clear_status("towel_cover")
	snaps.append(
		{"has_towel": c1.has_status("towel_cover"), "has_status_hes": c1.has_status("hesitate")}
	)
	var c2 := _unit({}, events)
	c2._immune_statuses.append("drowsy")
	c2.apply_status("drowsy", 3)
	c2.apply_status("hesitate", 1)
	snaps.append(_snap(c2))
	var p0 := _unit({}, events)
	var gate0: bool = p0.can_trigger_play_dead()
	p0._enable_habit_play_dead()
	var gate1: bool = p0.can_trigger_play_dead()
	var pl := _unit({"id": "s", "trigger": "on_lethal", "effects": []}, events)
	var gate2: bool = pl.can_trigger_play_dead()
	var tick0: bool = pl.tick_play_dead()
	pl.enter_play_dead(2, 3)
	var gate3: bool = pl.can_trigger_play_dead()
	var snap_enter: Dictionary = _snap(pl)
	pl._extend_play_dead(1)
	var tick1: bool = pl.tick_play_dead()
	var tick2: bool = pl.tick_play_dead()
	var tick3: bool = pl.tick_play_dead()
	(
		snaps
		. append(
			{
				"gate0": gate0,
				"gate1": gate1,
				"gate2": gate2,
				"tick0": tick0,
				"gate3": gate3,
				"snap_enter": snap_enter,
				"tick1": tick1,
				"tick2": tick2,
				"tick3": tick3,
				"after": _snap(pl),
			}
		)
	)
	pl.enter_play_dead(3, 2)
	pl._force_wake()
	snaps.append({"fw_default": _snap(pl)})
	pl.enter_play_dead(1, 2)
	pl._force_wake(4)
	snaps.append({"fw_given": _snap(pl)})
	pl.enter_play_dead(1, 2)
	pl.apply_status("wuwei_lay", 3)
	pl._lay_damage_reduce = 2
	pl.enter_play_dead(1, 2)
	snaps.append({"after_lay_clear": _snap(pl)})
	snaps.append({"events": events})
	var out: String = JSON.stringify(snaps)
	assert_eq(out.sha256_text(), PROBE_SHA, "拆分前后行为探针逐字节一致")
