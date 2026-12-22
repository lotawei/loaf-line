extends GutTest

## 商店 / 事件 / 买卖 / 备战席动作拆到 view/run_demo_shop_actions.gd 后的契约：
## 七个主动作（接受/跳过事件、买入、一键上阵、出售、刷新、主 CTA）与迁出的
## 选中/备战席/提示条 helper 行为不变；run_demo._on_* 只留一行委托。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return demo


func _skip_event(demo: Node) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	demo._refresh_phase()


func _put_unit_offer(run: RunLoop, slot: int, unit_id: String) -> void:
	## 把货架指定格换成一只确定棋子（走真实买入路径）。
	run._shop[slot] = {
		"unit_id": unit_id,
		"item_id": "",
		"name": unit_id,
		"star": 1,
		"price": 1,
		"sold": false,
		"frozen": false,
	}
	run._memory.ensure_shop_frozen_flags()


func _put_item_offer(run: RunLoop, slot: int, item_id: String) -> void:
	run._shop[slot] = run._memory.make_item_offer(item_id)
	run._memory.ensure_shop_frozen_flags()


func test_accept_and_skip_event_update_state_and_log() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("force_shop_event", {"id": "nap_bell"})))
	demo._refresh_phase()
	demo._on_accept_event()
	assert_eq(str(run.shop_event().get("state", "")), "accepted", "接受事件规则不变")
	assert_true(demo._toast.is_active(), "风味旁白 toast 仍弹出")
	assert_eq(demo._toast.line_text(), "铃声一响，整座公园都打了个盹。", "接受后 flavor_accept 旁白")
	## 事件已处理再接受 → 走失败日志分支
	demo._on_accept_event()
	assert_eq(demo._log_lines.back(), I18n.t("battle.oplog.accept_fail"))
	## 新事件走跳过
	var demo2 := await _demo()
	var run2: RunLoop = demo2._run
	assert_true(bool(run2.debug("force_shop_event", {"id": "box_delivery"})))
	demo2._refresh_phase()
	demo2._on_skip_event()
	assert_eq(str(run2.shop_event().get("state", "")), "skipped", "跳过事件规则不变")
	assert_eq(demo2._toast.line_text(), "纸箱在门口搁了一天，没人钻进去。", "跳过后 flavor_skip 旁白")
	demo2._on_skip_event()
	assert_eq(demo2._log_lines.back(), I18n.t("battle.oplog.skip_fail"))


func test_buy_unit_selects_bench_and_logs_hint() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("set_gold", {"amount": 20})
	_put_unit_offer(run, 0, "otter_towel")
	demo._refresh_phase()
	demo._on_buy(0)
	assert_true(bool(run.shop_offers()[0].get("sold", false)), "货架第 0 格已售")
	assert_eq(demo._selected_bench, run.bench_count() - 1, "买到后选中末位备战席")
	assert_false(demo._skill_info != null and demo._skill_info.panel.is_open(), "买到后不弹详情浮层")
	## 买不起的槽位 → 失败日志分支
	_put_unit_offer(run, 1, "otter_towel")
	run.debug("set_gold", {"amount": 0})
	demo._refresh_phase()
	demo._on_buy(1)
	assert_eq(demo._log_lines.back(), I18n.t("battle.oplog.buy_fail"))


func test_buy_item_auto_equips_toast_and_clears_selection() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	run.debug("set_gold", {"amount": 20})
	demo._refresh_phase()
	demo._selected_bench = 1
	_put_item_offer(run, 0, "warm_pad")
	demo._refresh_phase()
	demo._on_buy(0)
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "warm_pad", "买入即自动穿戴")
	var toast: ItemEquipToast = demo._toast
	assert_true(toast.is_active(), "穿戴提示条仍弹出")
	assert_eq(toast.line_text(), "暖垫 → 水獭毛巾")
	assert_eq(demo._selected_bench, -1, "买饰品后清空选中")
	assert_eq(demo._selected_field, -1)


func test_auto_place_empty_toast_and_deploys_bench() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	_skip_event(demo)
	demo._on_auto_place()
	assert_eq(demo._toast.line_text(), I18n.t("battle.auto_place_empty_toast"), "空场 toast")
	assert_true(demo._toast.is_active())
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	demo._refresh_phase()
	demo._selected_bench = 0
	demo._on_auto_place()
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "一键上阵落到前左")
	assert_eq(demo._selected_bench, -1, "上阵后清空选中")


func test_sell_pick_hint_field_and_bench_flow() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	_skip_event(demo)
	demo._on_sell()
	assert_eq(demo._log_lines.back(), I18n.t("battle.oplog.pick_before_sell"), "未选先提示")
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	demo._selected_field = Board.Slot.FRONT_LEFT
	demo._refresh_phase()
	var price: int = run.sell_price_for("field", Board.Slot.FRONT_LEFT)
	var gold_before := int(run.snapshot()["gold"])
	demo._on_sell()
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "场上棋子已卖")
	assert_eq(int(run.snapshot()["gold"]), gold_before + price, "卖出加金")
	assert_gte(price, 1)
	assert_eq(demo._selected_field, -1, "卖后清空选中")
	## 备战席路径
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1, "skip_merge": true})
	demo._refresh_phase()
	demo._selected_bench = run.bench_count() - 1
	var bprice: int = run.sell_price_for("bench", demo._selected_bench)
	gold_before = int(run.snapshot()["gold"])
	demo._on_sell()
	assert_eq(int(run.snapshot()["gold"]), gold_before + bprice, "备战席卖出加金")
	assert_eq(demo._selected_bench, -1)


func test_reroll_deducts_gold_and_replaces_offers() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	_skip_event(demo)
	run.debug("set_gold", {"amount": 20})
	demo._refresh_phase()
	var cost: int = RunEconomy.reroll_cost()
	var before: Array = []
	for offer in run.shop_offers():
		before.append(str(offer.get("unit_id", "")) + "|" + str(offer.get("item_id", "")))
	demo._on_reroll()
	assert_eq(int(run.snapshot()["gold"]), 20 - cost, "刷新扣金")
	var after: Array = []
	for offer in run.shop_offers():
		after.append(str(offer.get("unit_id", "")) + "|" + str(offer.get("item_id", "")))
	assert_ne(before, after, "货架内容换新")
	## 金币不够 → 失败日志分支
	run.debug("set_gold", {"amount": 0})
	demo._refresh_phase()
	demo._on_reroll()
	assert_eq(demo._log_lines.back(), I18n.t("battle.oplog.reroll_fail"))


func test_shop_cta_auto_place_block_and_start_battle() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	## 空场 → 一键上阵
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	demo._refresh_phase()
	demo._on_shop_cta()
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "空场 CTA 一键上阵")
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "上阵后仍在商店")
	## 有棋 + 事件未处理 → 阻断并提示
	assert_false(run.shop_event_resolved())
	demo._on_shop_cta()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "事件未处理不开战")
	assert_true(demo._event_label.text.find("请先接受或跳过") >= 0, "事件条给出提示")
	## 处理事件后 → 直接开战
	demo._on_skip_event()
	demo._on_shop_cta()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "CTA 直接开战")


func test_run_demo_delegates_and_moved_helpers_still_invoke() -> void:
	var demo := await _demo()
	_skip_event(demo)
	assert_true("_run" in demo and "_shop_sheet" in demo and "_event_label" in demo)
	demo._toast_show("test-line")
	assert_eq(demo._toast.line_text(), "test-line", "run_demo._toast_show 委托 toast_show")
	demo._clear_selection()
	assert_eq(demo._selected_bench, -1)
	assert_eq(demo._selected_field, -1)
	## 备战席短按仍可选中（bench_pressed 迁出后信号与直调路径不变）
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1, "skip_merge": true})
	demo._refresh_phase()
	demo._on_bench_pressed(0)
	assert_eq(demo._selected_bench, 0, "点备战席选中该格")
	demo._refresh_selection_chrome()
	demo._on_bench_pressed(0)
	assert_eq(demo._selected_bench, -1, "再点同一只取消选中")
