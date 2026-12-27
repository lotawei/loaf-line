extends GutTest

## sim/skill_cast.gd（从 sim/skill_runtime.gd 迁出的主动施法 / 效果分派块）直测 +
## SkillRuntime 9 个同名薄委托契约：on_battle_start / perform_as_action /
## can_cast_priority_skill / perform_priority_skill / after_basic_attack / on_revive /
## try_pounce / _run_effect_list / _apply_effect。行为与拆分前逐字一致，不改 view/data。

const RUNTIME_SRC := "res://sim/skill_runtime.gd"
const HELPER_SRC := "res://sim/skill_cast.gd"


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


func test_thin_delegates_and_source_contract() -> void:
	var runtime_src := FileAccess.get_file_as_string(RUNTIME_SRC)
	var runtime_lines := runtime_src.split("\n")
	var runtime_count := runtime_lines.size()
	if runtime_count > 0 and runtime_lines[runtime_count - 1] == "":
		runtime_count -= 1
	assert_true(runtime_count <= 320, "skill_runtime.gd ≤320 行（实际 %d）" % runtime_count)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	var helper_lines := helper_src.split("\n")
	var helper_count := helper_lines.size()
	if helper_count > 0 and helper_lines[helper_count - 1] == "":
		helper_count -= 1
	assert_true(helper_count <= 320, "skill_cast.gd ≤320 行（实际 %d）" % helper_count)
	for delegate in [
		"SkillCast.on_battle_start(self)",
		"SkillCast.perform_as_action(self, actor)",
		"return SkillCast.can_cast_priority_skill(self, actor)",
		"SkillCast.perform_priority_skill(self, actor)",
		"SkillCast.after_basic_attack(self, actor, target)",
		"SkillCast.on_revive(self, unit)",
		"SkillCast.try_pounce(self, actor)",
		"SkillCast.run_effect_list(self, actor, effects, context_target, is_action, only_when)",
		"return SkillCast.apply_effect(self, actor, effect, context_target)",
	]:
		assert_true(runtime_src.contains(delegate), "runtime 应薄委托：%s" % delegate)
	for gone in [
		'var interval := int(actor.skill.get("act_interval", 1))',
		"var damaged_enemy := false",
		'var etype := str(effect.get("type", ""))',
		'var target_key := "pounce_target"',
		'var effects: Array = unit.skill.get("revive_effects", [])',
	]:
		assert_false(runtime_src.contains(gone), "迁出实现不应留在 runtime：%s" % gone)
	assert_true(
		runtime_src.contains("const FIRST_ACTION_TRIGGERS := SkillCast.FIRST_ACTION_TRIGGERS")
	)
	assert_eq(SkillRuntime.FIRST_ACTION_TRIGGERS, SkillCast.FIRST_ACTION_TRIGGERS, "底层常量别名同源")
	assert_true(helper_src.contains("class_name SkillCast"))
	var static_count := 0
	for raw in helper_lines:
		var code := str(raw).strip_edges()
		if code.begins_with("static func "):
			static_count += 1
		elif code.begins_with("func "):
			assert_true(false, "helper 函数应全 static：%s" % code)
		if code.begins_with("#"):
			continue
		assert_false(code.contains("SkillRuntime"), "helper 代码不反向引用 SkillRuntime：%s" % code)
	assert_eq(static_count, 9, "helper 9 个 static 函数")
	for fn in [
		"static func on_battle_start(host",
		"static func perform_as_action(host",
		"static func can_cast_priority_skill(",
		"static func perform_priority_skill(host",
		"static func after_basic_attack(host",
		"static func on_revive(host",
		"static func try_pounce(host",
		"static func run_effect_list(",
		"static func apply_effect(",
	]:
		assert_true(helper_src.contains(fn), "SkillCast 缺少 %s" % fn)


func test_perform_as_action_charge_and_release_beats() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "sloth_mochi"]], [[Board.Slot.FRONT_LEFT, "otter_towel"]]
	)
	var skills: SkillRuntime = battle._skills
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(int(actor.skill.get("act_interval", 1)), 2, "慢工哈欠 act_interval=2")
	enemy.hp = enemy.max_hp
	var mark := battle.events().size()
	skills.perform_as_action(actor)
	var charged_events := battle.events_since(mark)
	assert_true(actor._is_charged(), "蓄力拍置 charged")
	assert_true(
		_has_event(
			charged_events,
			"skill",
			{
				"side": actor.side,
				"slot": actor.slot,
				"skill_id": actor.skill_id,
				"unit_id": actor.unit_id,
			}
		),
		"蓄力拍发 skill 事件（字段齐全）"
	)
	assert_true(enemy.has_status("drowsy"), "蓄力拍只跑 when=before 的哈欠")
	assert_eq(enemy._status_beats("drowsy"), 1)
	assert_eq(enemy.hp, enemy.max_hp, "蓄力拍不打出伤害")
	var mark2 := battle.events().size()
	skills.perform_as_action(actor)
	var release_events := battle.events_since(mark2)
	assert_false(actor._is_charged(), "释放拍清 charged")
	assert_true(_has_event(release_events, "skill", {"unit_id": actor.unit_id}), "释放拍发 skill")
	assert_eq(enemy.hp, enemy.max_hp - actor.atk, "释放拍打出 atk 伤害")
	# 再一轮回到蓄力拍
	skills.perform_as_action(actor)
	assert_true(actor._is_charged(), "循环回蓄力拍")


func test_can_cast_priority_skill_whitelist_and_three_branches() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "sparrow_chorus"], [Board.Slot.BACK_LEFT, "cat_box"]],
		[[Board.Slot.FRONT_LEFT, "otter_towel"]]
	)
	var skills: SkillRuntime = battle._skills
	var sparrow := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var cat_box := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_false(skills.can_cast_priority_skill(null), "null 不能首动放技能")
	var as_action_unit := sparrow
	var orig_skill: Dictionary = sparrow.skill
	as_action_unit.skill = {"id": "t_as_action", "trigger": "as_action", "effects": []}
	assert_false(skills.can_cast_priority_skill(as_action_unit), "as_action 不在白名单")
	as_action_unit.skill = {"id": "t_after", "trigger": "after_basic_attack", "effects": []}
	assert_true(skills.can_cast_priority_skill(as_action_unit), "after_basic_attack 在白名单")
	as_action_unit.skill = {"id": "t_start", "trigger": "on_battle_start", "effects": []}
	assert_true(skills.can_cast_priority_skill(as_action_unit), "on_battle_start 在白名单")
	as_action_unit.skill = {
		"id": "t_hurt", "trigger": "on_battle_start_or_ally_hurt", "effects": []
	}
	assert_true(skills.can_cast_priority_skill(as_action_unit), "on_battle_start_or_ally_hurt 在白名单")
	as_action_unit.skill = orig_skill
	# 分支 1：after_basic_attack → 先选攻击目标，effects 打在该目标上（sparrow_chorus miss_prone）
	var mark := battle.events().size()
	skills.perform_priority_skill(sparrow)
	assert_true(_has_event(battle.events_since(mark), "skill", {"unit_id": sparrow.unit_id}))
	assert_true(enemy.has_status("miss_prone"), "after_basic_attack 分支对选中目标挂 miss_prone")
	assert_eq(enemy.hp, enemy.max_hp, "首动放技能不打普攻")
	# 分支 2：on_battle_start → 无 context_target，钻纸箱（cat_box）
	enemy.clear_status("miss_prone")
	var mark2 := battle.events().size()
	skills.perform_priority_skill(cat_box)
	assert_true(_has_event(battle.events_since(mark2), "skill", {"unit_id": cat_box.unit_id}))
	assert_true(cat_box._hidden, "on_battle_start 分支跑 effects（hide_in_box）")
	assert_true(cat_box._squeezed, "邻格凑热闹队友（sparrow）把纸箱挤了")
	# 分支 3：其它 trigger → is_action=true 结算（puddle_stomp 的 damaged_enemy 路径）
	var duck_battle := _battle(
		[[Board.Slot.FRONT_LEFT, "duck_boots"]], [[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var duck := duck_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var panda := duck_battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	panda.hp = panda.max_hp
	var mark3 := duck_battle.events().size()
	duck_battle._skills.perform_priority_skill(duck)
	assert_true(_has_event(duck_battle.events_since(mark3), "skill", {"unit_id": duck.unit_id}))
	assert_eq(panda.hp, panda.max_hp - duck.atk, "其它分支按 is_action=true 结算 effects")
	assert_true(duck_battle._habits._cell_has_puddle(panda.side, panda.slot), "留水洼分支生效")


func test_on_battle_start_both_sides_start_effects_and_trigger() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "cat_box"], [Board.Slot.BACK_LEFT, "hedgehog_yarn"]],
		[[Board.Slot.FRONT_LEFT, "cat_box"]]
	)
	var events := battle.events()
	var player_cat := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy_cat := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var hedgehog := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_true(
		_has_event(events, "skill", {"side": player_cat.side, "unit_id": player_cat.unit_id}),
		"我方 on_battle_start 发 skill"
	)
	assert_true(
		_has_event(events, "skill", {"side": enemy_cat.side, "unit_id": enemy_cat.unit_id}),
		"敌方 on_battle_start 也走同一入口"
	)
	assert_true(player_cat._hidden, "我方钻纸箱生效")
	assert_true(enemy_cat._hidden, "敌方钻纸箱生效")
	var hedgehog_skill := false
	for ev in events:
		if str(ev.get("type", "")) == "skill" and ev.get("unit_id") == hedgehog.unit_id:
			hedgehog_skill = true
	assert_false(hedgehog_skill, "非 on_battle_start trigger 的 start_effects 不发 skill")
	assert_eq(battle._habits._token_max_size("yarn"), 1, "start_effects（spawn_yarn）双方/我方均跑")


func test_try_pounce_squeezed_and_on_revive() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "cat_box"], [Board.Slot.BACK_LEFT, "tanuki_teahouse"]],
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "shiba_sigh"]]
	)
	var skills: SkillRuntime = battle._skills
	var cat := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var tanuki := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var enemy_back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	enemy_back.hp = enemy_back.max_hp
	var mark := battle.events().size()
	skills.try_pounce(cat)
	var evs := battle.events_since(mark)
	assert_true(
		_has_event(
			evs,
			"pounce",
			{
				"side": cat.side,
				"slot": cat.slot,
				"unit_id": cat.unit_id,
				"target_side": enemy_back.side,
				"target_slot": enemy_back.slot,
			}
		),
		"扑击事件字段齐全（pounce_target=enemy_back）"
	)
	assert_eq(enemy_back.hp, enemy_back.max_hp - cat.atk, "扑击按 atk 打后排")
	# 挤压态：改打 squeeze_pounce_target=enemy_front 并走 _pounce_with_squeezers
	var enemy_front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy_front.hp = enemy_front.max_hp
	cat._mark_squeezed(1)
	var mark_sq := battle.events().size()
	skills.try_pounce(cat)
	var sq_evs := battle.events_since(mark_sq)
	assert_true(
		_has_event(
			sq_evs, "pounce", {"target_slot": enemy_front.slot, "target_side": enemy_front.side}
		),
		"挤压态扑击目标改 enemy_front"
	)
	assert_eq(enemy_front.hp, enemy_front.max_hp - cat.atk)
	assert_true(cat._squeezed, "挤压触发后仍标记 squeezed 供挤爆链")
	# on_revive：tanuki belly_burp revive_effects = damage_enemy_front + wet
	enemy_front.clear_status("wet")
	enemy_front.hp = enemy_front.max_hp
	var mark_rv := battle.events().size()
	skills.on_revive(tanuki)
	assert_true(
		_has_event(battle.events_since(mark_rv), "skill", {"unit_id": tanuki.unit_id}),
		"on_revive 发 skill"
	)
	assert_eq(enemy_front.hp, enemy_front.max_hp - tanuki.atk, "revive_effects 打前排")
	assert_true(enemy_front.has_status("wet"), "revive_effects apply_wet")
	assert_eq(enemy_front._status_beats("wet"), 2)
	skills.on_revive(null)
	var plain := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_true(plain != null)
	var otter_battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]], [[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var otter := otter_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var mark_no := otter_battle.events().size()
	otter_battle._skills.on_revive(otter)
	assert_eq(otter_battle.events_since(mark_no).size(), 0, "无 revive_effects 不发声")


func test_run_effect_list_filters_lively_join_and_apply_effect_branches() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "duck_boots"], [Board.Slot.FRONT_RIGHT, "corgi_wiggle"]],
		[[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var duck := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var panda := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	panda.hp = panda.max_hp
	# only_when 过滤：只跑 when=before 的效果
	var heavy_effects: Array = [
		{"type": "yawn", "target": "enemy_front_same_column", "beats": 1, "when": "before"},
		{"type": "damage_attack_target", "amount": 2},
	]
	var mark := battle.events().size()
	skills._run_effect_list(duck, heavy_effects, null, true, "before")
	assert_true(panda.has_status("drowsy"), "only_when=before 只跑带 before 的效果")
	assert_eq(panda.hp, panda.max_hp, "only_when 过滤掉伤害")
	var before_size := battle.events().size()
	assert_true(before_size >= mark)
	# 造成敌方伤害 + is_action → 触发凑热闹相邻补打（两只 lively 凑成 2 档）
	panda.clear_status("drowsy")
	var mark_join := battle.events().size()
	skills._run_effect_list(duck, [{"type": "damage_enemy_front", "amount": 1}], null, true)
	assert_true(
		_has_event(battle.events_since(mark_join), "habit_join", {"side": duck.side}),
		"damaged_enemy + is_action 触发 _trigger_lively_join"
	)
	# invite_lively_neighbor 把 damaged_enemy 置回 false → 不再触发 _trigger_lively_join
	# （单独一场无凑热闹队友，排除 invite_lively 自身 _join_one 事件干扰）
	var inv_battle := _battle(
		[[Board.Slot.FRONT_LEFT, "duck_boots"]], [[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var inv_duck := inv_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var inv_panda := inv_battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	inv_panda.hp = inv_panda.max_hp
	var mark_inv := inv_battle.events().size()
	inv_battle._skills._run_effect_list(
		inv_duck,
		[{"type": "damage_enemy_front", "amount": 1}, {"type": "invite_lively_neighbor"}],
		null,
		true
	)
	assert_eq(inv_panda.hp, inv_panda.max_hp - 1, "damage 仍生效")
	var inv_events := inv_battle.events_since(mark_inv)
	var joined := false
	for ev in inv_events:
		if str(ev.get("type", "")) == "habit_join":
			joined = true
	assert_false(joined, "invite_lively_neighbor 清零 damaged_enemy")
	# _apply_effect 分支逐值
	duck.hp = duck.max_hp - 2
	assert_eq(skills._apply_effect(duck, {"type": "heal_self", "amount": 2}, null), duck)
	assert_eq(duck.hp, duck.max_hp, "heal_self 自愈")
	var shield_before := duck._shield_value()
	assert_eq(skills._apply_effect(duck, {"type": "grant_self_shield", "amount": 2}, null), duck)
	assert_eq(duck._shield_value(), shield_before + 2, "grant_self_shield +2")
	assert_eq(
		skills._apply_effect(
			duck, {"type": "grant_self_damage_reduce", "beats": 1, "amount": 1}, null
		),
		duck
	)
	assert_true(duck.has_status("towel_cover"), "grant_self_damage_reduce 挂 towel_cover")
	duck.apply_status("drowsy", 1)
	var shield2 := duck._shield_value()
	assert_eq(
		skills._apply_effect(duck, {"type": "nap_blanket_if_drowsy_or_yawned", "shield": 1}, null),
		duck
	)
	assert_eq(duck._shield_value(), shield2 + 1, "困倦时午睡被 +1 护盾")
	assert_true(duck.has_status("nap_blanket"))
	assert_eq(skills._apply_effect(duck, {"type": "redirect_hit"}, panda), duck, "被动标记返回 actor")
	assert_eq(
		skills._apply_effect(duck, {"type": "no_such_effect"}, panda),
		panda,
		"未知 type 返回 context_target"
	)
	# 处世哲学主动效果经 _apply_effect 分派到 PhilosophyRuntime（已存在不刷新）
	var blend_battle := _battle(
		[[Board.Slot.FRONT_LEFT, "capybara_drift"]], [[Board.Slot.FRONT_LEFT, "shiba_sigh"]]
	)
	var blend_actor := blend_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var blend_ret := blend_battle._skills._apply_effect(
		blend_actor, {"type": "blend_in", "beats": 2}, null
	)
	assert_eq(blend_ret, blend_actor, "哲学主动效果返回 actor")
	assert_true(blend_actor.has_status("blend"), "blend_in 分派给 PhilosophyRuntime 生效")
	var atk_after := blend_actor.atk
	blend_battle._skills._apply_effect(blend_actor, {"type": "blend_in", "beats": 2}, null)
	assert_eq(blend_actor.atk, atk_after, "已存在不刷新（早期早退不改 atk）")
