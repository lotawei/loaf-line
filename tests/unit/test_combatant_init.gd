extends GutTest

## CombatantInit（setup / has_habit 块）拆分契约：
## 薄委托 + 源码契约 + 24 只 × 3 星 setup 全字段/免疫表基线 + 星级夹取 + 状态复位。

const COMBATANT_SRC := "res://sim/combatant.gd"
const HELPER_SRC := "res://sim/combatant_init.gd"
const UNIT_DIR := "res://data/units"
const SKILL_DIR := "res://data/skills"
const ROSTER_PATH := "res://data/roster/pool_24.json"
const PROBE_SHA := "cbe50a96bcd3c0b58beea14b8c0e3ed1f903dffe7ff1965f02fbdd4282aec0aa"


func _catalog() -> UnitCatalog:
	var cat := UnitCatalog.new()
	cat.load_all()
	return cat


func _setup_for(cat: UnitCatalog, unit_id: String, star: int) -> Combatant:
	var def := cat.get_unit(unit_id)
	var skill_id := str(def.get("skill_id", ""))
	var skill_def := cat.get_skill_for_star(skill_id, star) if cat.has_skill(skill_id) else {}
	var c := Combatant.new()
	c.setup(def, 0, 0, skill_def)
	return c


func _fields(c: Combatant) -> Dictionary:
	return {
		"unit_id": c.unit_id,
		"side": c.side,
		"slot": c.slot,
		"star": c.star,
		"atk": c.atk,
		"max_hp": c.max_hp,
		"hp": c.hp,
		"skill_id": c.skill_id,
		"skill": c.skill,
		"habits": c.habits,
		"karma_debt": c.karma_debt,
		"karma_fired": c.karma_fired,
		"fortune_parity": c.fortune_parity,
		"dodge_counter": c.dodge_counter,
		"whiff_counter": c.whiff_counter,
		"enlighten_used": c.enlighten_used,
		"hoard_actions": c.hoard_actions,
		"still_skips": c.still_skips,
		"attack_bonus": c._attack_bonus,
		"statuses": c._statuses,
		"shield": c._shield,
		"shield_gained": c._shield_gained,
		"immune": c._immune_statuses,
		"stretch_ready": c._stretch_ready,
		"acted": c._acted,
		"play_dead": c._play_dead,
		"fainted": c._fainted,
		"hidden": c._hidden,
		"bathing": c._bathing,
		"slipper": c._slipper,
		"hanging": c._hanging,
		"charged": c._charged,
		"last_attacker_side": c._last_attacker_side,
		"last_attacker_slot": c._last_attacker_slot,
		"bandage_first_skill": c._bandage_first_skill,
		"piece_uid": c._piece_uid,
		"item_id": c._item_id,
		"temp_damage_reduce": c._temp_damage_reduce,
		"thick_skin_used": c._thick_skin_used,
		"pass_buck_last_beat": c._pass_buck_last_beat,
		"cheat_death_used": c._cheat_death_used,
		"lay_flat_shield_used": c._lay_flat_shield_used,
		"lay_flat_front_used": c._lay_flat_front_used,
		"blend_orig_atk": c._blend_orig_atk,
		"blend_skip_tick": c._blend_skip_tick,
		"envy_beats": c._envy_beats,
		"envy_beats_total": c._envy_beats_total,
		"envy_pct": c._envy_pct,
		"envy_hesitate_on_tick": c._envy_hesitate_on_tick,
		"envy_hesitate_ticks": c._envy_hesitate_ticks,
		"envy_hesitate_beats": c._envy_hesitate_beats,
		"fool_cursor": c._fool_cursor,
		"fool_last_target_slot": c._fool_last_target_slot,
		"lay_damage_reduce": c._lay_damage_reduce,
	}


func test_thin_delegates_and_source_contract() -> void:
	var combatant_src := FileAccess.get_file_as_string(COMBATANT_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(
		helper_src.contains("class_name CombatantInit"), "helper 应有 class_name CombatantInit"
	)
	for fn in ["setup", "has_habit"]:
		assert_true(
			helper_src.contains("static func %s(" % fn), "CombatantInit 缺少 static func %s" % fn
		)
		assert_true(
			combatant_src.contains("CombatantInit.%s(self" % fn), "combatant.gd 缺少 %s 的薄委托" % fn
		)
	for gone in [
		"star = clampi(int(skill_def.get",
		"skill = skill_def.duplicate(true)",
		"habits.append(str(h))",
		"CombatantStates.reset_battle_state(self)\n\tCombatantResources.reset_battle_state(self)",
		"return habits.has(habit_id)",
	]:
		assert_false(combatant_src.contains(gone), "迁出实现不应留在 combatant.gd：%s" % gone)
	var lines := combatant_src.split("\n")
	assert_lte(lines.size(), 345, "sim/combatant.gd 行数红线 ≤345（实际 %d）" % lines.size())
	var helper_lines := helper_src.split("\n")
	assert_lte(helper_lines.size(), 90, "sim/combatant_init.gd ≤90 行（实际 %d）" % helper_lines.size())
	for raw in helper_lines:
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("Combatant."), "helper 代码不反向引用 Combatant：%s" % code)
		assert_false(code.contains(": Combatant"), "helper 不写 Combatant 类型标注：%s" % code)


func test_setup_fields_probe_matches_baseline() -> void:
	var cat := _catalog()
	var ids: Array = []
	for id in RosterCatalog.pool_ids("pool_24"):
		ids.append(str(id))
	ids.sort()
	assert_eq(ids.size(), 24, "24 只池内棋子")
	var parts: Array = []
	for unit_id in ids:
		for star in [1, 2, 3]:
			var c := _setup_for(cat, unit_id, star)
			parts.append([unit_id, star, _fields(c)])
	var blob := JSON.stringify(parts)
	assert_eq(blob.sha256_text(), PROBE_SHA, "24 只 × 3 星 setup 全字段/免疫表基线")


func test_setup_clamps_star_and_prefers_skill_def_star() -> void:
	var cat := _catalog()
	var def := cat.get_unit("otter_towel")
	var skill_id := str(def.get("skill_id", ""))
	var low := Combatant.new()
	low.setup(def, 1, 2, {"id": skill_id, "star": 0, "trigger": "passive", "effects": []})
	assert_eq(low.star, 1, "star 0 夹到 1")
	assert_eq(low.side, 1)
	assert_eq(low.slot, 2)
	var high := Combatant.new()
	high.setup(def, 0, 0, {"id": skill_id, "star": 9, "trigger": "passive", "effects": []})
	assert_eq(high.star, 3, "star 9 夹到 3")
	var from_def := Combatant.new()
	from_def.setup({"id": "x", "atk": 1, "hp": 2, "star": 2}, 0, 0, {})
	assert_eq(from_def.star, 2, "skill_def 无 star 时读 def.star")
	assert_eq(from_def.atk, 1)
	assert_eq(from_def.max_hp, 2)
	assert_eq(from_def.hp, 2, "hp 初始化为 max_hp")


func test_setup_copies_skill_and_habits_and_has_habit() -> void:
	var skill_def := {"id": "s", "star": 1, "trigger": "passive", "effects": [{"type": "a"}]}
	var def := {"id": "u1", "atk": 3, "hp": 4, "skill_id": "s", "habits": ["glutton", 7]}
	var c := Combatant.new()
	c.setup(def, 0, 0, skill_def)
	assert_eq(c.habits, ["glutton", "7"], "habits 转字符串数组")
	assert_true(c.has_habit("glutton"))
	assert_true(c.has_habit("7"))
	assert_false(c.has_habit("nope"))
	skill_def["effects"].append({"type": "b"})
	assert_eq(c.skill.get("effects", []).size(), 1, "skill 深拷贝，外部修改不影响")
	assert_eq(c.unit_id, "u1")
	assert_eq(c.skill_id, "s")


func test_setup_resets_previous_state() -> void:
	var cat := _catalog()
	var c := _setup_for(cat, "otter_towel", 2)
	c.apply_status("drowsy", 3)
	c._add_shield(4)
	c.set_meta_uid(77)
	c.set_item_id("warm_pad")
	c.enable_bandage_first_skill()
	c.hp = 1
	c.mark_fainted()
	c.hoard_actions = 5
	c.karma_debt = 9
	c._set_hanging(true)
	c._set_charged(true)
	c._set_last_attacker(1, 3)
	c.set_temp_damage_reduce(2)
	c.setup(cat.get_unit("otter_towel"), 0, 4, cat.get_skill_for_star("wet_towel", 1))
	assert_eq(c._statuses.size(), 0, "状态清空")
	assert_eq(c._shield_value(), 0, "护盾清零")
	assert_eq(c.shield_gained(), 0, "护盾累计清零")
	assert_eq(c.meta_uid(), 0, "piece_uid 归零")
	assert_eq(c.item_id(), "", "item_id 清空")
	assert_false(c.has_bandage_first_skill(), "创可贴标记清空")
	assert_false(c.is_fainted(), "阵亡标记清空")
	assert_eq(c.hp, c.max_hp, "hp 回满")
	assert_eq(c.hoard_actions, 0, "哲学计数清空")
	assert_eq(c.karma_debt, 0)
	assert_eq(c._is_hanging(), false)
	assert_eq(c._is_charged(), false)
	assert_eq(c.last_attacker_cell(), Vector2i(-1, -1))
	assert_eq(c._temp_damage_reduce, 0)
	assert_eq(c.slot, 4)
