extends GutTest

## 界面契约：商店 → 上阵 → 开战；站位前2靠上；结算仅回商店；正式精灵可挂。


func _skip_shop_event_if_needed(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(2)
	return run


func test_shop_to_lineup_to_battle_and_back() -> void:
	var run := _loop()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP)
	assert_false(run.begin_battle(), "商店阶段不能直接开战，须先去上阵")
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.LINEUP)
	assert_true(run.return_to_shop_from_lineup())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SHOP)
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "snore_cotton", "回商店保留阵容")
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE)


func test_player_front_row_is_toward_enemy_in_view_contract() -> void:
	assert_true(BoardViewLayout.player_front_is_toward_enemy())
	var rows: Array = BoardViewLayout.player_row_order()
	assert_eq(rows.size(), 2)
	assert_eq(rows[0].size(), 2, "上层是前排两格")
	assert_eq(rows[1].size(), 3, "下层是后排三格")


func test_settle_loss_keeps_official_bandage_and_return_shop_only() -> void:
	var run := _loop()
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	_skip_shop_event_if_needed(run)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).mark_fainted()
	run.debug("finish_battle", {"won": false})
	assert_eq(run.settle_actions(), ["回商店"])
	assert_eq(str(run.settle_info()["title"]), "本场落败")
	assert_eq(
		str(run.settle_info()["consequence"]), "阵亡的棋子带着创可贴回备战席：下次上场开场少 1 血，但第一次出手直接放技能（跳过普攻）。"
	)
	assert_true(bool(run.settle_info()["bandage_rules_applied"]))


func test_formal_lean_sprites_are_present() -> void:
	assert_true(UnitSprites.all_lean_formal(), "六人正式 64×64 idle/00 + animation.json 须在 art/units")
	assert_eq(UnitSprites.FRAME, 64)
