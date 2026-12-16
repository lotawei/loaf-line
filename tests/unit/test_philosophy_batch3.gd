extends GutTest

## 处世哲学第三批 6 个技能契约测试（拍子制、最小通用原语）：
## 厚积薄发（hoard_charge）/ 塞翁失马（misstep_swing）/ 掩耳盗铃（head_in_sand）/
## 破罐破摔（last_man）/ 画蛇添足（extra_step）/ 以静制动（still_counter）。
## 只读模拟层公开状态与事件，不改规则。

const BATCH3_IDS := [
	"squirrel_hoard",
	"pony_misstep",
	"ostrich_cover",
	"badger_grit",
	"snake_extra",
	"snail_wait",
]
const EFFECT_IDS := [
	"hoard_charge",
	"misstep_swing",
	"head_in_sand",
	"last_man",
	"extra_step",
	"still_counter",
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _passive_skill() -> Dictionary:
	## 测试用被动壳：让棋子走普攻，避免主动技能干扰断言。
	return {"id": "", "name": "测试被动", "trigger": "passive", "effects": []}


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func _has_skill(events: Array, skill_id: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "skill" and str(ev.get("skill_id", "")) == skill_id:
			return true
	return false


func _has_skip(events: Array, reason: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "skip" and str(ev.get("reason", "")) == reason:
			return true
	return false


func _has_habit(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
	return false


func _skill_effect(catalog: UnitCatalog, skill_id: String) -> Dictionary:
	var skill := catalog.get_skill(skill_id)
	var effects: Array = skill.get("effects", [])
	if effects.is_empty():
		return {}
	return effects[0]


func test_batch3_data_catalog_and_skill_effects() -> void:
	var catalog := _catalog()
	var expected := {
		"squirrel_hoard":
		["松鼠攒攒", "uncommon", ["fluffy", "laoyoutiao"], "mid", 3, 5, "hoard_charge"],
		"pony_misstep":
		["小马失蹄", "uncommon", ["lively", "tianmingren"], "mid", 3, 6, "misstep_swing"],
		"ostrich_cover":
		["鸵鸟埋头", "uncommon", ["playdead", "tangpingxue"], "back", 3, 5, "head_in_sand"],
		"badger_grit": ["獾獾硬撑", "uncommon", ["fluffy", "tianmingren"], "front", 3, 7, "last_man"],
		"snake_extra": ["画蛇添足", "common", ["lively", "laoyoutiao"], "front", 2, 5, "extra_step"],
		"snail_wait":
		["蜗牛慢慢", "common", ["playdead", "tangpingxue"], "back", 2, 6, "still_counter"],
	}
	for unit_id in expected.keys():
		var row: Array = expected[unit_id]
		assert_true(catalog.has_unit(unit_id), "缺少第三批棋子 %s" % unit_id)
		var def := catalog.get_unit(unit_id)
		assert_eq(str(def.get("name", "")), str(row[0]), unit_id)
		assert_eq(str(def.get("rarity", "")), str(row[1]), unit_id)
		assert_eq(def.get("habits", []), row[2], "%s 习性：1 旧习性 + 1 哲学羁绊" % unit_id)
		assert_eq(str(def.get("preferred_row", "")), str(row[3]), unit_id)
		assert_eq(int(def.get("atk", -1)), int(row[4]), unit_id)
		assert_eq(int(def.get("hp", -1)), int(row[5]), unit_id)
		assert_eq(str(def.get("skill_id", "")), str(row[6]), unit_id)
		assert_true(catalog.has_skill(str(row[6])), "%s 技能数据缺失" % unit_id)
	## 技能参数（拍子制口径写死在数据里）
	var hoard := _skill_effect(catalog, "hoard_charge")
	assert_eq(str(hoard.get("type", "")), "hoard_charge")
	assert_eq(int(hoard.get("actions", 0)), 3)
	assert_eq(int(hoard.get("bonus", 0)), 2)
	var misstep := _skill_effect(catalog, "misstep_swing")
	assert_eq(str(misstep.get("type", "")), "misstep_swing")
	assert_eq(int(misstep.get("bonus", 0)), 1)
	var bury := _skill_effect(catalog, "head_in_sand")
	assert_eq(str(bury.get("type", "")), "head_in_sand")
	assert_eq(int(bury.get("beats", 0)), 1)
	assert_eq(int(bury.get("bonus_damage", 0)), 2)
	var grit := _skill_effect(catalog, "last_man")
	assert_eq(str(grit.get("type", "")), "last_man")
	assert_eq(int(grit.get("hp_num", 0)), 1)
	assert_eq(int(grit.get("hp_den", 0)), 3)
	assert_eq(int(grit.get("bonus", 0)), 1)
	var extra := _skill_effect(catalog, "extra_step")
	assert_eq(str(extra.get("type", "")), "extra_step")
	assert_eq(int(extra.get("bonus_damage", 0)), 1)
	assert_eq(int(extra.get("hesitate_beats", 0)), 1)
	var still := _skill_effect(catalog, "still_counter")
	assert_eq(str(still.get("type", "")), "still_counter")
	assert_eq(int(still.get("bonus_per_skip", 0)), 1)
	assert_eq(int(still.get("cap", 0)), 2)
	## 池子已切到 24 只：第三批 6 只都在池内
	var pool := RunLoop.lean_unit_ids()
	assert_eq(pool.size(), 24, "商店池 24 只")
	for unit_id in BATCH3_IDS:
		assert_true(pool.has(unit_id), "%s 应进 24 池" % unit_id)


func test_hoard_charge_bonus_on_fourth_action() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "squirrel_hoard")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var squirrel := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 100
	enemy.hp = 100
	enemy.atk = 0
	battle.start()
	## 前 3 次行动：每次普攻 3 点，攒满 3 层。
	for _i in 3:
		battle._perform_action(squirrel)
	assert_eq(squirrel.hoard_actions, 3, "3 次行动攒 3 层")
	assert_eq(enemy.hp, 91, "100 - 3×3")
	## 第 4 次行动：多打 2 点（3+2=5），计数清零。
	battle._perform_action(squirrel)
	assert_eq(squirrel.hoard_actions, 0, "第 4 次出手后重新攒起")
	assert_eq(enemy.hp, 86, "100 - 9 - 5")
	assert_true(_has_habit(battle.events(), "hoard_charge"), "发 habit 事件供表现层播报")
	## 第 5 次回到普通伤害。
	battle._perform_action(squirrel)
	assert_eq(enemy.hp, 83, "100 - 14 - 3")
	assert_eq(squirrel.hoard_actions, 1)
	## 跳过行动不算「行动」。
	battle._skip(squirrel, "drowsy")
	assert_eq(squirrel.hoard_actions, 1, "跳过拍不攒层")


func test_misstep_swing_triggers_on_ally_faint_stacks_and_ignores_enemy_death() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "pony_misstep")
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "otter_towel", -1, _passive_skill()
	)
	var pony := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	var ally_a := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally_b := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var enemy_back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	enemy.max_hp = 100
	enemy.hp = 100
	enemy.atk = 0
	enemy_back.max_hp = 100
	enemy_back.hp = 100
	enemy_back.atk = 0
	for ally in [ally_a, ally_b]:
		ally.max_hp = 10
		ally.hp = 10
	battle.start()
	## 先用一次普攻确认基准伤害 3。
	battle._perform_action(pony)
	assert_eq(enemy.hp, 97)
	assert_eq(pony._attack_bonus_value(), 0)
	## 己方第一只阵亡 → 下次攻击 +1。
	battle._deal_direct(enemy, ally_a, 99)
	assert_true(ally_a.is_fainted())
	assert_eq(pony._attack_bonus_value(), 1, "己方阵亡触发塞翁失马 +1")
	assert_true(_has_habit(battle.events(), "misstep_swing"))
	## 己方第二只再阵亡 → 叠到 +2。
	battle._deal_direct(enemy, ally_b, 99)
	assert_true(ally_b.is_fainted())
	assert_eq(pony._attack_bonus_value(), 2, "多次阵亡可叠加")
	## 敌方阵亡不触发（不增加自己的加伤池）。
	battle._deal_direct(pony, enemy_back, 999)
	assert_true(enemy_back.is_fainted())
	assert_eq(pony._attack_bonus_value(), 2, "敌方阵亡不触发")
	## 下次攻击打出 3+2=5，然后清空。
	battle._perform_action(pony)
	assert_eq(enemy.hp, 92, "97 - (3+2)")
	assert_eq(pony._attack_bonus_value(), 0, "攻击后清空")
	battle._perform_action(pony)
	assert_eq(enemy.hp, 89, "回到普通伤害 3")


func test_head_in_sand_untargetable_for_one_beat_then_attack_plus_two() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "ostrich_cover")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var ostrich := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 50
	enemy.hp = 50
	enemy.atk = 0
	battle.start()
	## 第 1 拍：埋头 1 拍，不可被单体选中，不造成伤害。
	battle._resolve_actor_turn(ostrich)
	assert_true(_has_skill(battle.events(), "head_in_sand"), "埋头发技能事件")
	assert_true(ostrich.has_status("bury_head"), "进入埋头状态")
	assert_eq(ostrich._status_beats("bury_head"), 1)
	assert_true(ostrich.is_untargetable(), "埋头期间不可被单体选中")
	assert_null(battle._select_attack_target(Battle.Side.ENEMY), "对面单体选不中埋头单位")
	assert_eq(enemy.hp, 50, "埋头拍不造成伤害")
	## 横排/全体仍可命中（不可选 ≠ 无敌）。
	battle._deal_direct(enemy, ostrich, 1, true, true)
	assert_eq(ostrich.hp, 4, "横排真伤可命中埋头单位")
	## 第 2 拍：解除埋头，攻击对面前排 3+2=5。
	battle._resolve_actor_turn(ostrich)
	assert_false(ostrich.has_status("bury_head"), "下一拍解除埋头")
	assert_false(ostrich.is_untargetable())
	assert_eq(enemy.hp, 45, "50 - (3+2)")
	assert_true(_has_habit(battle.events(), "head_in_sand"))
	## 第 3 拍再次埋头（不攻击），第 4 拍再打 5。
	battle._resolve_actor_turn(ostrich)
	assert_true(ostrich.has_status("bury_head"))
	assert_eq(enemy.hp, 45, "再次埋头不造成伤害")
	battle._resolve_actor_turn(ostrich)
	assert_false(ostrich.has_status("bury_head"))
	assert_eq(enemy.hp, 40, "50 - 10")


func test_last_man_bonus_only_when_hp_at_or_below_third() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "badger_grit")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var badger := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 100
	enemy.hp = 100
	enemy.atk = 0
	battle.start()
	assert_eq(badger.max_hp, 7)
	battle._perform_action(badger)
	assert_eq(enemy.hp, 97, "满血 7：无加伤，3 伤")
	badger.hp = 3
	battle._perform_action(badger)
	assert_eq(enemy.hp, 94, "3 血 > 7/3：仍无加伤")
	badger.hp = 2
	battle._perform_action(badger)
	assert_eq(enemy.hp, 90, "2 血 ≤ 7/3：3+1=4 伤")
	badger.hp = 7
	battle._perform_action(badger)
	assert_eq(enemy.hp, 87, "回满血后加伤消失")
	## 整数边界：最大生命 6 时，2 血正好 1/3 触发，3 血不触发。
	var edge := Battle.new(_catalog())
	edge.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "badger_grit")
	edge.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var badger2 := edge.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy2 := edge.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy2.max_hp = 100
	enemy2.hp = 100
	enemy2.atk = 0
	edge.start()
	badger2.max_hp = 6
	badger2.hp = 2
	edge._perform_action(badger2)
	assert_eq(enemy2.hp, 96, "6 血上限的 2 血 = 1/3，触发 +1（3+1=4）")
	badger2.hp = 3
	edge._perform_action(badger2)
	assert_eq(enemy2.hp, 93, "3 血 > 1/3，不触发")


func test_extra_step_deals_plus_one_then_hesitates_one_beat() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snake_extra")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var snake := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 100
	enemy.hp = 100
	enemy.atk = 0
	battle.start()
	## 第 1 拍：打 front 2+1=3 伤，自己挂犹豫 1 拍。
	battle._resolve_actor_turn(snake)
	assert_true(_has_skill(battle.events(), "extra_step"))
	assert_eq(enemy.hp, 97, "自身攻击 2 + 添足 1 = 3")
	assert_true(snake.has_status("hesitate"), "自己下一拍犹豫")
	assert_eq(snake._status_beats("hesitate"), 1)
	## 第 2 拍：犹豫跳过行动，不造成伤害。
	battle._resolve_actor_turn(snake)
	assert_true(_has_skip(battle.events(), "hesitate"), "下一拍跳过行动")
	assert_false(snake.has_status("hesitate"))
	assert_eq(enemy.hp, 97, "犹豫拍没有伤害")
	## 第 3 拍：再次出手 3 伤并重新挂犹豫。
	battle._resolve_actor_turn(snake)
	assert_eq(enemy.hp, 94)
	assert_true(snake.has_status("hesitate"))
	## 边界：对面没有目标时不出伤、也不空挂犹豫。
	var solo := Battle.new(_catalog())
	solo.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snake_extra")
	solo.start()
	var snake2 := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	solo._resolve_actor_turn(snake2)
	assert_false(snake2.has_status("hesitate"), "无目标时不空挂犹豫")


func test_still_counter_bonus_per_skip_caps_at_two_and_clears_on_attack() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "snail_wait")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var snail := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 100
	enemy.hp = 100
	enemy.atk = 0
	battle.start()
	assert_eq(snail.still_skips, 0)
	battle._perform_action(snail)
	assert_eq(enemy.hp, 98, "未跳拍时普攻 2 伤")
	## 真跳过 1 拍（犯困）：攒 1 层，下次攻击 +1。
	snail.apply_status("drowsy", 1)
	battle._resolve_actor_turn(snail)
	assert_true(_has_skip(battle.events(), "drowsy"))
	assert_eq(snail.still_skips, 1, "跳过 1 拍攒 1 层")
	battle._resolve_actor_turn(snail)
	assert_eq(snail.still_skips, 0, "攻击后清空")
	assert_eq(enemy.hp, 95, "98 - (2+1)")
	## 连续跳过 2 拍攒到上限 2，第 3 次跳过仍封顶 2。
	battle._skip(snail, "drowsy")
	battle._skip(snail, "hesitate")
	battle._skip(snail, "drowsy")
	assert_eq(snail.still_skips, 2, "上限 2 层")
	battle._perform_action(snail)
	assert_eq(enemy.hp, 91, "95 - (2+2)")
	assert_eq(snail.still_skips, 0)
	assert_true(_has_habit(battle.events(), "still_counter"), "触发时发 habit 事件")
	battle._perform_action(snail)
	assert_eq(enemy.hp, 89, "回到普通 2 伤")


func test_batch3_skill_copy_has_no_raw_effect_types_or_seconds() -> void:
	var catalog := _catalog()
	var code_word := RegEx.new()
	code_word.compile("[A-Za-z]+_[A-Za-z_]+")
	for unit_id in BATCH3_IDS:
		assert_true(SkillInfoCopy.LEAN_SKILL.has(unit_id), "%s 应有技能文案" % unit_id)
		var info := SkillInfoCopy.build(catalog, unit_id, 1, {})
		assert_false(str(info.get("name", "")).is_empty(), unit_id)
		assert_false(str(info.get("skill_name", "")).is_empty(), unit_id)
		assert_false(str(info.get("skill_trigger", "")).is_empty(), unit_id)
		assert_false(str(info.get("skill_body", "")).is_empty(), unit_id)
		assert_false(str(info.get("star3", "")).is_empty(), unit_id)
		var def := catalog.get_unit(unit_id)
		assert_eq(
			str(info.get("rarity_label", "")),
			SkillInfoCopy.rarity_label(str(def.get("rarity", "common")))
		)
		for key in ["skill_trigger", "skill_body", "star3"]:
			var text := str(info.get(key, ""))
			assert_null(code_word.search(text), "%s %s 出现代码词：%s" % [unit_id, key, text])
			assert_true(text.find("秒") < 0, "%s %s 出现「秒」" % [unit_id, key])
		for h in info.get("habits", []):
			var tier2 := str((h as Dictionary).get("tier2", ""))
			assert_null(code_word.search(tier2), "%s 习性说明出现代码词：%s" % [unit_id, tier2])
	for effect_type in EFFECT_IDS:
		var skill := catalog.get_skill(effect_type)
		var effect := _skill_effect(catalog, effect_type)
		var phrase := SkillInfoCopy._effect_phrase(effect, 0)
		assert_ne(phrase, effect_type, "通用摘要不能回退成原始 effect type")
		assert_null(code_word.search(phrase), "%s 摘要出现代码词：%s" % [effect_type, phrase])
		assert_false(skill.is_empty())
		assert_null(code_word.search(str(skill.get("name", ""))))
		var line := RunDemoBattleFeed.format_event(
			{"type": "habit", "effect": effect_type, "unit_id": BATCH3_IDS[0]}, {}
		)
		assert_null(code_word.search(line), "战斗日志出现代码词：%s" % line)
	## 新状态签必须中文
	var bury_label := str(FeedbackScheduler.STATUS_LABELS.get("bury_head", "bury_head"))
	assert_null(code_word.search(bury_label), "状态签应是中文：%s" % bury_label)
