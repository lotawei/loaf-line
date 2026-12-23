extends GutTest

## 摊位 1/4（stall-coins）：局外金币产出与存档。
## data/stall/coins.json 表值/坏表兜底 / StallCoins.run_reward 边界 /
## GameSave.meta.coins 归一化（老存档缺字段回落 0）/ add_coins / spend_coins /
## finish_run 入账 / RunSaveBridge 传真实胜场 / 首页 _home_data()["coins"] 读真实余额。

const APP_SHELL := preload("res://view/app_shell.tscn")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const COINS_PATH := "res://data/stall/coins.json"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	GameAssets.clear_cache()
	StageService.reset_for_tests()
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	GameAssets.clear_cache()
	StageService.reset_for_tests()
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _doc() -> Dictionary:
	assert_true(FileAccess.file_exists(COINS_PATH), "缺 data/stall/coins.json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(COINS_PATH))
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "coins.json 须是 JSON 对象")
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


func _force_end(demo: Node, wins_before_loss: int) -> void:
	## 把一趟主线推到结束相位：先赢 wins_before_loss 场，再一直输到 RUN_OVER（或先通关）。
	var run: RunLoop = demo._run
	var won := 0
	var guard := 0
	while (
		int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR
		and int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_OVER
	):
		guard += 1
		if guard > 64:
			assert_true(false, "run did not reach end within 64 transitions")
			return
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			assert_true(run.go_to_lineup())
		elif phase == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle())
		elif phase == RunLoop.Phase.BATTLE:
			var win := won < wins_before_loss
			run.debug("finish_battle", {"won": win})
			if win:
				won += 1
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		else:
			assert_true(false, "unexpected phase %d" % phase)
			return


func test_coins_table_schema_and_gameassets_read() -> void:
	var doc := _doc()
	assert_eq(int(doc.get("schema_version", 0)), 1, "schema_version=1")
	assert_eq(int(doc.get("per_win", -1)), 1, "每胜 1 金")
	assert_eq(int(doc.get("clear_bonus", -1)), 3, "通关额外 3 金")
	assert_eq(StallCoins.per_win(), 1)
	assert_eq(StallCoins.clear_bonus(), 3)
	assert_true(GameAssets._json_cache.has("res://data/stall/coins.json"), "读表应走 GameAssets.json")


func test_run_reward_boundaries() -> void:
	assert_eq(StallCoins.run_reward(false, 0), 0, "0 胜失败 0 金")
	assert_eq(StallCoins.run_reward(false, 3), 3, "失败按已达胜场给")
	assert_eq(StallCoins.run_reward(true, 0), 3, "通关哪怕 0 胜也给通关奖励")
	assert_eq(StallCoins.run_reward(true, 6), 9, "6 胜通关 = 6 + 3")
	assert_eq(StallCoins.run_reward(false, -2), 0, "负胜场按 0")
	assert_eq(StallCoins.run_reward(true, -5), 3, "负胜场不影响通关奖励")


func test_bad_table_falls_back_to_defaults() -> void:
	GameAssets._json_cache["res://data/stall/coins.json"] = {}
	assert_eq(StallCoins.run_reward(true, 2), 5, "缺 schema_version → 默认 1/3")
	GameAssets._json_cache["res://data/stall/coins.json"] = {
		"schema_version": 99, "per_win": 100, "clear_bonus": 100
	}
	assert_eq(StallCoins.run_reward(true, 1), 4, "未知 schema 版本 → 默认值")
	GameAssets._json_cache["res://data/stall/coins.json"] = {
		"schema_version": 1, "per_win": -5, "clear_bonus": "oops"
	}
	assert_eq(StallCoins.per_win(), 1, "负值回落默认")
	assert_eq(StallCoins.clear_bonus(), 3, "非数值回落默认")
	GameAssets.clear_cache()
	assert_eq(StallCoins.run_reward(true, 2), 5, "清缓存后重读盘上表")


func test_meta_coins_default_old_save_and_garbage() -> void:
	var store := MemorySaveStore.new()
	var save := GameSave.new(store)
	assert_eq(int(save.load_meta().get("coins", -1)), 0, "新存档 coins = 0")
	store.save(GameSave.SLOT_META, {"tutorial_done": true})
	assert_eq(int(save.load_meta().get("coins", -1)), 0, "老存档缺 coins 回落 0")
	store.save(GameSave.SLOT_META, {"coins": -7})
	assert_eq(int(save.load_meta().get("coins", -1)), 0, "负数夹回 0")
	store.save(GameSave.SLOT_META, {"coins": "oops"})
	assert_eq(int(save.load_meta().get("coins", -1)), 0, "垃圾值回落 0")
	store.save(GameSave.SLOT_META, {"coins": 12})
	assert_eq(int(save.load_meta().get("coins", -1)), 12, "正常值可读")
	save.save_meta({"coins": -3})
	assert_eq(int(save.load_meta().get("coins", -1)), 0, "save_meta 同样规范化负数")


func test_add_and_spend_coins() -> void:
	var save := GameSave.new()
	assert_eq(save.add_coins(5), 5, "入账返回余额")
	assert_eq(save.add_coins(0), 5, "加 0 不变")
	assert_eq(save.add_coins(-3), 5, "负数入账忽略")
	assert_eq(int(save.load_meta().get("coins", -1)), 5, "余额落盘")
	assert_false(save.spend_coins(6), "余额不足不扣")
	assert_eq(int(save.load_meta().get("coins", -1)), 5, "余额不足余额不变")
	assert_false(save.spend_coins(-1), "负数扣款拒绝")
	assert_true(save.spend_coins(0), "扣 0 视作成功")
	assert_true(save.spend_coins(5), "余额足扣款成功")
	assert_eq(int(save.load_meta().get("coins", -1)), 0, "扣完归 0")
	assert_false(save.spend_coins(1), "空余额再扣拒绝")


func test_finish_run_credits_coins() -> void:
	var save := GameSave.new()
	save.finish_run(false, 3, "stage_1", 2)
	assert_eq(int(save.load_meta().get("coins", -1)), 2, "失败按 2 胜给 2 金")
	save.finish_run(true, 6, "stage_1", 6)
	assert_eq(int(save.load_meta().get("coins", -1)), 11, "6 胜通关再入 6+3 = 9")
	save.finish_run(true, 6, "stage_1")
	assert_eq(int(save.load_meta().get("coins", -1)), 14, "旧调用方不传 wins 仍拿通关奖励 3")
	save.finish_run(false, 2)
	assert_eq(int(save.load_meta().get("coins", -1)), 14, "不传 wins 的失败 +0")
	assert_eq(save.load_run(), {}, "finish_run 仍清掉进行中的一趟")


func test_run_save_bridge_passes_real_wins() -> void:
	## 6 胜通关：真实胜场 6 → 6 + 3 = 9（若传 0 只会是 3）。
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo)
	await get_tree().process_frame
	_force_end(demo, 99)
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "6 胜推至通关")
	assert_eq(int(demo._run.snapshot()["wins"]), 6, "快照胜场为 6")
	demo._refresh_phase()
	assert_eq(int(GameSave.new().load_meta().get("coins", -1)), 9, "RunSaveBridge 传真实胜场：6 + 3 = 9")
	demo.queue_free()
	await get_tree().process_frame
	## 失败趟：赢 1 场后耗尽 5 心 → 1 金（不是 0，也不是通关奖励）。
	SaveStore.set_shared(MemorySaveStore.new())
	var demo2: Node = RUN_DEMO.instantiate()
	demo2.pending_leader_id = "bath_lifeguard"
	add_child_autofree(demo2)
	await get_tree().process_frame
	_force_end(demo2, 1)
	assert_eq(int(demo2._run.snapshot()["phase"]), RunLoop.Phase.RUN_OVER, "耗尽 5 心结束")
	assert_eq(int(demo2._run.snapshot()["wins"]), 1, "快照胜场为 1")
	demo2._refresh_phase()
	assert_eq(int(GameSave.new().load_meta().get("coins", -1)), 1, "失败按 1 胜入账 1 金（无通关奖励）")


func test_daily_challenge_produces_no_coins() -> void:
	## 每日挑战首版不产金币（只升不降可重复挑战，给金币＝可刷）：通关也只记 daily_best。
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	demo.start_daily("2026-12-22", "bath_lifeguard", "stage_1")
	_force_end(demo, 99)
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "每日 6 胜通关")
	demo._refresh_phase()
	var save := GameSave.new()
	assert_eq(int(save.load_meta().get("coins", -1)), 0, "每日挑战不通关也不产局外金币")
	assert_true(bool(save.daily_best("2026-12-22").get("cleared", false)), "当日最佳照常记录")


func test_home_data_coins_reflects_real_meta() -> void:
	var save := GameSave.new()
	save.finish_run(true, 6, "stage_1", 6)
	assert_eq(int(save.load_meta().get("coins", -1)), 9)
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	assert_eq(int(shell._home_data().get("coins", -1)), 9, '首页 _home_data()["coins"] 读真实 meta')
