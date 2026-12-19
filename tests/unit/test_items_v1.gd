extends GutTest

## v1.0 第二刀：其余 8 件饰品。先红后绿；数值沿用模拟层已有同类量。

const ItemCostSignals := preload("res://view/item_cost_signals.gd")


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(19)
	return run


func _skip(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func _equip_and_battle(
	run: RunLoop, unit_id: String, item_id: String, slot: int = Board.Slot.FRONT_LEFT
) -> Combatant:
	_skip(run)
	run.debug("add_bench", {"unit_id": unit_id, "star": 1})
	run.place_from_bench(0, slot)
	assert_true(run.debug("equip_item", {"slot": slot, "item_id": item_id}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	return run.battle().get_combatant(Battle.Side.PLAYER, slot)


func test_item_catalog_lists_eight_new_trinkets_at_price_2() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	for item_id in [
		"yarn_ball",
		"warm_pad",
		"mini_boots",
		"bandage",
		"bell_collar",
		"small_quilt",
		"lemon_slice",
		"bow"
	]:
		var d := items.get_item(item_id)
		assert_false(d.is_empty(), item_id)
		assert_eq(int(d.get("price", 0)), 2, "%s 价格沿用 2 金" % item_id)
		assert_eq(str(d.get("kind", "")), "trinket")
	assert_true(items.shopable_ids().has("yarn_ball"))
	assert_false(items.shopable_ids().has("old_box"), "旧纸箱不进普通货架池")


func test_yarn_ball_opens_with_yarn_token_and_tangles_forward() -> void:
	## 缠脚 beats=1（yarn_tangle.tangle_beats）；治疗量不涉及。
	var run := _loop()
	_equip_and_battle(run, "hamster_cheek", "yarn_ball", Board.Slot.BACK_LEFT)
	assert_true(run.battle()._habits._has_token("yarn"), "开场应登记毛线 token")
	var tangled := false
	for ev in run.battle().events():
		if str(ev.get("type", "")) == "status_applied" and str(ev.get("status", "")) == "drowsy":
			if int(ev.get("side", -1)) == Battle.Side.ENEMY:
				tangled = true
	assert_true(tangled, "向前滚一格应给敌方缠脚（drowsy 1）")


func test_yarn_ball_grows_when_glutton_present() -> void:
	## 接毛线意面：有贪吃时 grow_token，与 combo yarn_pasta 同量 +1。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.BACK_LEFT, "item_id": "yarn_ball"})
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	assert_gte(run.battle()._habits._token_max_size("yarn"), 2, "贪吃在场时毛线应变大")


func test_warm_pad_gives_nap_unit_blanket_and_shield_1() -> void:
	## 午睡被 + 护盾 1，沿用 team_nap_blanket.shield=1。
	var run := _loop()
	var unit := _equip_and_battle(run, "snore_cotton", "warm_pad")
	assert_true(unit.has_status("nap_blanket"), "午睡单位开场应有午睡被")
	assert_gte(unit._shield_value(), 1, "护盾量沿用 1")


func test_mini_boots_grants_raincoat_slip_immunity() -> void:
	## raincoat 状态沿用 grant_raincoat / slip 免疫。
	var run := _loop()
	var unit := _equip_and_battle(run, "otter_towel", "mini_boots")
	assert_true(unit.has_status("raincoat"), "迷你雨靴开场应有雨衣免疫滑倒")


func _win_without_faint(run: RunLoop) -> void:
	var battle := run.battle()
	for slot in Board.SLOT_COUNT:
		var enemy: Combatant = battle.get_combatant(Battle.Side.ENEMY, slot)
		if enemy != null and enemy.is_alive():
			enemy.mark_fainted()
	var guard := 0
	while not battle.is_finished() and guard < 200:
		guard += 1
		if not run.step_battle():
			break


func test_bandage_item_equip_does_not_apply_defeat_consequence_early() -> void:
	## 装备创可贴饰品本身不挂落败后果：本场没阵亡，下场开局血量不减、不开首动技能。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "bandage"}))
	var piece := run.field_piece(Board.Slot.FRONT_LEFT)
	assert_eq(str(piece.get("item_id", "")), "bandage")
	assert_false(bool(piece.get("bandage", false)), "装备当下不应挂上落败后的 bandage 标记")
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(unit.hp, unit.max_hp, "戴着创可贴但没阵亡，开局不应少血")
	assert_false(unit.has_bandage_first_skill(), "戴着创可贴但没阵亡，不应开 bandage 首动")
	_win_without_faint(run)
	assert_true(bool(run.settle_info()["won"]), "本场应胜利")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "possum_flop", "没阵亡应留在原位")
	piece = run.field_piece(Board.Slot.FRONT_LEFT)
	assert_eq(str(piece.get("item_id", "")), "bandage", "存活后仍戴着创可贴饰品")
	assert_false(bool(piece.get("bandage", false)), "没阵亡就不应带落败标记")
	assert_true(run.return_to_shop())
	_skip(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	unit = run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(unit.hp, unit.max_hp, "下一场开局血量不减")
	assert_false(unit.has_bandage_first_skill(), "下一场不开 bandage 首动")


func test_bandage_item_wearer_faints_then_gets_existing_bandage_consequence() -> void:
	## 戴着创可贴阵亡：按现有创可贴规则回备战席；再上场时下场开局少 1 血 + 首动技能。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "bandage"}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(unit.hp, unit.max_hp, "阵亡前不应少血")
	unit.mark_fainted()
	run.debug("finish_battle", {"won": false})
	assert_true(bool(run.settle_info()["bandage_rules_applied"]))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "")
	var idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "snore_cotton":
			idx = i
	assert_gte(idx, 0, "戴创可贴阵亡的棋子应回备战席")
	assert_true(bool(run.bench_piece(idx).get("bandage", false)), "阵亡后按现有规则挂 bandage")
	assert_true(run.return_to_shop())
	_skip(run)
	run.place_from_bench(idx, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	unit = run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(unit.hp, 4, "再上场时下场开局少 1 点血（5 → 4）")
	assert_true(unit.has_bandage_first_skill(), "再上场时开 bandage 首动")


func _loose_bandage_index(run: RunLoop) -> int:
	for i in run.bench_count():
		var b := run.bench_piece(i)
		if str(b.get("unit_id", "")) == "" and str(b.get("item_id", "")) == "bandage":
			return i
	return -1


func test_bandage_item_all_equip_paths_agree_no_early_flag() -> void:
	## 购买自动装配、备战席调试装配、纯饰品拖装：装备创可贴都不提前挂落败标记。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run._memory.receive_item("bandage")
	assert_eq(str(run.bench_piece(0).get("item_id", "")), "bandage", "购买应装到没带饰品的棋子")
	assert_false(bool(run.bench_piece(0).get("bandage", false)), "receive_item 不应提前挂 bandage")

	var run2 := _loop()
	_skip(run2)
	run2.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	assert_true(run2.debug("equip_bench_item", {"index": 0, "item_id": "bandage"}))
	assert_false(bool(run2.bench_piece(0).get("bandage", false)), "备战席装配不应提前挂 bandage")

	var run3 := _loop()
	_skip(run3)
	run3.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run3.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run3.place_from_bench(1, Board.Slot.FRONT_LEFT)
	run3.debug("equip_bench_item", {"index": 0, "item_id": "dried_fish"})
	run3.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run3._memory.receive_item("bandage")
	var loose := _loose_bandage_index(run3)
	assert_gte(loose, 0, "无处可装时创可贴应作为纯饰品进备战席")
	run3.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	var bare := -1
	for i in run3.bench_count():
		if str(run3.bench_piece(i).get("unit_id", "")) == "sparrow_chorus":
			bare = i
	assert_gte(bare, 0)
	assert_true(run3._equip_bench_loose_item(loose, bare), "纯饰品应能装到备战席棋子")
	bare = -1
	for i in run3.bench_count():
		if str(run3.bench_piece(i).get("unit_id", "")) == "sparrow_chorus":
			bare = i
	assert_gte(bare, 0, "装备后麻雀仍在备战席")
	assert_eq(str(run3.bench_piece(bare).get("item_id", "")), "bandage")
	assert_false(bool(run3.bench_piece(bare).get("bandage", false)), "纯饰品装备不应挂落败标记")

	var run4 := _loop()
	_skip(run4)
	run4.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run4.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run4.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run4._memory.receive_item("bandage")
	loose = _loose_bandage_index(run4)
	assert_gte(loose, 0)
	(run4._field[Board.Slot.FRONT_LEFT] as Dictionary)["item_id"] = ""
	assert_true(run4.place_from_bench(loose, Board.Slot.FRONT_LEFT))
	assert_eq(str(run4.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "bandage")
	assert_false(
		bool(run4.field_piece(Board.Slot.FRONT_LEFT).get("bandage", false)), "纯饰品装到场上不应挂落败标记"
	)


func test_bell_collar_allows_second_lively_joiner() -> void:
	## 默认 try_join 只拉 1 个；铃铛项圈多拉一个。
	var run := _loop()
	_skip(run)
	## 三只爱凑热闹：柯基 + 麻雀 + 水獭不够 lively；用两只 lively 邻格
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	## 2 合 1 下第二只柯基用 2★（不同星不合成），才能同时站两只柯基
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 2})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.place_from_bench(0, Board.Slot.BACK_MIDDLE)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "bell_collar"})
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	## 推到有普攻夹击：手动触发 join 接口
	var actor := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var target := run.battle().get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	if target == null:
		## 敌阵可能空：放一只
		run.battle().place_with_skill(
			Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek", 5, {}
		)
		target = run.battle().get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var joiners: Array = run.battle()._habits.try_join_attack(actor, target)
	assert_gte(joiners.size(), 2, "铃铛项圈应多拉一个凑热闹")


func test_small_quilt_heals_1_when_yawned() -> void:
	## 回一点血 = heal 1（小鱼干 / fluff）；再睡沿用 drowsy 1 拍。
	var run := _loop()
	var unit := _equip_and_battle(run, "hamster_cheek", "small_quilt")
	var hp_before := unit.hp
	unit.hp = maxi(1, unit.hp - 1)
	run.battle()._skills._apply_drowsy_with_items(unit, 1)
	assert_eq(unit.hp, mini(unit.max_hp, hp_before), "小被子被哈欠应回 1 血")
	assert_true(unit.has_status("drowsy"), "仍睡 1 拍（无半拍系统，沿用 1）")


func test_lemon_slice_wakes_drowsy_on_friendly_lick() -> void:
	## 酸得弹起来：舔到时清 drowsy（提前醒）；装死仍走 friendly_interact 反击。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "lemon_slice"})
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var lemon := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var lick := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	lemon.apply_status("drowsy", 1)
	run.battle()._skills.friendly_interact(lick, lemon)
	## 装死才会 wake；这里测柠檬对 drowsy 的提前醒
	run.battle()._skills.apply_lemon_on_lick(lick, lemon)
	assert_false(lemon.has_status("drowsy"), "柠檬被舔应提前醒（清 drowsy）")


func test_bow_makes_tail_guard_absorb_twice() -> void:
	## 选「摇尾巴多吸一次」：同一击按 absorb_ratio 再吸一轮（沿用 0.5），不改棋盘/拍子/新数值。
	## 装备前后前排承伤应有可观测差异。
	var without := _tail_guard_hit_split(false)
	var with_bow := _tail_guard_hit_split(true)
	assert_lt(with_bow["front_lost"], without["front_lost"], "蝴蝶结多吸一次后前排应少掉血")
	assert_gt(with_bow["guard_lost"], without["guard_lost"], "蝴蝶结多吸一次后柯基应多承伤")
	assert_eq(
		with_bow["front_lost"] + with_bow["guard_lost"],
		without["front_lost"] + without["guard_lost"],
		"总伤害仍守恒"
	)


func _tail_guard_hit_split(equip_bow: bool) -> Dictionary:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	if equip_bow:
		run.debug("equip_item", {"slot": Board.Slot.BACK_LEFT, "item_id": "bow"})
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var battle := run.battle()
	## 清掉开场事件里的杂伤，改用固定攻击力砸前排
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var guard := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var front_before := front.hp
	var guard_before := guard.hp
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	if attacker == null:
		battle.place_with_skill(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", 5, {})
		attacker = battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	attacker.atk = 4
	battle._apply_damage(attacker, front, 4)
	front = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	guard = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	return {
		"front_lost": front_before - front.hp,
		"guard_lost": guard_before - guard.hp,
	}


func test_shop_roll_can_offer_new_trinkets_not_only_dried_fish() -> void:
	var run := _loop()
	var seen: Dictionary = {}
	for seed in range(1, 80):
		run.start_run(seed)
		_skip(run)
		for offer in run.shop_offers():
			var iid := str(offer.get("item_id", ""))
			if iid != "":
				seen[iid] = true
	assert_true(seen.has("dried_fish") or seen.size() > 0)
	## 统计应能刷到非旧纸箱的新饰品（种子扫描）
	var non_box := false
	for k in seen.keys():
		if str(k) != "old_box" and str(k) != "":
			non_box = true
	assert_true(non_box, "普通货架 15% 应扩到已实现饰品")


func test_park_bench_heals_adjacent_allies_and_costs_self_hp() -> void:
	## M2.5 新饰品：相邻友军（前右/后左/后中）各回 1 血；自己少 1 血（保底 1）。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.place_from_bench(0, Board.Slot.BACK_RIGHT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "park_bench"})
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var battle := run.battle()
	var owner := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var far := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	assert_eq(owner.hp, owner.max_hp - 1, "自己开场少 1 血")
	## 制造伤口后重跑效果：相邻回 1 血，非相邻不回
	ally.hp = ally.max_hp - 1
	far.hp = far.max_hp - 1
	owner.hp = owner.max_hp
	run._memory.activate_park_bench(owner)
	assert_eq(ally.hp, ally.max_hp, "相邻友军回 1 血")
	assert_eq(far.hp, far.max_hp - 1, "非相邻友军不回血")
	assert_eq(owner.hp, owner.max_hp - 1, "自己少 1 血")
	var heal_ev := false
	var shift_ev := false
	for ev in battle.events():
		if (
			str(ev.get("type", "")) == "heal"
			and str(ev.get("skill_id", "")) == "park_bench"
			and int(ev.get("amount", 0)) == 1
		):
			heal_ev = true
		if (
			str(ev.get("type", "")) == "hp_shift"
			and str(ev.get("source", "")) == "park_bench"
			and int(ev.get("amount", 0)) == -1
		):
			shift_ev = true
			assert_eq(ItemCostSignals.detect(ev, battle), "park_bench")
	assert_true(heal_ev, "应发 park_bench 治疗事件")
	assert_true(shift_ev, "应发 park_bench 少血事件")


func test_morning_fan_stretches_but_skips_first_action() -> void:
	## M2.5 新饰品：开场伸懒腰（下次攻击 +1 伤），代价犯困 1 拍跳过首次行动。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "morning_fan"})
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var battle := run.battle()
	var unit := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.has_status("drowsy"), "开场犯困 1 拍")
	assert_true(unit._stretch_ready, "开场伸懒腰就绪")
	var drowsy_src := false
	for ev in battle.events():
		if (
			str(ev.get("type", "")) == "status_applied"
			and str(ev.get("status", "")) == "drowsy"
			and str(ev.get("source", "")) == "morning_fan"
		):
			drowsy_src = true
			assert_eq(ItemCostSignals.detect(ev, battle), "morning_fan")
	assert_true(drowsy_src, "应发 morning_fan 犯困事件（含代价信号）")
	run.step_battle()
	var skipped := false
	for ev in battle.events():
		if (
			str(ev.get("type", "")) == "skip"
			and int(ev.get("side", -1)) == Battle.Side.PLAYER
			and int(ev.get("slot", -1)) == Board.Slot.FRONT_LEFT
			and str(ev.get("reason", "")) == "drowsy"
		):
			skipped = true
	assert_true(skipped, "首次行动应因犯困跳过")
	assert_true(unit._stretch_ready, "跳过首次行动不消耗伸懒腰")
	assert_eq(unit.consume_stretch_bonus(), 1, "下次攻击 +1 伤")


func test_mini_boots_raincoat_blocks_one_slip_only() -> void:
	## 文案改为「挡下一次滑倒」：雨衣用掉后第二次滑倒仍会犯困。
	var run := _loop()
	var unit := _equip_and_battle(run, "otter_towel", "mini_boots")
	var habits := run.battle()._habits
	assert_true(unit.has_status("raincoat"), "开场带雨衣")
	habits._apply_slip(unit, unit)
	assert_false(unit.has_status("raincoat"), "第一次滑倒消耗雨衣")
	assert_false(unit.has_status("drowsy"), "第一次滑倒被挡下")
	habits._apply_slip(unit, unit)
	assert_true(unit.has_status("drowsy"), "第二次滑倒会犯困")


func test_bell_collar_squeezes_box_hider_with_cost_signal() -> void:
	## 铃铛项圈代价补实：戴着钻纸箱会被挤（少躲一拍）并发 item_proc 信号。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var battle := Battle.new(catalog)
	battle.place_with_skill(
		Battle.Side.PLAYER,
		Board.Slot.FRONT_LEFT,
		"cat_box",
		5,
		catalog.get_skill_for_star("box_hide", 1)
	)
	battle.place_with_skill(
		Battle.Side.ENEMY,
		Board.Slot.FRONT_LEFT,
		"hamster_cheek",
		3,
		catalog.get_skill_for_star("share_treat", 1)
	)
	var boxed := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	boxed.set_item_id("bell_collar")
	battle.start()
	assert_true(boxed._is_squeezed(), "戴铃铛项圈钻纸箱更容易被挤")
	var proc := false
	for ev in battle.events():
		if str(ev.get("type", "")) == "item_proc" and str(ev.get("item_id", "")) == "bell_collar":
			proc = true
			assert_eq(ItemCostSignals.detect(ev, battle), "bell_collar")
	assert_true(proc, "纸箱被挤应发 item_proc 事件")


func test_bandage_cost_event_and_signal_when_replayed() -> void:
	## 创可贴饰品：阵亡后回备战，再上场开场少 1 血 → hp_shift(source=bandage) 供提示条。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "bandage"}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).mark_fainted()
	run.debug("finish_battle", {"won": false})
	assert_true(run.return_to_shop())
	_skip(run)
	var idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "snore_cotton":
			idx = i
			break
	assert_gte(idx, 0)
	run.place_from_bench(idx, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var found := false
	for ev in run.battle().events():
		if (
			str(ev.get("type", "")) == "hp_shift"
			and str(ev.get("source", "")) == "bandage"
			and int(ev.get("amount", 0)) == -1
		):
			found = true
			assert_eq(ItemCostSignals.detect(ev, run.battle()), "bandage")
	assert_true(found, "创可贴再上场应发 hp_shift 事件（含代价信号）")


func test_new_trinkets_buy_equip_and_sell_refund() -> void:
	## 取得 / 穿戴 / 卖价：买公园长椅自动装到最高战力空槽，卖价仍按棋子本体，不因饰品变成白赚。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("set_gold", {"amount": 20})
	run._shop[0] = run._memory.make_item_offer("park_bench")
	run._memory.ensure_shop_frozen_flags()
	assert_true(run.buy_shop_slot(0), "公园长椅可从商店买入")
	assert_eq(int(run.snapshot()["gold"]), 18, "价格 2 金")
	assert_eq(
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "park_bench", "买入自动穿戴"
	)
	var refund := run.sell_price_for("field", Board.Slot.FRONT_LEFT)
	assert_gt(refund, 0, "带饰品的棋仍可卖")
	assert_true(run.sell_field(Board.Slot.FRONT_LEFT))
	assert_eq(int(run.snapshot()["gold"]), 18 + refund, "卖价按棋子本体结算")


func test_new_item_extra_returns_to_bench_as_loose_after_merge() -> void:
	## 2 合 1：直接继承 1 件，多余的新饰品回备战席成纯饰品。
	var run := _loop()
	_skip(run)
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true}))
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "park_bench"}))
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true}))
	assert_true(run.debug("equip_bench_item", {"index": 0, "item_id": "morning_fan"}))
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	var merged_item := ""
	var loose_item := ""
	for slot in Board.SLOT_COUNT:
		var p: Dictionary = run.field_piece(slot)
		if not p.is_empty() and str(p.get("unit_id", "")) == "corgi_wiggle":
			merged_item = str(p.get("item_id", ""))
	for i in run.bench_count():
		var b := run.bench_piece(i)
		if str(b.get("unit_id", "")) == "" and str(b.get("item_id", "")) != "":
			loose_item = str(b.get("item_id", ""))
	assert_eq(merged_item, "park_bench", "合成体继承先收的那件")
	assert_eq(loose_item, "morning_fan", "多余的新饰品回备战席")
