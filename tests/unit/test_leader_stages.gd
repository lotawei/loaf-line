extends GutTest

## M2-C 带队人局内 3 阶段：阶段数据 schema、效果精确断言、回合边界顺序、snapshot 续玩、视图提示。
## 6 回合关（stage_1 rounds.length = 6）下阶段落在 at_round 1 / 3 / 5：开局 / 中期 / 后期。

const APP_SHELL := preload("res://view/app_shell.tscn")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const LEADER_IDS := ["bath_lifeguard", "park_ranger", "warm_pad_keeper"]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _loop() -> RunLoop:
	return RunLoop.new(_catalog())


func _def(leader_id: String) -> Dictionary:
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	return leaders.get_leader(leader_id)


func _offer_item_ids(run: RunLoop) -> Array:
	var ids: Array = []
	for offer in run.shop_offers():
		var item_id := str(offer.get("item_id", ""))
		if item_id != "":
			ids.append(item_id)
	return ids


func _distinct_count(items: Array) -> int:
	var seen: Array = []
	for item in items:
		if item not in seen:
			seen.append(item)
	return seen.size()


func _begin_round_battle(run: RunLoop) -> bool:
	## 当前商店相位 → 上阵 → 开战；缺前排时把备战席第一只棋子放上去。
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
		for i in run.bench_count():
			if str(run.bench_piece(i).get("unit_id", "")) != "":
				run.place_from_bench(i, Board.Slot.FRONT_LEFT)
				break
	if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
		if not run.go_to_lineup():
			return false
	if int(run.snapshot()["phase"]) == RunLoop.Phase.LINEUP:
		return run.begin_battle()
	return int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE


func _win_round(run: RunLoop) -> void:
	## 固定策略赢下当前回合并回到下一回合商店。
	assert_true(_begin_round_battle(run), "进入战斗")
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE)
	run.debug("finish_battle", {"won": true})
	if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
		assert_true(run.return_to_shop(), "回下一回合商店")


func _battle_with_team() -> Battle:
	## 五个位置都摆上技能各不相同的我方单位 + 一只敌方单位。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "snore_cotton")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "sparrow_chorus")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.start()
	return battle


func _effect_keys(def_id: String, round: int) -> Array:
	var keys: Array = []
	for eff in LeaderRuntime.effects_for_round(_def(def_id), round):
		keys.append(str((eff as Dictionary).get("type", "")))
	return keys


func _assert_effects(def_id: String, round: int, expected: Array) -> void:
	assert_eq(
		JSON.stringify(LeaderRuntime.effects_for_round(_def(def_id), round)),
		JSON.stringify(expected),
		"%s 第 %d 回合效果" % [def_id, round]
	)


func test_leader_schema_and_stage_validation() -> void:
	var run_catalog := UnitCatalog.new()
	run_catalog.load_all()
	var run := RunLoop.new(run_catalog)
	var max_round: int = run._round_cap()
	for leader_id in LEADER_IDS:
		var def := _def(leader_id)
		assert_false(def.is_empty(), leader_id)
		assert_eq(int(def.get("schema_version", 0)), 1, leader_id)
		assert_false(str(def.get("blurb", "")).is_empty(), leader_id)
		var stages: Variant = def.get("stages", [])
		assert_eq(typeof(stages), TYPE_ARRAY, leader_id)
		var list: Array = stages
		assert_eq(list.size(), 3, "%s 应有 3 个阶段" % leader_id)
		assert_eq(LeaderRuntime.validate(def, max_round), [], "%s schema 校验 0 错" % leader_id)
		for i in list.size():
			var st: Dictionary = list[i]
			assert_eq(int(st.get("index", 0)), i + 1)
		assert_eq(int((list[0] as Dictionary).get("at_round", 0)), 1)
		assert_eq(int((list[1] as Dictionary).get("at_round", 0)), 3)
		assert_eq(int((list[2] as Dictionary).get("at_round", 0)), 5)
		assert_lte(int((list[2] as Dictionary).get("at_round", 0)), max_round, "阶段 3 必须 ≤ 关长")
		var first_effects: Array = (list[0] as Dictionary).get("effects", [])
		assert_eq(
			str(def.get("passive_id", "")), str((first_effects[0] as Dictionary).get("type", ""))
		)
		assert_eq(str(def.get("passive", "")), str((list[0] as Dictionary).get("text", "")))
		assert_eq(str(def.get("exclusive_item_id", "")), "")
		assert_eq(str((def.get("unlock", {}) as Dictionary).get("type", "")), "default")
		var habits: Dictionary = def.get("affinity", {})
		var catalog := _catalog()
		for habit_id in habits.get("habits", []) as Array:
			assert_true(
				catalog.has_habit(str(habit_id)), "%s affinity habit %s" % [leader_id, habit_id]
			)


func test_validate_rejects_at_round_beyond_rounds_length() -> void:
	var def := _def("warm_pad_keeper")
	var run_catalog := UnitCatalog.new()
	run_catalog.load_all()
	var run := RunLoop.new(run_catalog)
	var max_round: int = run._round_cap()
	assert_eq(LeaderRuntime.validate(def, max_round), [])
	var bad := def.duplicate(true)
	((bad["stages"] as Array)[2] as Dictionary)["at_round"] = max_round + 1
	var errors := LeaderRuntime.validate(bad, max_round)
	assert_gt(errors.size(), 0, "at_round 超过关长必须报错")
	assert_true(str(errors[0]).find("超过关长") >= 0, "错误信息带 at_round 与关长")
	var edge := def.duplicate(true)
	((edge["stages"] as Array)[2] as Dictionary)["at_round"] = max_round
	assert_eq(LeaderRuntime.validate(edge, max_round), [], "at_round == 关长合法")
	var dup := def.duplicate(true)
	((dup["stages"] as Array)[1] as Dictionary)["at_round"] = 1
	assert_gt(LeaderRuntime.validate(dup, max_round).size(), 0, "at_round 须严格递增")
	var unknown := def.duplicate(true)
	var effs: Array = ((unknown["stages"] as Array)[0] as Dictionary)["effects"] as Array
	(effs[0] as Dictionary)["type"] = "no_such_effect"
	assert_gt(LeaderRuntime.validate(unknown, max_round).size(), 0, "未知 effect 必须报错")


func test_active_stages_and_effects_exact_for_all_leaders() -> void:
	for leader_id in LEADER_IDS:
		var def := _def(leader_id)
		assert_eq(LeaderRuntime.active_stages(def, 1).size(), 1, leader_id)
		assert_eq(LeaderRuntime.active_stages(def, 2).size(), 1, leader_id)
		assert_eq(LeaderRuntime.active_stages(def, 3).size(), 2, leader_id)
		assert_eq(LeaderRuntime.active_stages(def, 4).size(), 2, leader_id)
		assert_eq(LeaderRuntime.active_stages(def, 5).size(), 3, leader_id)
		assert_eq(LeaderRuntime.active_stages(def, 6).size(), 3, leader_id)
		assert_eq(LeaderRuntime.active_stages(def, 8).size(), 3, leader_id)
		assert_eq(LeaderRuntime.stage_index_for_round(def, 1), 1, leader_id)
		assert_eq(LeaderRuntime.stage_index_for_round(def, 2), 1, leader_id)
		assert_eq(LeaderRuntime.stage_index_for_round(def, 3), 2, leader_id)
		assert_eq(LeaderRuntime.stage_index_for_round(def, 4), 2, leader_id)
		assert_eq(LeaderRuntime.stage_index_for_round(def, 5), 3, leader_id)
		assert_eq(LeaderRuntime.stage_index_for_round(def, 6), 3, leader_id)
		assert_eq(LeaderRuntime.stage_index_for_round(def, 8), 3, leader_id)
		assert_eq(LeaderRuntime.stage_index_for_round(def, 1, 3), 3, "阶段只增不减")
		assert_eq(LeaderRuntime.effects_for_round(def, 0).size(), 0, "第 0 回合无效果")

	## 浴场救生员：R1~R2 后中；R3~R4 后中+后左；R5 起后排三格 + 全队 +1 护盾。
	var puddle1 := {
		"type": "opening_puddle_back_middle",
		"params": {"slots": ["back_middle"]},
	}
	var puddle2 := {
		"type": "opening_puddle_back_middle",
		"params": {"slots": ["back_middle", "back_left"]},
	}
	var puddle3 := {
		"type": "opening_puddle_back_middle",
		"params": {"slots": ["back_left", "back_middle", "back_right"]},
	}
	var shield := {"type": "battle_start_shield", "params": {"side": "player", "amount": 1.0}}
	_assert_effects("bath_lifeguard", 1, [puddle1])
	_assert_effects("bath_lifeguard", 2, [puddle1])
	_assert_effects("bath_lifeguard", 3, [puddle2])
	_assert_effects("bath_lifeguard", 4, [puddle2])
	_assert_effects("bath_lifeguard", 5, [puddle3, shield])
	_assert_effects("bath_lifeguard", 6, [puddle3, shield])
	_assert_effects("bath_lifeguard", 8, [puddle3, shield])

	## 公园巡查员：R1~R2 后排辅助三技能预充能（阶段 1 现状不变）；
	## R3~R4 开场后排辅助棋子（摇尾巴/望风/合唱）各 +1 护盾；R5 起开场后排三格各 +1 护盾。
	## 2026-12-21：24 池没有 act_interval>1 的技能，`back_support_ready` 的 `_charged` 空转，
	## 阶段 2/3 换成 24 池真生效的 `battle_start_shield`（scope 过滤，数据驱动）。
	var ready1 := {
		"type": "back_support_ready",
		"params":
		{
			"scope": "back_support",
			"skills": ["tail_guard", "lookout", "chorus_distract"],
		},
	}
	var shield_support := {
		"type": "battle_start_shield",
		"params": {"side": "player", "amount": 1.0, "scope": "back_support"},
	}
	var shield_back := {
		"type": "battle_start_shield",
		"params": {"side": "player", "amount": 1.0, "scope": "back_all"},
	}
	_assert_effects("park_ranger", 1, [ready1])
	_assert_effects("park_ranger", 2, [ready1])
	_assert_effects("park_ranger", 3, [shield_support])
	_assert_effects("park_ranger", 4, [shield_support])
	_assert_effects("park_ranger", 5, [shield_back])
	_assert_effects("park_ranger", 6, [shield_back])
	_assert_effects("park_ranger", 8, [shield_back])

	## 暖垫店长：R1~R2 一件任意；R3~R4 一件零食保底 + 一件随机；R5 起一件零食 + 一件饰品。
	var shop1 := {"type": "shop_guaranteed_item", "params": {"count": 1.0, "kinds": "any"}}
	var shop2 := {"type": "shop_guaranteed_item", "params": {"count": 2.0, "kinds": ["snack"]}}
	var shop3 := {
		"type": "shop_guaranteed_item",
		"params": {"count": 2.0, "kinds": ["snack", "trinket"]},
	}
	_assert_effects("warm_pad_keeper", 1, [shop1])
	_assert_effects("warm_pad_keeper", 2, [shop1])
	_assert_effects("warm_pad_keeper", 3, [shop2])
	_assert_effects("warm_pad_keeper", 4, [shop2])
	_assert_effects("warm_pad_keeper", 5, [shop3])
	_assert_effects("warm_pad_keeper", 6, [shop3])
	_assert_effects("warm_pad_keeper", 8, [shop3])
	assert_eq(_effect_keys("bath_lifeguard", 5).size(), 2)


func test_bath_lifeguard_battle_stage_effects_exact() -> void:
	var def := _def("bath_lifeguard")
	## 阶段 1：只后中水洼，无护盾。
	var b1 := _battle_with_team()
	var shields1: Array = _player_shields(b1)
	assert_false(b1._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE))
	LeaderRuntime.apply_battle_effects(b1, def, 1)
	assert_true(b1._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE))
	assert_false(b1._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_LEFT))
	assert_false(b1._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT))
	assert_eq(_player_shields(b1), shields1, "阶段 1 不加护盾")

	## 阶段 2：后中 + 后左，后右仍无水，无护盾。
	var b2 := _battle_with_team()
	var shields2: Array = _player_shields(b2)
	LeaderRuntime.apply_battle_effects(b2, def, 3)
	assert_true(b2._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE))
	assert_true(b2._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_LEFT))
	assert_false(b2._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT))
	assert_eq(_player_shields(b2), shields2, "阶段 2 不加护盾")

	## 阶段 3：后排三格都有水，我方每只 +1 护盾，敌方不加。
	var b3 := _battle_with_team()
	var shields3: Array = _player_shields(b3)
	var enemy_shield_before := (
		b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)._shield_value()
	)
	LeaderRuntime.apply_battle_effects(b3, def, 5)
	for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
		assert_true(b3._habits._cell_has_puddle(Battle.Side.PLAYER, slot), "阶段 3 后排水洼")
	assert_false(b3._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT))
	var shields3_after: Array = _player_shields(b3)
	assert_eq(shields3_after.size(), 5)
	for i in 5:
		assert_eq(int(shields3_after[i]), int(shields3[i]) + 1, "我方第 %d 格 +1 护盾" % i)
	var enemy := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_eq(enemy._shield_value(), enemy_shield_before, "敌方不加护盾")


func test_park_ranger_battle_stage_effects_exact() -> void:
	var def := _def("park_ranger")
	## 阶段 1（现状不变）：只后排辅助三技能（摇尾巴 / 合唱）预充能；不加护盾。
	var b1 := _battle_with_team()
	_assert_all_uncharged(b1, "起始未充能")
	var shields1: Array = _player_shields(b1)
	LeaderRuntime.apply_battle_effects(b1, def, 1)
	_assert_charged(b1, Board.Slot.BACK_LEFT, true, "摇尾巴预充能")
	_assert_charged(b1, Board.Slot.BACK_MIDDLE, true, "合唱预充能")
	_assert_charged(b1, Board.Slot.BACK_RIGHT, false, "后排非辅助技能不预充能")
	_assert_charged(b1, Board.Slot.FRONT_LEFT, false, "前排不预充能")
	_assert_charged(b1, Board.Slot.FRONT_RIGHT, false, "前排不预充能")
	_assert_no_bandage_first_skill(b1)
	assert_eq(_player_shields(b1), shields1, "阶段 1 不加护盾")

	## 阶段 2：开场我方后排辅助棋子（摇尾巴 / 合唱）各 +1 护盾；后排非辅助与前排、敌方不加。
	var b2 := _battle_with_team()
	var shields2: Array = _player_shields(b2)
	var enemy_shield2 := b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)._shield_value()
	LeaderRuntime.apply_battle_effects(b2, def, 3)
	var shields2_after: Array = _player_shields(b2)
	assert_eq(int(shields2_after[2]), int(shields2[2]) + 1, "阶段 2 后左摇尾巴 +1 护盾")
	assert_eq(int(shields2_after[3]), int(shields2[3]) + 1, "阶段 2 后中合唱 +1 护盾")
	assert_eq(int(shields2_after[4]), int(shields2[4]), "阶段 2 后右非辅助技能不加")
	assert_eq(int(shields2_after[0]), int(shields2[0]), "阶段 2 前左不加护盾")
	assert_eq(int(shields2_after[1]), int(shields2[1]), "阶段 2 前右不加护盾")
	assert_eq(
		b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)._shield_value(),
		enemy_shield2,
		"阶段 2 敌方不加护盾"
	)
	_assert_all_uncharged(b2, "阶段 2 不再挂空转的预充能")
	_assert_no_bandage_first_skill(b2)

	## 阶段 3：开场我方后排三格各 +1 护盾（比阶段 2 多覆盖后右）；前排与敌方不加。
	var b3 := _battle_with_team()
	var shields3: Array = _player_shields(b3)
	var enemy_shield3 := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)._shield_value()
	LeaderRuntime.apply_battle_effects(b3, def, 5)
	var shields3_after: Array = _player_shields(b3)
	for slot_idx in [2, 3, 4]:
		assert_eq(
			int(shields3_after[slot_idx]),
			int(shields3[slot_idx]) + 1,
			"阶段 3 后排第 %d 格 +1 护盾" % slot_idx
		)
	assert_eq(int(shields3_after[0]), int(shields3[0]), "阶段 3 前左不加护盾")
	assert_eq(int(shields3_after[1]), int(shields3[1]), "阶段 3 前右不加护盾")
	assert_eq(
		b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)._shield_value(),
		enemy_shield3,
		"阶段 3 敌方不加护盾"
	)
	_assert_all_uncharged(b3, "阶段 3 不再挂空转的预充能")
	_assert_no_bandage_first_skill(b3)


func test_battle_start_shield_scope_filter_is_data_driven() -> void:
	## 通用原语：battle_start_shield 支持 scope（all / back_all / back_support）+ skills 白名单 + extra_slots；
	## 缺省 scope=all（bath_lifeguard 阶段 3 的旧写法不加 scope 也走全场）。不写 if unit_id。
	var back_support_def := {
		"stages":
		[
			{
				"index": 1,
				"at_round": 1,
				"effects":
				[
					{
						"type": "battle_start_shield",
						"params": {"side": "player", "amount": 1, "scope": "back_support"},
					},
				],
			},
		],
	}
	var b := _battle_with_team()
	var before: Array = _player_shields(b)
	LeaderRuntime.apply_battle_effects(b, back_support_def, 1)
	var after: Array = _player_shields(b)
	## back_support 默认白名单 = tail_guard / lookout / chorus_distract：
	## 后左柯基（摇尾巴）+ 后中麻雀（合唱）各 +1；后排仓鼠（招待）与前排不加。
	assert_eq(int(after[2]), int(before[2]) + 1, "后左摇尾巴 +1 护盾")
	assert_eq(int(after[3]), int(before[3]) + 1, "后中合唱 +1 护盾")
	assert_eq(int(after[4]), int(before[4]), "后排非辅助技能不加护盾")
	assert_eq(int(after[0]), int(before[0]), "前左不加护盾")
	assert_eq(int(after[1]), int(before[1]), "前右不加护盾")

	## scope=back_all + extra_slots：白名单技能 + 额外格都覆盖。
	var back_extra_def := {
		"stages":
		[
			{
				"index": 1,
				"at_round": 1,
				"effects":
				[
					{
						"type": "battle_start_shield",
						"params":
						{
							"side": "player",
							"amount": 1,
							"scope": "back_all",
							"skills": ["tail_guard"],
							"extra_slots": ["back_middle"],
						},
					},
				],
			},
		],
	}
	var b_extra := _battle_with_team()
	var before_extra: Array = _player_shields(b_extra)
	LeaderRuntime.apply_battle_effects(b_extra, back_extra_def, 1)
	var after_extra: Array = _player_shields(b_extra)
	assert_eq(int(after_extra[2]), int(before_extra[2]) + 1, "白名单尾巴护盾")
	assert_eq(int(after_extra[3]), int(before_extra[3]) + 1, "extra_slots 后中也有护盾")
	assert_eq(int(after_extra[4]), int(before_extra[4]), "后排未命中格不加")

	## scope=all + amount=2：全场五格各 +2。
	var all_def := {
		"stages":
		[
			{
				"index": 1,
				"at_round": 1,
				"effects":
				[
					{
						"type": "battle_start_shield",
						"params": {"side": "player", "amount": 2, "scope": "all"},
					},
				],
			},
		],
	}
	var b_all := _battle_with_team()
	var before_all: Array = _player_shields(b_all)
	LeaderRuntime.apply_battle_effects(b_all, all_def, 1)
	var after_all: Array = _player_shields(b_all)
	for i in 5:
		assert_eq(int(after_all[i]), int(before_all[i]) + 2, "scope=all 第 %d 格 +2" % i)


func test_park_ranger_run_round_boundaries_battle_effects() -> void:
	## 端到端：R1~R2 阶段 1 无护盾；R2→R3 阶段 2 后排三格 +1；R4→R5 阶段 3 全场 +1。
	var run := _loop()
	run.start_run(7)
	assert_true(run.apply_leader("park_ranger"))
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "corgi_wiggle":
			run.place_from_bench(i, Board.Slot.BACK_LEFT)
			break
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "otter_towel":
			run.place_from_bench(i, Board.Slot.FRONT_LEFT)
			break

	for round_idx in [1, 2]:
		assert_eq(int(run.snapshot()["round_index"]), round_idx)
		assert_eq(int(run._leader_stage_index), 1, "R%d 仍阶段 1" % round_idx)
		assert_true(_begin_round_battle(run))
		assert_eq(
			_slot_shield(run.battle(), Board.Slot.FRONT_LEFT), 0, "R%d 阶段 1 前排无护盾" % round_idx
		)
		assert_eq(_slot_shield(run.battle(), Board.Slot.BACK_LEFT), 0, "R%d 阶段 1 后排无护盾" % round_idx)
		run.debug("finish_battle", {"won": true})
		if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())

	## R3：阶段 2 → 后排辅助柯基 +1 护盾，前排水獭不加。
	assert_eq(int(run.snapshot()["round_index"]), 3)
	assert_eq(int(run._leader_stage_index), 2, "R2→R3 切到阶段 2")
	assert_eq(int(LeaderRuntime.take_stage_notice(run).get("index", 0)), 2, "R3 发出阶段 2 通知")
	assert_true(_begin_round_battle(run))
	assert_eq(_slot_shield(run.battle(), Board.Slot.BACK_LEFT), 1, "R3 阶段 2 后排 +1 护盾")
	assert_eq(_slot_shield(run.battle(), Board.Slot.FRONT_LEFT), 0, "R3 阶段 2 前排不加")
	var corgi_r3 := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_not_null(corgi_r3)
	assert_false(corgi_r3._is_charged(), "阶段 2 不再挂空转预充能")
	run.debug("finish_battle", {"won": true})
	if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
		assert_true(run.return_to_shop())

	## R4：仍阶段 2；R4 → R5 切阶段 3 → 开场后排三格各 +1 护盾。
	assert_eq(int(run.snapshot()["round_index"]), 4)
	assert_eq(int(run._leader_stage_index), 2, "R4 仍阶段 2")
	assert_true(_begin_round_battle(run))
	assert_eq(_slot_shield(run.battle(), Board.Slot.BACK_LEFT), 1, "R4 阶段 2 后排 +1")
	assert_eq(_slot_shield(run.battle(), Board.Slot.FRONT_LEFT), 0, "R4 阶段 2 前排不加")
	run.debug("finish_battle", {"won": true})
	if int(run.snapshot()["phase"]) == RunLoop.Phase.SETTLE:
		assert_true(run.return_to_shop())

	assert_eq(int(run.snapshot()["round_index"]), 5)
	assert_eq(int(run._leader_stage_index), 3, "R4→R5 切到阶段 3")
	assert_eq(int(LeaderRuntime.take_stage_notice(run).get("index", 0)), 3, "R5 发出阶段 3 通知")
	assert_true(_begin_round_battle(run))
	assert_eq(_slot_shield(run.battle(), Board.Slot.BACK_LEFT), 1, "R5 阶段 3 后排 +1")
	assert_eq(_slot_shield(run.battle(), Board.Slot.FRONT_LEFT), 0, "R5 阶段 3 前排不加（只后排三格）")


func _slot_shield(battle: Battle, slot: int) -> int:
	var unit := battle.get_combatant(Battle.Side.PLAYER, slot)
	if unit == null:
		return -1
	return unit._shield_value()


func _player_shields(battle: Battle) -> Array:
	var out: Array = []
	for slot in Board.SLOT_COUNT:
		var unit := battle.get_combatant(Battle.Side.PLAYER, slot)
		out.append(unit._shield_value() if unit != null else -1)
	return out


func _assert_all_uncharged(battle: Battle, msg: String) -> void:
	for slot in Board.SLOT_COUNT:
		_assert_charged(battle, slot, false, msg)


func _assert_charged(battle: Battle, slot: int, expected: bool, msg: String) -> void:
	var unit := battle.get_combatant(Battle.Side.PLAYER, slot)
	assert_not_null(unit, msg)
	if unit == null:
		return
	assert_eq(unit._is_charged(), expected, "%s（第 %d 格 %s）" % [msg, slot, unit.skill_id])


func _assert_no_bandage_first_skill(battle: Battle) -> void:
	for slot in Board.SLOT_COUNT:
		var unit := battle.get_combatant(Battle.Side.PLAYER, slot)
		if unit != null:
			assert_false(unit.has_bandage_first_skill(), "巡查员绝不挂 bandage_first_skill")


func test_warm_pad_keeper_shop_effects_exact() -> void:
	var run := _loop()
	run.start_run(3)
	assert_true(run.apply_leader("warm_pad_keeper"))
	var def := _def("warm_pad_keeper")

	## 阶段 1：空货架补 1 件。
	run._shop.clear()
	LeaderRuntime.apply_shop_effects(run, def, 1)
	var ids1 := _offer_item_ids(run)
	assert_eq(ids1.size(), 1, "阶段 1 保底 1 件")
	assert_true(run._item_catalog.shopable_ids().has(str(ids1[0])), "保底必须是可刷零食/饰品")

	## 阶段 2：空货架补 2 件且不同 id，其中至少 1 件是零食。
	run._shop.clear()
	LeaderRuntime.apply_shop_effects(run, def, 3)
	var ids2 := _offer_item_ids(run)
	assert_eq(ids2.size(), 2, "阶段 2 保底 2 件")
	assert_eq(_distinct_count(ids2), 2, "阶段 2 两件不同 id")
	var snacks2 := 0
	for item_id2 in ids2:
		if run._item_catalog.is_snack(str(item_id2)):
			snacks2 += 1
	assert_gte(snacks2, 1, "阶段 2 至少 1 件零食保底")

	## 阶段 2：已有 1 件只补到 2 件，不重复。
	run._shop.clear()
	var first_pick := str(run._item_catalog.shopable_ids()[0])
	run._shop.append(run._memory.make_item_offer(first_pick))
	LeaderRuntime.apply_shop_effects(run, def, 3)
	var ids2b := _offer_item_ids(run)
	assert_eq(ids2b.size(), 2, "已有 1 件补到 2 件")
	assert_eq(_distinct_count(ids2b), 2, "保留原 id 并补不同 id")

	## 阶段 3：至少 1 件零食 + 1 件饰品。
	run._shop.clear()
	LeaderRuntime.apply_shop_effects(run, def, 5)
	var ids3 := _offer_item_ids(run)
	assert_eq(ids3.size(), 2, "阶段 3 保底 2 件")
	var snacks := 0
	var trinkets := 0
	for item_id in ids3:
		if run._item_catalog.is_snack(str(item_id)):
			snacks += 1
		if run._item_catalog.is_trinket(str(item_id)):
			trinkets += 1
	assert_eq(snacks, 1, "阶段 3 至少 1 件零食")
	assert_eq(trinkets, 1, "阶段 3 至少 1 件饰品")


func test_round_boundary_order_warm_pad_keeper_r2_to_r3_and_r5() -> void:
	var run := _loop()
	run.start_run(11)
	assert_true(run.apply_leader("warm_pad_keeper"))
	assert_eq(int(run.snapshot()["round_index"]), 1)
	assert_eq(int(run._leader_stage_index), 1, "选人即阶段 1")
	assert_eq(_offer_item_ids(run).size(), 1, "R1 商店阶段 1：1 件保底")
	assert_true(LeaderRuntime.take_stage_notice(run).is_empty(), "阶段 1 不弹觉醒横幅")

	## R1 → R2：仍是阶段 1，商店仍 1 件；不发通知。
	_win_round(run)
	assert_eq(int(run.snapshot()["round_index"]), 2)
	assert_eq(int(run._leader_stage_index), 1, "R1→R2 阶段不变")
	assert_eq(_offer_item_ids(run).size(), 1, "R1→R2 商店仍阶段 1 一件保底")
	assert_true(LeaderRuntime.take_stage_notice(run).is_empty(), "R1→R2 不发阶段通知")

	## R2 → R3：round_index 自增后、_roll_shop 之前已切到阶段 2 → 第一口 R3 商店就 2 件不同。
	_win_round(run)
	assert_eq(int(run.snapshot()["round_index"]), 3)
	assert_eq(int(run._leader_stage_index), 2, "R2→R3 切到阶段 2")
	var ids3 := _offer_item_ids(run)
	assert_eq(ids3.size(), 2, "R2→R3 第一口商店已应用阶段 2：两件")
	assert_eq(_distinct_count(ids3), 2, "阶段 2 两件不同 id")
	var notice := LeaderRuntime.take_stage_notice(run)
	assert_eq(int(notice.get("index", 0)), 2, "R3 发出阶段 2 通知")
	assert_eq(str(notice.get("name", "")), "双份保底")
	assert_eq(str(notice.get("text", "")), "每回合商店至少出现一件零食，再加一件随机货（两件不同，零食或小饰品）。")
	assert_true(LeaderRuntime.take_stage_notice(run).is_empty(), "通知消费后清空")

	## R3 → R4：阶段 2 仍两件；R4 → R5 切阶段 3（1 零食 + 1 饰品）。
	_win_round(run)
	assert_eq(int(run.snapshot()["round_index"]), 4)
	assert_eq(int(run._leader_stage_index), 2)
	assert_eq(_offer_item_ids(run).size(), 2, "R4 仍阶段 2 两件")
	_win_round(run)
	assert_eq(int(run.snapshot()["round_index"]), 5)
	assert_eq(int(run._leader_stage_index), 3, "R4→R5 切到阶段 3")
	var ids5 := _offer_item_ids(run)
	assert_eq(ids5.size(), 2, "R5 商店阶段 3 两件")
	var has_snack := false
	var has_trinket := false
	for item_id in ids5:
		if run._item_catalog.is_snack(str(item_id)):
			has_snack = true
		if run._item_catalog.is_trinket(str(item_id)):
			has_trinket = true
	assert_true(has_snack, "R5 商店有零食")
	assert_true(has_trinket, "R5 商店有饰品")
	var notice5 := LeaderRuntime.take_stage_notice(run)
	assert_eq(int(notice5.get("index", 0)), 3, "R5 发出阶段 3 通知")
	assert_eq(str(notice5.get("name", "")), "零食配饰品")


func test_bath_lifeguard_run_round_boundaries_battle_effects() -> void:
	var run := _loop()
	run.start_run(5)
	assert_true(run.apply_leader("bath_lifeguard"))
	assert_eq(int(run._leader_stage_index), 1)

	## R1：仅后中水洼。
	assert_true(_begin_round_battle(run))
	assert_true(run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE))
	assert_false(run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_LEFT))
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())

	## R2：仍阶段 1。
	assert_eq(int(run.snapshot()["round_index"]), 2)
	assert_eq(int(run._leader_stage_index), 1)
	assert_true(_begin_round_battle(run))
	assert_true(run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE))
	assert_false(run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_LEFT))
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())

	## R3：阶段 2 → 后中 + 后左；通知就绪。
	assert_eq(int(run.snapshot()["round_index"]), 3)
	assert_eq(int(run._leader_stage_index), 2)
	assert_eq(int(LeaderRuntime.take_stage_notice(run).get("index", 0)), 2)
	assert_true(_begin_round_battle(run))
	assert_true(run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE))
	assert_true(run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_LEFT))
	assert_false(run.battle()._habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT))
	run.debug("finish_battle", {"won": true})
	assert_true(run.return_to_shop())

	## R4：仍阶段 2；R4 → R5 切阶段 3 → 后排三格水洼 + 开场我方 +1 护盾。
	assert_eq(int(run.snapshot()["round_index"]), 4)
	assert_eq(int(run._leader_stage_index), 2, "R4 仍阶段 2")
	_win_round(run)
	assert_eq(int(run.snapshot()["round_index"]), 5)
	assert_eq(int(run._leader_stage_index), 3, "R4→R5 切到阶段 3")
	assert_eq(int(LeaderRuntime.take_stage_notice(run).get("index", 0)), 3)
	assert_true(_begin_round_battle(run))
	var battle := run.battle()
	for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
		assert_true(battle._habits._cell_has_puddle(Battle.Side.PLAYER, slot), "R5 后排三格水洼")
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_not_null(otter)
	assert_gte(otter._shield_value(), 1, "R5 开场我方每只 +1 护盾")


func test_snapshot_roundtrip_keeps_leader_stage_index() -> void:
	var run := _loop()
	run.start_run(13)
	assert_true(run.apply_leader("bath_lifeguard"))
	## 推进到 R4（阶段 2）。
	_win_round(run)
	_win_round(run)
	_win_round(run)
	assert_eq(int(run.snapshot()["round_index"]), 4)
	assert_eq(int(run._leader_stage_index), 2)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	var state := RunSnapshot.capture(run)
	assert_eq(int(state.get("leader_stage_index", -1)), 2, "capture 存 leader_stage_index")
	var resumed := _loop()
	assert_true(RunSnapshot.restore(resumed, state))
	assert_eq(int(resumed._leader_stage_index), 2, "restore 后阶段不回退")
	assert_eq(int(resumed.snapshot()["round_index"]), 4)
	assert_eq(
		JSON.stringify(RunSnapshot.capture(resumed)),
		JSON.stringify(state),
		"快照往返一致（含 leader_stage_index）"
	)

	## 旧存档（无 leader_stage_index 字段）读入默认 0 不崩；越界/乱值同样回退 0。
	var legacy := state.duplicate(true)
	legacy.erase("leader_stage_index")
	var from_legacy := _loop()
	assert_true(RunSnapshot.restore(from_legacy, legacy), "旧存档可恢复")
	assert_eq(int(from_legacy._leader_stage_index), 0, "旧存档默认 0")
	assert_eq(int(from_legacy.snapshot()["round_index"]), 4)
	var garbage := state.duplicate(true)
	garbage["leader_stage_index"] = "abc"
	var from_garbage := _loop()
	assert_true(RunSnapshot.restore(from_garbage, garbage))
	assert_eq(int(from_garbage._leader_stage_index), 0, "乱值回退 0")
	var out_of_range := state.duplicate(true)
	out_of_range["leader_stage_index"] = 99
	var from_range := _loop()
	assert_true(RunSnapshot.restore(from_range, out_of_range))
	assert_eq(int(from_range._leader_stage_index), 0, "越界回退 0")
	## 恢复后的回合继续推进：阶段不会从 0 回退到旧值，正常前进到阶段 3。
	if str(from_legacy.shop_event().get("state", "")) == "pending":
		from_legacy.skip_shop_event()
	_win_round(from_legacy)
	_win_round(from_legacy)
	assert_eq(int(from_legacy.snapshot()["round_index"]), 6)
	assert_eq(int(from_legacy._leader_stage_index), 3, "旧存档续玩到 R6 正常进入阶段 3")


func test_skill_info_copy_and_leader_screen_list_three_stages() -> void:
	for leader_id in LEADER_IDS:
		var def := _def(leader_id)
		var line := SkillInfoCopy.leader_stage_line(def)
		var tip := SkillInfoCopy.leader_stage_tooltip(def)
		var rows := SkillInfoCopy.leader_stage_rows(def)
		var stages: Array = def.get("stages", []) as Array
		assert_eq(rows.size(), stages.size(), "%s 阶段行数 = 3" % leader_id)
		assert_eq("\n".join(rows), tip, "%s tooltip 与阶段行一致" % leader_id)
		for row in rows:
			assert_true(str(row).find("第") >= 0, "%s 阶段行带回合" % leader_id)
		for stage in stages:
			var st: Dictionary = stage
			assert_true(
				line.find("第%d回合 %s" % [int(st.get("at_round", 0)), str(st.get("name", ""))]) >= 0
			)
			assert_true(tip.find(str(st.get("text", ""))) >= 0)
	var shell: Control = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	shell._show_leader()
	await get_tree().process_frame
	for leader_id in LEADER_IDS:
		var label := shell.find_child("LeaderStages_%s" % leader_id, true, false) as Label
		assert_not_null(label, "带队人卡片有阶段说明标签")
		if label == null:
			continue
		var def2 := _def(leader_id)
		for stage2 in def2.get("stages", []) as Array:
			var st2: Dictionary = stage2
			assert_true(label.text.find(str(st2.get("name", ""))) >= 0, "卡片列出阶段名")
			assert_true(
				label.text.find("第%d回合" % int(st2.get("at_round", 0))) >= 0, "卡片列出 at_round"
			)


func test_view_shows_leader_stage_banner_on_awakening() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "warm_pad_keeper"
	add_child_autofree(demo)
	await get_tree().process_frame
	var run: RunLoop = demo._run
	assert_eq(int(run._leader_stage_index), 1)
	_win_round(run)
	_win_round(run)
	assert_eq(int(run.snapshot()["round_index"]), 3)
	demo._refresh_phase()
	await get_tree().process_frame
	var toast: Control = demo._toast
	assert_true(toast.visible, "进入阶段 2 弹出横幅气泡")
	var title_label := toast.find_child("ItemEquipText", true, false) as Label
	assert_not_null(title_label)
	if title_label != null:
		assert_true(title_label.text.find("带队人觉醒") >= 0)
		assert_true(title_label.text.find("双份保底") >= 0)
	var cost_label := toast.find_child("ItemEquipCost", true, false) as Label
	assert_not_null(cost_label)
	if cost_label != null:
		assert_true(cost_label.visible)
		assert_true(cost_label.text.find("两件") >= 0)
