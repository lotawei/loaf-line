extends GutTest

## 一局记忆 · 五条商店事件全部启用并真正生效（接受生效 / 跳过不生效 / 只本场或本回合 / 互不串味）。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(3)
	return run


func _accept(run: RunLoop, event_id: String) -> void:
	assert_true(run.debug("force_shop_event", {"id": event_id}))
	assert_true(run.accept_shop_event())


func _place(run: RunLoop, unit_id: String, slot: int) -> void:
	assert_true(bool(run.debug("add_bench", {"unit_id": unit_id, "star": 1})))
	assert_true(run.place_from_bench(run.bench_count() - 1, slot))


func _start_battle(run: RunLoop) -> Battle:
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	return run.battle()


func _event_seen(battle: Battle, predicate: Callable, limit: int = 30) -> bool:
	for _i in limit:
		for ev in battle.events():
			if bool(predicate.call(ev)):
				return true
		if battle.is_finished() or not battle.step():
			break
	for ev in battle.events():
		if bool(predicate.call(ev)):
			return true
	return false


func _glutton_offer() -> Dictionary:
	## 池内贪吃且原价 ≥ 2 的只有浣熊（稀有 3 金），折后能看出差价。
	return {
		"unit_id": "raccoon_balance",
		"item_id": "",
		"name": "浣熊",
		"star": 1,
		"price": 3,
		"sold": false,
		"frozen": false,
	}


func _non_glutton_offer() -> Dictionary:
	return {
		"unit_id": "capybara_drift",
		"item_id": "",
		"name": "水豚",
		"star": 1,
		"price": 2,
		"sold": false,
		"frozen": false,
	}


func _is_front_left_skip_drowsy(ev: Dictionary) -> bool:
	return (
		str(ev.get("type", "")) == "skip"
		and str(ev.get("reason", "")) == "drowsy"
		and int(ev.get("side", -1)) == Battle.Side.PLAYER
		and int(ev.get("slot", -1)) == Board.Slot.FRONT_LEFT
	)


func _is_player_nap_yawn(ev: Dictionary) -> bool:
	return (
		str(ev.get("type", "")) == "habit"
		and str(ev.get("effect", "")) == "yawn_after_action"
		and int(ev.get("source_side", -1)) == Battle.Side.PLAYER
	)


func _is_player_wet_sponge(ev: Dictionary) -> bool:
	return (
		str(ev.get("type", "")) == "combo"
		and str(ev.get("combo_id", "")) == "wet_sponge"
		and int(ev.get("side", -1)) == Battle.Side.PLAYER
	)


func test_catnip_tea_delays_nap_units_first_action() -> void:
	var run := _loop()
	_accept(run, "catnip_tea")
	_place(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	var battle := _start_battle(run)
	var unit := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(unit.has_status("drowsy"), "猫薄荷茶：午睡单位开场晚一拍")
	assert_true(bool(unit.skill.get("guaranteed", false)), "猫薄荷茶：午睡哈欠必触发标记")
	assert_true(
		_event_seen(battle, _is_front_left_skip_drowsy), "开场晚半拍：午睡单位第一拍真的跳过行动（reason=drowsy）"
	)


func test_catnip_tea_guarantees_nap_yawn_with_single_nap_unit() -> void:
	var run := _loop()
	_accept(run, "catnip_tea")
	_place(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	_place(run, "corgi_wiggle", Board.Slot.FRONT_RIGHT)
	var battle := _start_battle(run)
	var nap := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var non_nap := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	assert_true(nap.has_status("drowsy"), "午睡单位开场晚半拍")
	assert_false(non_nap.has_status("drowsy"), "非午睡单位不受开场晚半拍影响")
	assert_false(nap.has_status("wet"), "猫薄荷茶不带阵雨的湿")
	assert_true(_event_seen(battle, _is_player_nap_yawn), "单只午睡（未凑 2 只档）也必触发行动后哈欠")


func test_catnip_tea_skipped_does_not_apply() -> void:
	var run := _loop()
	assert_true(run.skip_shop_event())
	_place(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	var battle := _start_battle(run)
	var nap := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_false(nap.has_status("drowsy"), "跳过猫薄荷茶：不犯困")
	assert_false(bool(nap.skill.get("guaranteed", false)), "跳过猫薄荷茶：不挂必触发标记")
	assert_false(_event_seen(battle, _is_player_nap_yawn), "跳过时单只午睡不会触发哈欠（仍要 2 只档）")


func test_catnip_tea_only_lasts_one_battle() -> void:
	var run := _loop()
	_accept(run, "catnip_tea")
	_place(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	var first := _start_battle(run)
	assert_true(first.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).has_status("drowsy"))
	assert_false(run._pending_battle_flags.has("nap_yawn_guaranteed_late"), "开场已消费标记")
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	_place(run, "mole_blur", Board.Slot.BACK_LEFT)
	var second := _start_battle(run)
	var fresh_nap := second.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_false(fresh_nap.has_status("drowsy"), "下一场新上场的午睡单位不再犯困")
	assert_false(bool(fresh_nap.skill.get("guaranteed", false)), "下一场不再挂必触发标记")
	## stage_1 R2 敌方 0 号位是午睡棉棉：若事件残留会一起犯困
	var enemy_nap := second.get_combatant(Battle.Side.ENEMY, 0)
	assert_not_null(enemy_nap)
	assert_false(enemy_nap.has_status("drowsy"), "猫薄荷茶只本场：下场敌方午睡不犯困")


func test_treat_sale_discounts_glutton_purchases() -> void:
	var run := _loop()
	run.debug("set_gold", {"amount": 10})
	run._shop[0] = _glutton_offer()
	run._shop[1] = _non_glutton_offer()
	_accept(run, "treat_sale")
	assert_eq(run.shop_price_for_offer(run.shop_offers()[0]), 2, "贪吃单位本回合购买省 1 金")
	assert_eq(run.shop_price_for_offer(run.shop_offers()[1]), 2, "非贪吃单位原价")
	var gold_before := int(run.snapshot()["gold"])
	assert_true(run.buy_shop_slot(0))
	assert_eq(int(run.snapshot()["gold"]), gold_before - 2, "实际扣款按折后价 3→2")


func test_treat_sale_skipped_does_not_discount() -> void:
	var run := _loop()
	run.debug("set_gold", {"amount": 10})
	run._shop[0] = _glutton_offer()
	assert_true(run.skip_shop_event())
	assert_eq(run.shop_price_for_offer(run.shop_offers()[0]), 3, "跳过：贪吃单位原价")
	assert_eq(run.shop_price_modifier_for_unit("raccoon_balance"), 0, "跳过：无减价修正")


func test_treat_sale_only_lasts_this_shop_turn() -> void:
	var run := _loop()
	run.debug("set_gold", {"amount": 20})
	_accept(run, "treat_sale")
	assert_eq(run.shop_price_modifier_for_unit("raccoon_balance"), -1, "本回合贪吃减 1 金")
	_place(run, "corgi_wiggle", Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())
	assert_eq(run.shop_price_modifier_for_unit("raccoon_balance"), 0, "折扣只本回合：下一口商店已清零")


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
	_place(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	var battle := _start_battle(run)
	var player := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(player.has_status("drowsy"), "集体午睡铃：双方开场先伸懒腰（推迟一拍）")
	assert_true(player._stretch_ready, "开场应先伸懒腰")
	assert_false(player.has_status("wet"), "集体午睡铃不带阵雨的湿")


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
	_place(run, "otter_towel", Board.Slot.FRONT_LEFT)
	_place(run, "corgi_wiggle", Board.Slot.FRONT_RIGHT)
	var battle := _start_battle(run)
	var wet_count := 0
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			assert_true(unit.has_status("wet"), "阵雨：全场开局带湿")
			assert_false(unit.has_status("drowsy"), "阵雨不与午睡铃/猫薄荷茶串味")
			wet_count += 1
	assert_eq(wet_count, 4, "R1 场上 2 我方 + 2 敌人")
	var status_events := 0
	var fur_drops := 0
	for ev in battle.events():
		var et := str(ev.get("type", ""))
		if (
			et == "status_applied"
			and str(ev.get("status", "")) == "wet"
			and str(ev.get("source", "")) == "open_wet_all"
		):
			status_events += 1
		if et == "fur_drop":
			assert_eq(int(ev.get("side", -1)), Battle.Side.PLAYER, "R1 敌阵没有毛茸茸")
			assert_eq(int(ev.get("slot", -1)), Board.Slot.FRONT_RIGHT, "只有毛茸茸开掉毛")
			assert_eq(str(ev.get("unit_id", "")), "corgi_wiggle")
			fur_drops += 1
	assert_eq(status_events, wet_count, "每只湿都走 status_applied 出横幅/状态图标")
	assert_eq(fur_drops, 1, "阵雨：毛茸茸掉毛变沉（开局多掉一团）")
	assert_eq(
		str(run.snapshot().get("battle_notice", "")),
		"事件生效：阵雨 · 全场开局带「湿」，毛茸茸的掉毛变沉",
		"开战横幅取事件数据里的 battle_notice"
	)


func test_shower_warms_wet_sponge_line() -> void:
	var run := _loop()
	_accept(run, "shower")
	_place(run, "otter_towel", Board.Slot.FRONT_LEFT)
	_place(run, "whale_float", Board.Slot.FRONT_RIGHT)
	_place(run, "beaver_grind", Board.Slot.BACK_LEFT)
	_place(run, "corgi_wiggle", Board.Slot.BACK_MIDDLE)
	var battle := _start_battle(run)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	assert_not_null(corgi)
	assert_true(corgi.has_status("wet"), "阵雨先给毛茸茸挂湿")
	assert_true(_event_seen(battle, _is_player_wet_sponge), "三只湿漉漉的抖水 + 毛茸茸带湿 → 湿毛海绵线路预热")
	assert_gte(corgi._shield_value(), 1, "湿毛海绵：湿的毛茸茸开局拿到 1 护盾")


func test_shower_skipped_does_not_apply() -> void:
	var run := _loop()
	assert_true(run.skip_shop_event())
	_place(run, "corgi_wiggle", Board.Slot.FRONT_LEFT)
	var battle := _start_battle(run)
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			assert_false(unit.has_status("wet"), "跳过阵雨：全场不带湿")
	for ev in battle.events():
		assert_ne(str(ev.get("type", "")), "fur_drop", "跳过阵雨：不掉毛")
		assert_ne(str(ev.get("source", "")), "open_wet_all", "跳过阵雨：不发事件状态")


func test_shower_only_lasts_one_battle() -> void:
	var run := _loop()
	_accept(run, "shower")
	_place(run, "otter_towel", Board.Slot.FRONT_LEFT)
	var first := _start_battle(run)
	assert_true(first.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).has_status("wet"))
	assert_false(run._pending_battle_flags.has("open_wet_all"), "开场已消费标记")
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	_place(run, "corgi_wiggle", Board.Slot.FRONT_RIGHT)
	var second := _start_battle(run)
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = second.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			assert_false(unit.has_status("wet"), "阵雨只本场：下一场不再带湿")


func test_nap_bell_does_not_emit_fake_heal() -> void:
	var run := _loop()
	_accept(run, "nap_bell")
	_place(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	var battle := _start_battle(run)
	var player := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var healed := false
	var stretch_status := false
	for ev in battle.events():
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
	## 猫薄荷茶「必触发」：yawn 技能 after_basic_attack 本来无失败判定；
	## 午睡习性的行动后哈欠由 habit_runtime.after_action 读 guaranteed 标记强制触发。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var skill := catalog.get_skill("yawn")
	assert_eq(str(skill.get("trigger", "")), "after_basic_attack")
	assert_false(skill.has("fail_chance"), "午睡哈欠本来就没有失败判定")
	assert_false(skill.has("chance"), "午睡哈欠本来就没有概率失败字段")
