extends GutTest

## sim/run_debug.gd（从 sim/run_loop.gd 迁出的 debug 测试钩子分派块）直测 +
## RunLoop 同名薄委托 / 源码契约。行为与原 debug() 逐条一致：不新开 public 入口、
## 不新增 RunLoop public 方法、op 分派分支 / 返回形状 / 字段赋值不变。


func _loop(seed_value: int = 7) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _ready_battle(run: RunLoop, unit_id: String = "otter_towel") -> bool:
	if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
		run.debug("add_bench", {"unit_id": unit_id, "star": 1})
		if not run.place_from_bench(0, Board.Slot.FRONT_LEFT):
			return false
	if int(run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
		if not run.go_to_lineup():
			return false
	return run.begin_battle()


func test_run_loop_thin_delegates_and_source_contract() -> void:
	var loop_src := FileAccess.get_file_as_string("res://sim/run_loop.gd")
	var lines := loop_src.strip_edges(false, true).split("\n")
	assert_lte(lines.size(), 660, "run_loop.gd 迁出后 ≤660 行测锁")
	assert_lte(lines.size(), 650, "run_loop.gd 迁出后 ≤650 行")
	assert_true(
		loop_src.contains("func debug(op: String, args: Dictionary = {}) -> Variant:"),
		"debug 同名薄委托保留"
	)
	assert_true(
		loop_src.contains(
			"func _debug_add_bench(unit_id: String, star: int, skip_merge: bool = false) -> bool:"
		),
		"_debug_add_bench 同名薄委托保留"
	)
	assert_true(
		loop_src.contains("func _debug_force_shop_event(event_id: String) -> bool:"),
		"_debug_force_shop_event 同名薄委托保留"
	)
	assert_true(loop_src.contains("return RunDebug.debug(self, op, args)"), "debug 委托到 RunDebug")
	assert_true(
		loop_src.contains("return RunDebug._debug_add_bench(self, unit_id, star, skip_merge)"),
		"_debug_add_bench 委托到 RunDebug"
	)
	assert_true(
		loop_src.contains("return RunDebug._debug_force_shop_event(self, event_id)"),
		"_debug_force_shop_event 委托到 RunDebug"
	)
	## 迁出的实现体不应留在 run_loop（抽查关键字面量）
	assert_false(loop_src.contains('"prime_snack_mood"'), "debug match 分派已迁出")
	assert_false(loop_src.contains('"last_roll_reports"'), "debug match 分派已迁出（last_roll_reports）")
	assert_false(loop_src.contains("debug_mark_mood_yawned"), "mark_mood_yawned 分派已迁出")
	var helper_src := FileAccess.get_file_as_string("res://sim/run_debug.gd")
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("RunLoop"), "helper 代码不反向引用 RunLoop：%s" % code)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("func "):
			assert_true(false, "helper 不允许非 static 顶层函数：%s" % code)
	assert_true(helper_src.contains("class_name RunDebug"))
	assert_true(
		helper_src.contains(
			"static func debug(host, op: String, args: Dictionary = {}) -> Variant:"
		)
	)
	assert_true(
		(
			helper_src
			. contains(
				"static func _debug_add_bench(host, unit_id: String, star: int, skip_merge: bool = false) -> bool:"
			)
		)
	)
	assert_true(
		helper_src.contains("static func _debug_force_shop_event(host, event_id: String) -> bool:")
	)
	assert_eq(RunDebug.PHASE_BATTLE, RunLoop.Phase.BATTLE, "PHASE_BATTLE 对齐 Phase")
	assert_eq(RunDebug.PHASE_SHOP, RunLoop.Phase.SHOP, "PHASE_SHOP 对齐 Phase")
	assert_eq(RunDebug.PHASE_SETTLE, RunLoop.Phase.SETTLE, "PHASE_SETTLE 对齐 Phase")


func test_debug_dispatch_baseline_all_ops() -> void:
	var run := _loop()
	## set_gold：负数夹到 0，正数直落
	assert_true(bool(run.debug("set_gold", {"amount": 23})), "set_gold 返回 true")
	assert_eq(int(run._gold), 23, "set_gold 写 _gold")
	assert_true(bool(run.debug("set_gold", {"amount": -5})), "set_gold 负数仍 true")
	assert_eq(int(run._gold), 0, "set_gold 负数夹到 0")
	## 未知 op / 缺参：返回 false，不改状态
	var gold_before: int = run._gold
	assert_false(bool(run.debug("no_such_op", {})), "未知 op 返回 false")
	assert_eq(int(run._gold), gold_before, "未知 op 不改状态")
	## last_roll_reports：深拷贝（改返回值不影响宿主）
	run._last_roll_reports = [{"skipped": "x"}]
	var reports: Variant = run.debug("last_roll_reports")
	assert_eq(reports, [{"skipped": "x"}], "last_roll_reports 透传快照")
	(reports as Array)[0]["skipped"] = "changed"
	assert_eq(str(run._last_roll_reports[0]["skipped"]), "x", "last_roll_reports 返回深拷贝")
	## prime_snack_mood：置强制零食 + 减价 1
	assert_true(bool(run.debug("prime_snack_mood")), "prime_snack_mood 返回 true")
	assert_true(run._force_snack_next_shop, "prime_snack_mood 置强制零食")
	assert_eq(int(run._snack_price_bonus), -1, "prime_snack_mood 减价 1")
	## set_roll_modifiers：原样注入列表
	var mods: Array = [{"type": "rarity_bias"}]
	assert_true(
		bool(run.debug("set_roll_modifiers", {"modifiers": mods})), "set_roll_modifiers 返回 true"
	)
	assert_eq(run._roll_modifiers, mods, "set_roll_modifiers 注入列表")
	assert_true(bool(run.debug("set_roll_modifiers", {})), "set_roll_modifiers 缺参回落空表")
	assert_eq(run._roll_modifiers, [], "set_roll_modifiers 缺参清空")
	## mark_mood_yawned / equip_item / equip_bench_item 走 _memory 既有入口
	assert_true(bool(run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})), "备一只")
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT), "上阵到前左")
	assert_true(
		bool(run.debug("mark_mood_yawned", {"slot": Board.Slot.FRONT_LEFT})),
		"mark_mood_yawned 命中场上有棋格"
	)
	assert_false(
		bool(run.debug("mark_mood_yawned", {"slot": Board.Slot.FRONT_RIGHT})),
		"空格 mark_mood_yawned 失败"
	)
	assert_true(
		bool(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "park_bench"})),
		"equip_item 命中"
	)
	assert_eq(
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")),
		"park_bench",
		"equip_item 写入 item_id"
	)
	assert_true(
		bool(
			run.debug("set_field_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "morning_fan"})
		),
		"set_field_item 同分支"
	)
	assert_eq(
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")),
		"morning_fan",
		"set_field_item 覆盖 item_id"
	)
	assert_false(
		bool(run.debug("equip_item", {"slot": Board.Slot.BACK_RIGHT, "item_id": "park_bench"})),
		"空位 equip_item 失败"
	)
	assert_true(
		bool(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})),
		"再备一只"
	)
	assert_true(
		bool(run.debug("equip_bench_item", {"index": 0, "item_id": "warm_pad"})),
		"equip_bench_item 命中"
	)
	assert_eq(str(run.bench_piece(0).get("item_id", "")), "warm_pad", "equip_bench_item 写入 item_id")
	assert_false(
		bool(run.debug("equip_bench_item", {"index": 99, "item_id": "warm_pad"})),
		"越界 equip_bench_item 失败"
	)


func test_debug_add_bench_full_bench_out_of_pool_and_merge_gate() -> void:
	var run := _loop()
	## 池外单位（旧 reserve 名单）直接 false
	assert_false(
		bool(run.debug("add_bench", {"unit_id": "heavy_yawn", "star": 1})), "池外单位 add_bench 失败"
	)
	assert_eq(run.bench_count(), 0, "池外单位不落备战席")
	## skip_merge=true：同名同星不合成
	assert_true(
		bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})),
		"skip_merge 放第一张"
	)
	assert_true(
		bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})),
		"skip_merge 放第二张"
	)
	assert_eq(run.bench_count(), 2, "skip_merge 时两张都在")
	## 默认 skip_merge=false：第 3 张触发 2 合 1（留 1 张 2★ + 1 张 1★）
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})), "默认走合并")
	assert_eq(run.bench_count(), 2, "3 张 1★ 合掉 2 张后剩 2 张")
	var stars: Array = []
	for i in run.bench_count():
		stars.append(int(run.bench_piece(i).get("star", 0)))
	stars.sort()
	assert_eq(stars, [1, 2], "合出 1 张 2★ + 余 1 张 1★")
	## 两张同名同星 → 直接 2 合 1 成一张
	var merge_run := _loop()
	assert_true(
		bool(
			merge_run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
		),
		"先放一张"
	)
	assert_true(
		bool(merge_run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})), "第二张默认合并"
	)
	assert_eq(merge_run.bench_count(), 1, "两张 1★ 合成一张 2★")
	assert_eq(int(merge_run.bench_piece(0).get("star", 0)), 2, "合成体 2★")
	## 满席：填满到 bench_slot_count 后再塞即 false
	var guard := 0
	while run.bench_count() < RunEconomy.bench_slot_count() and guard < 20:
		guard += 1
		run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 3, "skip_merge": true})
	assert_eq(run.bench_count(), RunEconomy.bench_slot_count(), "备战席填满")
	assert_false(
		bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})), "满席 add_bench 失败"
	)
	assert_eq(run.bench_count(), RunEconomy.bench_slot_count(), "满席不再落子")


func test_run_debug_helper_direct_calls_match_host_delegates() -> void:
	var run := _loop()
	assert_true(
		bool(
			RunDebug.debug(
				run, "add_bench", {"unit_id": "corgi_wiggle", "star": 2, "skip_merge": true}
			)
		),
		"helper 直调 add_bench"
	)
	assert_eq(run.bench_count(), 1, "helper 直调落备战席")
	assert_eq(int(run.bench_piece(0).get("star", 0)), 2, "helper 直调保留星级")
	assert_true(
		bool(RunDebug._debug_add_bench(run, "sparrow_chorus", 1, true)), "_debug_add_bench 直调"
	)
	assert_eq(run.bench_count(), 2, "helper 直调 _debug_add_bench 落子")
	assert_false(bool(RunDebug._debug_add_bench(run, "heavy_yawn", 1, true)), "helper 直调池外单位失败")
	assert_true(bool(RunDebug.debug(run, "set_gold", {"amount": 17})), "helper 直调 set_gold")
	assert_eq(int(run._gold), 17, "helper 直调写 _gold")
	assert_false(bool(RunDebug.debug(run, "unknown_op")), "helper 直调未知 op false")
	## 薄委托与 helper 直调等价
	var via_host := _loop()
	var via_helper := _loop()
	via_host.debug("set_gold", {"amount": 9})
	RunDebug.debug(via_helper, "set_gold", {"amount": 9})
	assert_eq(int(via_host._gold), int(via_helper._gold), "set_gold 两条路径等价")
	via_host.debug("force_shop_event", {"id": "shower"})
	RunDebug.debug(via_helper, "force_shop_event", {"id": "shower"})
	assert_eq(via_host.shop_event(), via_helper.shop_event(), "force_shop_event 两条路径等价")
	assert_eq(RunDebug.PHASE_LINEUP, RunLoop.Phase.LINEUP, "PHASE_LINEUP 对齐 Phase")
	assert_eq(RunDebug.PHASE_RUN_CLEAR, RunLoop.Phase.RUN_CLEAR, "PHASE_RUN_CLEAR 对齐 Phase")
	assert_eq(RunDebug.PHASE_RUN_OVER, RunLoop.Phase.RUN_OVER, "PHASE_RUN_OVER 对齐 Phase")


func test_debug_force_shop_event_unknown_and_pending_state() -> void:
	var run := _loop()
	run._accepted_effect = "旧效果"
	var state_before := str(run.shop_event().get("state", ""))
	assert_false(bool(run.debug("force_shop_event", {"id": "no_such_event"})), "未知事件 fail")
	assert_eq(str(run.shop_event().get("state", "")), state_before, "未知事件不动当前事件")
	assert_eq(run._accepted_effect, "旧效果", "未知事件不清已接受效果")
	assert_true(bool(run.debug("force_shop_event", {"id": "box_delivery"})), "已知事件命中")
	var ev: Dictionary = run.shop_event()
	assert_eq(str(ev.get("id", "")), "box_delivery", "挂上指定事件")
	assert_eq(str(ev.get("state", "")), "pending", "置 pending")
	assert_eq(
		int(ev.get("accept_cost", -1)),
		int(ev.get("accept_cost", ShopEventCatalog.ACCEPT_COST)),
		"accept_cost 补齐"
	)
	assert_gte(int(ev.get("accept_cost", -1)), 0, "accept_cost 数值有效")
	assert_eq(run._accepted_effect, "", "强制事件清已接受效果")
	## 直调 helper 与薄委托同源
	var direct := _loop()
	assert_true(RunDebug._debug_force_shop_event(direct, "nap_bell"), "helper 直调命中")
	assert_eq(str(direct.shop_event().get("id", "")), "nap_bell", "helper 直调挂上事件")
	## finish_battle op：BATTLE 相位才生效，落 SETTLE 并记胜负
	var battle_run := _loop()
	assert_true(_ready_battle(battle_run), "进 BATTLE")
	assert_true(bool(battle_run.debug("finish_battle", {"won": true})), "finish_battle 返回 true")
	assert_eq(int(battle_run._phase), RunLoop.Phase.SETTLE, "赢一场落 SETTLE")
	assert_eq(int(battle_run._wins), 1, "胜场 +1")
	assert_true(bool(battle_run.last_battle_report.get("won", false)), "写 BattleReport won=true")
	## 不在 BATTLE 相位时 op 仍返回 true 但不改相位/胜场
	var wins_before: int = battle_run._wins
	assert_true(bool(battle_run.debug("finish_battle", {"won": false})), "非 BATTLE 相位 op 仍 true")
	assert_eq(int(battle_run._wins), wins_before, "非 BATTLE 相位不改胜场")
	assert_eq(int(battle_run._phase), RunLoop.Phase.SETTLE, "非 BATTLE 相位不改相位")
