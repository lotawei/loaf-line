extends GutTest

## 暂停放弃本场：走既有落败结算（掉 1 心），无跳过商店出口。


func _skip_shop_event_if_needed(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(3)
	return run


func _enter_battle(run: RunLoop) -> void:
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())


func test_forfeit_battle_drops_heart_and_settles_loss() -> void:
	var run := _loop()
	_enter_battle(run)
	assert_eq(int(run.snapshot()["hearts"]), RunEconomy.STARTING_HEARTS)
	assert_true(run.forfeit_battle())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
	assert_eq(int(run.snapshot()["hearts"]), RunEconomy.STARTING_HEARTS - 1)
	assert_eq(str(run.settle_info()["title"]), "本场落败")
	assert_eq(run.settle_actions(), ["回商店"])
	assert_false(bool(run.settle_info()["can_skip_shop"]))
	assert_false(bool(run.settle_info()["won"]))


func test_forfeit_on_last_heart_ends_run() -> void:
	var run := _loop()
	run.debug("set_gold", {"amount": 10})
	## 先打掉到只剩 1 心
	for _i in RunEconomy.STARTING_HEARTS - 1:
		_enter_battle(run)
		assert_true(run.forfeit_battle())
		assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
		assert_true(run.return_to_shop())
	assert_eq(int(run.snapshot()["hearts"]), 1)
	_enter_battle(run)
	assert_true(run.forfeit_battle())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_OVER)
	assert_eq(int(run.snapshot()["hearts"]), 0)
	assert_eq(str(run.settle_info()["title"]), "冒险失败")
	assert_eq(run.settle_actions(), ["再来一局"])
	assert_false(run.return_to_shop())


func test_forfeit_only_from_battle() -> void:
	var run := _loop()
	assert_false(run.forfeit_battle())
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_false(run.forfeit_battle(), "上阵阶段不能放弃本场")


func test_enemy_deploying_label_is_buzhenzhong() -> void:
	assert_eq(BoardViewLayout.enemy_deploying_label(), "布阵中")
