extends GutTest

## C 方案：结算结束 → 自动一键上阵。
## 阵亡棋子按创可贴规则回备战席之后（sim/run_memory.gd，不改规则），玩家不必再手点
## 「一键上阵」：结算收尾、进商店/上阵页之前，自动把备战席按战力补回空位。
## 四条硬约束，全部在这里钉死：
##   1) 补位后棋盘上每只棋子只出现一次，不造假棋子（备战席不够就留正常空位）；
##   2) 幂等：再调一次不重复上人，棋盘与备战席逐格不变；
##   3) 敌方一格都不动；
##   4) 补位之后不再画幽灵格，只在顶部提示条说一句「阵亡 N 只已回备战席并自动补位」。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const GHOST_META := "bench_return_ghost"
const DEAD_IDS := ["snore_cotton", "corgi_wiggle", "hamster_cheek"]
const DEAD_SLOTS := [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]


func _loop(seed_value: int = 2026) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	return run


func _skip_event(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


## 三只上阵 → 全部阵亡 → 落败结算。不点结算按钮，停在 SETTLE。
func _lose_with_three_dead() -> Dictionary:
	var run := _loop()
	_skip_event(run)
	for i in DEAD_IDS.size():
		run.debug("add_bench", {"unit_id": DEAD_IDS[i], "star": 1})
		run.place_from_bench(0, int(DEAD_SLOTS[i]))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	## 表现层在开战一瞬拍的快照（view/run_demo.gd:_on_fight 同一份数据）
	var pre := LineupCards.snapshot_field(run)
	for slot in Board.SLOT_COUNT:
		var c: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, slot)
		if c != null:
			c.mark_fainted()
	run.debug("finish_battle", {"won": false})
	return {"run": run, "pre": pre}


## 结算结束：这一步在正式界面里是「点回商店」，随后才自动补位。
func _settle_and_apply(bag: Dictionary) -> Dictionary:
	var run: RunLoop = bag["run"]
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE, "前提：落败后停在结算")
	assert_true(run.return_to_shop(), "结算结束应能回商店")
	return SettleAutoPlace.apply(run, bag["pre"])


func _field_uids(run: RunLoop) -> Array:
	var out := []
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = run.field_piece(slot)
		out.append(int(piece.get("uid", 0)) if not piece.is_empty() else 0)
	return out


func _every_piece_uid(run: RunLoop) -> Array:
	var out := []
	for uid in _field_uids(run):
		if int(uid) > 0:
			out.append(int(uid))
	for i in run.bench_count():
		out.append(int(run.bench_piece(i).get("uid", 0)))
	return out


func _enemy_uids(run: RunLoop) -> Array:
	var out := []
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = run.enemy_field_piece(slot)
		out.append(
			(
				"%s★%d" % [str(piece.get("unit_id", "")), int(piece.get("star", 1))]
				if not piece.is_empty()
				else "-"
			)
		)
	return out


func test_settle_auto_place_fills_the_board_with_each_piece_once() -> void:
	var bag := _lose_with_three_dead()
	var run: RunLoop = bag["run"]
	assert_eq(_field_uids(run).count(0), Board.SLOT_COUNT, "前提：阵亡后棋盘被摘空")
	assert_eq(run.bench_count(), DEAD_IDS.size(), "前提：三只都带着创可贴回备战席")

	var res := _settle_and_apply(bag)
	assert_eq(int(res["fainted"]), 3, "三只阵亡都要算进提示文案")
	assert_eq(int(res["placed"]), 3, "三只都要自动补位")
	assert_eq(run.bench_count(), 0, "补位后备战席应清空")

	var field_uids := _field_uids(run)
	assert_eq(field_uids.count(0), Board.SLOT_COUNT - 3, "只补了阵亡腾出来的 3 格")
	var all := _every_piece_uid(run)
	all.sort()
	var uniq := all.duplicate()
	uniq.sort()
	for i in uniq.size() - 1:
		assert_ne(uniq[i], uniq[i + 1], "同一只棋子不许同时占两格：uid %d" % uniq[i])
	assert_eq(all.size(), 3, "棋盘 + 备战席合起来仍是那三只，不凭空多棋")
	assert_string_contains(str(res["note"]), "阵亡 3 只已回备战席并自动补位", "提示条要一句人话")


func test_second_apply_is_idempotent() -> void:
	var bag := _lose_with_three_dead()
	_settle_and_apply(bag)
	var run: RunLoop = bag["run"]
	var field_before := _field_uids(run)
	var bench_before := run.bench_count()
	var again := SettleAutoPlace.apply(run, bag["pre"])
	assert_eq(int(again["placed"]), 0, "幂等：第二次不许再上人")
	assert_eq(_field_uids(run), field_before, "幂等：棋盘逐格不变")
	assert_eq(run.bench_count(), bench_before, "幂等：备战席不变")
	SettleAutoPlace.apply(run, bag["pre"])
	assert_eq(_field_uids(run), field_before, "第三次同样不动：不把已在场的棋子再塞一次")


func test_empty_bench_is_a_harmless_noop() -> void:
	var run := _loop()
	_skip_event(run)
	assert_eq(run.bench_count(), 0, "前提：备战席空着")
	var before := _field_uids(run)
	var res := SettleAutoPlace.apply(run, {})
	assert_eq(int(res["placed"]), 0, "没棋可上就不上")
	assert_eq(str(res["note"]), "", "没阵亡就别编提示")
	assert_eq(_field_uids(run), before, "棋盘不变")
	assert_eq(run.bench_count(), 0, "备战席不变")


func test_shortfall_keeps_remaining_slots_really_empty() -> void:
	var bag := _lose_with_three_dead()
	var run: RunLoop = bag["run"]
	## 备战席少一只（模拟玩家把带创可贴的棋卖了）：只剩 2 只可补
	assert_true(run.return_to_shop())
	run._bench.remove_at(0)
	var res := SettleAutoPlace.apply(run, bag["pre"])
	assert_eq(int(res["fainted"]), 2, "卖掉的脚不再算阵亡回席")
	assert_eq(int(res["placed"]), 2, "有几只补几只")
	assert_eq(_field_uids(run).count(0), Board.SLOT_COUNT - 2, "补不到的格子保持空位")
	assert_eq(_every_piece_uid(run).size(), 2, "不许造假棋子凑数")
	assert_eq(LineupCards.ghost_count(run, bag["pre"]), 0, "补位后不再画幽灵格")


func test_enemy_side_is_untouched() -> void:
	var bag := _lose_with_three_dead()
	var run: RunLoop = bag["run"]
	## 先结算回商店（换回合会换敌阵，这是 sim 的事），再盯住补位这一步
	assert_true(run.return_to_shop())
	var enemy_before := _enemy_uids(run)
	var res := SettleAutoPlace.apply(run, bag["pre"])
	assert_eq(int(res["placed"]), 3, "前提：这一步真的补了 3 只")
	assert_eq(_enemy_uids(run), enemy_before, "敌方逐格必须一模一样（本回合预定敌阵）")


func test_ghost_marks_are_gone_after_auto_place() -> void:
	var bag := _lose_with_three_dead()
	var run: RunLoop = bag["run"]
	## 前提：创可贴规则真的把三格画成幽灵格（这是上一轮的现象）
	assert_eq(LineupCards.ghost_count(run, bag["pre"]), 3, "前提：结算时三格都是幽灵格")
	_settle_and_apply(bag)
	assert_eq((bag["pre"] as Dictionary).size(), 0, "补位后旧快照必须作废")
	assert_eq(LineupCards.ghost_count(run, bag["pre"]), 0, "补位后不再有幽灵格")


## —— 真界面：落败结算 → 点回商店 → 上阵页应当是满的 ——
func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func test_lineup_page_after_settle_press_is_full_and_ghost_free() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	for i in DEAD_IDS.size():
		run.debug("add_bench", {"unit_id": DEAD_IDS[i], "star": 1})
		run.place_from_bench(0, int(DEAD_SLOTS[i]))
	run.go_to_lineup()
	demo._refresh_phase()
	demo._on_fight()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "开战应进入战场")
	for slot in Board.SLOT_COUNT:
		var c: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, slot)
		if c != null:
			c.mark_fainted()
	run.debug("finish_battle", {"won": false})
	demo._refresh_phase()
	demo._on_settle_pressed()  ## 结算结束 → 自动一键上阵
	demo._refresh_phase()
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	assert_true(run.go_to_lineup(), "商店应能去上阵")
	demo._refresh_phase()
	await get_tree().process_frame

	var filled := 0
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) == "":
			continue
		filled += 1
		var panel: PanelContainer = demo._player_slots[slot]
		assert_false(bool(panel.get_meta(GHOST_META, false)), "补位之后不许再是幽灵格")
		var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
		assert_not_null(sprite.texture, "槽 %d 要画出真棋子立绘" % slot)
		assert_almost_eq(sprite.self_modulate.a, 1.0, 0.001, "真棋子立绘不许是淡影")
	assert_eq(filled, DEAD_IDS.size(), "上阵页一打开就该是满的")

	var notice: Control = demo._lineup_notice
	assert_not_null(notice, "顶部要有那句提示条")
	assert_true(notice.visible, "自动补位后提示条要出现")
	var label: Label = notice.find_child("NoticeText", true, false)
	assert_not_null(label)
	assert_string_contains(label.text, "阵亡 3 只已回备战席并自动补位", "提示条文案要完整")
	## 可点击关闭
	notice.dismiss()
	assert_false(notice.visible, "点一下就收起来")
	demo.queue_free()
