extends GutTest

## 商店池 12 只（旧 6 + 处世哲学首批 6）：稀有度定价 / 权重抽取 / 敌阵混入 /
## 新技能在真实 RunLoop 里能触发。只读公开状态与事件，不改规则。

const OLD_IDS := [
	"snore_cotton",
	"possum_flop",
	"hamster_cheek",
	"corgi_wiggle",
	"otter_towel",
	"sparrow_chorus",
]
const NEW_IDS := [
	"shiba_sigh",
	"snakehead_guard",
	"capybara_drift",
	"fox_envy",
	"owl_tilt",
	"whale_float",
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _run() -> RunLoop:
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	return run


func _skip_shop_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func _battle_with(run: RunLoop, lineup: Array, enemy_plan: Array) -> Battle:
	## 真实 RunLoop 路径开战：改敌阵表（apply_stage_tables）→ debug 入备战席 → 上阵 → 开战。
	run.apply_stage_tables(
		{1: enemy_plan},
		[[88, 10, 2], [84, 13, 3], [78, 17, 5], [70, 22, 8], [62, 26, 12], [54, 31, 15]]
	)
	for entry in lineup:
		assert_true(
			bool(run.debug("add_bench", {"unit_id": str(entry[0]), "star": 1})),
			"新棋应能放进备战席：%s" % str(entry[0])
		)
	for i in lineup.size():
		assert_true(run.place_from_bench(0, int(lineup[i][1])), "应能上阵 %s" % str(lineup[i][0]))
	_skip_shop_event(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	return run.battle()


func _step_until(battle: Battle, predicate: Callable, limit: int = 40) -> bool:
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


func _is_skill(ev: Dictionary, skill_id: String, side: int = -1) -> bool:
	if str(ev.get("type", "")) != "skill" or str(ev.get("skill_id", "")) != skill_id:
		return false
	return side < 0 or int(ev.get("side", -1)) == side


func test_pool_is_twelve_and_prices_follow_rarity() -> void:
	var catalog := _catalog()
	var pool := RunLoop.lean_unit_ids()
	assert_eq(pool.size(), 12, "池子 = 旧 6 + 新 6 = 12 只")
	for unit_id in OLD_IDS + NEW_IDS:
		assert_true(unit_id in pool, "池内应有 %s" % unit_id)
		assert_true(UnitArtFlat.has_art(unit_id), "%s 应有扁平矢量立绘（不能缺图占位）" % unit_id)
		var def := catalog.get_unit(unit_id)
		assert_true(catalog.has_skill(str(def.get("skill_id", ""))), "%s 技能数据缺失" % unit_id)
	var rarity_count := {"common": 0, "uncommon": 0, "rare": 0}
	for unit_id in pool:
		var rarity := str(catalog.get_unit(unit_id).get("rarity", "common"))
		rarity_count[rarity] = int(rarity_count.get(rarity, 0)) + 1
	assert_eq(int(rarity_count["common"]), 8, "池内常见 8 只（旧 6 + 柴犬叹气 + 乌鳢护崽）")
	assert_eq(int(rarity_count["uncommon"]), 2, "池内少见 2 只（水豚随波 + 狐狸眼红）")
	assert_eq(int(rarity_count["rare"]), 2, "池内稀有 2 只（猫头鹰歪头 + 鲸鱼浮浮）")
	## 18 只旧数据没图没技能：不进池，也不能 debug 塞进备战席
	var run := _run()
	assert_false(
		bool(run.debug("add_bench", {"unit_id": "meerkat_sentry", "star": 1})), "池外棋子不得进备战席"
	)
	## 新棋能买入、三合一、穿饰品
	run.debug("set_gold", {"amount": 20})
	run._shop[0] = {
		"unit_id": "owl_tilt",
		"item_id": "",
		"name": "猫头鹰歪头",
		"star": 1,
		"price": 3,
		"sold": false,
		"frozen": false,
	}
	assert_true(run.buy_shop_slot(0), "新棋可从货架买入")
	assert_eq(int(run.snapshot()["gold"]), 17, "稀有 3 金")
	assert_eq(run.bench_count(), 1)
	assert_true(bool(run.debug("add_bench", {"unit_id": "owl_tilt", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "owl_tilt", "star": 1})))
	var merged := false
	for i in run.bench_count():
		var piece: Dictionary = run.bench_piece(i)
		if str(piece.get("unit_id", "")) == "owl_tilt" and int(piece.get("star", 0)) == 2:
			merged = true
	assert_true(merged, "新棋 3 只 1★ 应三合一成 2★")
	var target_idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "owl_tilt":
			target_idx = i
	assert_gte(target_idx, 0)
	assert_true(
		bool(run.debug("equip_bench_item", {"index": target_idx, "item_id": "bow"})), "新棋能穿饰品"
	)
	## 货架权重按稀有度：0/100/0 只出少见（2 金），0/0/100 只出稀有（3 金）。
	## 池内少见/稀有各只有 2 只、同名封顶 2 张，5 格全压一档时会溢出到别档（兜底逻辑），
	## 所以断言「价格永远等于稀有度价 + 至少 4 格是该档」。
	var price_run := _run()
	price_run.debug("set_gold", {"amount": 200})
	price_run.apply_stage_tables(
		{}, [[0, 100, 0], [0, 100, 0], [0, 100, 0], [0, 100, 0], [0, 100, 0], [0, 100, 0]]
	)
	assert_true(price_run.reroll_shop())
	var uncommon_offers := 0
	for offer in price_run.shop_offers():
		if str(offer.get("item_id", "")) != "":
			continue
		var rarity := str(catalog.get_unit(str(offer.get("unit_id", ""))).get("rarity", ""))
		assert_eq(int(offer.get("price", -1)), RunEconomy.price_for_rarity(rarity), "售价按稀有度")
		if rarity == "uncommon":
			uncommon_offers += 1
	assert_gte(uncommon_offers, 4, "权重 0/100/0：5 格里至少 4 格是少见")
	price_run.apply_stage_tables(
		{}, [[0, 0, 100], [0, 0, 100], [0, 0, 100], [0, 0, 100], [0, 0, 100], [0, 0, 100]]
	)
	assert_true(price_run.reroll_shop())
	var rare_offers := 0
	for offer in price_run.shop_offers():
		if str(offer.get("item_id", "")) != "":
			continue
		var rarity2 := str(catalog.get_unit(str(offer.get("unit_id", ""))).get("rarity", ""))
		assert_eq(int(offer.get("price", -1)), RunEconomy.price_for_rarity(rarity2), "售价按稀有度")
		if rarity2 == "rare":
			rare_offers += 1
	assert_gte(rare_offers, 4, "权重 0/0/100：5 格里至少 4 格是稀有")
	## 默认权重表逐档爬升：常见递减、少见/稀有递增
	var band_run := _run()
	band_run._round_index = 1
	var r1 := band_run._shop_weight_band()
	band_run._round_index = 6
	var r6 := band_run._shop_weight_band()
	assert_gt(int(r1[0]), int(r6[0]), "常见权重随回合递减")
	assert_lt(int(r1[1]), int(r6[1]), "少见权重随回合递增")
	assert_lt(int(r1[2]), int(r6[2]), "稀有权重随回合递增")
	assert_eq(int(r1[0]) + int(r1[1]) + int(r1[2]), 100, "每档权重和为 100")
	assert_eq(int(r1[0]), 88, "R1 常见 88 / 少见 10 / 稀有 2")


func test_enemy_plans_showcase_all_six_new_units() -> void:
	var catalog := _catalog()
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/stages/runs/stage_1.json")
	)
	assert_true(typeof(parsed) == TYPE_DICTIONARY, "stage_1.json 应是对象")
	var rounds: Array = (parsed as Dictionary).get("rounds", [])
	assert_eq(rounds.size(), 8, "R1~R8 八档敌阵")
	var new_seen := {}
	for raw_round in rounds:
		var round_data: Dictionary = raw_round
		var round_index := int(round_data.get("round", 0))
		var entries: Array = round_data.get("enemy", [])
		assert_gt(entries.size(), 0, "R%d 不能没有敌人" % round_index)
		assert_lte(entries.size(), Board.SLOT_COUNT, "R%d 敌人不能超过 5 格" % round_index)
		for entry in entries:
			var unit_id := str((entry as Dictionary).get("unit_id", ""))
			assert_true(catalog.has_unit(unit_id), "R%d 敌阵用了不存在的棋子 %s" % [round_index, unit_id])
			assert_true(UnitArtFlat.has_art(unit_id), "R%d 敌阵棋子 %s 应有立绘" % [round_index, unit_id])
			assert_true(
				catalog.has_skill(str(catalog.get_unit(unit_id).get("skill_id", ""))),
				"%s 技能数据缺失" % unit_id
			)
			if unit_id in NEW_IDS:
				new_seen[unit_id] = true
			if round_index <= 3:
				assert_true(unit_id in OLD_IDS, "R%d 只用旧 6 只，保住新手节奏" % round_index)
	for unit_id in NEW_IDS:
		assert_true(new_seen.has(unit_id), "新棋 %s 至少要出现在一个敌阵计划里" % unit_id)
	## 表现层别把新状态 / 新光环的原始 id 播到玩家眼前（状态签 / 战斗日志）
	var code_word := RegEx.new()
	code_word.compile("[A-Za-z]+_[A-Za-z_]+")
	for status_name in ["hesitate", "blend", "wuwei_lay", "envy_curse"]:
		var label := str(FeedbackScheduler.STATUS_LABELS.get(status_name, status_name))
		assert_null(code_word.search(label), "状态签 %s 应是中文：%s" % [status_name, label])
	for effect_name in [
		"thick_skin_first_hits",
		"pass_buck_on_hit",
		"death_cheat_once",
		"blessing_after_cheat",
		"lay_flat_shield",
		"lay_flat_front_damage",
		"learned_helplessness",
	]:
		var line := RunDemoBattleFeed.format_event(
			{"type": "habit", "effect": effect_name, "unit_id": "owl_tilt"}, {"owl_tilt": "猫头鹰歪头"}
		)
		assert_null(code_word.search(line), "战斗日志出现代码词：%s" % line)


func test_shiba_sigh_learned_helplessness_triggers_in_real_run_loop() -> void:
	var run := _run()
	var battle := _battle_with(
		run,
		[["whale_float", Board.Slot.FRONT_LEFT], ["shiba_sigh", Board.Slot.BACK_LEFT]],
		[{"slot": 1, "unit_id": "snore_cotton", "star": 1}]
	)
	var hit := _step_until(
		battle,
		func(ev):
			return (
				str(ev.get("type", "")) == "status_applied"
				and str(ev.get("status", "")) == "hesitate"
				and int(ev.get("side", -1)) == Battle.Side.ENEMY
				and str(ev.get("source", "")) == "learned_helplessness"
			)
	)
	assert_true(hit, "柴犬叹气：对面连续 3 次出手没打倒人，应让出手的那只犹豫 1 拍")
	assert_true(
		_step_until(
			battle,
			func(ev):
				return (
					str(ev.get("type", "")) == "habit"
					and str(ev.get("effect", "")) == "learned_helplessness"
				),
			4
		),
		"应发 learned_helplessness 习性事件供表现层播气泡"
	)


func test_capybara_drift_blend_in_triggers_in_real_run_loop() -> void:
	var run := _run()
	var battle := _battle_with(
		run,
		[["capybara_drift", Board.Slot.BACK_LEFT]],
		[{"slot": 0, "unit_id": "hamster_cheek", "star": 2}]
	)
	assert_true(
		_step_until(battle, func(ev): return _is_skill(ev, "blend_in", Battle.Side.PLAYER), 20),
		"水豚随波首动应施放和光同尘"
	)
	var capy := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_not_null(capy)
	assert_true(capy.has_status("blend"), "施放后进入 blend 2 拍")
	assert_true(capy.is_untargetable(), "blend 期间不可被单体选中")


func test_whale_float_lay_flat_triggers_in_real_run_loop() -> void:
	var run := _run()
	var battle := _battle_with(
		run,
		[["whale_float", Board.Slot.FRONT_LEFT]],
		[{"slot": 0, "unit_id": "possum_flop", "star": 1}]
	)
	assert_true(
		_step_until(
			battle,
			func(ev):
				return (
					str(ev.get("type", "")) == "status_applied"
					and str(ev.get("status", "")) == "wuwei_lay"
					and int(ev.get("side", -1)) == Battle.Side.PLAYER
				),
			20
		),
		"鲸鱼浮浮首动应进入无为而治（wuwei_lay）"
	)
	var whale := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(whale.has_status("wuwei_lay"), "躺平状态挂在鲸鱼自己身上")
	assert_true(
		_step_until(
			battle,
			func(ev):
				return (
					str(ev.get("type", "")) == "skip"
					and str(ev.get("reason", "")) == "lay_flat"
					and int(ev.get("side", -1)) == Battle.Side.PLAYER
				),
			20
		),
		"躺平期间轮到自己跳过行动（reason=lay_flat）"
	)


func test_owl_tilt_fool_immunity_triggers_in_real_run_loop() -> void:
	var run := _run()
	var battle := _battle_with(
		run,
		[["owl_tilt", Board.Slot.FRONT_LEFT]],
		[{"slot": 0, "unit_id": "snore_cotton", "star": 1}]
	)
	var immune := _step_until(
		battle,
		func(ev):
			return (
				str(ev.get("type", "")) == "status_immune"
				and str(ev.get("status", "")) == "drowsy"
				and int(ev.get("side", -1)) == Battle.Side.PLAYER
				and int(ev.get("slot", -1)) == Board.Slot.FRONT_LEFT
			),
		30
	)
	assert_true(immune, "猫头鹰歪头应免疫对面哈欠的犯困（status_immune）")
	var owl := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_false(owl.has_status("drowsy"), "免疫的状态不写入状态表")


func test_fox_envy_curse_envy_triggers_in_real_run_loop() -> void:
	var run := _run()
	var battle := _battle_with(
		run,
		[["fox_envy", Board.Slot.BACK_LEFT]],
		[{"slot": 0, "unit_id": "hamster_cheek", "star": 1}]
	)
	assert_true(
		_step_until(battle, func(ev): return _is_skill(ev, "curse_envy", Battle.Side.PLAYER), 20),
		"狐狸眼红首动应施放德不配位"
	)
	var target := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_not_null(target)
	assert_true(target.has_status("envy_curse"), "对面应被挂上德不配位")


func test_snakehead_guard_sacrifice_shield_triggers_in_real_run_loop() -> void:
	var run := _run()
	var battle := _battle_with(
		run,
		[["snakehead_guard", Board.Slot.FRONT_LEFT], ["snore_cotton", Board.Slot.BACK_LEFT]],
		[{"slot": 1, "unit_id": "hamster_cheek", "star": 2}]
	)
	assert_true(
		_step_until(
			battle, func(ev): return _is_skill(ev, "sacrifice_shield", Battle.Side.PLAYER), 10
		),
		"乌鳢护崽首动应施放知行合一"
	)
	var guard := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_eq(ally.hp, 4, "抽最近友军当前生命 30%（5→4，向下取整）")
	assert_gte(guard._shield_value(), 2, "抽 1 点换成 1+1=2 点护盾")
	assert_true(
		_step_until(
			battle,
			func(ev):
				return str(ev.get("type", "")) == "hp_shift" and int(ev.get("amount", 0)) == -1,
			4
		),
		"抽血应发 hp_shift 事件同步表现层血条"
	)
