extends GutTest

## sim/run_shop_actions.gd（从 sim/run_loop.gd 迁出的商店 / 买卖 / 上阵 / 挪位 / 合成动作块）直测 +
## RunLoop 薄委托 / 字段契约。规则与原实现一致：不新开 public 入口、不新增 RunLoop public 方法、
## 不改 RNG 调用顺序 / 规则语义。


func _loop(seed_value: int = 7) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _put_unit_offer(run: RunLoop, slot: int, unit_id: String) -> void:
	run._shop[slot] = {
		"unit_id": unit_id,
		"item_id": "",
		"name": unit_id,
		"star": 1,
		"price":
		RunEconomy.price_for_rarity(str(run._catalog.get_unit(unit_id).get("rarity", "common"))),
		"sold": false,
		"frozen": false,
	}
	run._memory.ensure_shop_frozen_flags()


func _put_item_offer(run: RunLoop, slot: int, item_id: String) -> void:
	run._shop[slot] = run._memory.make_item_offer(item_id)
	run._memory.ensure_shop_frozen_flags()


func _loose_items(run: RunLoop) -> Array:
	var out: Array = []
	for i in run.bench_count():
		var b := run.bench_piece(i)
		if str(b.get("unit_id", "")) == "" and str(b.get("item_id", "")) != "":
			out.append(i)
	return out


func test_buy_shop_slot_unit_and_item_through_helper() -> void:
	var run := _loop()
	run.debug("set_gold", {"amount": 20})
	_put_unit_offer(run, 0, "otter_towel")
	var gold_before: int = run._gold
	assert_true(RunShopActions.buy_shop_slot(run, 0), "helper 直调买入棋子")
	assert_true(bool(run.shop_offers()[0].get("sold", false)), "买后置已售")
	assert_eq(run.shop_offers()[0].get("unit_id", "x"), "", "已售清空 unit_id")
	assert_lt(run._gold, gold_before, "扣除金币")
	assert_false(RunShopActions.buy_shop_slot(run, 0), "已售再买失败")
	_put_item_offer(run, 1, "bandage")
	assert_true(RunShopActions.buy_shop_slot(run, 1), "helper 直调买入饰品")
	assert_false(run.last_item_equip.is_empty(), "饰品买入走 receive_item 记 last_item_equip")
	## 池外/越界/金币不足
	assert_false(RunShopActions.buy_shop_slot(run, 99), "越界失败")
	run.debug("set_gold", {"amount": 0})
	_put_unit_offer(run, 2, "corgi_wiggle")
	assert_false(RunShopActions.buy_shop_slot(run, 2), "金币不足失败")


func test_reroll_shop_costs_and_phase_guard() -> void:
	var run := _loop()
	var cost: int = run._reroll_cost()
	run.debug("set_gold", {"amount": cost})
	assert_true(RunShopActions.reroll_shop(run), "helper 直调刷新")
	assert_eq(run._gold, 0, "扣刷新费")
	assert_false(RunShopActions.reroll_shop(run), "金币不足失败")
	run.debug("set_gold", {"amount": 10})
	run._phase = RunLoop.Phase.BATTLE
	assert_false(RunShopActions.reroll_shop(run), "非 SHOP 相位失败")
	assert_eq(run._gold, 10, "失败不扣钱")


func test_place_from_bench_recall_and_full_bench_swap() -> void:
	var run := _loop()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	assert_true(RunShopActions.place_from_bench(run, 0, Board.Slot.FRONT_LEFT), "helper 直调上阵")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel")
	assert_eq(run.bench_count(), 1, "上阵后少一只")
	## 撤回备战
	assert_true(RunShopActions.recall_field_to_bench(run, Board.Slot.FRONT_LEFT), "撤回备战")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "")
	assert_eq(run.bench_count(), 2)
	## 占位放回备战（撤回后备战顺序 = [hamster_cheek, otter_towel]）
	assert_true(RunShopActions.place_from_bench(run, 0, Board.Slot.FRONT_LEFT))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "hamster_cheek")
	assert_true(RunShopActions.place_from_bench(run, 0, Board.Slot.FRONT_LEFT), "占用格：原棋回备战")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "新棋上阵顶替")
	assert_eq(run.bench_count(), 1, "下来的棋回备战")
	assert_eq(str(run.bench_piece(0).get("unit_id", "")), "hamster_cheek", "原棋回备战、非丢失")
	assert_false(RunShopActions.place_from_bench(run, 5, Board.Slot.FRONT_LEFT), "越界备战索引失败")
	assert_false(RunShopActions.place_from_bench(run, 0, 99), "越界格位失败")


func test_place_from_bench_triggers_merge_two_copies() -> void:
	## 2 合 1：备战两只同名 1★，上阵一只触发合成 2★
	var run := _loop()
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	assert_eq(run.bench_count(), 2)
	assert_true(RunShopActions.place_from_bench(run, 0, Board.Slot.FRONT_LEFT))
	var placed: Dictionary = run.field_piece(Board.Slot.FRONT_LEFT)
	assert_eq(str(placed.get("unit_id", "")), "corgi_wiggle")
	assert_eq(int(placed.get("star", 0)), 2, "上阵触发 _try_merge 合出 2★")
	assert_eq(run.bench_count(), 0, "第二只被吃掉")
	## try_merge 直调同规则
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1, "skip_merge": true})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1, "skip_merge": true})
	RunShopActions.try_merge(run)
	assert_eq(run.bench_count(), 1)
	assert_eq(int(run.bench_piece(0).get("star", 0)), 2)


func test_auto_place_best_fills_empty_slots_by_power() -> void:
	var run := _loop()
	run._bench.clear()
	run._bench.append({"unit_id": "snore_cotton", "star": 1})
	run._bench.append({"unit_id": "possum_flop", "star": 1})
	run._bench.append({"unit_id": "corgi_wiggle", "star": 2})
	var placed := RunShopActions.auto_place_best(run)
	assert_eq(placed, 3, "helper 直调一键上阵")
	assert_eq(run.bench_count(), 0, "备战清空")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "corgi_wiggle", "战力最高落第一空位")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_RIGHT), "snore_cotton")
	assert_eq(run.field_unit_id(Board.Slot.BACK_LEFT), "possum_flop")
	## 填满剩余 2 个空位后再调用返回 0
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	assert_eq(RunShopActions.auto_place_best(run), 2, "填空余下两格")
	assert_eq(run.bench_count(), 0, "满场后备战清空")
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	assert_eq(RunShopActions.auto_place_best(run), 0, "满场不再上阵")
	assert_eq(run.bench_count(), 1, "满场时棋子留备战")


func test_sell_field_bench_and_price_for_refund() -> void:
	var run := _loop()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	var expected_bench := RunShopActions.sell_price_for(run, "bench", 0)
	assert_gt(expected_bench, 0, "备战出售价 > 0")
	assert_eq(expected_bench, RunShopActions.refund_for(run, run.bench_piece(0)))
	var gold_before: int = run._gold
	assert_true(RunShopActions.sell_bench(run, 0), "helper 直调出售备战")
	assert_eq(run._gold, gold_before + expected_bench, "按 refund_for 加金")
	assert_false(RunShopActions.sell_bench(run, 0), "空位再卖失败")
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 2})
	RunShopActions.place_from_bench(run, 0, Board.Slot.FRONT_LEFT)
	var expected_field := RunShopActions.sell_price_for(run, "field", Board.Slot.FRONT_LEFT)
	assert_eq(run._gold, gold_before + expected_bench, "卖备战不重复加金")
	assert_true(RunShopActions.sell_field(run, Board.Slot.FRONT_LEFT))
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "")
	assert_eq(run._gold, gold_before + expected_bench + expected_field)
	assert_eq(RunShopActions.sell_price_for(run, "field", Board.Slot.FRONT_LEFT), 0, "空位卖价 0")
	assert_eq(RunShopActions.sell_price_for(run, "bogus", 0), 0, "未知 kind 返回 0")
	## 卖价严格低于重攒成本（1★ 1 份本体价；3★ 回收 2 份 < 4 份重攒成本）
	assert_eq(
		RunShopActions.refund_for(run, {"unit_id": "otter_towel", "star": 1}),
		RunEconomy.price_for_rarity("common"),
		"1★ 按 1 份本体价回收"
	)
	assert_lt(
		RunShopActions.refund_for(run, {"unit_id": "otter_towel", "star": 3}),
		RunEconomy.price_for_rarity("common") * RunEconomy.merge_cost_copies(3),
		"3★ 卖价严格低于重攒成本"
	)


func test_move_swap_field_and_editable_guards() -> void:
	var run := _loop()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	RunShopActions.place_from_bench(run, 0, Board.Slot.FRONT_LEFT)
	RunShopActions.place_from_bench(run, 0, Board.Slot.FRONT_RIGHT)
	## 挪到空位
	assert_true(RunShopActions.move_field(run, Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE))
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), "otter_towel")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "")
	## 挪到占用格 = 交换
	assert_true(RunShopActions.move_field(run, Board.Slot.BACK_MIDDLE, Board.Slot.FRONT_RIGHT))
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), "hamster_cheek")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_RIGHT), "otter_towel")
	## swap_field 直调
	assert_true(RunShopActions.swap_field(run, Board.Slot.BACK_MIDDLE, Board.Slot.FRONT_RIGHT))
	assert_eq(run.field_unit_id(Board.Slot.BACK_MIDDLE), "otter_towel")
	## 守门：空格 / 同格 / 越界 / 非编辑相位
	assert_false(RunShopActions.move_field(run, Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT))
	assert_false(
		RunShopActions.swap_field(run, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_MIDDLE), "同格失败"
	)
	assert_false(RunShopActions.swap_field(run, Board.Slot.BACK_MIDDLE, 99), "越界失败")
	assert_false(RunShopActions.move_field(run, -1, Board.Slot.BACK_MIDDLE))
	assert_false(RunShopActions.editable_distinct_slots(run, Board.Slot.BACK_MIDDLE, 99))
	assert_true(
		RunShopActions.editable_distinct_slots(run, Board.Slot.BACK_MIDDLE, Board.Slot.FRONT_RIGHT)
	)
	run._phase = RunLoop.Phase.BATTLE
	assert_false(
		RunShopActions.move_field(run, Board.Slot.BACK_MIDDLE, Board.Slot.FRONT_RIGHT), "战斗相位禁止挪位"
	)


func test_loose_item_guard_and_bench_equip_through_helper() -> void:
	var run := _loop()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run._bench.append(run._memory._make_loose_item("bandage"))
	var loose := _loose_items(run)
	assert_eq(loose.size(), 1, "纯饰品散件进备战席")
	assert_true(RunShopActions.is_loose_item(run.bench_piece(int(loose[0]))), "纯饰品识别")
	assert_false(
		RunShopActions.is_loose_item(
			run.bench_piece(0) if int(loose[0]) != 0 else run.bench_piece(1)
		)
	)
	var unit_index := 0 if int(loose[0]) != 0 else 1
	var unit_id := str(run.bench_piece(unit_index).get("unit_id", ""))
	assert_eq(unit_id, "otter_towel")
	assert_true(
		RunShopActions.equip_bench_loose_item(run, int(loose[0]), unit_index), "helper 直调备战席装配"
	)
	assert_eq(_loose_items(run).size(), 0, "饰品已装到备战席棋上")
	var found := false
	for i in run.bench_count():
		var b := run.bench_piece(i)
		if str(b.get("unit_id", "")) == "otter_towel":
			found = str(b.get("item_id", "")) == "bandage"
	assert_true(found, "bandage 挂到 otter_towel")
	## 纯饰品上阵：只能装到场上没饰品的棋，不占格
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	var hamster_index := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "hamster_cheek":
			hamster_index = i
	assert_gte(hamster_index, 0)
	RunShopActions.place_from_bench(run, hamster_index, Board.Slot.FRONT_LEFT)
	run._bench.append(run._memory._make_loose_item("dried_fish"))
	var loose2 := _loose_items(run)
	assert_eq(loose2.size(), 1)
	assert_true(
		RunShopActions.place_from_bench(run, int(loose2[0]), Board.Slot.FRONT_LEFT),
		"纯饰品点场上棋 = 装备不换下"
	)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "hamster_cheek")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "dried_fish")


func test_run_loop_thin_delegates_and_source_contract() -> void:
	var loop_src := FileAccess.get_file_as_string("res://sim/run_loop.gd")
	var lines := loop_src.split("\n")
	assert_lte(lines.size(), 1000, "run_loop.gd 迁出后 ≤1000 行")
	var delegates := {
		"buy_shop_slot": "RunShopActions.buy_shop_slot(self, index)",
		"reroll_shop": "RunShopActions.reroll_shop(self)",
		"place_from_bench": "RunShopActions.place_from_bench(self, bench_index, slot)",
		"auto_place_best": "RunShopActions.auto_place_best(self)",
		"sell_field": "RunShopActions.sell_field(self, slot)",
		"sell_bench": "RunShopActions.sell_bench(self, index)",
		"sell_price_for": "RunShopActions.sell_price_for(self, kind, index)",
		"_refund_for": "RunShopActions.refund_for(self, piece)",
		"recall_field_to_bench": "RunShopActions.recall_field_to_bench(self, slot)",
		"move_field": "RunShopActions.move_field(self, from_slot, to_slot)",
		"swap_field": "RunShopActions.swap_field(self, slot_a, slot_b)",
		"_editable_distinct_slots": "RunShopActions.editable_distinct_slots(self, slot_a, slot_b)",
		"_try_merge": "RunShopActions.try_merge(self)",
		"_equip_bench_loose_item":
		"RunShopActions.equip_bench_loose_item(self, item_index, target_index)",
		"_is_loose_item": "RunShopActions.is_loose_item(piece)",
	}
	for fn in delegates:
		assert_true(loop_src.contains("RunShopActions."), "run_loop 引用 RunShopActions")
		assert_true(loop_src.contains(str(delegates[fn])), "委托保留：%s" % fn)
		assert_true(loop_src.contains("func %s(" % fn), "同名薄委托保留：%s" % fn)
	var helper_src := FileAccess.get_file_as_string("res://sim/run_shop_actions.gd")
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("RunLoop"), "helper 代码不反向引用 RunLoop：%s" % code)
	assert_true(helper_src.contains("class_name RunShopActions"))
	assert_true(helper_src.contains("static func buy_shop_slot(host, index: int) -> bool:"))
	## 迁出的实现体不应留在 run_loop（抽查关键注释/字面量）
	assert_false(
		loop_src.contains("_memory.ensure_shop_frozen_flags()\n\t_shop_frozen[index] = false"),
		"买入实现已迁出"
	)
	assert_false(loop_src.contains("_shop_item_offers_forced.erase(item_id)"), "饰品买断实现已迁出")
