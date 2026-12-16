extends GutTest

## 处世哲学首批 6 个技能契约测试：和光同尘 / 无为而治 / 习得性无助 / 大智若愚 / 德不配位 / 知行合一。
## 只读模拟层公开状态与事件，不改规则。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _passive_skill() -> Dictionary:
	## 测试用被动壳：让棋子走普攻，便于单独观察状态拍数与触发时机。
	return {"id": "", "name": "测试被动", "trigger": "passive", "effects": []}


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func _has_habit(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
	return false


func _count_ticks(events: Array, side: int, slot: int) -> int:
	var n := 0
	for ev in events:
		if (
			str(ev.get("type", "")) == "tick"
			and int(ev.get("side", -1)) == side
			and int(ev.get("slot", -1)) == slot
		):
			n += 1
	return n


func _step_until_turns(battle: Battle, side: int, slot: int, turns: int, limit: int = 60) -> void:
	for _i in limit:
		if _count_ticks(battle.events(), side, slot) >= turns:
			return
		if not battle.step():
			return
	assert_true(_count_ticks(battle.events(), side, slot) >= turns, "未在限制拍数内等到回合")


func _skips_for(events: Array, side: int, slot: int) -> Array:
	var out: Array = []
	for ev in events:
		if (
			str(ev.get("type", "")) == "skip"
			and int(ev.get("side", -1)) == side
			and int(ev.get("slot", -1)) == slot
		):
			out.append(str(ev.get("reason", "")))
	return out


func test_blend_in_averages_atk_untargetable_two_turns_then_restores() -> void:
	# 1) 水豚随波首动施放：atk 取全场存活平均、blend 2 拍、不可被单体选中
	var live := Battle.new(_catalog())
	live.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift")
	live.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "sloth_mochi")
	live.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "tanuki_teahouse")
	var live_capy := live.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	live.start()
	live.step()
	assert_eq(live_capy.atk, 3, "全场存活 atk 平均 floor((2+4+4)/3)=3")
	assert_true(live_capy.has_status("blend"), "施放和光同尘进入 blend")
	assert_eq(live_capy._status_beats("blend"), 2, "blend 2 拍")
	assert_true(live_capy.is_untargetable(), "blend 期间不可被单体选中")
	# 2) 状态拍数：2 次自己行动后恢复原 atk（用普攻壳，避免 as_action 每拍重施刷新计数）
	var battle := Battle.new(_catalog())
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "sloth_mochi", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "tanuki_teahouse", -1, _passive_skill()
	)
	var capy := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var sloth := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle.start()
	for unit in [capy, sloth, enemy]:
		unit.max_hp = 40
		unit.hp = 40
	battle._skills._apply_effect(capy, {"type": "blend_in", "beats": 2}, null)
	capy._blend_skip_tick = false
	assert_eq(capy.atk, 3)
	assert_true(capy.is_untargetable())
	assert_ne(battle._select_attack_target(Battle.Side.ENEMY, enemy), capy, "普攻不选 blend 单位")
	for _i in 60:
		if _count_ticks(battle.events(), Battle.Side.PLAYER, Board.Slot.FRONT_LEFT) >= 2:
			break
		if not battle.step():
			break
	assert_eq(capy.atk, 2, "2 拍结束后恢复原 atk")
	assert_false(capy.has_status("blend"))
	assert_false(capy.is_untargetable())
	# 仅 1 只存活：不改 atk，改为自己 +1 护盾
	var solo := Battle.new(_catalog())
	solo.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift", -1, _passive_skill()
	)
	solo.start()
	var lone := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	solo._skills._apply_effect(lone, {"type": "blend_in", "beats": 2}, null)
	assert_eq(lone.atk, 2, "仅 1 只存活不改 atk")
	assert_eq(lone._shield_value(), 1, "不空过这拍：自己 +1 护盾")
	assert_false(lone.has_status("blend"))


func test_lay_flat_skips_two_turns_shields_adjacent_and_reduces_damage() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "whale_float")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	var whale := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle.start()
	whale.max_hp = 40
	whale.hp = 40
	ally.max_hp = 40
	ally.hp = 40
	enemy.max_hp = 40
	enemy.hp = 40
	battle.step()
	assert_true(whale.has_status("wuwei_lay"), "施放无为而治进入躺平")
	assert_eq(whale._status_beats("wuwei_lay"), 2, "躺平 2 拍")
	assert_eq(whale._damage_reduce(), 1, "躺平期间自身减伤 +1")
	assert_eq(ally._shield_value(), 0)
	_step_until_turns(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 2)
	assert_eq(_skips_for(battle.events(), Battle.Side.PLAYER, Board.Slot.FRONT_LEFT), ["lay_flat"])
	assert_eq(ally._shield_value(), 1, "第 1 次跳过：相邻友军 +1 护盾")
	assert_eq(whale._status_beats("wuwei_lay"), 1)
	_step_until_turns(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 3)
	assert_eq(
		_skips_for(battle.events(), Battle.Side.PLAYER, Board.Slot.FRONT_LEFT),
		["lay_flat", "lay_flat"]
	)
	assert_eq(ally._shield_value(), 2, "2 拍共 +2 护盾/人")
	assert_false(whale.has_status("wuwei_lay"), "第 2 次跳过后状态结束")
	assert_eq(whale._damage_reduce(), 0, "躺平结束减伤归零")
	assert_eq(whale._shield_value(), 0, "鲸鱼本身不在这 2 拍里白拿盾（无躺平学 2 档时）")


func test_learned_helplessness_hesitates_attacker_after_three_failed_attacks() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "shiba_sigh")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton")
	var shiba := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var snore := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	battle.start()
	shiba.max_hp = 60
	shiba.hp = 60
	snore.max_hp = 60
	snore.hp = 60
	# 前 2 次攻击未击杀：还不犹豫
	_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, 2)
	assert_false(snore.has_status("hesitate"), "2 次未击杀不触发")
	_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, 3)
	assert_true(snore.has_status("hesitate"), "连续 3 次攻击未击杀 → 攻击者犹豫")
	assert_eq(snore._status_beats("hesitate"), 1, "犹豫 1 拍")
	assert_true(_has_habit(battle.events(), "learned_helplessness"))
	# 下一拍直接跳过（被犹豫吃掉这一动）
	_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, 4)
	assert_true(
		_skips_for(battle.events(), Battle.Side.ENEMY, Board.Slot.BACK_RIGHT).has("hesitate")
	)


func test_fool_immunity_blocks_control_and_ignores_focus_with_hashed_targets() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "owl_tilt")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	var owl := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy_back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	var enemy_front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle.start()
	for status_name in ["drowsy", "hesitate", "lured", "miss_prone"]:
		owl.apply_status(status_name, 2)
		assert_false(owl.has_status(status_name), "大智若愚免疫 %s" % status_name)
	assert_true(_has_event(battle.events(), "status_immune"), "被控时发 status_immune 事件")
	owl.apply_status("wet", 2)
	assert_true(owl.has_status("wet"), "湿不免疫（保住湿漉漉联动）")
	# 免嘲：集火指向 snore，但 owl 带大智若愚，集火分支被跳过
	battle._set_focus(Battle.Side.PLAYER, Battle.Side.ENEMY, enemy_back.slot, 1)
	assert_eq(battle._select_attack_target(Battle.Side.PLAYER, otter), enemy_back, "其他单位仍吃集火")
	var hits := {enemy_front.slot: 0, enemy_back.slot: 0}
	var last_slot := -1
	var consecutive_same := false
	for _i in 12:
		var picked := battle._select_attack_target(Battle.Side.PLAYER, owl)
		assert_true(picked != null)
		if picked.slot == last_slot:
			consecutive_same = true
		last_slot = picked.slot
		hits[picked.slot] = int(hits.get(picked.slot, 0)) + 1
	assert_false(consecutive_same, "散列选目标不连续两次打同一只")
	assert_gt(int(hits[enemy_front.slot]), 0, "目标池含后排以外全部可选中单位")
	assert_gt(int(hits[enemy_back.slot]), 0, "敌方前排也可被随缘选中")


func test_curse_envy_targets_item_holder_ticks_six_percent_hesitates_then_clears() -> void:
	var battle := Battle.new(_catalog())
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "fox_envy", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "sparrow_chorus", -1, _passive_skill()
	)
	var fox := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var holder := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var plain := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	fox.atk = 0
	fox.max_hp = 60
	fox.hp = 60
	holder.set_item_id("bow")
	holder.max_hp = 50
	holder.hp = 50
	plain.max_hp = 50
	plain.hp = 50
	battle.start()
	(
		battle
		. _skills
		. _apply_effect(
			fox,
			{
				"type": "curse_envy",
				"beats": 3,
				"dot_pct_item": 0.06,
				"dot_pct_plain": 0.04,
				"hesitate_on_tick": 2,
				"hesitate_beats": 1,
			},
			null
		)
	)
	assert_true(holder.has_status("envy_curse"), "优先诅咒带饰品的敌人（即使 atk 更低）")
	assert_false(plain.has_status("envy_curse"), "不带饰品的敌人不被选")
	assert_eq(plain.hp, 50)
	var holder_side := Battle.Side.ENEMY
	var holder_slot := Board.Slot.FRONT_LEFT
	_step_until_turns(battle, holder_side, holder_slot, 1, 40)
	assert_eq(holder.hp, 47, "第 1 次目标行动：floor(50*0.06)=3 真伤")
	_step_until_turns(battle, holder_side, holder_slot, 2, 40)
	assert_eq(holder.hp, 44, "第 2 次目标行动：再掉 3 血")
	assert_true(
		_skips_for(battle.events(), holder_side, holder_slot).has("hesitate"), "第 2 次行动被犹豫跳过"
	)
	_step_until_turns(battle, holder_side, holder_slot, 3, 40)
	assert_eq(holder.hp, 41, "第 3 次目标行动：掉血后清除")
	assert_false(holder.has_status("envy_curse"), "第 3 次行动后诅咒清除")


func test_sacrifice_shield_takes_thirty_percent_keeps_one_and_adds_bonus() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snakehead_guard")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton")
	var snake := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	battle.start()
	enemy.atk = 0  # 让敌方只站桩不磨盾，方便断言护盾精确值
	ally.max_hp = 10
	ally.hp = 10
	battle.step()
	assert_eq(ally.hp, 7, "抽最近友军 30%：floor(10*0.3)=3")
	assert_eq(snake._shield_value(), 4, "自身护盾 = 抽取量 3 + 位移补偿 1")
	assert_true(_has_event(battle.events(), "hp_shift"), "发 hp_shift 让血条同步")
	assert_false(_has_skill_damage_after(battle.events(), 1), "抽血不走伤害管线，不发 hit")
	ally.hp = 1
	_step_until_turns(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 2)
	assert_eq(ally.hp, 1, "友军至少留 1 血，不抽死")
	assert_eq(snake._shield_value(), 5, "友军残血改给自己 +1 护盾")
	# 无合适友军：同样自身 +1 护盾，不空过
	var solo := Battle.new(_catalog())
	solo.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snakehead_guard")
	solo.place(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton")
	solo.start()
	var lone := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	solo.step()
	assert_eq(lone._shield_value(), 1, "无友军时给自己 +1 护盾")
	assert_eq(solo.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT).hp, 5)


func _has_skill_damage_after(events: Array, from_index: int) -> bool:
	for ev in events.slice(from_index):
		if str(ev.get("type", "")) == "hit":
			return true
	return false
