extends GutTest

## 一局记忆 · 小鱼干 / 旧纸箱开场效果，以及每只最多 1 件、2 合 1 继承。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(19)
	return run


func _skip(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func test_dried_fish_feeds_adjacent_ally_at_battle_start() -> void:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var fed := false
	for ev in run.battle().events():
		if str(ev.get("type", "")) == "heal" and str(ev.get("skill_id", "")) == "dried_fish":
			fed = true
	assert_true(fed, "小鱼干开场应投喂相邻一只并治疗")


func test_old_box_hides_owner_for_one_beat() -> void:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "old_box"}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.is_untargetable(), "旧纸箱开场钻入：不可被选为目标")
	var hide_ev := false
	for ev in run.battle().events():
		if str(ev.get("type", "")) == "hide" and str(ev.get("source", "")) == "old_box":
			hide_ev = true
	assert_true(hide_ev, "应发出旧纸箱躲藏事件")


func test_old_box_only_hides_without_pounce_on_emerge() -> void:
	## 旧纸箱文案只写「钻箱躲一拍（代价：少动一拍）」：现身不扑击；技能躲藏仍默认扑出。
	assert_true(Combatant.new().hide_pounces(), "未设置时默认躲藏后扑击（技能路径）")
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "possum_flop", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "old_box"}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var boxed := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_false(boxed.hide_pounces(), "旧纸箱躲藏不扑击")
	var hid := false
	var pounced := false
	var guard := 0
	while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 60:
		guard += 1
		run.step_battle()
	for ev in run.battle().events():
		var etype := str(ev.get("type", ""))
		if etype == "skip" and str(ev.get("reason", "")) == "hide":
			hid = true
		if etype == "pounce" and int(ev.get("side", -1)) == Battle.Side.PLAYER:
			pounced = true
	assert_true(hid, "旧纸箱开场应跳过一拍（躲藏）")
	assert_false(pounced, "旧纸箱现身不触发我方扑击")


func test_receive_item_skips_occupied_piece_max_one_each() -> void:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	assert_true(run.debug("force_shop_event", {"id": "box_delivery"}))
	assert_true(run.accept_shop_event())
	var box_idx := -1
	for i in run.shop_offers().size():
		if str(run.shop_offers()[i].get("item_id", "")) == "old_box":
			box_idx = i
			break
	assert_gte(box_idx, 0, "纸箱到货后应有旧纸箱")
	run.debug("set_gold", {"amount": 20})
	assert_true(run.buy_shop_slot(box_idx))
	var left := run.field_piece(Board.Slot.FRONT_LEFT)
	var right := run.field_piece(Board.Slot.FRONT_RIGHT)
	assert_eq(str(left.get("item_id", "")), "dried_fish", "已有饰品的棋不会被第二件覆盖")
	assert_eq(str(right.get("item_id", "")), "old_box", "第二件装到没有饰品的棋")


func test_merge_inherits_one_item_and_extras_return_to_bench() -> void:
	## 2 合 1：两只 1★ 柯基各挂 1 件饰品（小鱼干在前左、旧纸箱在备战），
	## 第二只上场即合成 → 2★ 只继承 1 件（收割按格位顺序先收前左的小鱼干），旧纸箱回备战席成纯饰品。
	var run := _loop()
	_skip(run)
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true}))
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	assert_true(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true}))
	assert_eq(run.bench_count(), 1)
	assert_true(run.debug("equip_bench_item", {"index": 0, "item_id": "old_box"}))
	## 第二只上场触发 2 合 1（两件饰品都已挂好）
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	var merged_star := 0
	var merged_item := ""
	var loose_items := 0
	for slot in Board.SLOT_COUNT:
		var p: Dictionary = run.field_piece(slot)
		if p.is_empty():
			continue
		if str(p.get("unit_id", "")) == "corgi_wiggle":
			merged_star = int(p.get("star", 1))
			merged_item = str(p.get("item_id", ""))
	for i in run.bench_count():
		var b := run.bench_piece(i)
		if str(b.get("unit_id", "")) == "corgi_wiggle":
			merged_star = maxi(merged_star, int(b.get("star", 1)))
			merged_item = str(b.get("item_id", ""))
		elif str(b.get("item_id", "")) != "":
			loose_items += 1
	assert_eq(merged_star, 2, "2 合 1 应升到 2 星")
	assert_eq(merged_item, "dried_fish", "合成体只继承 1 件饰品（先收前左那只的）")
	assert_eq(loose_items, 1, "多余 1 件饰品回备战席成纯饰品")
	var loose_id := ""
	for i in run.bench_count():
		var b2 := run.bench_piece(i)
		if str(b2.get("unit_id", "")) == "":
			loose_id = str(b2.get("item_id", ""))
	assert_eq(loose_id, "old_box", "被挤下的那件回备战席")
