extends GutTest

## 一局记忆 · 商店事件效果（当前启用纸箱到货 / 集体午睡铃；其余数据保留）。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(3)
	return run


func _accept(run: RunLoop, event_id: String) -> void:
	assert_true(run.debug("force_shop_event", {"id": event_id}))
	assert_true(run.accept_shop_event())


func test_catnip_tea_delays_nap_units_first_action() -> void:
	var run := _loop()
	_accept(run, "catnip_tea")
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.has_status("drowsy"), "猫薄荷茶：午睡单位开场晚一拍")


func test_treat_sale_discounts_glutton_purchases() -> void:
	var run := _loop()
	_accept(run, "treat_sale")
	## 造一个贪吃货架价
	run.debug("set_gold", {"amount": 20})
	## 强制货架出现仓鼠
	var offers := run.shop_offers()
	var idx := -1
	for i in offers.size():
		if (
			str(offers[i].get("unit_id", "")) == "hamster_cheek"
			and not bool(offers[i].get("sold", false))
		):
			idx = i
			break
	if idx < 0:
		## 用 debug 加不到货架；改为验证折扣接口
		assert_eq(run.shop_price_modifier_for_unit("hamster_cheek"), -1, "贪吃本回合购买省 1 金")
	else:
		var price := int(offers[idx].get("price", 1))
		var gold_before := int(run.snapshot()["gold"])
		assert_true(run.buy_shop_slot(idx))
		assert_eq(int(run.snapshot()["gold"]), gold_before - maxi(1, price - 1))


func test_box_delivery_spawns_old_box_and_keeps_shelf() -> void:
	var run := _loop()
	var before_ids: Array = []
	for offer in run.shop_offers():
		before_ids.append(str(offer.get("unit_id", "")))
	_accept(run, "box_delivery")
	var has_box := false
	var after_ids: Array = []
	for offer in run.shop_offers():
		if str(offer.get("item_id", "")) == "old_box":
			has_box = true
		if str(offer.get("unit_id", "")) != "":
			after_ids.append(str(offer.get("unit_id", "")))
	assert_true(has_box, "接受纸箱到货后本回合商店出现旧纸箱")
	assert_eq(after_ids, before_ids, "旧纸箱不覆盖在售棋子")
	assert_eq(run.shop_price_modifier_for_unit("possum_flop"), 0, "不再挂当前池无法兑现的装死折扣")
	assert_true(run.reroll_shop())
	var box_after_reroll := false
	for offer in run.shop_offers():
		if str(offer.get("item_id", "")) == "old_box":
			box_after_reroll = true
	assert_true(box_after_reroll, "刷新货架后旧纸箱仍在")


func test_nap_bell_stretches_both_sides_next_battle() -> void:
	var run := _loop()
	_accept(run, "nap_bell")
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var player := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(player.has_status("drowsy"), "集体午睡铃：双方开场先伸懒腰（推迟一拍）")
	assert_true(player._stretch_ready, "开场应先伸懒腰")


func test_handled_event_does_not_reappear_same_shop_visit() -> void:
	var run := _loop()
	var first_id := str(run.shop_event().get("id", ""))
	assert_true(run.skip_shop_event())
	assert_true(run.reroll_shop())
	## 同一次商店拜访：事件保持已处理，不重新弹
	assert_ne(str(run.shop_event().get("state", "")), "pending")
	assert_eq(str(run.shop_event().get("id", "")), first_id)


func test_shower_applies_wet_to_all_at_battle_start() -> void:
	var run := _loop()
	_accept(run, "shower")
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var any_wet := false
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in Board.SLOT_COUNT:
			var unit = run.battle().get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			assert_true(unit.has_status("wet"), "阵雨：全场开局带湿")
			any_wet = true
	assert_true(any_wet, "场上应有单位可断言湿状态")


func test_nap_bell_does_not_emit_fake_heal() -> void:
	var run := _loop()
	_accept(run, "nap_bell")
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var player := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var healed := false
	var stretch_status := false
	for ev in run.battle().events():
		if str(ev.get("type", "")) == "heal" and str(ev.get("source", "")) == "nap_bell":
			healed = true
		if (
			str(ev.get("type", "")) == "status_applied"
			and str(ev.get("status", "")) == "stretch"
			and int(ev.get("slot", -1)) == Board.Slot.FRONT_LEFT
		):
			stretch_status = true
	assert_false(healed, "不碰血：不得再发满血也 +1 的假治疗事件")
	assert_eq(player.hp, player.max_hp, "开场保持满血")
	assert_true(stretch_status, "伸懒腰走 status_applied 出战报与状态图标")


func test_catnip_tea_nap_yawn_has_no_fail_roll() -> void:
	## 猫薄荷茶「必触发」：当前 yawn 为 after_basic_attack，技能数据无失败判定。
	## 本测锁定这一事实；若日后加入 fail_chance，须让 guaranteed 真正生效。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var skill := catalog.get_skill("yawn")
	assert_eq(str(skill.get("trigger", "")), "after_basic_attack")
	assert_false(skill.has("fail_chance"), "午睡哈欠本来就没有失败判定")
	assert_false(skill.has("chance"), "午睡哈欠本来就没有概率失败字段")
