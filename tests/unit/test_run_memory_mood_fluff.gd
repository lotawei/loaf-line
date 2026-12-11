extends GutTest

## 一局记忆 · 小情绪与并肩绒球。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(11)
	return run


func _skip(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func test_yawned_unit_gets_stretch_delay_and_shield_next_battle() -> void:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	## 敌方会打哈欠：把棉棉放到敌方计划外——直接开战让玩家水獭被对面哈欠
	## 更稳：玩家棉棉打哈欠对面；我们测的是「被哈欠」的玩家单位。
	## 放两只玩家：仓鼠（低威胁）+ 水獭，再手动给水獭打上 yawned mood。
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)  # otter
	run.place_from_bench(0, Board.Slot.BACK_LEFT)  # cotton（备用）
	## 直接标记 mood 并走下场
	var piece: Dictionary = run.field_piece(Board.Slot.FRONT_LEFT)
	## field_piece 返回副本，用 debug 接口
	assert_true(run.debug("mark_mood_yawned", {"slot": Board.Slot.FRONT_LEFT}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	## 本场先随便结束
	run.debug("finish_battle", {"won": true})
	## 若 begin 已消费 mood，需要在结算前标记；改测：结算后标记再下场
	assert_true(run.return_to_shop())
	_skip(run)
	## 重新标记备战/场上 mood 并开战
	## 场上应还留着水獭
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel")
	assert_true(run.debug("mark_mood_yawned", {"slot": Board.Slot.FRONT_LEFT}))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.has_status("drowsy"), "被哈欠过：首动推迟一拍")
	assert_eq(unit._shield_value(), 1, "薄护盾挡 1 点")
	assert_true(unit._stretch_ready, "开场先伸懒腰")


func test_adjacent_pair_two_battles_triggers_fluff_heal() -> void:
	var run := _loop()
	_skip(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	## 两场都存活
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())
	_skip(run)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_RIGHT), "hamster_cheek")
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	## 并肩应开场互舔 +1 血；满血看事件
	var ev := run.battle().events()
	var fluff_heals := 0
	for e in ev:
		if str(e.get("type", "")) == "heal" and str(e.get("source", "")) == "fluff":
			fluff_heals += 1
	assert_gte(fluff_heals, 2, "并肩绒球开场应互相治疗")
	run.debug("finish_battle", {"won": true})
	assert_true(
		(
			str(run.settle_info().get("consequence", "")).contains("并肩")
			or str(run.settle_info().get("consequence", "")).contains("绒球")
		),
		"结算应提到并肩绒球"
	)


func test_fed_glutton_mood_discounts_snack_when_present() -> void:
	var run := _loop()
	_skip(run)
	assert_true(run.debug("set_gold", {"amount": 20}))
	## 先刷出零食，再点小情绪减价（模拟「下回合已有零食」）
	assert_true(run.debug("prime_snack_mood", {}))
	assert_true(run.reroll_shop())
	var snack_idx := -1
	var base_price := 0
	for i in run.shop_offers().size():
		var offer: Dictionary = run.shop_offers()[i]
		if str(offer.get("item_id", "")) == "dried_fish":
			snack_idx = i
			base_price = int(offer.get("price", 2))
			break
	assert_gte(snack_idx, 0, "有零食时应能看到小鱼干")
	## force 已在 reroll 消费；减价标记应仍在本回合商店生效
	var paid := run.shop_price_for_offer(run.shop_offers()[snack_idx])
	assert_eq(paid, maxi(1, base_price - 1), "有零食则售价少 1 金（最低 1）")


func test_fed_glutton_mood_forces_snack_when_absent() -> void:
	var run := _loop()
	_skip(run)
	assert_true(run.debug("prime_snack_mood", {}))
	assert_true(run.reroll_shop())
	var has_snack := false
	for offer in run.shop_offers():
		if str(offer.get("item_id", "")) == "dried_fish":
			has_snack = true
	assert_true(has_snack, "无零食时必刷出 1 件小鱼干")
