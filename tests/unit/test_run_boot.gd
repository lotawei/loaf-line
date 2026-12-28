extends GutTest

## sim/run_boot.gd（从 sim/run_loop.gd 迁出的会话初始化 / 开局 / 快照块）直测 +
## RunLoop 同名薄委托 / 源码契约。行为与原实现逐字一致：_init / load_stage_tables /
## apply_stage_tables / start_run / apply_leader / _advance_leader_stage / snapshot / _make_piece
## 调用路径不变，不新增 RunLoop public 方法。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _loop(seed_value: int = 7, stage_id: String = "") -> RunLoop:
	var run := RunLoop.new(_catalog(), stage_id)
	run.start_run(seed_value)
	return run


func test_run_loop_thin_delegates_and_source_contract() -> void:
	var loop_src := FileAccess.get_file_as_string("res://sim/run_loop.gd")
	var lines := loop_src.strip_edges(false, true).split("\n")
	assert_lte(lines.size(), 510, "run_loop.gd 迁出后 ≤510 行测锁")
	assert_lte(lines.size(), 505, "run_loop.gd 迁出后 ≤505 行")
	assert_true(
		loop_src.contains('func _init(catalog: UnitCatalog, stage_id: String = "") -> void:'),
		"_init 保留"
	)
	assert_true(
		loop_src.contains('func load_stage_tables(stage_id: String = "") -> void:'),
		"load_stage_tables 同名薄委托保留"
	)
	assert_true(
		loop_src.contains(
			"func apply_stage_tables(enemy_plans: Dictionary, shop_weights: Array) -> void:"
		),
		"apply_stage_tables 同名薄委托保留"
	)
	assert_true(loop_src.contains("func start_run(seed_value: int = 1) -> void:"), "start_run 保留")
	assert_true(
		loop_src.contains("func apply_leader(leader_id: String) -> bool:"), "apply_leader 同名薄委托保留"
	)
	assert_true(
		loop_src.contains("func _advance_leader_stage() -> void:"), "_advance_leader_stage 保留"
	)
	assert_true(loop_src.contains("func snapshot() -> Dictionary:"), "snapshot 同名薄委托保留")
	assert_true(
		loop_src.contains("func _make_piece(unit_id: String, star: int) -> Dictionary:"),
		"_make_piece 同名薄委托保留"
	)
	assert_true(
		loop_src.contains("static func lean_unit_ids() -> Array:"), "static lean_unit_ids 薄委托保留"
	)
	assert_true(loop_src.contains("RunBoot.session_init(self, catalog, stage_id)"), "_init 委托")
	assert_true(
		loop_src.contains("RunBoot.load_stage_tables(self, stage_id)"), "load_stage_tables 委托"
	)
	assert_true(
		loop_src.contains("RunBoot.apply_stage_tables(self, enemy_plans, shop_weights)"),
		"apply_stage_tables 委托"
	)
	assert_true(loop_src.contains("RunBoot.start_run(self, seed_value)"), "start_run 委托")
	assert_true(
		loop_src.contains("return RunBoot.apply_leader(self, leader_id)"), "apply_leader 委托"
	)
	assert_true(loop_src.contains("RunBoot.advance_leader_stage(self)"), "_advance_leader_stage 委托")
	assert_true(loop_src.contains("return RunBoot.snapshot(self)"), "snapshot 委托")
	assert_true(
		loop_src.contains("return RunBoot.make_piece(self, unit_id, star)"), "_make_piece 委托"
	)
	assert_true(loop_src.contains("return RunBoot.lean_unit_ids()"), "lean_unit_ids 委托")
	## 已迁出的实现体不应留在 run_loop（抽查字面量）
	assert_false(loop_src.contains("ShopEventCatalog.new()"), "_init 建事件表已迁出")
	assert_false(loop_src.contains("StageService.current_stage_id()"), "load_stage_tables 已迁出")
	assert_false(loop_src.contains('"max_hearts"'), "snapshot 字典已迁出")
	var helper_src := FileAccess.get_file_as_string("res://sim/run_boot.gd")
	var helper_lines := helper_src.strip_edges(false, true).split("\n")
	assert_lte(helper_lines.size(), 180, "run_boot.gd ≤180 行")
	assert_true(helper_src.contains("class_name RunBoot"))
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		## 只查字符串字面量之外的代码标识（报错文案里的 "RunLoop: ..." 不算引用）
		var outside := ""
		var parts := code.split('"')
		for i in parts.size():
			if i % 2 == 0:
				outside += parts[i]
		assert_false(outside.contains("RunLoop"), "helper 代码不反向引用 RunLoop：%s" % code)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("func "):
			assert_true(false, "helper 不允许非 static 顶层函数：%s" % code)
	assert_true(helper_src.contains("const PHASE_SHOP := 0"), "helper 独立 PHASE_SHOP 常量")
	assert_true(helper_src.contains("const MAX_STAR := 3"), "helper 独立 MAX_STAR 常量")
	assert_eq(RunBoot.PHASE_SHOP, RunLoop.Phase.SHOP, "PHASE_SHOP 对齐 RunLoop.Phase.SHOP")
	assert_eq(RunBoot.MAX_STAR, RunLoop.MAX_STAR, "MAX_STAR 对齐 RunLoop.MAX_STAR")


func test_session_init_wires_catalogs_memory_and_stage_tables() -> void:
	var run := RunLoop.new(_catalog(), "stage_2")
	assert_eq(run._stage_id, "stage_2", "显式 stage_id 落到 _stage_id")
	assert_ne(run._event_catalog, null, "事件表已建")
	assert_ne(run._item_catalog, null, "饰品表已建")
	assert_ne(run._leader_catalog, null, "带队人表已建")
	assert_ne(run._memory, null, "RunMemory 已建")
	assert_ne(run._rng, null, "rng 已建")
	assert_eq(run._field.size(), Board.SLOT_COUNT, "_field 五格")
	for slot in Board.SLOT_COUNT:
		assert_true(run._field[slot] == null, "开局 _field 全空")
	assert_eq(run._stage_tables.stage_id(), "stage_2", "StageTables 已载 stage_2")
	assert_eq(run._unit_pool, run._stage_tables.unit_pool(), "_unit_pool 读表")
	assert_true(run._event_catalog.drawable_ids().size() > 0, "事件池非空")
	for ev_id in run._event_catalog.drawable_ids():
		assert_true(
			ev_id in run._stage_tables.events_config().get("enabled", []),
			"可抽事件都在关卡 enabled 里：%s" % ev_id
		)
	## 无 stage_id：走 StageService 当前关（默认 stage_1）
	var default_run := RunLoop.new(_catalog())
	assert_eq(default_run._stage_id, StageTables.DEFAULT_STAGE_ID, "缺省关 stage_1")
	## load_stage_tables 可换关（同名薄委托）
	default_run.load_stage_tables("stage_1_hard")
	assert_eq(default_run._stage_id, "stage_1_hard", "load_stage_tables 改 _stage_id")
	assert_eq(default_run._stage_tables.stage_id(), "stage_1_hard", "StageTables 换到 hard")


func test_start_run_resets_state_and_rolls_deterministic_shop() -> void:
	var run := _loop(11)
	## 弄脏全部运行态
	run._gold = 999
	run._hearts = 1
	run._wins = 4
	run._round_index = 5
	run._bench.append({"unit_id": "otter_towel", "star": 1, "uid": 77})
	run._field[0] = {"unit_id": "otter_towel", "star": 1, "uid": 78}
	run._last_battle_won = true
	run._had_fainted_allies = true
	run._settle_note = "x"
	run._shop_event = {"id": "shower", "state": "accepted"}
	run._accepted_effect = "wet"
	run._battle_event_notice = "notice"
	run._bandage_rules_applied = true
	run._mood_notes.append("m")
	run._fluff_note = "f"
	run._prev_adjacent_pairs.append({"a": 1, "b": 2})
	run._shop_frozen.append(true)
	run._carried_frozen_offers.append({"unit_id": "otter_towel"})
	run._shop_item_offers_forced.append("warm_pad")
	run._pending_battle_flags["x"] = true
	run._glutton_shop_discount = -2
	run._playdead_shop_discount = -3
	run._force_snack_next_shop = true
	run._snack_price_bonus = -4
	run._event_resolved_this_visit = true
	run._next_piece_uid = 42
	run._last_item_equip = {"ok": true}
	run.last_battle_report = {"won": true}
	run._leader_id = "park_ranger"
	run._leader_passive_id = "p"
	run._leader_stage_index = 2
	run._leader_stage_notice = {"stage": 3}
	run.start_run(23)
	assert_eq(run._phase, RunLoop.Phase.SHOP, "相位回 SHOP")
	assert_eq(run._gold, run._starting_gold(), "金回起始值")
	assert_eq(run._hearts, run._starting_hearts(), "心回起始值")
	assert_eq(run._wins, 0, "胜场清零")
	assert_eq(run._round_index, 1, "回合回 1")
	assert_eq(run._bench, [], "备战席清空")
	assert_true(run._field[0] == null, "场上清空")
	assert_true(run._battle == null, "战斗清空")
	assert_false(run._last_battle_won, "胜负清")
	assert_false(run._had_fainted_allies, "阵亡标记清")
	assert_eq(run._settle_note, "", "结算备注清")
	assert_true(
		run._shop_event.is_empty() or str(run._shop_event.get("state", "")) == "pending", "事件重 roll"
	)
	assert_eq(run._accepted_effect, "", "已接受效果清")
	assert_eq(run._battle_event_notice, "", "开战通知清")
	assert_false(run._bandage_rules_applied, "创可贴标清")
	assert_eq(run._mood_notes, [], "小情绪清")
	assert_eq(run._fluff_note, "", "毛躁清")
	assert_eq(run._prev_adjacent_pairs, [], "相邻对清")
	for frozen_flag in run._shop_frozen:
		assert_false(bool(frozen_flag), "冻结标清")
	assert_eq(run._carried_frozen_offers, [], "带入冻结清")
	assert_eq(run._shop_item_offers_forced, [], "强制饰品清")
	assert_eq(run._pending_battle_flags, {}, "待生效旗标清")
	assert_eq(run._glutton_shop_discount, 0, "贪吃折扣清")
	assert_eq(run._playdead_shop_discount, 0, "装死折扣清")
	assert_false(run._force_snack_next_shop, "强制零食清")
	assert_eq(run._snack_price_bonus, 0, "零食价清")
	assert_false(run._event_resolved_this_visit, "事件访问标清")
	assert_eq(run._next_piece_uid, 1, "棋子 uid 归 1")
	assert_eq(run._last_item_equip, {}, "上次佩戴清")
	assert_eq(run.last_battle_report, {}, "战报清")
	assert_eq(run._leader_id, "", "带队人清")
	assert_eq(run._leader_passive_id, "", "被动清")
	assert_eq(run._leader_stage_index, 0, "阶段清")
	assert_eq(run._leader_stage_notice, {}, "阶段通知清")
	assert_eq(run._master_seed, 23, "master seed 写入")
	assert_eq(run._rng.seed, 23, "rng seed 写入")
	assert_eq(run._shop.size(), RunLoop.SHOP_SLOT_COUNT, "起手 5 格货架")
	## 同 seed 可重现、异 seed 不同
	assert_eq(
		JSON.stringify(_loop(23).shop_offers()), JSON.stringify(run.shop_offers()), "同 seed 同货架"
	)
	assert_ne(
		JSON.stringify(_loop(24).shop_offers()), JSON.stringify(run.shop_offers()), "异 seed 异货架"
	)


func test_apply_leader_writes_passive_and_starter_bench() -> void:
	var run := _loop(5)
	assert_false(run.apply_leader("no_such_leader"), "未知道人 false")
	assert_eq(run._leader_id, "", "未知 id 不写 _leader_id")
	assert_eq(run.bench_count(), 0, "未知 id 不给棋子")
	assert_true(run.apply_leader("warm_pad_keeper"), "暖垫店长可开")
	assert_eq(run._leader_id, "warm_pad_keeper", "写入 leader_id")
	assert_ne(run._leader_passive_id, "", "写入 passive_id")
	assert_eq(run._leader_stage_index, 1, "开局即落阶段 1（index 1 起）")
	assert_eq(run.bench_count(), 1, "起手宠物进备战席")
	var starter := str(run.bench_piece(0).get("unit_id", ""))
	var def: Dictionary = run._leader_catalog.get_leader("warm_pad_keeper")
	assert_eq(starter, str(def.get("starter_unit_id", "")), "备战席是起手宠物")
	assert_eq(int(run.bench_piece(0).get("star", 0)), 1, "起手宠物 1★")
	assert_eq(run._gold, run._starting_gold(), "不扣金（0 金起手仍可用）")
	assert_eq(run.bench_piece(0).get("item_id", ""), "", "不自动带饰品")


func test_advance_leader_stage_index_and_notice() -> void:
	## 无带队人：空转
	var bare := _loop(3)
	bare._round_index = 3
	bare._advance_leader_stage()
	assert_eq(bare._leader_stage_index, 0, "无带队人空转")
	assert_eq(bare._leader_stage_notice, {}, "无带队人无通知")
	## 暖垫店长 R1 阶段 0；R3 进阶段 1 并记通知
	var run := _loop(3)
	assert_true(run.apply_leader("warm_pad_keeper"), "选人")
	run._round_index = 1
	run._advance_leader_stage()
	assert_eq(run._leader_stage_index, 1, "R1 仍在阶段 1")
	assert_eq(run._leader_stage_notice, {}, "未进阶段无通知")
	run._round_index = 3
	run._advance_leader_stage()
	assert_eq(run._leader_stage_index, 2, "R3 进阶段 2")
	assert_ne(run._leader_stage_notice, {}, "新阶段写通知")
	run._round_index = 5
	run._advance_leader_stage()
	assert_eq(run._leader_stage_index, 3, "R5 进阶段 3")
	assert_ne(run._leader_stage_notice, {}, "阶段 3 写通知")


func test_snapshot_fields_and_event_applied_flag() -> void:
	var run := _loop(9)
	var snap := run.snapshot()
	for key in [
		"stage_id",
		"phase",
		"gold",
		"hearts",
		"max_hearts",
		"wins",
		"round_index",
		"wins_to_clear",
		"interest",
		"event_applied",
		"battle_notice",
		"leader_id"
	]:
		assert_true(snap.has(key), "snapshot 含 %s" % key)
	assert_eq(snap["stage_id"], StageTables.DEFAULT_STAGE_ID, "stage_id")
	assert_eq(int(snap["phase"]), RunLoop.Phase.SHOP, "phase SHOP")
	assert_eq(int(snap["gold"]), run._gold, "gold")
	assert_eq(int(snap["hearts"]), run._starting_hearts(), "hearts")
	assert_eq(int(snap["max_hearts"]), run._starting_hearts(), "max_hearts")
	assert_eq(int(snap["wins"]), 0, "wins")
	assert_eq(int(snap["round_index"]), 1, "round_index")
	assert_eq(int(snap["wins_to_clear"]), run._round_cap(), "wins_to_clear 是关长度")
	assert_eq(int(snap["interest"]), run._interest_for_gold(run._gold), "interest")
	assert_false(bool(snap["event_applied"]), "未接受事件")
	assert_eq(str(snap["leader_id"]), "", "未选带队人")
	## 接受事件 → event_applied true；battle_notice 透传
	run._gold = 99
	assert_true(run.accept_shop_event(), "接受事件")
	run._battle_event_notice = "湿身"
	var snap2 := run.snapshot()
	assert_true(bool(snap2["event_applied"]), "接受后 event_applied true")
	assert_eq(str(snap2["battle_notice"]), "湿身", "battle_notice 透传")


func test_apply_stage_tables_swaps_enemy_plans_and_weights() -> void:
	var run := _loop(4)
	run.apply_stage_tables({1: [{"slot": 0, "unit_id": "possum_flop", "star": 3}]}, [[100, 0, 0]])
	run.start_run(4)
	assert_eq(int(run.snapshot()["wins_to_clear"]), 1, "自定义表关长度 1")
	var plan := run.enemy_field_piece(0)
	assert_eq(str(plan.get("unit_id", "")), "possum_flop", "自定义敌阵生效")
	assert_eq(int(plan.get("star", 0)), 3, "自定义敌阵星级")
	## 权重 100/0/0 → 5 格全 common
	var catalog := _catalog()
	for offer in run.shop_offers():
		var unit_id := str(offer.get("unit_id", ""))
		if unit_id == "":
			continue
		assert_eq(str(catalog.get_unit(unit_id).get("rarity", "")), "common", "权重档强制 common")


func test_lean_unit_ids_and_helper_direct_calls_match_host() -> void:
	var ids := RunLoop.lean_unit_ids()
	assert_eq(ids.size(), 24, "默认关池 24 只")
	assert_eq(ids, RosterCatalog.pool_ids(StageTables.DEFAULT_POOL_ID), "lean_unit_ids 读池子表")
	assert_eq(RunBoot.lean_unit_ids(), ids, "helper 直调同源")
	## make_piece：uid 递增 + 星级夹取
	var run := _loop(2)
	var p1 := run._make_piece("otter_towel", 1)
	var p2 := run._make_piece("otter_towel", 5)
	assert_eq(int(p1["uid"]), 1, "首张 uid 1")
	assert_eq(int(p2["uid"]), 2, "次张 uid 2")
	assert_eq(int(p2["star"]), RunLoop.MAX_STAR, "星级夹到 3★")
	assert_eq(int(run._next_piece_uid), 3, "uid 计数递增")
	assert_eq(p1["item_id"], "", "新棋子无饰品")
	assert_false(bool(p1["bandage"]), "新棋子无创可贴")
	assert_false(bool(p1["mood_fed"]), "新棋子未喂")
	assert_false(bool(p1["mood_yawned"]), "新棋子未打哈欠")
	## helper 直调与宿主薄委托同源（同一 seed 全快照一致）
	var a := _loop(13)
	var b := RunLoop.new(_catalog())
	RunBoot.start_run(b, 13)
	assert_eq(JSON.stringify(a.snapshot()), JSON.stringify(b.snapshot()), "start_run 两路快照一致")
	assert_eq(JSON.stringify(a.shop_offers()), JSON.stringify(b.shop_offers()), "两路货架一致")
	assert_true(RunBoot.apply_leader(b, "park_ranger"), "helper 直调 apply_leader")
	assert_true(a.apply_leader("park_ranger"), "宿主 apply_leader")
	assert_eq(JSON.stringify(a.snapshot()), JSON.stringify(b.snapshot()), "apply_leader 两路一致")
	assert_eq(JSON.stringify(a._bench), JSON.stringify(b._bench), "起手宠物两路一致")
	b._round_index = 3
	RunBoot.advance_leader_stage(b)
	assert_eq(b._leader_stage_index, a._leader_stage_index + 1, "helper 直调推进阶段")
	assert_ne(b._leader_stage_notice, {}, "helper 直调写阶段通知")
