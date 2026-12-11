extends GutTest

## v1.0 第二刀：3 个带队人。规则在模拟层；界面只选与展示。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return RunLoop.new(catalog)


func test_leader_catalog_has_three_leaders() -> void:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	assert_eq(leaders.all_ids().size(), 3)
	assert_eq(str(leaders.get_leader("warm_pad_keeper").get("starter_unit_id", "")), "snore_cotton")
	assert_eq(str(leaders.get_leader("park_ranger").get("starter_unit_id", "")), "corgi_wiggle")
	assert_eq(str(leaders.get_leader("bath_lifeguard").get("starter_unit_id", "")), "otter_towel")


func test_apply_leader_adds_starter_to_bench_free() -> void:
	var run := _loop()
	run.start_run(3)
	var gold := int(run.snapshot()["gold"])
	assert_true(run.apply_leader("warm_pad_keeper"))
	assert_eq(str(run.snapshot().get("leader_id", "")), "warm_pad_keeper")
	assert_eq(run.bench_count(), 1)
	var piece := run.bench_piece(0)
	assert_eq(str(piece.get("unit_id", "")), "snore_cotton")
	assert_eq(int(piece.get("star", 0)), 1)
	assert_eq(int(run.snapshot()["gold"]), gold, "起始宠物不额外扣金")


func test_warm_pad_keeper_guarantees_shop_item_each_round() -> void:
	var run := _loop()
	run.start_run(11)
	run.apply_leader("warm_pad_keeper")
	## 刷新多回合商店，每回合都至少一件零食/饰品
	for _i in 5:
		if str(run.shop_event().get("state", "")) == "pending":
			run.skip_shop_event()
		var has_item := false
		for offer in run.shop_offers():
			if str(offer.get("item_id", "")) != "":
				has_item = true
				break
		assert_true(has_item, "暖垫店长每回合商店至少一件零食或小饰品")
		## 推进到下一回合商店
		run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT)
		assert_true(run.go_to_lineup())
		assert_true(run.begin_battle())
		run.debug("finish_battle", {"won": true})
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())


func test_bath_lifeguard_opens_puddle_on_player_back_middle() -> void:
	var run := _loop()
	run.start_run(5)
	run.apply_leader("bath_lifeguard")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	assert_true(
		run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE),
		"浴场救生员水洼在我方后中"
	)


func test_park_ranger_readies_back_support_skills() -> void:
	## 热身机制是 act_interval 的 _charged；巡查员只预充能，不挂创可贴首动。
	var run := _loop()
	run.start_run(7)
	run.apply_leader("park_ranger")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_RIGHT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var corgi := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var sparrow := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	assert_true(corgi._is_charged(), "摇尾巴应预充能（跳过热身）")
	assert_true(sparrow._is_charged(), "合唱应预充能（跳过热身）")
	assert_false(corgi.has_bandage_first_skill(), "巡查员不得挂 bandage_first_skill")
	assert_false(sparrow.has_bandage_first_skill(), "巡查员不得挂 bandage_first_skill")


func test_park_ranger_keeps_back_item_after_action_and_settle() -> void:
	## 回归：后排戴饰品，行动并结算后饰品仍在（不得借用会清 item_id 的创可贴钩子）。
	var run := _loop()
	run.start_run(7)
	run.apply_leader("park_ranger")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	## 前排放肉盾，后排放戴饰品的柯基（起始宠）
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	var corgi_idx := -1
	var otter_idx := -1
	for i in run.bench_count():
		var id := str(run.bench_piece(i).get("unit_id", ""))
		if id == "corgi_wiggle" and corgi_idx < 0:
			corgi_idx = i
		elif id == "otter_towel":
			otter_idx = i
	assert_gte(corgi_idx, 0)
	assert_gte(otter_idx, 0)
	run.place_from_bench(otter_idx, Board.Slot.FRONT_LEFT)
	## 下标可能因移除而变
	corgi_idx = -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "corgi_wiggle":
			corgi_idx = i
			break
	run.place_from_bench(corgi_idx, Board.Slot.BACK_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.BACK_LEFT, "item_id": "bow"}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var corgi := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_eq(corgi.item_id(), "bow")
	assert_false(corgi.has_bandage_first_skill())
	assert_true(corgi._is_charged())
	## 推若干拍，让后排有机会出手 / 吸伤
	for _i in 12:
		if run.battle().is_finished():
			break
		run.step_battle()
	corgi = run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	if corgi != null and corgi.is_alive():
		assert_eq(corgi.item_id(), "bow", "行动后战斗单位仍应保留饰品")
	run.debug("finish_battle", {"won": true})
	var kept := false
	var field_piece: Variant = run.field_piece(Board.Slot.BACK_LEFT)
	if (
		typeof(field_piece) == TYPE_DICTIONARY
		and str(field_piece.get("unit_id", "")) == "corgi_wiggle"
	):
		assert_eq(str(field_piece.get("item_id", "")), "bow", "结算后场上仍保留饰品")
		kept = true
	for i in run.bench_count():
		var b: Dictionary = run.bench_piece(i)
		if str(b.get("unit_id", "")) == "corgi_wiggle" and str(b.get("item_id", "")) == "bow":
			kept = true
			break
	assert_true(kept, "行动并结算后，戴蝴蝶结的柯基仍应保留 bow")


func test_park_ranger_chorus_still_basic_then_skill() -> void:
	## 回归：合唱仍是 after_basic_attack——先普攻再触发，不被创可贴优先技能路径改掉。
	var run := _loop()
	run.start_run(7)
	run.apply_leader("park_ranger")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	var sparrow_idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "sparrow_chorus":
			sparrow_idx = i
			break
	assert_gte(sparrow_idx, 0, "备战席应有麻雀（起始柯基之外）")
	run.place_from_bench(sparrow_idx, Board.Slot.BACK_MIDDLE)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var sparrow := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	assert_eq(sparrow.unit_id, "sparrow_chorus")
	assert_false(sparrow.has_bandage_first_skill(), "合唱不得挂创可贴首动")
	var saw_basic := false
	var saw_chorus := false
	for _i in 40:
		if run.battle().is_finished():
			break
		var before := run.battle().events().size()
		run.step_battle()
		var new_ev: Array = run.battle().events().slice(before)
		var beat_basic := false
		var beat_chorus := false
		for ev in new_ev:
			var et := str(ev.get("type", ""))
			if (
				et == "basic_attack"
				and int(ev.get("side", -1)) == Battle.Side.PLAYER
				and int(ev.get("slot", -1)) == Board.Slot.BACK_MIDDLE
			):
				beat_basic = true
			if (
				et == "skill"
				and str(ev.get("skill_id", "")) == "chorus_distract"
				and int(ev.get("side", -1)) == Battle.Side.PLAYER
			):
				beat_chorus = true
		if beat_basic:
			saw_basic = true
		if beat_chorus:
			saw_chorus = true
			assert_true(beat_basic, "合唱触发的同一拍应先有普攻")
			break
	assert_true(saw_basic, "麻雀应有普攻")
	assert_true(saw_chorus, "麻雀应触发合唱")


func test_park_ranger_does_not_grant_bandage_first_skill() -> void:
	## 总调度书面决定：热身只指 act_interval 的 _charged。
	## 巡查员只预充能，不给后排摇尾巴 / 合唱挂 bandage 首动。
	## 望风不在六只商店池，debug 不能放入，这里不扩池。
	var run := _loop()
	run.start_run(7)
	run.apply_leader("park_ranger")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	var sparrow_idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "sparrow_chorus":
			sparrow_idx = i
			break
	assert_gte(sparrow_idx, 0)
	run.place_from_bench(sparrow_idx, Board.Slot.BACK_RIGHT)
	var corgi_idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "corgi_wiggle":
			corgi_idx = i
			break
	assert_gte(corgi_idx, 0)
	run.place_from_bench(corgi_idx, Board.Slot.BACK_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var corgi := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var sparrow := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	assert_eq(corgi.skill_id, "tail_guard")
	assert_eq(sparrow.skill_id, "chorus_distract")
	assert_false(corgi.has_bandage_first_skill(), "巡查员不会给摇尾巴挂 bandage 首动")
	assert_false(sparrow.has_bandage_first_skill(), "巡查员不会给合唱挂 bandage 首动")
