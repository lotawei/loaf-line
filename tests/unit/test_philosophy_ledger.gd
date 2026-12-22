extends GutTest

## sim/philosophy_ledger.gd（从 sim/philosophy_runtime.gd 迁出的过犹不及账本）直测 +
## philosophy_runtime 薄委托契约。规则与原实现一致：全场累计面板记账、唯一最高输出 ×work_mult、
## 唯一最高承伤 ×hit_mult、beat < start_beat 或存活 < min_alive 不判定、不改 RNG。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _over_battle() -> Battle:
	## beaver_grind 带被动 over_work（work_mult 0.7 / hit_mult 1.3 / min_alive 2 / start_beat 2）。
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "beaver_grind")
	battle.place(Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "hamster_cheek")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.start()
	for unit in [
		battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT),
		battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT),
		battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT),
	]:
		unit.max_hp = 30
		unit.hp = 30
	return battle


func test_active_and_param_read_over_work_from_alive_unit() -> void:
	var battle := _over_battle()
	assert_true(PhilosophyLedger.active(battle), "存活 beaver_grind 带 over_work → active")
	assert_almost_eq(float(PhilosophyLedger.param(battle, "work_mult", 0.7)), 0.7, 0.0001)
	assert_almost_eq(float(PhilosophyLedger.param(battle, "hit_mult", 1.3)), 1.3, 0.0001)
	assert_eq(PhilosophyLedger.param(battle, "no_such_key", 9), 9, "缺 key 回默认值")
	var beaver := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	beaver.hp = 0
	assert_false(PhilosophyLedger.active(battle), "阵亡后不再 active")
	assert_eq(PhilosophyLedger.param(battle, "work_mult", 0.7), 0.7, "无存活 over_work → 默认值")


func test_settle_damage_accumulates_ledger_and_toggles_statuses() -> void:
	var battle := _over_battle()
	var beaver := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var otter := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle._beat = 2
	PhilosophyLedger.settle_damage(battle, beaver, otter, 2)
	assert_eq(battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT]["dealt"], 2)
	assert_eq(battle._ledger[Battle.Side.ENEMY][Board.Slot.FRONT_LEFT]["taken"], 2)
	assert_true(beaver.has_status("over_work"), "唯一最高输出 → over_work")
	assert_true(otter.has_status("over_hit"), "唯一最高承伤 → over_hit")
	PhilosophyLedger.settle_damage(battle, beaver, otter, 3)
	assert_eq(battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT]["dealt"], 5, "累计记账")
	# 薄委托：skill_runtime.on_damage_settled → philosophy_runtime → 账本
	battle._skills.on_damage_settled(beaver, otter, 4)
	assert_eq(battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT]["dealt"], 9, "薄委托落账")


func test_settle_damage_without_over_work_clears_and_noops_ledger() -> void:
	var battle := Battle.new(_catalog())
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
	battle.start()
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle._beat = 2
	PhilosophyLedger.settle_damage(battle, otter, hamster, 3)
	assert_eq(
		battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT]["dealt"], 0, "无 over_work 不记账"
	)
	assert_false(hamster.has_status("over_hit"))


func test_unique_top_ties_and_zero_return_null() -> void:
	var battle := _over_battle()
	var beaver := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var otter := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var alive := [beaver, hamster, otter]
	assert_eq(PhilosophyLedger.unique_top(battle, alive, "dealt"), null, "全 0 不算最高")
	battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT]["dealt"] = 4
	assert_eq(PhilosophyLedger.unique_top(battle, alive, "dealt"), beaver)
	battle._ledger[Battle.Side.PLAYER][Board.Slot.BACK_LEFT]["dealt"] = 4
	assert_eq(PhilosophyLedger.unique_top(battle, alive, "dealt"), null, "并列不判定")


func test_unit_dead_clears_cell_and_recomputes_statuses() -> void:
	var battle := _over_battle()
	var beaver := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var otter := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle._beat = 2
	PhilosophyLedger.settle_damage(battle, beaver, otter, 2)
	assert_true(otter.has_status("over_hit"))
	PhilosophyLedger.unit_dead(battle, otter)
	assert_eq(battle._ledger[Battle.Side.ENEMY][Board.Slot.FRONT_LEFT], {"dealt": 0, "taken": 0})
	assert_false(otter.has_status("over_hit"), "阵亡清账后不再承伤最高")
	battle._skills.on_unit_dead(beaver)
	assert_eq(battle._ledger[Battle.Side.PLAYER][Board.Slot.FRONT_LEFT], {"dealt": 0, "taken": 0})


func test_clear_over_statuses_and_valid_slot_guards() -> void:
	var battle := _over_battle()
	var beaver := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var otter := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	battle._beat = 2
	PhilosophyLedger.settle_damage(battle, beaver, otter, 2)
	PhilosophyLedger.clear_over_statuses(battle)
	assert_false(beaver.has_status("over_work"))
	assert_false(otter.has_status("over_hit"))
	assert_true(PhilosophyLedger.valid_slot(beaver))
	assert_false(PhilosophyLedger.valid_slot(null))
	var stray := beaver
	stray.slot = 99
	assert_false(PhilosophyLedger.valid_slot(stray), "越界槽位不入账")
	stray.slot = Board.Slot.FRONT_LEFT
