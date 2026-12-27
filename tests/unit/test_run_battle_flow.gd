extends GutTest

## sim/run_battle_flow.gd（从 sim/run_loop.gd 迁出的开战 / 推进 / 放弃 / 结算 / 回商店流程块）直测 +
## RunLoop 薄委托 / 源码契约。规则与原实现一致：不新开 public 入口、不新增 RunLoop public 方法、
## 不改 RNG 调用顺序 / 规则语义。

const FLOW_HELPERS := {
	"shop_event_resolved": "RunBattleFlow.shop_event_resolved(self)",
	"go_to_lineup": "RunBattleFlow.go_to_lineup(self)",
	"return_to_shop_from_lineup": "RunBattleFlow.return_to_shop_from_lineup(self)",
	"settle_info": "RunBattleFlow.settle_info(self)",
	"settle_actions": "RunBattleFlow.settle_actions(self)",
	"_settle_title": "RunBattleFlow._settle_title(self)",
	"begin_battle": "RunBattleFlow.begin_battle(self)",
	"step_battle": "RunBattleFlow.step_battle(self)",
	"forfeit_battle": "RunBattleFlow.forfeit_battle(self)",
	"return_to_shop": "RunBattleFlow.return_to_shop(self)",
	"_debug_finish_battle": "RunBattleFlow._debug_finish_battle(self, player_won)",
	"_apply_settle_outcome": "RunBattleFlow._apply_settle_outcome(self)",
	"_settle_from_battle": "RunBattleFlow._settle_from_battle(self)",
	"_any_player_fainted_or_missing": "RunBattleFlow._any_player_fainted_or_missing(self)",
	"_apply_round_payout": "RunBattleFlow._apply_round_payout(self)",
	"_has_any_field_unit": "RunBattleFlow._has_any_field_unit(self)",
	"_place_starred": "RunBattleFlow._place_starred(self, battle, side, slot, piece)",
	"_place_enemy_lineup": "RunBattleFlow._place_enemy_lineup(self, battle)",
	"_enemy_plan_for_round": "RunBattleFlow._enemy_plan_for_round(self)",
}


func _loop(seed_value: int = 7) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _ready_battle(run: RunLoop, unit_id: String = "otter_towel") -> bool:
	## SHOP →（备一只）上阵 → 开战。
	if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
		run.debug("add_bench", {"unit_id": unit_id, "star": 1})
		if not run.place_from_bench(0, Board.Slot.FRONT_LEFT):
			return false
	if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
		if not run.go_to_lineup():
			return false
	return run.begin_battle()


func _player_units(run: RunLoop) -> int:
	var count := 0
	for slot in Board.SLOT_COUNT:
		if run.battle().get_combatant(Battle.Side.PLAYER, slot) != null:
			count += 1
	return count


func _enemy_units(run: RunLoop) -> int:
	var count := 0
	for slot in Board.SLOT_COUNT:
		if run.battle().get_combatant(Battle.Side.ENEMY, slot) != null:
			count += 1
	return count


func test_run_loop_thin_delegates_and_source_contract() -> void:
	var loop_src := FileAccess.get_file_as_string("res://sim/run_loop.gd")
	var lines := loop_src.strip_edges(false, true).split("\n")
	assert_lte(lines.size(), 720, "run_loop.gd 迁出后 ≤720 行测锁")
	assert_lte(lines.size(), 700, "run_loop.gd 迁出后 ≤700 行")
	for fn in FLOW_HELPERS:
		assert_true(loop_src.contains(str(FLOW_HELPERS[fn])), "薄委托保留：%s" % fn)
		assert_true(loop_src.contains("func %s(" % fn), "同名薄委托保留：%s" % fn)
	assert_eq(RunLoop.MAX_BEATS, RunBattleFlow.MAX_BEATS, "MAX_BEATS 常量别名同源")
	assert_eq(RunBattleFlow.MAX_BEATS, 90, "拍数上限仍是 90")
	var helper_src := FileAccess.get_file_as_string("res://sim/run_battle_flow.gd")
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("RunLoop"), "helper 代码不反向引用 RunLoop：%s" % code)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("func "):
			assert_true(false, "helper 不允许非 static 顶层函数：%s" % code)
		elif code.begins_with("static func "):
			assert_true(true, "静态函数：%s" % code)
	assert_true(helper_src.contains("class_name RunBattleFlow"))
	assert_true(helper_src.contains("static func begin_battle(host) -> bool:"))
	assert_true(helper_src.contains("static func return_to_shop(host) -> bool:"))
	assert_eq(RunBattleFlow.PHASE_SHOP, RunLoop.Phase.SHOP, "PHASE_SHOP 对齐 Phase")
	assert_eq(RunBattleFlow.PHASE_LINEUP, RunLoop.Phase.LINEUP, "PHASE_LINEUP 对齐 Phase")
	assert_eq(RunBattleFlow.PHASE_BATTLE, RunLoop.Phase.BATTLE, "PHASE_BATTLE 对齐 Phase")
	assert_eq(RunBattleFlow.PHASE_SETTLE, RunLoop.Phase.SETTLE, "PHASE_SETTLE 对齐 Phase")
	assert_eq(RunBattleFlow.PHASE_RUN_CLEAR, RunLoop.Phase.RUN_CLEAR, "PHASE_RUN_CLEAR 对齐")
	assert_eq(RunBattleFlow.PHASE_RUN_OVER, RunLoop.Phase.RUN_OVER, "PHASE_RUN_OVER 对齐")
	## 迁出的实现体不应留在 run_loop（抽查关键字面量）
	assert_false(loop_src.contains("_battle.force_finish()"), "step_battle 实现已迁出")
	assert_false(loop_src.contains("host._carried_frozen_offers"), "helper 用 host 前缀")
	assert_false(
		loop_src.contains("_carried_frozen_offers.append((offer as Dictionary).duplicate(true))"),
		"冻结货品带入实现已迁出"
	)
	assert_false(loop_src.contains("BattleReport.build(_battle"), "BattleReport 调用已迁出")
	assert_false(loop_src.contains("unit.enable_bandage_first_skill()"), "落阵实现已迁出")


func test_begin_battle_builds_battle_places_lineups_and_clears_notice() -> void:
	var run := _loop()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.go_to_lineup())
	run._battle_event_notice = "旧提示"
	run._settle_note = "旧结算"
	run._mood_notes.append("mood")
	run._fluff_note = "fluff"
	assert_true(RunBattleFlow.begin_battle(run), "helper 直调开战")
	assert_ne(run._battle, null, "建了 Battle")
	assert_eq(run._phase, RunLoop.Phase.BATTLE, "相位进 BATTLE")
	assert_eq(run._battle_event_notice, "", "开战清事件提示")
	assert_eq(run._settle_note, "", "开战清结算说明")
	assert_eq(run._mood_notes.size(), 0, "开战清小情绪")
	assert_eq(run._fluff_note, "", "开战清 fluff")
	assert_false(run._last_battle_won, "开战重置胜负")
	assert_eq(_player_units(run), 1, "我方落阵 1 只")
	var mine: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_ne(mine, null)
	assert_eq(mine.unit_id, "otter_towel", "落阵单位正确")
	assert_gte(_enemy_units(run), 1, "敌阵按关卡预定落阵")
	assert_false(RunBattleFlow.begin_battle(run), "非 LINEUP 相位再开战失败")


func test_step_battle_advances_until_settle() -> void:
	var run := _loop()
	assert_false(RunBattleFlow.step_battle(run), "非 BATTLE 相位 step 失败")
	assert_true(_ready_battle(run))
	var guard := 0
	while guard < 200:
		guard += 1
		if not RunBattleFlow.step_battle(run):
			break
	assert_lt(guard, 200, "有界循环内结束")
	assert_true(run._battle.is_finished(), "战斗已结束")
	assert_ne(int(run._phase), RunLoop.Phase.BATTLE, "离开 BATTLE 相位")
	assert_true(
		int(run._phase) in [RunLoop.Phase.SETTLE, RunLoop.Phase.RUN_CLEAR, RunLoop.Phase.RUN_OVER],
		"落在结算/通关/失败相位"
	)
	assert_false(run.last_battle_report.is_empty(), "写 last_battle_report")
	assert_eq(bool(run.last_battle_report.get("won", false)), run._last_battle_won)
	assert_false(RunBattleFlow.step_battle(run), "离开 BATTLE 相位后 step 返回 false")


func test_forfeit_battle_loses_heart_and_records_report() -> void:
	var run := _loop()
	assert_false(RunBattleFlow.forfeit_battle(run), "非 BATTLE 相位放弃失败")
	assert_true(_ready_battle(run))
	var hearts_before: int = run._hearts
	assert_true(RunBattleFlow.forfeit_battle(run), "helper 直调放弃本场")
	assert_eq(int(run._hearts), hearts_before - 1, "放弃掉 1 心")
	assert_false(run._last_battle_won, "放弃算落败")
	assert_eq(int(run._phase), RunLoop.Phase.SETTLE, "走既有落败结算停在 SETTLE")
	assert_false(run.last_battle_report.is_empty(), "放弃也写 BattleReport")
	assert_false(bool(run.last_battle_report.get("won", true)), "报告 won=false")
	assert_false(run.settle_info().get("can_skip_shop", true), "不可跳过商店")


func test_return_to_shop_advances_round_leader_stage_and_carries_frozen() -> void:
	var run := _loop()
	assert_true(run.apply_leader("park_ranger"), "带一个带队人验阶段推进")
	var frozen_unit := str(run.shop_offers()[1].get("unit_id", ""))
	assert_true(run.toggle_freeze_shop_slot(1), "冻结 1 号格")
	assert_true(_ready_battle(run))
	assert_false(RunBattleFlow.return_to_shop(run), "非 SETTLE 相位回商店失败")
	RunBattleFlow._debug_finish_battle(run, true)
	assert_eq(int(run._phase), RunLoop.Phase.SETTLE, "赢一场后停在 SETTLE")
	## 把回合拨到 R2 → R3，验带队人阶段推进（at_round 1/3/5）
	run._round_index = 2
	var gold_before: int = run._gold
	var expected_gold: int = (
		gold_before
		+ run._interest_for_gold(gold_before)
		+ run._gold_per_round()
		+ run._gold_per_win()
	)
	assert_true(RunBattleFlow.return_to_shop(run), "helper 直调回商店")
	assert_eq(int(run._phase), RunLoop.Phase.SHOP, "相位回 SHOP")
	assert_eq(int(run._round_index), 3, "回合 +1")
	assert_eq(run._battle, null, "清旧 Battle")
	assert_eq(run._settle_note, "", "清结算说明")
	assert_eq(run._battle_event_notice, "", "清事件提示")
	assert_eq(run._accepted_effect, "", "清已接受事件效果")
	assert_eq(int(run._gold), expected_gold, "发利息 + 每回合金 + 胜场金")
	assert_eq(int(run._leader_stage_index), 2, "R2→R3 带队人切到阶段 2")
	assert_false(run._leader_stage_notice.is_empty(), "记录阶段切换通知")
	assert_eq(run.shop_offers().size(), RunEconomy.SHOP_SLOT_COUNT, "重 roll 货架")
	var carried := false
	for offer in run.shop_offers():
		if bool(offer.get("frozen", false)) and str(offer.get("unit_id", "")) == frozen_unit:
			carried = true
	assert_true(carried, "冻结货品带到下一回合商店")


func test_phase_transitions_settle_queries_and_guards() -> void:
	var run := _loop()
	## 胜负相位守门：满胜 / 0 心时不回商店
	assert_true(_ready_battle(run))
	RunBattleFlow._debug_finish_battle(run, true)
	run._wins = run._round_cap()
	assert_false(RunBattleFlow.return_to_shop(run), "满胜后不回商店")
	assert_eq(int(run._phase), RunLoop.Phase.SETTLE, "失败不改相位")
	run._wins = 0
	run._hearts = 0
	assert_false(RunBattleFlow.return_to_shop(run), "0 心不回商店")
	run._hearts = 3
	## 结算查询三件套
	run._last_battle_won = true
	assert_eq(run._settle_title(), I18n.t("settle.title.win"), "胜负结算标题")
	run._last_battle_won = false
	assert_eq(run._settle_title(), I18n.t("settle.title.lose"))
	run._phase = RunLoop.Phase.RUN_CLEAR
	assert_eq(run._settle_title(), I18n.t("settle.title.run_clear"))
	assert_eq(run.settle_actions(), [I18n.t("settle.action.replay")], "通关后动作")
	run._phase = RunLoop.Phase.RUN_OVER
	assert_eq(run._settle_title(), I18n.t("settle.title.run_over"))
	run._phase = RunLoop.Phase.SETTLE
	assert_eq(run.settle_actions(), [I18n.t("settle.action.back_to_shop")], "结算动作")
	assert_eq(bool(run.settle_info().get("won", true)), false, "settle_info 透传胜负")
	assert_eq(run._settle_title(), I18n.t("settle.title.lose"))
	run._phase = RunLoop.Phase.BATTLE
	assert_eq(run._settle_title(), "", "战斗相位无结算标题")
	assert_eq(run.settle_actions(), [], "战斗相位无结算动作")
	## go_to_lineup / return_to_shop_from_lineup 薄委托与守门
	var fresh := _loop()
	fresh.debug("force_shop_event", {"id": "box_delivery"})
	assert_eq(str(fresh.shop_event().get("state", "")), "pending")
	assert_false(fresh.shop_event_resolved(), "事件待处理")
	assert_false(fresh.go_to_lineup(), "事件未处理不能去上阵")
	fresh.debug("force_shop_event", {"id": "box_delivery"})
	assert_true(fresh.skip_shop_event())
	assert_true(fresh.shop_event_resolved(), "跳过即已处理")
	fresh._snack_price_bonus = -1
	assert_true(fresh.go_to_lineup(), "处理后去上阵")
	assert_eq(int(fresh._phase), RunLoop.Phase.LINEUP)
	assert_eq(int(fresh._snack_price_bonus), 0, "离开商店清零食减价")
	assert_false(fresh.go_to_lineup(), "已在 LINEUP 再 go 失败")
	assert_true(fresh.return_to_shop_from_lineup(), "回商店相位")
	assert_eq(int(fresh._phase), RunLoop.Phase.SHOP)
	assert_false(fresh.return_to_shop_from_lineup(), "非 LINEUP 回商店失败")
