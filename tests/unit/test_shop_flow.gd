extends GutTest

## 商店主流程（去掉 LINEUP 中间页）：
##   空场主按钮=一键上阵（备战席也没棋则禁用+tooltip）；场上有棋主按钮=开始本回合→直接开战；
##   事件未处理时主按钮禁用并提示先接受/跳过；手动布阵（点备战再点格子）保留；
##   旧 go_to_lineup / 战斗中断续玩在 view 都收回商店，不展示 lineup 画面；
##   回归：货架卡只有「买下之后」才显示已售。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo(leader: String = "") -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	if leader != "":
		demo.pending_leader_id = leader
	add_child_autofree(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return demo


func _skip_event(demo: Node) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	demo._refresh_phase()


func _sold_tags(demo: Node) -> int:
	var n := 0
	for child in demo._shop_row.get_children():
		if child is Button and not child.is_queued_for_deletion():
			if child.find_child("SoldTag", true, false) != null:
				n += 1
	return n


func _live_offer_buttons(demo: Node) -> Array:
	var out: Array = []
	for child in demo._shop_row.get_children():
		if child is Button and not child.is_queued_for_deletion():
			out.append(child)
	return out


func _bench_button(demo: Node, index: int) -> Button:
	var live: Array = []
	for child in demo._shop_bench_row.get_children():
		if child is Button and not child.is_queued_for_deletion():
			live.append(child)
	return live[index] as Button


func _player_slot_button(demo: Node, slot: int) -> Button:
	for child in demo._player_slots[slot].get_children():
		if child is Button:
			return child
	return null


func test_empty_shop_cta_is_auto_place_disabled_when_nothing_to_place() -> void:
	var demo: Node = await _demo()
	_skip_event(demo)
	await get_tree().process_frame
	var sheet: ShopSheet = demo._shop_sheet
	assert_eq(sheet.go.text, ShopSheet.cta_auto(), "空场主按钮=一键上阵")
	assert_true(sheet.go.disabled, "场上无棋且备战席也没棋 → 一键上阵禁用")
	assert_true(
		sheet.go.tooltip_text.find("备战席") >= 0, "禁用 tooltip 说明原因：%s" % sheet.go.tooltip_text
	)
	assert_false(sheet.auto.is_visible_in_tree(), "主按钮已是一键上阵时不重复摆第二个")
	assert_true(bool(demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	demo._refresh_phase()
	await get_tree().process_frame
	assert_false(sheet.go.disabled, "备战席有棋时一键上阵可用")
	assert_true(
		sheet.go.tooltip_text.find("空位") >= 0, "可用 tooltip 说明会自动上阵：%s" % sheet.go.tooltip_text
	)


func test_shop_cta_auto_place_then_start_battle_without_lineup() -> void:
	var demo: Node = await _demo("warm_pad_keeper")
	var run: RunLoop = demo._run
	await get_tree().process_frame
	var sheet: ShopSheet = demo._shop_sheet
	## 事件未处理：空场主按钮仍是一键上阵，点了就上阵（不离开商店）
	assert_false(run.shop_event_resolved())
	assert_eq(sheet.go.text, ShopSheet.cta_auto())
	assert_false(sheet.go.disabled, "一键上阵不受事件约束（和旧次按钮一致）")
	sheet.go.pressed.emit()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "一键上阵后仍在商店")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "snore_cotton", "起始宠物被自动上阵")
	## 有棋 + 事件未处理：主按钮变开始本回合但禁用，提示先接受/跳过
	assert_eq(sheet.go.text, ShopSheet.cta_start())
	assert_true(sheet.go.disabled, "事件未处理时开始本回合禁用")
	assert_true(
		sheet.go.tooltip_text.find("接受") >= 0 or sheet.go.tooltip_text.find("跳过") >= 0,
		"tooltip 提示先处理事件：%s" % sheet.go.tooltip_text
	)
	demo._on_shop_cta()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "未处理事件点主按钮不开战")
	assert_true(demo._event_label.text.find("请先接受或跳过") >= 0, "事件条给出提示")
	## 处理事件后：主按钮可用，点击直接进战斗，不出现 LINEUP 屏
	demo._on_skip_event()
	await get_tree().process_frame
	assert_false(sheet.go.disabled, "事件处理后开始本回合可用")
	sheet.go.pressed.emit()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "开始本回合直接开战")
	assert_false(demo._shop_card.is_visible_in_tree(), "开战后商店收起")
	assert_null(demo.find_child("LineupActions", true, false), "没有 LINEUP 中间页动作栏")
	assert_null(demo.find_child("LineupDock", true, false), "没有 LINEUP 中间页底座")


func test_manual_placement_in_shop_keeps_click_click_gestures() -> void:
	var demo: Node = await _demo()
	_skip_event(demo)
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})))
	demo._refresh_phase()
	await get_tree().process_frame
	var sheet: ShopSheet = demo._shop_sheet
	assert_eq(sheet.go.text, ShopSheet.cta_auto(), "空场主按钮还是一键上阵")
	_bench_button(demo, 0).pressed.emit()
	await get_tree().process_frame
	assert_eq(demo._selected_bench, 0, "商店里点备战席棋子只选中")
	_player_slot_button(demo, Board.Slot.BACK_LEFT).pressed.emit()
	await get_tree().process_frame
	assert_eq(run.field_unit_id(Board.Slot.BACK_LEFT), "corgi_wiggle", "再点棋盘格子放上去")
	assert_eq(demo._selected_bench, -1, "放完清掉选中")
	assert_eq(sheet.go.text, ShopSheet.cta_start(), "场上有棋后主按钮变开始本回合")
	assert_true(sheet.auto.is_visible_in_tree(), "有棋后保留次按钮一键上阵（补位用）")
	assert_true(sheet.auto.disabled, "备战席空时补位一键上阵置灰")


func test_lineup_phase_is_mapped_back_to_shop_by_view() -> void:
	var demo: Node = await _demo()
	_skip_event(demo)
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup(), "sim 旧入口仍可进 LINEUP")
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "view 统一收回商店，不展示 LINEUP")
	assert_true(demo._shop_card.is_visible_in_tree(), "商店卡片可见")
	assert_eq(demo._shop_sheet.go.text, ShopSheet.cta_start(), "主按钮=开始本回合")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "阵型保留")
	assert_null(demo.find_child("LineupActions", true, false))
	demo._shop_sheet.go.pressed.emit()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "再点主按钮直接开战")


func test_battle_breakpoint_resume_lands_in_shop_not_lineup() -> void:
	## 战斗中被打断的存档恢复后 sim 回到 LINEUP；view 必须把玩家直接放回商店。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var source := RunLoop.new(catalog)
	source.start_run(7)
	assert_true(source.apply_leader("warm_pad_keeper"))
	if str(source.shop_event().get("state", "")) == "pending":
		assert_true(source.skip_shop_event())
	source.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	assert_true(source.place_from_bench(source.bench_count() - 1, Board.Slot.FRONT_LEFT))
	assert_true(source.go_to_lineup())
	assert_true(source.begin_battle())
	var snapshot := RunSnapshot.capture(source)

	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_resume_snapshot = snapshot
	add_child_autofree(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	var run: RunLoop = demo._run
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP, "续玩落在商店（不是 LINEUP 屏）")
	assert_true(demo._shop_card.is_visible_in_tree(), "商店界面可见")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "开战前阵型保留")
	assert_eq(demo._shop_sheet.go.text, ShopSheet.cta_start(), "主按钮=开始本回合，由玩家决定何时开战")
	assert_null(demo.find_child("LineupActions", true, false), "没有 LINEUP 中间页")
	demo._shop_sheet.go.pressed.emit()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "点开始本回合重新开战")


func test_shop_offers_show_sold_only_after_buying_regression() -> void:
	var demo: Node = await _demo("warm_pad_keeper")
	_skip_event(demo)
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("set_gold", {"amount": 30})))
	demo._refresh_phase()
	await get_tree().process_frame
	## 新开回合：五张卡都未售
	var offers: Array = run.shop_offers()
	assert_eq(offers.size(), 5)
	for o in offers:
		assert_false(bool(o.get("sold", false)), "未买之前不得出现已售")
	assert_eq(_sold_tags(demo), 0, "五张货架卡都不显示「已售」")
	assert_eq(_live_offer_buttons(demo).size(), 5)
	## 买第 0 张：只有它变已售
	var btn0: Button = _live_offer_buttons(demo)[0] as Button
	btn0.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	offers = run.shop_offers()
	assert_true(bool(offers[0].get("sold", false)), "买下的第 0 格 sold=true")
	assert_eq(str(offers[0].get("unit_id", "")), "", "买下后清空 unit_id")
	assert_eq(str(offers[0].get("name", "")), "", "买下后清空 name")
	for i in range(1, offers.size()):
		assert_false(bool(offers[i].get("sold", false)), "第 %d 格未买仍待售" % i)
	assert_eq(_sold_tags(demo), 1, "只有已买那张卡显示「已售」")
	## 刷新商店：新货架全部待售
	demo._on_reroll()
	await get_tree().process_frame
	await get_tree().process_frame
	for o in run.shop_offers():
		assert_false(bool(o.get("sold", false)), "刷新后不得保留已售")
	assert_eq(_sold_tags(demo), 0, "刷新后无「已售」卡")
	## 买一张后拍快照恢复：已售状态保持一致，未买不变成已售
	var b1: Button = _live_offer_buttons(demo)[0] as Button
	b1.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_sold_tags(demo), 1)
	var snapshot := RunSnapshot.capture(run)
	var restored := RunLoop.new(demo._catalog)
	assert_true(RunSnapshot.restore(restored, snapshot))
	var sold_count := 0
	for o in restored.shop_offers():
		if bool(o.get("sold", false)):
			sold_count += 1
	assert_eq(sold_count, 1, "恢复后只有已买那张是已售")
	## 打完一场回新回合：货架重新全待售
	if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
		for bi in run.bench_count():
			if str(run.bench_piece(bi).get("unit_id", "")) != "":
				run.place_from_bench(bi, Board.Slot.FRONT_LEFT)
				break
	demo._refresh_phase()
	demo._shop_sheet.go.pressed.emit()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE)
	run.debug("finish_battle", {"won": true})
	demo._refresh_phase()
	demo._on_settle_pressed()
	await get_tree().process_frame
	_skip_event(demo)
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["round_index"]), 2)
	for o in run.shop_offers():
		assert_false(bool(o.get("sold", false)), "新回合货架不得残留已售")
	assert_eq(_sold_tags(demo), 0, "新回合五张卡都待售")
