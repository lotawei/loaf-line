extends GutTest

## 一局记忆 · 创可贴：阵亡回备战席，下场少 1 血且首次技能优先/必成。


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(42)
	return run


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func test_fainted_allies_return_to_bench_with_bandage_survivors_keep_slots() -> void:
	var run := _loop()
	_skip_event(run)
	## 场上两只：前排会死，后排存活
	run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 1})
	run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_RIGHT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	## 强制前排阵亡、后排存活
	var battle := run.battle()
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	front.mark_fainted()
	run.debug("finish_battle", {"won": false})
	assert_true(bool(run.settle_info()["bandage_rules_applied"]), "创可贴规则应真正生效")
	assert_eq(
		str(run.settle_info()["consequence"]), I18n.t(RunLoop.BANDAGE_COPY_KEY), "确实发生时才显示官方原句"
	)
	## 阵亡的回备战，不占原位；存活的留在原位
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "阵亡棋子不占原站位")
	assert_eq(run.field_unit_id(Board.Slot.BACK_RIGHT), "sparrow_chorus", "存活留原位")
	var found_bandage := false
	for i in run.bench_count():
		var piece := run.bench_piece(i)
		if str(piece.get("unit_id", "")) == "hamster_cheek":
			assert_true(bool(piece.get("bandage", false)), "阵亡棋子应带创可贴标记")
			found_bandage = true
	assert_true(found_bandage, "阵亡棋子应回备战席")


func test_bandage_next_battle_loses_one_hp_and_prioritizes_first_skill() -> void:
	var run := _loop()
	_skip_event(run)
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).mark_fainted()
	run.debug("finish_battle", {"won": false})
	assert_true(bool(run.settle_info()["bandage_rules_applied"]))
	assert_true(run.return_to_shop())
	_skip_event(run)
	## 把带创可贴的棉棉重新上阵
	var bandage_idx := -1
	for i in run.bench_count():
		if bool(run.bench_piece(i).get("bandage", false)):
			bandage_idx = i
			break
	assert_gte(bandage_idx, 0, "应有带创可贴的棋子")
	run.place_from_bench(bandage_idx, Board.Slot.FRONT_LEFT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	## 星倍后 hp5*1=5，创可贴少 1 → 4
	assert_eq(unit.hp, 4, "下场开局少 1 点血")
	assert_eq(unit.max_hp, 5, "最大生命仍按星级")
	assert_true(unit.has_bandage_first_skill(), "本场第一次技能应优先/必成")
	## 第一拍：无失败判定的 after_basic_attack → 优先放技能（先技能不普攻）
	run.step_battle()
	var ev := run.battle().events()
	assert_true(_has_event(ev, "skill"), "创可贴首动应优先放技能")
	assert_false(_has_event(ev, "basic_attack"), "首动优先技能时不应先普攻")


func test_no_faint_means_no_bandage_copy_on_real_settle() -> void:
	var run := _loop()
	_skip_event(run)
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	## 直接判胜且场上两只都还活着
	var battle := run.battle()
	for slot in Board.SLOT_COUNT:
		var enemy = battle.get_combatant(Battle.Side.ENEMY, slot)
		if enemy != null and enemy.is_alive():
			enemy.mark_fainted()
	while not battle.is_finished():
		if not run.step_battle():
			break
	assert_true(bool(run.settle_info()["won"]))
	assert_false(bool(run.settle_info()["bandage_rules_applied"]))
	assert_eq(str(run.settle_info()["consequence"]), "", "没有创可贴就不要空行文案")


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func test_bandage_fainted_stays_off_field_when_bench_full() -> void:
	var run := _loop()
	_skip_event(run)
	## 用 3★ 填满备战席，避免 2 合 1；再上场一只，补满备战，然后阵亡。
	for _i in RunLoop.BENCH_SLOT_COUNT:
		assert_true(run.debug("add_bench", {"unit_id": "otter_towel", "star": 3}))
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT)
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT - 1)
	assert_true(run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3}))
	assert_eq(run.bench_count(), RunLoop.BENCH_SLOT_COUNT, "备战席再次满员")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel")
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).mark_fainted()
	run.debug("finish_battle", {"won": false})
	assert_true(bool(run.settle_info()["bandage_rules_applied"]))
	## 阵亡棋子不得因备战满而回到场上任何格
	for slot in Board.SLOT_COUNT:
		assert_eq(run.field_unit_id(slot), "", "备战满时阵亡棋子仍不占场上站位")
	var found := false
	for i in run.bench_count():
		var piece := run.bench_piece(i)
		if str(piece.get("unit_id", "")) == "otter_towel" and bool(piece.get("bandage", false)):
			found = true
	assert_true(found, "备战满时阵亡棋子应软溢出进备战席且带创可贴")
	assert_gte(run.bench_count(), RunLoop.BENCH_SLOT_COUNT, "允许短暂超过备战席上限")
