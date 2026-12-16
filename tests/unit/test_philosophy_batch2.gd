extends GutTest

## 处世哲学第二批 6 个技能契约测试（拍子制最小可行替代）：
## 过犹不及（over_work/over_hit）/ 端水大师（link_water）/ 天道好轮回（karma_debt）/
## 福祸相依（fortune 重击交替）/ 上善若水（enlighten 悟道）/ 难得糊涂（blur_counter 5 取 2）。
## 只读模拟层公开状态与事件，不改规则；新 6 只尚未进 lean 池。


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


func _count_event(events: Array, type_name: String) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			n += 1
	return n


func _count_event_where(events: Array, type_name: String, key: String, value: String) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) == type_name and str(ev.get(key, "")) == value:
			n += 1
	return n


func _has_habit(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
	return false


func _count_habit(events: Array, effect_type: String) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			n += 1
	return n


func _skill_effect(catalog: UnitCatalog, skill_id: String) -> Dictionary:
	var skill := catalog.get_skill(skill_id)
	var effects: Array = skill.get("effects", [])
	if effects.is_empty():
		return {}
	return effects[0]


func test_batch2_data_catalog_and_skill_effects() -> void:
	var catalog := _catalog()
	var expected := {
		"beaver_grind": ["河狸卷王", "uncommon", "over_work"],
		"raccoon_balance": ["浣熊端水", "rare", "link_water"],
		"weasel_karma": ["黄鼠狼讨债", "uncommon", "karma_debt"],
		"pig_fortune": ["福气猪", "common", "fortune"],
		"dolphin_grace": ["海豚渡水", "rare", "enlighten"],
		"mole_blur": ["鼹鼠迷糊", "common", "blur_counter"],
	}
	for unit_id in expected.keys():
		var row: Array = expected[unit_id]
		assert_true(catalog.has_unit(unit_id), "缺少第二批棋子 %s" % unit_id)
		var def := catalog.get_unit(unit_id)
		assert_eq(str(def.get("name", "")), str(row[0]))
		assert_eq(str(def.get("rarity", "")), str(row[1]))
		assert_eq(str(def.get("skill_id", "")), str(row[2]))
		assert_true(catalog.has_skill(str(row[2])), "%s 技能数据缺失" % unit_id)
	# 每只 1 旧习性 + 1 哲学羁绊（旧习性与哲学羁绊按 §5.1 表）
	assert_eq(catalog.get_unit("beaver_grind").get("habits", []), ["soggy", "laoyoutiao"])
	assert_eq(catalog.get_unit("raccoon_balance").get("habits", []), ["glutton", "laoyoutiao"])
	assert_eq(catalog.get_unit("weasel_karma").get("habits", []), ["lively", "tianmingren"])
	assert_eq(catalog.get_unit("pig_fortune").get("habits", []), ["glutton", "tianmingren"])
	assert_eq(catalog.get_unit("dolphin_grace").get("habits", []), ["soggy", "tangpingxue"])
	assert_eq(catalog.get_unit("mole_blur").get("habits", []), ["nap", "tangpingxue"])
	# 技能参数（拍子制口径写死在数据里，便于后续调参）
	var over := _skill_effect(catalog, "over_work")
	assert_eq(str(over.get("type", "")), "over_work")
	assert_almost_eq(float(over.get("work_mult", 0.0)), 0.7, 0.0001)
	assert_almost_eq(float(over.get("hit_mult", 0.0)), 1.3, 0.0001)
	var water := _skill_effect(catalog, "link_water")
	assert_eq(str(water.get("type", "")), "link_water")
	var karma := _skill_effect(catalog, "karma_debt")
	assert_eq(int(karma.get("window_beats", 0)), 3)
	assert_eq(int(karma.get("settle_beat", 0)), 4)
	assert_almost_eq(float(karma.get("multiplier", 0.0)), 1.2, 0.0001)
	assert_almost_eq(float(karma.get("cap_pct", 0.0)), 0.5, 0.0001)
	var fortune := _skill_effect(catalog, "fortune")
	assert_almost_eq(float(fortune.get("heavy_pct", 0.0)), 0.4, 0.0001)
	assert_eq(int(fortune.get("heavy_min", 0)), 2)
	assert_almost_eq(float(fortune.get("bless_mult", 0.0)), 2.0, 0.0001)
	assert_almost_eq(float(fortune.get("curse_mult", 0.0)), 1.5, 0.0001)
	var enlighten := _skill_effect(catalog, "enlighten")
	assert_eq(int(enlighten.get("beats", 0)), 2)
	assert_eq(int(enlighten.get("front_damage", 0)), 1)
	assert_eq(int(enlighten.get("self_heal", 0)), 1)
	var blur := _skill_effect(catalog, "blur_counter")
	assert_eq(int(blur.get("cycle", 0)), 5)
	var dodge_hits: Array = blur.get("dodge_hits", [])
	var whiff_hits: Array = blur.get("whiff_hits", [])
	assert_eq(dodge_hits.size(), 2)
	assert_eq(whiff_hits.size(), 2)
	assert_eq(int(dodge_hits[0]), 2)
	assert_eq(int(dodge_hits[1]), 4)
	assert_eq(int(whiff_hits[0]), 2)
	assert_eq(int(whiff_hits[1]), 4)
	# 红线守卫：新 6 只不进 lean 池（池子仍 12 只）
	var pool := RunLoop.lean_unit_ids()
	assert_eq(pool.size(), 12, "第二批不进池，lean 池保持 12 只")
	for unit_id in expected.keys():
		assert_false(pool.has(unit_id), "%s 不应出现在 lean 池" % unit_id)


func test_over_work_unique_top_deals_x07_and_over_hit_x13() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "beaver_grind")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	var beaver := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var otter := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle.start()
	for unit in [beaver, hamster, otter]:
		unit.max_hp = 20
		unit.hp = 20
	battle._beat = 2
	battle._apply_damage(beaver, otter, 2)
	assert_true(beaver.has_status("over_work"), "输出唯一最高 → over_work")
	assert_false(beaver.has_status("over_hit"))
	assert_true(otter.has_status("over_hit"), "承伤唯一最高 → over_hit")
	assert_eq(battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT]["dealt"], 2)
	assert_eq(battle._ledger[Battle.Side.ENEMY][Board.Slot.FRONT_LEFT]["taken"], 2)
	# 第二次出手：4 原始 → 输出 ×0.7 floor(2.8)=2 → 承伤 ×1.3 ceil(2.6)=3
	battle._apply_damage(beaver, otter, 4)
	assert_eq(otter.hp, 15, "20 - 2 - 3 = 15（先 ×0.7 再 ×1.3，记账仍按原始 incoming）")
	assert_eq(battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT]["dealt"], 6)
	assert_eq(battle._ledger[Battle.Side.ENEMY][Board.Slot.FRONT_LEFT]["taken"], 6)
	# 仓鼠打出 7 原始 → 超过河狸 6，输出第一易主；承伤仍是水獭
	battle._apply_damage(hamster, otter, 7)
	assert_false(beaver.has_status("over_work"), "不再是唯一最高 → 清除 over_work")
	assert_true(hamster.has_status("over_work"), "新唯一最高获得 over_work")
	assert_true(otter.has_status("over_hit"))
	assert_eq(otter.hp, 5, "15 - ceil(7*1.3)=15-10=5")


func test_over_work_both_statuses_can_coexist_and_beat1_gate() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "beaver_grind")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "hamster_cheek")
	var beaver := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var otter := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	battle.start()
	for unit in [beaver, otter, hamster]:
		unit.max_hp = 40
		unit.hp = 40
	# 第 1 拍不判定
	battle._beat = 1
	battle._apply_damage(beaver, otter, 3)
	assert_false(beaver.has_status("over_work"), "第 1 拍不判定")
	assert_false(otter.has_status("over_hit"), "第 1 拍不判定")
	assert_eq(battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT]["dealt"], 3, "账本仍记账")
	# 第 2 拍：河狸输出 3 + 5=8 稳居第一；再被打 3+3=6 也成承伤第一
	battle._beat = 2
	battle._apply_damage(beaver, otter, 5)
	assert_true(beaver.has_status("over_work"))
	battle._apply_damage(otter, beaver, 3)
	battle._apply_damage(hamster, beaver, 6)
	assert_true(beaver.has_status("over_work"), "输出唯一最高仍是河狸（8 > 仓鼠 6）")
	assert_true(beaver.has_status("over_hit"), "承伤唯一最高（9 > 水獭 8）→ over_work 与 over_hit 可同时挂在同一只")
	assert_false(otter.has_status("over_hit"), "水獭承伤被反超后清除 over_hit")
	# 护盾吸收也计入承伤（原始 incoming）
	var otter_hp := otter.hp
	var taken_before := int(battle._ledger[Battle.Side.ENEMY][Board.Slot.FRONT_LEFT]["taken"])
	otter._add_shield(5)
	battle._apply_damage(hamster, otter, 4)
	assert_eq(otter.hp, otter_hp, "护盾全挡不扣血")
	assert_eq(
		int(battle._ledger[Battle.Side.ENEMY][Board.Slot.FRONT_LEFT]["taken"]),
		taken_before + 4,
		"护盾吸收按原始 incoming 记承伤"
	)


func test_link_water_splits_damage_and_heal_with_recursion_guard() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "raccoon_balance")
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton", -1, _passive_skill()
	)
	var raccoon := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	for unit in [raccoon, otter, hamster]:
		unit.max_hp = 20
	raccoon.hp = 10  # 最高
	otter.hp = 6
	hamster.hp = 4  # 最低
	battle.start()
	assert_true(_has_event(battle.events(), "link"), "开场触发链接并发 link 事件")
	assert_eq(
		battle._links["%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_LEFT]], Board.Slot.BACK_RIGHT
	)
	assert_eq(
		battle._links["%d:%d" % [Battle.Side.PLAYER, Board.Slot.BACK_RIGHT]], Board.Slot.FRONT_LEFT
	)
	# 伤害平摊：5 → 主目标 ceil=3，伙伴 floor=2
	var hits_before := _count_event(battle.events(), "hit")
	battle._apply_damage(enemy, raccoon, 5)
	assert_eq(raccoon.hp, 7, "主目标拿 ceil(5/2)=3")
	assert_eq(hamster.hp, 2, "链接伙伴拿 floor(5/2)=2")
	assert_eq(_count_event(battle.events(), "hit") - hits_before, 2, "一次攻击只摊一层（递归保护）")
	# 奇数 1：主目标 1，伙伴 0（不产生伙伴 hit）
	hits_before = _count_event(battle.events(), "hit")
	battle._apply_damage(enemy, raccoon, 1)
	assert_eq(raccoon.hp, 6)
	assert_eq(hamster.hp, 2)
	assert_eq(_count_event(battle.events(), "hit") - hits_before, 1, "平摊后 floor(1/2)=0 不打伙伴")
	# 治疗平摊：5 → 主目标 ceil=3，伙伴 floor=2；治疗事件两段
	battle._heal_unit(raccoon, 5, {"source": "test"})
	assert_eq(raccoon.hp, 9, "主目标治疗 ceil(5/2)=3")
	assert_eq(hamster.hp, 4, "链接伙伴治疗 floor(5/2)=2")
	var heals := 0
	for ev in battle.events():
		if str(ev.get("type", "")) == "heal" and str(ev.get("source", "")) == "test":
			heals += 1
	assert_eq(heals, 2, "平摊治疗发两段 heal 事件")
	# 伙伴阵亡 → 链接永久断开，后续伤害不再平摊
	var raccoon_hp := raccoon.hp
	hamster.hp = 1
	battle._apply_damage(enemy, hamster, 2)
	assert_eq(hamster.hp, 0, "主目标拿 ceil(2/2)=1 致死（1→0 记为阵亡）")
	assert_true(_has_event(battle.events(), "link_broken"), "链接方阵亡 → link_broken")
	assert_true(battle._links.is_empty(), "链接永久解除，不再重连")
	raccoon_hp = raccoon.hp
	battle._apply_damage(enemy, raccoon, 4)
	assert_eq(raccoon.hp, raccoon_hp - 4, "断链后伤害不再分给已阵亡伙伴")


func test_link_water_no_link_when_all_equal_or_single_and_breaks_on_playdead() -> void:
	# 全员同血 → 不链接
	var same := Battle.new(_catalog())
	same.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "raccoon_balance")
	same.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel")
	same.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton", -1, _passive_skill()
	)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT]:
		var unit := same.get_combatant(Battle.Side.PLAYER, slot)
		unit.max_hp = 10
		unit.hp = 10
	same.start()
	assert_true(same._links.is_empty(), "全员同血不链接")
	assert_false(_has_event(same.events(), "link"))
	# 仅 1 只存活 → 不链接
	var solo := Battle.new(_catalog())
	solo.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "raccoon_balance")
	solo.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton", -1, _passive_skill()
	)
	solo.start()
	assert_true(solo._links.is_empty(), "仅 1 只存活不链接")
	# 链接方装死 → 立即永久断开
	var pd := Battle.new(_catalog())
	pd.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "raccoon_balance")
	pd.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel")
	pd.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "hamster_cheek")
	pd.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton", -1, _passive_skill()
	)
	var raccoon := pd.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var otter := pd.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var hamster := pd.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	for unit in [raccoon, otter, hamster]:
		unit.max_hp = 20
	raccoon.hp = 10
	otter.hp = 6
	hamster.hp = 4
	pd.start()
	assert_false(pd._links.is_empty())
	hamster.enter_play_dead(1, 1)
	pd._skills.validate_link()
	assert_true(pd._links.is_empty(), "装死 → 链接解除")
	assert_true(_has_event(pd.events(), "link_broken"))


func test_karma_debt_accumulates_three_beats_settles_on_fourth_with_true_damage() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var weasel := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	weasel.max_hp = 30
	weasel.hp = 30
	enemy.max_hp = 100
	enemy.hp = 100
	enemy.atk = 4
	battle.start()
	battle.step()  # beat1：黄鼠狼普攻 3 → 97
	battle.step()  # beat2：对面普攻 4 → 黄鼠狼 26，债 +4
	battle.step()  # beat3：黄鼠狼普攻 3 → 94
	assert_eq(weasel.karma_debt, 4, "前 3 拍承伤累计为债")
	assert_eq(enemy.hp, 94)
	assert_false(weasel.karma_fired)
	enemy._add_shield(5)
	battle.step()  # beat4：先结账（真伤无视护盾）→ 94-4=90
	assert_eq(enemy.hp, 90, "第 4 拍讨还 floor(4*1.2)=4 真伤")
	assert_eq(enemy._shield_value(), 5, "真伤无视护盾")
	assert_true(weasel.karma_fired, "每场仅一次")
	assert_eq(weasel.karma_debt, 0)
	assert_eq(_count_habit(battle.events(), "karma_debt"), 1)
	battle.step()  # beat5：只有普攻 3 被护盾吸收，不再二次讨债
	assert_eq(enemy.hp, 90, "后续拍不再结算轮回债")
	assert_eq(enemy._shield_value(), 2)


func test_karma_debt_counts_blocked_damage_selects_highest_atk_and_caps() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "snore_cotton", -1, _passive_skill()
	)
	var weasel := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var front := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	weasel.max_hp = 30
	weasel.hp = 30
	front.max_hp = 20
	front.hp = 20
	front.atk = 3
	back.max_hp = 20
	back.hp = 20
	back.atk = 5
	battle.start()
	weasel._add_shield(10)
	battle._beat = 1
	battle._apply_damage(front, weasel, 4)
	assert_eq(weasel.hp, 30, "护盾全挡不掉血")
	assert_eq(weasel._shield_value(), 6)
	assert_eq(weasel.karma_debt, 4, "被护盾挡掉也按原始 incoming 记债")
	battle._beat = 3
	battle._apply_damage(front, weasel, 4)
	assert_eq(weasel.karma_debt, 8, "窗口内继续累计")
	battle._skills.on_beat_tick(4)
	assert_eq(back.hp, 11, "讨债目标 = 敌方 atk 最高（后排 5 > 前排 3）：floor(8*1.2)=9")
	assert_eq(front.hp, 20, "非最高攻击目标不挨打")
	assert_true(_has_habit(battle.events(), "karma_debt"))
	# 上限：目标最大生命 50%（ceil），至少 1；空债不砸 1 点
	var capped := Battle.new(_catalog())
	capped.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma")
	capped.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var w2 := capped.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e2 := capped.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	w2.max_hp = 500
	w2.hp = 500
	e2.max_hp = 20
	e2.hp = 20
	capped.start()
	capped._beat = 2
	capped._apply_damage(e2, w2, 100)
	assert_eq(w2.karma_debt, 100)
	e2._add_shield(5)
	capped._skills.on_beat_tick(4)
	assert_eq(e2.hp, 10, "100*1.2=120 被上限 ceil(20*0.5)=10 截断")
	assert_eq(e2._shield_value(), 5)
	# 空债 / 阵亡不结算
	var empty := Battle.new(_catalog())
	empty.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma")
	empty.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var w3 := empty.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e3 := empty.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	e3.max_hp = 20
	e3.hp = 20
	empty.start()
	empty._skills.on_beat_tick(4)
	assert_eq(e3.hp, 20, "窗口内无承伤 → 不空砸 1 点")
	assert_true(w3.karma_fired)
	assert_false(_has_habit(empty.events(), "karma_debt"))
	var dead := Battle.new(_catalog())
	dead.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma")
	dead.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var w4 := dead.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e4 := dead.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	e4.max_hp = 20
	e4.hp = 20
	dead.start()
	w4.karma_debt = 10
	dead._deal_direct(e4, w4, 99)
	dead._skills.on_beat_tick(4)
	assert_eq(e4.hp, 20, "本单位窗口内阵亡 → 不结算")
	assert_false(_has_habit(dead.events(), "karma_debt"))


func test_fortune_heavy_hit_alternates_bless_shield_and_curse_boost() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "pig_fortune")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var pig := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	pig.max_hp = 10
	pig.hp = 10
	enemy.max_hp = 100
	enemy.hp = 100
	battle.start()
	battle._beat = 2
	# 第 1 次重击：最大生命 10 → 阈值 ceil(4)=4；福 = 先加 2×4=8 护盾
	battle._apply_damage(enemy, pig, 4)
	assert_eq(pig.hp, 10, "福盾 8 先吸收本次 4 点")
	assert_eq(pig._shield_value(), 4, "福盾余量 4 留存")
	assert_eq(pig.fortune_parity, 1)
	var fortune_ev: Array = []
	for ev in battle.events():
		if str(ev.get("type", "")) == "fortune":
			fortune_ev.append(ev)
	assert_eq(fortune_ev.size(), 1)
	assert_eq(str(fortune_ev[0].get("kind", "")), "bless")
	# 非重击（3 < 4）：不交替、不加盾
	battle._apply_damage(enemy, pig, 3)
	assert_eq(pig.fortune_parity, 1, "非重击不计数")
	assert_eq(pig._shield_value(), 1, "剩 1 盾")
	assert_eq(pig.hp, 10)
	# 第 2 次重击：祸 = 本次原始伤害 ceil(4*1.5)=6；先吃余下 1 盾再掉 5 血
	battle._apply_damage(enemy, pig, 4)
	assert_eq(pig.fortune_parity, 2)
	assert_eq(pig._shield_value(), 0)
	assert_eq(pig.hp, 5, "6 伤 - 1 盾 = 5，10-5=5")
	# 第 3 次重击回到福：再次加盾
	battle._apply_damage(enemy, pig, 4)
	assert_eq(pig.fortune_parity, 3)
	assert_eq(pig.hp, 5, "福盾挡住")
	assert_eq(pig._shield_value(), 4, "8-4=4")


func test_fortune_dot_excluded_but_true_damage_counts_as_heavy() -> void:
	var dot := Battle.new(_catalog())
	dot.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "pig_fortune")
	dot.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var pig := dot.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := dot.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	pig.max_hp = 10
	pig.hp = 10
	enemy.max_hp = 100
	enemy.hp = 100
	dot.start()
	# DoT（is_dot=true）：即使 8 点也不触发重击
	dot._deal_direct(enemy, pig, 8, true, true, true, true)
	assert_eq(pig.fortune_parity, 0, "DoT 不触发重击")
	assert_eq(pig._shield_value(), 0)
	assert_eq(pig.hp, 2)
	# 真伤（非 DoT）算 incoming：触发福
	var raw := Battle.new(_catalog())
	raw.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "pig_fortune")
	raw.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var pig2 := raw.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy2 := raw.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	pig2.max_hp = 10
	pig2.hp = 10
	enemy2.max_hp = 100
	enemy2.hp = 100
	raw.start()
	raw._deal_direct(enemy2, pig2, 4, true, false)
	assert_eq(pig2.fortune_parity, 1, "真伤也算重击")
	assert_eq(pig2._shield_value(), 8, "福盾按原始 4*2=8 加")
	assert_eq(pig2.hp, 6, "真伤无视护盾直接扣血")


func test_enlighten_triggers_once_at_half_alive_full_heals_then_front_true_damage() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "dolphin_grace")
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "snore_cotton", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "hamster_cheek", -1, _passive_skill()
	)
	var dolphin := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy_left := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var enemy_right := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	var enemy_back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	dolphin.max_hp = 20
	dolphin.hp = 20
	ally.max_hp = 10
	ally.hp = 10
	for enemy in [enemy_left, enemy_right, enemy_back]:
		enemy.max_hp = 10
		enemy.hp = 10
		enemy.atk = 0
	battle.start()
	assert_eq(battle._deployed_counts[Battle.Side.PLAYER], 2)
	dolphin.hp = 5
	battle._deal_direct(enemy_left, ally, 99)
	assert_true(dolphin.has_status("enlighten"), "队友倒下过半 → 悟道")
	assert_eq(dolphin._status_beats("enlighten"), 2, "enlighten 2 拍")
	assert_eq(dolphin.hp, 20, "回满血")
	assert_true(dolphin.is_untargetable(), "enlighten 期间不可被单体选中")
	assert_true(dolphin.enlighten_used, "每场一次")
	assert_true(_has_event(battle.events(), "enlighten"))
	assert_eq(battle._select_attack_target(Battle.Side.ENEMY, enemy_left), null, "单体选不中")
	# 横排/真伤仍可命中（不可选 ≠ 无敌）
	battle._deal_direct(enemy_left, dolphin, 1, true, true)
	assert_eq(dolphin.hp, 19, "横排真伤可命中 enlighten")
	dolphin.hp = 10
	dolphin.atk = 0
	enemy_left._add_shield(2)
	enemy_right._add_shield(2)
	# 驱动 2 次自己的行动拍 → 结束结算前排各 1 真伤 + 自回 1
	for _i in 60:
		if not dolphin.has_status("enlighten"):
			break
		if battle.is_finished():
			break
		battle.step()
	assert_false(dolphin.has_status("enlighten"), "2 拍后结束")
	assert_eq(dolphin.hp, 11, "结束时自回 1 血")
	assert_eq(enemy_left.hp, 9, "敌方前排左 1 点真伤")
	assert_eq(enemy_right.hp, 9, "敌方前排右 1 点真伤")
	assert_eq(enemy_left._shield_value(), 2, "真伤无视护盾")
	assert_eq(enemy_right._shield_value(), 2)
	assert_eq(enemy_back.hp, 10, "后排不受普度众生影响")
	# 二次扫描不会重复触发
	battle._skills.on_ally_faint_after(ally)
	assert_true(dolphin.enlighten_used)


func test_enlighten_needs_half_of_three_deployed_alive() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "dolphin_grace")
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton", -1, _passive_skill()
	)
	var dolphin := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var ally_a := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally_b := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle.start()
	assert_eq(battle._deployed_counts[Battle.Side.PLAYER], 3)
	battle._deal_direct(enemy, ally_a, 99)
	assert_false(dolphin.has_status("enlighten"), "3 上阵倒 1 → 存活 2 > floor(3/2)=1，不触发")
	battle._deal_direct(enemy, ally_b, 99)
	assert_true(dolphin.has_status("enlighten"), "再倒 1 → 存活 1 ≤ 1，触发")
	assert_true(dolphin.enlighten_used)


func test_blur_counter_cycle_five_dodge_two_whiff_two_and_edges() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "mole_blur")
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var mole := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	mole.max_hp = 30
	mole.hp = 30
	enemy.max_hp = 50
	enemy.hp = 50
	enemy.atk = 0
	battle.start()
	battle._beat = 2
	var landed := [true, false, true, false, true, true, false, true, false, true]
	for i in 10:
		var settled := battle._apply_damage(enemy, mole, 2)
		assert_eq(settled, bool(landed[i]), "第 %d 次单体受击闪避节律" % (i + 1))
	assert_eq(mole.hp, 18, "10 次里 4 次闪避，实际被击中 6 次 ×2")
	assert_eq(mole.dodge_counter, 10, "周期计数每场累计")
	assert_eq(_count_event(battle.events(), "avoided"), 4, "每次闪避发 avoided 事件")
	# 闪避不扣盾：第 11 次（周期第 1 位）命中扣盾；第 12 次（第 2 位）闪避不掉盾
	mole._add_shield(5)
	var hit11 := battle._apply_damage(enemy, mole, 2)
	assert_true(hit11)
	assert_eq(mole._shield_value(), 3, "命中先扣盾")
	var hp_before := mole.hp
	var shield_before := mole._shield_value()
	var hit12 := battle._apply_damage(enemy, mole, 2)
	assert_false(hit12, "第 12 次（周期第 2 位）闪避")
	assert_eq(mole.hp, hp_before, "闪避不掉血")
	assert_eq(mole._shield_value(), shield_before, "闪避不掉盾")
	# 真伤/DoT 必中，不消耗闪避周期
	var counter_before := mole.dodge_counter
	battle._deal_direct(enemy, mole, 5, true, true)
	assert_eq(mole.hp, hp_before - 5, "真伤必中")
	assert_eq(mole.dodge_counter, counter_before, "真伤不消耗闪避计数")
	# 自身普攻每 5 次第 2、4 次必打偏（同一次 action 周期）
	var atk_battle := Battle.new(_catalog())
	atk_battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "mole_blur")
	atk_battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	var mole2 := atk_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var target := atk_battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	target.max_hp = 50
	target.hp = 50
	target.atk = 0
	atk_battle.start()
	for _i in 10:
		atk_battle._perform_basic_attack(mole2)
	assert_eq(mole2.whiff_counter, 10)
	assert_eq(_count_event_where(atk_battle.events(), "miss", "reason", "blur"), 4)
	assert_eq(_count_event(atk_battle.events(), "basic_attack"), 6)
	assert_eq(target.hp, 50 - 6 * 2, "10 次普攻 4 次打偏，命中 6 次 ×2")
	# miss_prone 优先整拍打空，不消耗 whiff_counter
	mole2.apply_status("miss_prone", 1)
	atk_battle._perform_action(mole2)
	assert_eq(mole2.whiff_counter, 10, "miss_prone 不消耗打偏计数")
	assert_eq(_count_event(atk_battle.events(), "miss"), 5)
	# 新一场计数重置
	var fresh := Battle.new(_catalog())
	fresh.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "mole_blur")
	fresh.start()
	var fresh_mole := fresh.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(fresh_mole.dodge_counter, 0)
	assert_eq(fresh_mole.whiff_counter, 0)


func test_batch2_skill_copy_has_no_raw_effect_types_or_seconds() -> void:
	var catalog := _catalog()
	var code_word := RegEx.new()
	code_word.compile("[A-Za-z]+_[A-Za-z_]+")
	var unit_ids := [
		"beaver_grind",
		"raccoon_balance",
		"weasel_karma",
		"pig_fortune",
		"dolphin_grace",
		"mole_blur",
	]
	for unit_id in unit_ids:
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
	var effects := [
		"over_work",
		"link_water",
		"karma_debt",
		"fortune",
		"enlighten",
		"blur_counter",
	]
	for effect_type in effects:
		var skill := catalog.get_skill(effect_type)
		var effect := _skill_effect(catalog, effect_type)
		var phrase := SkillInfoCopy._effect_phrase(effect, 0)
		assert_ne(phrase, effect_type, "通用摘要不能回退成原始 effect type")
		assert_null(code_word.search(phrase), "%s 摘要出现代码词：%s" % [effect_type, phrase])
		assert_false(skill.is_empty())
		assert_null(code_word.search(str(skill.get("name", ""))))
