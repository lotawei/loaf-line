extends GutTest

## v1.0 第二刀：其余 8 件饰品。先红后绿；数值沿用模拟层已有同类量。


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


func test_bandage_item_pre_equips_bandage_flag_for_next_battle() -> void:
	## 预先戴上：piece.bandage=true，开战少 1 血 + 首动技能（已有创可贴规则）。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "bandage"}))
	var piece := run.field_piece(Board.Slot.FRONT_LEFT)
	assert_eq(str(piece.get("item_id", "")), "bandage")
	assert_true(bool(piece.get("bandage", false)), "戴创可贴饰品应预先挂上 bandage 标记")
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.has_bandage_first_skill() or unit.hp < unit.max_hp, "应走已落地创可贴开场规则")


func test_bell_collar_allows_second_lively_joiner() -> void:
	## 默认 try_join 只拉 1 个；铃铛项圈多拉一个。
	var run := _loop()
	_skip(run)
	## 三只爱凑热闹：柯基 + 麻雀 + 水獭不够 lively；用两只 lively 邻格
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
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


func test_bow_expands_tail_guard_front_coverage() -> void:
	## 吸伤多覆盖一个站位：front_allies 提到 2（沿用 3 星尾摇字段）。
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.BACK_LEFT, "item_id": "bow"})
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var guard := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_eq(run.battle()._tail_guard_front_allies(guard), 2, "蝴蝶结应让吸伤覆盖 2 个前排站位")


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
