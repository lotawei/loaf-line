extends GutTest

## sim/run_battle_memory.gd（从 sim/run_memory.gd 迁出的战斗侧记忆块）直测 +
## RunMemory 薄委托 / 源码契约。规则与原实现一致：不新开 public 入口、事件字段逐字不变、不碰 RNG。

const BATTLE_MEMORY_SCRIPT := preload("res://sim/run_battle_memory.gd")


func _loop(seed_val: int = 11) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_val)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _place(run: RunLoop, unit_id: String, slot: int) -> void:
	assert_true(bool(run.debug("add_bench", {"unit_id": unit_id, "star": 1})))
	assert_true(run.place_from_bench(run.bench_count() - 1, slot))


func _start_battle(run: RunLoop) -> Battle:
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	return run.battle()


func _clear_status(everyone: Array, status: String) -> void:
	for u in everyone:
		if u != null:
			(u as Combatant)._statuses.erase(status)


func _alive_units(battle: Battle) -> Array:
	var out: Array = []
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in Board.SLOT_COUNT:
			var u: Combatant = battle.get_combatant(side, slot)
			if u != null and u.is_alive():
				out.append(u)
	return out


func _count_from(events: Array, from: int, type_name: String, key: String, value: String) -> int:
	var n := 0
	for i in range(from, events.size()):
		var ev: Dictionary = events[i]
		if str(ev.get("type", "")) != type_name:
			continue
		if key != "" and str(ev.get(key, "")) != value:
			continue
		n += 1
	return n


func test_run_memory_keeps_thin_delegates_and_source_contract() -> void:
	var memory: RunMemory = _loop()._memory
	for method_name in [
		"apply_accepted_event_to_battle",
		"apply_bandage_and_memory_from_battle",
		"apply_opening_fluff_and_items",
		"apply_pending_event_flags_to_battle",
		"_emit_event_status",
		"_set_event_battle_notice",
	]:
		assert_true(memory.has_method(method_name), "RunMemory.%s 保留薄委托" % method_name)
		assert_true(
			_battle_memory_has_method(method_name), "RunBattleMemory.%s 为迁出实现" % method_name
		)
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://sim/run_memory.gd")
	)
	assert_ne(src, "", "读到 sim/run_memory.gd 源码")
	assert_true(src.count("\n") + 1 <= 230, "run_memory.gd 应降到 ≤230 行")
	for gone in [
		"并肩绒球：连打两场的邻居开场互相舔毛",
		'"battle.event_notice"',
		"unit2._mark_stretch_ready()",
		"fluff.append(pair)",
		"r._battle._heal_unit(left, 1",
		"r._battle._habits._drop_fur(unit)",
		"r._prev_adjacent_pairs = current_pairs.duplicate(true)",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 run_memory.gd：%s" % gone)
	for delegate in [
		"RunBattleMemory.apply_accepted_event_to_battle(self)",
		"RunBattleMemory.apply_bandage_and_memory_from_battle(self)",
		"RunBattleMemory.apply_opening_fluff_and_items(self)",
		"RunBattleMemory.apply_pending_event_flags_to_battle(self)",
		"RunBattleMemory._emit_event_status(self, unit, status, beats, source)",
		"RunBattleMemory._set_event_battle_notice(self, event_id)",
	]:
		assert_true(src.contains(delegate), "run_memory.gd 应委托：%s" % delegate)
	var helper_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://sim/run_battle_memory.gd")
	)
	assert_ne(helper_src, "", "读到 sim/run_battle_memory.gd 源码")
	assert_false(
		helper_src.contains("RunMemory"), "run_battle_memory.gd 不反向引用 RunMemory（避免 class_name 循环）"
	)
	assert_eq(helper_src.count("\nstatic func "), 6, "6 个迁出实现都是 static")
	assert_false(helper_src.contains("extends Node"), "helper 不碰节点树")
	assert_false(helper_src.contains("view/"), "helper 不依赖 view")


func test_bandage_helper_matches_delegate_on_twin_runs() -> void:
	## 同 seed 两局走完两场并肩：一局走薄委托、一局直调 helper，结算产物逐值一致。
	var run_a := _loop(11)
	var run_b := _loop(11)
	for run in [run_a, run_b]:
		_place(run, "otter_towel", Board.Slot.FRONT_LEFT)
		_place(run, "hamster_cheek", Board.Slot.FRONT_RIGHT)
		_start_battle(run)
		run.debug("finish_battle", {"won": true})
		assert_true(run.return_to_shop())
		if str(run.shop_event().get("state", "")) == "pending":
			assert_true(run.skip_shop_event())
		_start_battle(run)
		assert_true(bool(run._pending_battle_flags.get("fluff_triggered", false)), "第二场并肩已触发")
	run_a._memory.apply_bandage_and_memory_from_battle()
	RunBattleMemory.apply_bandage_and_memory_from_battle(run_b._memory)
	assert_true(run_a._fluff_note.contains("并肩绒球"), "委托路径留下并肩结算文案")
	assert_eq(run_b._fluff_note, run_a._fluff_note, "helper 与委托并肩文案一致")
	assert_eq(run_b._bandage_rules_applied, run_a._bandage_rules_applied)
	assert_eq(run_b._mood_notes, run_a._mood_notes)
	assert_eq(run_b._prev_adjacent_pairs, run_a._prev_adjacent_pairs, "相邻对记录一致")
	assert_eq(run_b._field, run_a._field, "场上回写一致")
	assert_eq(run_b._bench, run_a._bench, "备战席一致")
	assert_false(run_b._pending_battle_flags.has("fluff_triggered"), "helper 也消费掉 fluff_triggered")


func test_bandage_direct_helper_marks_faint_mood_and_notes() -> void:
	## 直调 helper：阵亡回备战+创可贴；被哈欠写 mood；分鱼干记小情绪并设下回合零食。
	var run := _loop(11)
	_place(run, "otter_towel", Board.Slot.FRONT_LEFT)
	_place(run, "hamster_cheek", Board.Slot.FRONT_RIGHT)
	var battle := _start_battle(run)
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var back := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	front.mark_fainted()
	## 伪造一条真实形状的 share_treat 治疗事件：贪吃被喂 → mood_fed + 下回合零食
	(
		battle
		. _emit(
			{
				"type": "heal",
				"skill_id": "share_treat",
				"side": Battle.Side.PLAYER,
				"slot": Board.Slot.FRONT_RIGHT,
				"source_slot": Board.Slot.FRONT_LEFT,
			}
		)
	)
	## 被哈欠：把敌人打过哈欠的状态事件也补一条（玩家侧）
	(
		battle
		. _emit(
			{
				"type": "status_applied",
				"status": "drowsy",
				"side": Battle.Side.PLAYER,
				"slot": Board.Slot.FRONT_RIGHT,
				"beats": 1,
			}
		)
	)
	run._pending_battle_flags["fluff_triggered"] = true
	run._force_snack_next_shop = false
	run._snack_price_bonus = 0
	RunBattleMemory.apply_bandage_and_memory_from_battle(run._memory)
	assert_true(run._bandage_rules_applied, "有人阵亡 → 创可贴规则生效")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_LEFT), "", "阵亡棋子不占原站位")
	assert_eq(run.field_unit_id(Board.Slot.FRONT_RIGHT), "hamster_cheek", "存活留原位")
	var benched: Dictionary = run.bench_piece(run.bench_count() - 1)
	assert_eq(str(benched.get("unit_id", "")), "otter_towel", "阵亡棋子回备战席")
	assert_true(bool(benched.get("bandage", false)), "阵亡棋子带创可贴")
	assert_true(back.has_habit("glutton"))
	assert_true(
		bool(run.field_piece(Board.Slot.FRONT_RIGHT).get("mood_yawned", false)), "被哈欠写 mood"
	)
	assert_true(bool(run.field_piece(Board.Slot.FRONT_RIGHT).get("mood_fed", false)), "被分鱼干写 mood")
	assert_true(run._force_snack_next_shop, "贪吃被喂 → 下回合必刷零食")
	assert_eq(run._snack_price_bonus, -1, "零食便宜 1 金")
	assert_eq(run._mood_notes.size(), 2, "哈欠 + 分鱼干两条小情绪")
	assert_true(str(run._mood_notes[0]).contains("分过小鱼干"), "先记分鱼干")
	assert_true(str(run._mood_notes[1]).contains("被哈欠睡过"), "再记被哈欠")
	assert_true(run._fluff_note.contains("并肩绒球"), "fluff_triggered 留下并肩文案")
	assert_false(run._pending_battle_flags.has("fluff_triggered"), "并启标记被消费")
	assert_eq(run._prev_adjacent_pairs.size(), 1, "只记一对相邻 uid")
	assert_eq(
		int((run._prev_adjacent_pairs[0] as Dictionary).get("a", 0)),
		mini(front.meta_uid(), back.meta_uid())
	)
	assert_true(run._memory.compose_settle_note().contains("并肩绒球"), "结算文案含并肩")


func test_open_wet_all_direct_helper_and_delegate_notice_match() -> void:
	## 阵雨事件：直调 helper 给全场挂湿 2 拍 + 发 status_applied；与薄委托同值。
	var run := _loop(11)
	var run2 := _loop(11)
	for r in [run, run2]:
		_place(r, "otter_towel", Board.Slot.FRONT_LEFT)
	var battle := _start_battle(run)
	_start_battle(run2)
	for r in [run, run2]:
		r._accepted_effect = "open_wet_all"
		r._pending_battle_flags["open_wet_all"] = true
		r._battle_event_notice = ""
		_clear_status(_alive_units(r.battle()), "wet")
	var alive := _alive_units(battle)
	var before := battle.events().size()
	RunBattleMemory.apply_accepted_event_to_battle(run._memory)
	for u in alive:
		assert_true((u as Combatant).has_status("wet"), "全场挂湿")
		assert_eq((u as Combatant)._status_beats("wet"), 2, "湿 2 拍")
	assert_eq(
		_count_from(battle.events(), before, "status_applied", "source", "open_wet_all"),
		alive.size(),
		"每只存活各一条 status_applied"
	)
	assert_eq(
		str((battle.events()[battle.events().size() - 1] as Dictionary).get("status", "")), "wet"
	)
	assert_false(run._pending_battle_flags.has("open_wet_all"), "标记已消费")
	assert_true(run._battle_event_notice.contains("事件生效"), "开战横幅取自事件数据")
	assert_true(run._battle_event_notice.contains("湿"), "横幅含 shower 的 battle_notice")
	run2._memory.apply_accepted_event_to_battle()
	assert_eq(run2._battle_event_notice, run._battle_event_notice, "helper 与委托横幅同值")
	assert_false(run2._pending_battle_flags.has("open_wet_all"))


func test_pending_event_flags_catnip_and_nap_bell_direct_helper() -> void:
	## 猫薄荷茶 → 午睡单位 drowsy 1 拍 + guaranteed；午睡铃 → 全体伸懒腰 + drowsy 1 拍。
	var run := _loop(11)
	_place(run, "snore_cotton", Board.Slot.FRONT_LEFT)
	_place(run, "otter_towel", Board.Slot.FRONT_RIGHT)
	var battle := _start_battle(run)
	var alive := _alive_units(battle)
	var nap_unit: Combatant = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	## 猫薄荷茶
	_clear_status(alive, "drowsy")
	for u in alive:
		(u as Combatant).skill.erase("guaranteed")
	run._pending_battle_flags["nap_yawn_guaranteed_late"] = true
	run._battle_event_notice = ""
	var before := battle.events().size()
	RunBattleMemory.apply_pending_event_flags_to_battle(run._memory)
	assert_true(nap_unit.has_status("drowsy"), "午睡单位犯困 1 拍")
	assert_eq(nap_unit._status_beats("drowsy"), 1)
	assert_true(bool(nap_unit.skill.get("guaranteed", false)), "午睡哈欠必触发标记")
	assert_eq(
		_count_from(battle.events(), before, "status_applied", "source", "catnip_tea"), 1, "只对午睡单位"
	)
	assert_false(run._pending_battle_flags.has("nap_yawn_guaranteed_late"), "标记已消费")
	assert_true(run._battle_event_notice.contains("猫薄荷"), "横幅含猫薄荷茶事件名")
	## 午睡铃
	_clear_status(alive, "drowsy")
	for u in alive:
		(u as Combatant)._stretch_ready = false
	run._pending_battle_flags["both_stretch"] = true
	run._battle_event_notice = ""
	var before2 := battle.events().size()
	RunBattleMemory.apply_pending_event_flags_to_battle(run._memory)
	for u in alive:
		assert_true((u as Combatant)._stretch_ready, "双方全体伸懒腰就绪")
		assert_true((u as Combatant).has_status("drowsy"), "双方全体犯困")
	assert_eq(
		_count_from(battle.events(), before2, "status_applied", "source", "nap_bell"),
		alive.size() * 2,
		"每只 stretch + drowsy 两条"
	)
	assert_eq(
		_count_from(battle.events(), before2, "status_applied", "status", "stretch"), alive.size()
	)
	assert_false(run._pending_battle_flags.has("both_stretch"), "标记已消费")
	assert_true(run._battle_event_notice.contains("午睡铃"), "横幅含午睡铃事件名")


func test_emit_event_status_and_notice_helper_equals_delegate() -> void:
	var run := _loop(11)
	_place(run, "otter_towel", Board.Slot.FRONT_LEFT)
	var battle := _start_battle(run)
	var unit := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	RunBattleMemory._emit_event_status(run._memory, unit, "wet", 2, "probe_src")
	var ev_a: Dictionary = battle.events()[battle.events().size() - 1]
	run._memory._emit_event_status(unit, "wet", 2, "probe_src")
	var ev_b: Dictionary = battle.events()[battle.events().size() - 1]
	assert_eq(ev_a, ev_b, "helper 与薄委托事件逐字段一致")
	assert_eq(str(ev_a.get("type", "")), "status_applied")
	assert_eq(str(ev_a.get("status", "")), "wet")
	assert_eq(int(ev_a.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(ev_a.get("slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(int(ev_a.get("beats", 0)), 2)
	assert_eq(str(ev_a.get("unit_id", "")), "otter_towel")
	assert_eq(str(ev_a.get("source", "")), "probe_src")
	run._battle_event_notice = ""
	RunBattleMemory._set_event_battle_notice(run._memory, "shower")
	var notice_a := run._battle_event_notice
	assert_ne(notice_a, "", "从事件数据取到横幅")
	run._battle_event_notice = ""
	run._memory._set_event_battle_notice("shower")
	assert_eq(run._battle_event_notice, notice_a, "helper 与薄委托横幅同值")
	run._battle_event_notice = "KEEP"
	RunBattleMemory._set_event_battle_notice(run._memory, "no_such_event")
	assert_eq(run._battle_event_notice, "KEEP", "未知事件不写横幅")


func _battle_memory_has_method(method_name: String) -> bool:
	var script: Script = BATTLE_MEMORY_SCRIPT
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false
