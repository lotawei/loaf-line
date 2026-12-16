extends GutTest

## 六人精益冒险环：商店 → 上阵 → 自动战斗 → 结算 → 有心进下一场商店。
## 经济与爱心数值对齐玩法策划；商店池从 data/roster/pool_24.json 读。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _skip_shop_event_if_needed(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func _loop() -> RunLoop:
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	return run


func test_lean_roster_uses_official_six_names() -> void:
	var catalog := _catalog()
	var expected := {
		"snore_cotton": "呼噜棉棉",
		"possum_flop": "负鼠翻车",
		"hamster_cheek": "仓鼠腮帮",
		"corgi_wiggle": "柯基摇摇",
		"otter_towel": "水獭毛巾",
		"sparrow_chorus": "麻雀合唱",
		"shiba_sigh": "柴犬叹气",
		"snakehead_guard": "乌鳢护崽",
		"capybara_drift": "水豚随波",
		"fox_envy": "狐狸眼红",
		"owl_tilt": "猫头鹰歪头",
		"whale_float": "鲸鱼浮浮",
		"beaver_grind": "河狸卷王",
		"raccoon_balance": "浣熊端水",
		"weasel_karma": "黄鼠狼讨债",
		"pig_fortune": "福气猪",
		"dolphin_grace": "海豚渡水",
		"mole_blur": "鼹鼠迷糊",
		"squirrel_hoard": "松鼠攒攒",
		"pony_misstep": "小马失蹄",
		"ostrich_cover": "鸵鸟埋头",
		"badger_grit": "獾獾硬撑",
		"snake_extra": "画蛇添足",
		"snail_wait": "蜗牛慢慢",
	}
	for unit_id in expected.keys():
		var def := catalog.get_unit(unit_id)
		assert_eq(str(def.get("name", "")), str(expected[unit_id]), "正式名必须一字不改：%s" % unit_id)
	var lean := RunLoop.lean_unit_ids()
	lean.sort()
	var want: Array = expected.keys()
	want.sort()
	assert_eq(lean, want, "商店池 = 旧 6 只 + 处世哲学三批 18 只 = 24 只（其余 18 只旧数据无图/不进池）")
	assert_eq(lean.size(), 24, "池子 24 只")


func test_economy_constants_match_design() -> void:
	assert_eq(RunEconomy.STARTING_GOLD, 10, "开局金钱 10")
	assert_eq(RunEconomy.GOLD_PER_ROUND, 6, "每回合发金 6（12 金一回合能买光货架，没有取舍）")
	assert_eq(RunEconomy.INTEREST_PER_STACK, 5, "每 5 金计 1 利息")
	assert_eq(RunEconomy.INTEREST_CAP, 5, "利息上限 +5")
	assert_eq(RunEconomy.REROLL_COST, 1, "刷新 1 金")
	assert_eq(RunEconomy.GOLD_PER_WIN, 2, "每胜额外 2 金")
	assert_eq(RunEconomy.sell_refund(1, 1), 1, "1★ 退原价")
	assert_eq(RunEconomy.sell_refund(1, 2), 2, "2★ 只退 2 本体价（合出用了 3 个）")
	assert_eq(RunEconomy.sell_refund(2, 3), 8, "3★ 只退 4 本体价（合出用了 9 个）")
	assert_eq(RunEconomy.STARTING_HEARTS, 6, "开局 6 心")
	var run := _loop()
	assert_eq(run._round_cap(), 8, "满 8 胜通关（关长度 = stage_1 rounds.length）")
	assert_eq(int(run.snapshot()["wins_to_clear"]), 8, "snapshot 带 wins_to_clear")
	assert_eq(RunEconomy.SHOP_SLOT_COUNT, 5, "货架 5 格")
	assert_eq(RunEconomy.BENCH_SLOT_COUNT, 8, "备战席 8 格（攒 3★ 要同时放 2 个 2★）")
	assert_eq(RunEconomy.price_for_rarity("common"), 1)
	assert_eq(RunEconomy.price_for_rarity("uncommon"), 2)
	assert_eq(RunEconomy.price_for_rarity("rare"), 3)


func test_interest_formula() -> void:
	assert_eq(RunEconomy.interest_for_gold(0), 0)
	assert_eq(RunEconomy.interest_for_gold(4), 0)
	assert_eq(RunEconomy.interest_for_gold(5), 1)
	assert_eq(RunEconomy.interest_for_gold(24), 4)
	assert_eq(RunEconomy.interest_for_gold(25), 5)
	assert_eq(RunEconomy.interest_for_gold(99), 5, "利息上限 +5")


func test_start_run_opens_shop_with_starting_gold_and_hearts() -> void:
	var run := _loop()
	var snap: Dictionary = run.snapshot()
	assert_eq(int(snap["phase"]), RunLoop.Phase.SHOP)
	assert_eq(int(snap["gold"]), 10)
	assert_eq(int(snap["hearts"]), RunEconomy.STARTING_HEARTS)
	assert_eq(int(snap["wins"]), 0)
	assert_eq(int(snap["round_index"]), 1)
	assert_eq(run.shop_offers().size(), 5)
	var lean_ids := RunLoop.lean_unit_ids()
	var catalog := _catalog()
	for offer in run.shop_offers():
		var unit_id := str(offer.get("unit_id", ""))
		if unit_id == "":
			assert_ne(str(offer.get("item_id", "")), "", "只有饰品/零食格可以是空 unit_id")
			assert_gte(int(offer.get("price", -1)), 1, "饰品/零食也有售价")
			continue
		assert_true(unit_id in lean_ids, "货架只出池内 24 只：%s" % unit_id)
		var def := catalog.get_unit(unit_id)
		var rarity := str(def.get("rarity", "common"))
		assert_eq(
			int(offer.get("price", -1)),
			RunEconomy.price_for_rarity(rarity),
			"售价按稀有度（common 1 / uncommon 2 / rare 3）：%s" % unit_id
		)
		assert_eq(int(offer.get("star", 0)), 1)


func test_buy_place_and_sell_update_gold_and_roster() -> void:
	var run := _loop()
	var offer0: Dictionary = run.shop_offers()[0]
	var unit_id := str(offer0["unit_id"])
	var price := int(offer0["price"])
	assert_true(run.buy_shop_slot(0), "应能购买货架 0")
	assert_eq(int(run.snapshot()["gold"]), 10 - price)
	assert_eq(run.bench_count(), 1)
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT), "备战席可上阵")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), unit_id)
	assert_eq(run.bench_count(), 0)
	assert_true(run.sell_field(Board.Slot.FRONT_LEFT), "可卖出场上棋子")
	assert_eq(int(run.snapshot()["gold"]), 10 - price + price, "1★ 卖出回原价（按稀有度定价）")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "")


func test_reroll_costs_one_gold() -> void:
	var run := _loop()
	assert_true(run.reroll_shop())
	assert_eq(int(run.snapshot()["gold"]), 9)
	assert_eq(run.shop_offers().size(), 5)


func test_three_same_merge_to_next_star() -> void:
	var run := _loop()
	## debug add_bench 会自动 try_merge；为测显式合并，先关自动路径：连续加三只后应已合成。
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_eq(run.bench_count(), 1)
	var piece: Dictionary = run.bench_piece(0)
	assert_eq(str(piece.get("unit_id", "")), "otter_towel")
	assert_eq(int(piece.get("star", 0)), 2)


func test_begin_battle_requires_at_least_one_field_unit() -> void:
	var run := _loop()
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_false(run.begin_battle(), "空场不能开战")
	## 上阵阶段可放置
	run.return_to_shop_from_lineup()
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE)
	assert_true(run.battle() != null)
	assert_false(run.battle().is_finished())


func test_settle_win_increments_wins_and_only_return_to_shop() -> void:
	var run := _loop()
	_force_win_battle(run)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
	assert_eq(int(run.snapshot()["wins"]), 1)
	assert_eq(int(run.snapshot()["hearts"]), RunEconomy.STARTING_HEARTS)
	assert_true(bool(run.settle_info()["won"]))
	assert_eq(run.settle_actions(), ["回商店"], "跑刀中本场结算主按钮只有回商店")
	assert_eq(str(run.settle_info()["title"]), "本场胜利")
	assert_false(bool(run.settle_info()["can_skip_shop"]), "不能跳过商店直接下一场")
	assert_true(run.return_to_shop())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP)
	assert_eq(int(run.snapshot()["round_index"]), 2)
	assert_gte(int(run.snapshot()["gold"]), 10, "进下一场商店至少拿到回合发金")


func test_settle_loss_drops_one_heart_and_bandage_copy_when_fainted() -> void:
	var run := _loop()
	_force_loss_battle(run)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
	assert_eq(int(run.snapshot()["hearts"]), RunEconomy.STARTING_HEARTS - 1)
	assert_eq(int(run.snapshot()["wins"]), 0)
	assert_false(bool(run.settle_info()["won"]))
	assert_eq(run.settle_actions(), ["回商店"])
	assert_eq(str(run.settle_info()["title"]), "本场落败")
	assert_eq(
		str(run.settle_info()["consequence"]),
		"阵亡的棋子带着创可贴回备战席：下次上场开场少 1 血，但第一次出手直接放技能（跳过普攻）。",
		"本场落败官方句"
	)
	assert_true(bool(run.settle_info()["bandage_rules_applied"]), "落败且有阵亡时应应用创可贴规则")


func test_eight_wins_clears_run() -> void:
	var run := _loop()
	for i in 8:
		_force_win_battle(run)
		if i < 7:
			assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
			assert_true(run.return_to_shop())
		else:
			assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR)
			assert_eq(int(run.snapshot()["wins"]), 8)
			assert_eq(str(run.settle_info()["title"]), "本趟通关")
			assert_eq(run.settle_actions(), ["再来一局"])
			assert_false(run.return_to_shop(), "通关后不能回商店继续")


func test_losses_past_round_cap_still_spawn_final_enemies() -> void:
	## 败场也会 +round_index；两败后冲最后两胜时 round 会到 9/10。
	## 必须复用最终敌阵，不能空场开局直接判胜。
	var run := _loop()
	var cap := run._round_cap()
	run._round_index = cap
	var final_plan: Array = run._enemy_plan_for_round()
	assert_gt(final_plan.size(), 0, "关卡最终回合必须有敌阵")
	run._round_index = 1
	_force_loss_battle(run)
	assert_true(run.return_to_shop())
	_force_loss_battle(run)
	assert_true(run.return_to_shop())
	while int(run.snapshot()["wins"]) < cap - 2:
		_force_win_battle(run)
		assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
		assert_true(run.return_to_shop())
	assert_eq(int(run.snapshot()["wins"]), cap - 2, "两败后应停在倒数第二胜之前")
	assert_gt(int(run.snapshot()["round_index"]), cap, "败场推进后 round 会超过关长度")
	for _i in 2:
		assert_eq(run._enemy_plan_for_round(), final_plan, "越界回合须复用最终敌阵，不能空阵")
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
			run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT)
		_skip_shop_event_if_needed(run)
		assert_true(run.go_to_lineup())
		assert_true(run.begin_battle())
		var battle: Battle = run.battle()
		assert_false(battle.is_finished(), "有敌人时开战不能立刻结束")
		var enemy_alive := 0
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = battle.get_combatant(Battle.Side.ENEMY, slot)
			if unit != null and unit.is_alive():
				enemy_alive += 1
		assert_eq(enemy_alive, final_plan.size(), "最终敌阵应完整上阵")
		assert_ne(str(battle.winner()), "player", "空场即胜不能发生")
		run.debug("finish_battle", {"won": true})
		if int(run.snapshot()["wins"]) < cap:
			assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
			assert_true(run.return_to_shop())
		else:
			assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR)
	assert_eq(int(run.snapshot()["wins"]), cap)


func test_zero_hearts_ends_run() -> void:
	var run := _loop()
	for i in RunEconomy.STARTING_HEARTS:
		_force_loss_battle(run)
		if i < RunEconomy.STARTING_HEARTS - 1:
			assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
			assert_true(run.return_to_shop())
		else:
			assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_OVER)
			assert_eq(int(run.snapshot()["hearts"]), 0)
			assert_eq(str(run.settle_info()["title"]), "冒险失败")
			assert_eq(run.settle_actions(), ["再来一局"])
			assert_false(run.return_to_shop())


func test_payout_applies_interest_then_round_gold() -> void:
	var run := _loop()
	run.debug("set_gold", {"amount": 23})
	_force_win_battle(run)
	assert_true(run.return_to_shop())
	## 结算时 23 金 → 利息 4；发回合金 6 + 胜利奖励 2 → 35
	assert_eq(int(run.snapshot()["gold"]), 35)


func _force_win_battle(run: RunLoop) -> void:
	var phase := int(run.snapshot()["phase"])
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
			run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT)
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
			_skip_shop_event_if_needed(run)
			assert_true(run.go_to_lineup())
		assert_true(run.begin_battle())
	run.debug("finish_battle", {"won": true})


func _force_loss_battle(run: RunLoop) -> void:
	var phase := int(run.snapshot()["phase"])
	if phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP:
		if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
			run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
			run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT)
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
			_skip_shop_event_if_needed(run)
			assert_true(run.go_to_lineup())
		assert_true(run.begin_battle())
	## 落败且要测创可贴时，需有实际阵亡
	var battle := run.battle()
	if battle != null:
		for slot in Board.SLOT_COUNT:
			var unit = battle.get_combatant(Battle.Side.PLAYER, slot)
			if unit != null and unit.is_alive():
				unit.mark_fainted()
	run.debug("finish_battle", {"won": false})


func test_real_battle_steps_into_settle() -> void:
	var run := _loop()
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var finished := false
	for _i in 200:
		if int(run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
			finished = true
			break
		run.step_battle()
	assert_true(finished, "真实战斗应在限制拍数内进入结算或终局")
	var phase := int(run.snapshot()["phase"])
	assert_true(
		(
			phase == RunLoop.Phase.SETTLE
			or phase == RunLoop.Phase.RUN_CLEAR
			or phase == RunLoop.Phase.RUN_OVER
		)
	)
	if phase == RunLoop.Phase.SETTLE:
		assert_eq(run.settle_actions(), ["回商店"])
