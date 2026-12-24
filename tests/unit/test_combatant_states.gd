extends GutTest

## sim/combatant_states.gd（从 sim/combatant.gd 迁出的状态 / 装死 / 躲藏 / 洗澡 / 拖鞋块）直测
## + combatant.gd 薄委托契约：status 施加·拍数·清除·消费 / 大智若愚免疫 / 装死 tick·复活·守门·强醒 /
## hide / bath / slipper 进出与拍数 / mark_fainted 状态清空 / 薄委托与源码契约（≤470 行 + helper 不反向引用）。
## 行为与原 sim/combatant.gd 实现逐字一致。

const COMBATANT_SRC := "res://sim/combatant.gd"
const HELPER_SRC := "res://sim/combatant_states.gd"


func _unit(skill: Dictionary = {}) -> Combatant:
	var c := Combatant.new()
	var skill_def: Dictionary = skill
	if skill_def.is_empty():
		skill_def = {"id": "test_skill", "trigger": "passive", "effects": []}
	c.setup({"id": "otter_towel", "atk": 2, "hp": 5, "habits": []}, 0, 0, skill_def)
	return c


func test_status_apply_beats_clear_and_consume() -> void:
	var c := _unit()
	assert_false(c.has_status("drowsy"), "初始无状态")
	c.apply_status("drowsy", 2)
	assert_true(c.has_status("drowsy"))
	assert_eq(c._status_beats("drowsy"), 2)
	c.apply_status("drowsy", 1)
	assert_eq(c._status_beats("drowsy"), 2, "同状态取较大拍数不缩短")
	c.apply_status("drowsy", 0)
	assert_eq(c._status_beats("drowsy"), 2, "beats<=0 不写入")
	c.apply_status("hesitate", 1)
	assert_eq(c.consume_status_for_action(), "hesitate", "先 hesitate 后 drowsy")
	assert_false(c.has_status("hesitate"), "1 拍消费即清")
	assert_eq(c.consume_status_for_action(), "drowsy")
	assert_eq(c._status_beats("drowsy"), 1, "drowsy 只减 1 拍未清")
	assert_eq(c.consume_status_for_action(), "drowsy")
	assert_false(c.has_status("drowsy"), "耗尽后清除")
	assert_eq(c.consume_status_for_action(), "", "无状态可行动")
	c.apply_status("towel_cover", 3)
	c.clear_status("towel_cover")
	assert_false(c.has_status("towel_cover"), "clear_status 直接清")


func test_fool_immunity_emits_and_blocks() -> void:
	var c := _unit()
	c._immune_statuses.append("drowsy")
	var events: Array = []
	c._emit_cb = func(ev: Dictionary) -> void: events.append(ev)
	c.apply_status("drowsy", 3)
	assert_false(c.has_status("drowsy"), "免疫状态不写入状态表")
	assert_eq(events.size(), 1, "发一条 status_immune")
	assert_eq(str(events[0].get("type", "")), "status_immune")
	assert_eq(str(events[0].get("status", "")), "drowsy")
	assert_eq(int(events[0].get("side", -1)), 0)
	assert_eq(int(events[0].get("slot", -1)), 0)
	assert_eq(str(events[0].get("unit_id", "")), "otter_towel")
	c.apply_status("hesitate", 1)
	assert_true(c.has_status("hesitate"), "非免疫名单照常写入")
	assert_eq(events.size(), 1, "正常写入不发事件")


func test_consume_status_for_action_skip_reasons() -> void:
	var c := _unit()
	c.enter_play_dead(1, 2)
	assert_eq(c.consume_status_for_action(), "play_dead", "装死优先")
	c._force_wake(0)
	assert_eq(c.consume_status_for_action(), "")
	c._enter_hide(1)
	assert_eq(c.consume_status_for_action(), "hide")
	c._tick_hide()
	assert_eq(c.consume_status_for_action(), "")
	c._enter_slipper(1)
	assert_eq(c.consume_status_for_action(), "slipper")
	c._tick_slipper()
	assert_eq(c.consume_status_for_action(), "")
	c._enter_bath(0, false)
	assert_eq(c.consume_status_for_action(), "bath")
	c._mark_bath_skipped()
	assert_eq(c.consume_status_for_action(), "", "洗澡已跳过则不再挡行动")
	c._end_bath()


func test_play_dead_tick_revive_gates_and_force_wake() -> void:
	var passive := _unit()
	assert_false(passive.can_trigger_play_dead(), "无 on_lethal 技能不可触发装死")
	passive._enable_habit_play_dead()
	assert_true(passive.can_trigger_play_dead(), "习性装死可触发")
	var on_lethal := _unit({"id": "s", "trigger": "on_lethal", "effects": []})
	assert_true(on_lethal.can_trigger_play_dead(), "on_lethal 技能可触发")
	assert_true(on_lethal.tick_play_dead() == false, "未装死 tick 返回 false")
	on_lethal.enter_play_dead(2, 3)
	assert_true(on_lethal.is_play_dead(), "进入装死")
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
	assert_false(on_lethal.is_play_dead(), "强制唤醒")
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


func test_hide_enter_pounces_and_tick() -> void:
	var c := _unit()
	assert_true(c.hide_pounces(), "默认躲藏扑出")
	c._enter_hide(2, false)
	assert_true(c._is_hidden())
	assert_false(c.hide_pounces(), "旧纸箱只躲不扑")
	assert_false(c._tick_hide(), "剩余 1 拍")
	assert_true(c._tick_hide(), "耗尽现身返回 true")
	assert_false(c._is_hidden())
	assert_false(c._tick_hide(), "未隐藏 tick 返回 false")
	c._enter_hide(0)
	assert_eq(c._hidden_beats, 1, "最小 1 拍")
	assert_true(c.hide_pounces())


func test_bath_and_slipper_blocks() -> void:
	var c := _unit()
	assert_true(c._can_enter_slipper(), "初始可穿拖鞋")
	c._enter_bath(2, true)
	assert_true(c._is_bathing())
	assert_true(c._does_bath_spill())
	assert_eq(c._damage_reduce(), 2, "洗澡减伤点数生效")
	c._end_bath()
	assert_false(c._is_bathing())
	assert_false(c._does_bath_spill())
	assert_eq(c._damage_reduce(), 0, "结束洗澡减伤归零")
	c._enter_slipper(2)
	assert_true(c._is_slipper())
	assert_false(c._can_enter_slipper(), "穿过一次后不可再穿")
	assert_true(c.has_status("slipper"), "拖鞋状态写入状态表")
	c._tick_slipper()
	assert_false(c._is_slipper())
	assert_false(c.has_status("slipper"))
	assert_false(c._can_enter_slipper(), "已用标记保留")


func test_mark_fainted_resets_state() -> void:
	var c := _unit()
	c.enter_play_dead(2, 3)
	c._enter_hide(2)
	c._enter_bath(1, true)
	c._enter_slipper(2)
	c.apply_status("drowsy", 2)
	c._add_shield(3)
	c._envy_beats = 3
	c._envy_pct = 0.2
	c._lay_damage_reduce = 1
	c._blend_skip_tick = true
	c.mark_fainted()
	assert_true(c.is_fainted())
	assert_eq(c.hp, 0)
	assert_false(c.is_play_dead())
	assert_false(c._is_hidden())
	assert_false(c._is_bathing())
	assert_false(c._is_slipper())
	assert_false(c.has_status("drowsy"))
	assert_eq(c._shield_value(), 0)
	assert_eq(c._envy_beats, 0)
	assert_almost_eq(c._envy_pct, 0.0, 0.0001)
	assert_eq(c._envy_hesitate_on_tick, 2)
	assert_eq(c._envy_hesitate_beats, 1)
	assert_eq(c._lay_damage_reduce, 0)
	assert_false(c._blend_skip_tick)
	assert_false(c.is_alive(), "阵亡后不存活")


func test_thin_delegates_and_source_contract() -> void:
	var combatant_src := FileAccess.get_file_as_string(COMBATANT_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name CombatantStates"))
	for fn in [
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
		"_enter_hide",
		"hide_pounces",
		"_tick_hide",
		"_enter_bath",
		"_mark_bath_skipped",
		"_end_bath",
		"_does_bath_spill",
		"_enter_slipper",
		"_can_enter_slipper",
		"_tick_slipper",
		"mark_fainted",
	]:
		assert_true(
			helper_src.contains("static func %s(" % fn), "CombatantStates 缺少 static func %s" % fn
		)
		assert_true(
			combatant_src.contains("CombatantStates.%s(self" % fn), "combatant.gd 缺少 %s 的薄委托" % fn
		)
	for gone in [
		"if _immune_statuses.has(status):",
		"_statuses[status] = max(",
		"if _play_dead_beats > 0:",
		"_hide_pounce = pounce",
		"_bath_damage_reduce = maxi(0, p_reduce)",
		"_envy_hesitate_beats = 1\n\t_lay_damage_reduce = 0\n\t_blend_skip_tick = false",
	]:
		assert_false(combatant_src.contains(gone), "迁出实现不应留在 combatant.gd：%s" % gone)
	var lines := combatant_src.split("\n")
	assert_lte(lines.size(), 471, "sim/combatant.gd 行数红线 ≤470（实际 %d）" % lines.size())
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("Combatant."), "helper 代码不反向引用 Combatant：%s" % code)
		assert_false(code.contains(": Combatant"), "helper 不写 Combatant 类型标注：%s" % code)
