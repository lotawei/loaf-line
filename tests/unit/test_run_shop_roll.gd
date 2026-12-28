extends GutTest

## sim/run_shop_roll.gd（从 sim/run_loop.gd 迁出的商店/事件 roll 块）直测 +
## RunLoop 同名薄委托 / 源码契约。行为与原实现逐字一致：不新增 RunLoop public 方法、
## 不改 ShopRoller ctx 键顺序 / RNG 调用顺序 / 事件字段。


func _loop(seed_value: int = 7) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	return run


func test_run_loop_thin_delegates_and_source_contract() -> void:
	var loop_src := FileAccess.get_file_as_string("res://sim/run_loop.gd")
	var lines := loop_src.strip_edges(false, true).split("\n")
	assert_lte(lines.size(), 650, "run_loop.gd 迁出后 ≤650 行测锁")
	assert_lte(lines.size(), 505, "run_loop.gd 迁出后 ≤505 行（run-loop-boot-extract 后实测 503）")
	assert_true(loop_src.contains("func _roll_shop_event() -> void:"), "_roll_shop_event 同名薄委托保留")
	assert_true(loop_src.contains("func _roll_shop() -> void:"), "_roll_shop 同名薄委托保留")
	assert_true(
		loop_src.contains("func _shop_weight_band() -> Array:"), "_shop_weight_band 同名薄委托保留"
	)
	assert_true(
		loop_src.contains("func _roll_rarity(band: Array) -> String:"), "_roll_rarity 同名薄委托保留"
	)
	assert_true(
		loop_src.contains("RunShopRoll._roll_shop_event(self)"), "_roll_shop_event 委托到 RunShopRoll"
	)
	assert_true(loop_src.contains("RunShopRoll._roll_shop(self)"), "_roll_shop 委托到 RunShopRoll")
	assert_true(
		loop_src.contains("return RunShopRoll._shop_weight_band(self)"),
		"_shop_weight_band 委托到 RunShopRoll"
	)
	assert_true(
		loop_src.contains("return RunShopRoll._roll_rarity(self, band)"),
		"_roll_rarity 委托到 RunShopRoll"
	)
	## 迁出的实现体不应留在 run_loop
	assert_false(loop_src.contains("ShopRoller.new().roll(ctx)"), "roll 实现已迁出")
	assert_false(loop_src.contains("_event_catalog.pick_random("), "事件抽取实现已迁出")
	assert_false(loop_src.contains("ShopRoller.roll_rarity("), "稀有度抽签实现已迁出")
	var helper_src := FileAccess.get_file_as_string("res://sim/run_shop_roll.gd")
	var helper_lines := helper_src.strip_edges(false, true).split("\n")
	assert_lte(helper_lines.size(), 85, "helper ≤85 行")
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("RunLoop"), "helper 代码不反向引用 RunLoop：%s" % code)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("func "):
			assert_true(false, "helper 不允许非 static 顶层函数：%s" % code)


func test_roll_shop_helper_matches_host_delegate_and_is_deterministic() -> void:
	for seed_value in [1, 7, 19]:
		var a := _loop(seed_value)
		var b := _loop(seed_value)
		a._roll_shop()
		RunShopRoll._roll_shop(b)
		assert_eq(JSON.stringify(a._shop), JSON.stringify(b._shop), "seed %d 货架一致" % seed_value)
		assert_eq(
			JSON.stringify(a.shop_event()),
			JSON.stringify(b.shop_event()),
			"seed %d 事件一致" % seed_value
		)
		assert_eq(
			JSON.stringify(a._last_roll_reports),
			JSON.stringify(b._last_roll_reports),
			"seed %d reports 一致" % seed_value
		)
		var again := _loop(seed_value)
		again._roll_shop()
		assert_eq(
			JSON.stringify(again._shop), JSON.stringify(a._shop), "seed %d 同种子两次一致" % seed_value
		)


func test_roll_shop_event_pending_and_deterministic() -> void:
	var a := _loop(21)
	var b := _loop(21)
	a._shop_event = {}
	b._shop_event = {}
	RunShopRoll._roll_shop_event(a)
	RunShopRoll._roll_shop_event(b)
	assert_false(a._shop_event.is_empty(), "事件池非空时应抽到事件")
	assert_eq(str(a._shop_event.get("state", "")), "pending", "事件状态 pending")
	var ev_id := str(a._shop_event.get("id", ""))
	var ev_def: Dictionary = a._event_catalog.get_event(ev_id)
	assert_eq(
		int(a._shop_event.get("accept_cost", -1)),
		int(ev_def.get("accept_cost", ShopEventCatalog.ACCEPT_COST)),
		"accept_cost 与事件定义一致"
	)
	assert_gt(int(a._shop_event.get("accept_cost", -1)), 0, "accept_cost 为正")
	assert_eq(str(a._shop_event.get("id", "")), str(b._shop_event.get("id", "")), "同种子同 rng 位事件一致")
	var empty_run := _loop(3)
	var empty_catalog := ShopEventCatalog.new()
	empty_run._event_catalog = empty_catalog
	empty_run._shop_event = {}
	RunShopRoll._roll_shop_event(empty_run)
	assert_true(empty_run._shop_event.is_empty(), "空事件池清空 _shop_event")


func test_roll_shop_keeps_existing_event_and_rolls_when_empty() -> void:
	var run := _loop(5)
	run._shop_event = {"id": "sentinel", "state": "pending", "accept_cost": 1}
	run._roll_shop()
	assert_eq(str(run._shop_event.get("id", "")), "sentinel", "已有事件不重 roll")
	run._shop_event = {}
	run._roll_shop()
	assert_false(run._shop_event.is_empty(), "无事件时补 roll")
	assert_eq(str(run._shop_event.get("state", "")), "pending", "补 roll 事件 pending")
	assert_true(str(run._shop_event.get("id", "")) != "", "补 roll 事件有 id")


func test_roll_shop_consumes_force_snack_and_collects_reports() -> void:
	var run := _loop(9)
	assert_false(run._force_snack_next_shop, "开局后 force_snack 为 false")
	run._force_snack_next_shop = true
	run._roll_modifiers = [123]
	run._roll_shop()
	assert_false(run._force_snack_next_shop, "force_snack 一次性消费")
	assert_true(JSON.stringify(run._shop).contains("dried_fish"), "必刷零食 dried_fish")
	assert_eq(run._last_roll_reports.size(), 1, "非法 modifier 记报告")
	assert_true(str(run._last_roll_reports[0]).contains("忽略非 RollModifier"), "报告文案一致")
	run._roll_modifiers = []
	run._roll_shop()
	assert_eq(run._last_roll_reports.size(), 0, "合法/空 modifiers 清空 reports")


func test_shop_weight_band_and_rarity_through_helper() -> void:
	var run := _loop(13)
	for round_index in range(1, 7):
		run._round_index = round_index
		assert_eq(
			RunShopRoll._shop_weight_band(run),
			run._shop_weight_band(),
			"第 %d 回合权重档同源" % round_index
		)
		assert_eq(
			RunShopRoll._shop_weight_band(run),
			run._stage_tables.band_for_round(round_index),
			"权重档读表"
		)
	run.apply_stage_tables({}, [[100, 0, 0]])
	for _i in 20:
		assert_eq(
			RunShopRoll._roll_rarity(run, [100, 0, 0]), "common", "helper 直调 100/0/0 只出 common"
		)
	run.apply_stage_tables({}, [[0, 100, 0]])
	for _i in 20:
		assert_eq(
			RunShopRoll._roll_rarity(run, [0, 100, 0]), "uncommon", "helper 直调 0/100/0 只出 uncommon"
		)
	var a := _loop(29)
	var b := _loop(29)
	a.apply_stage_tables({}, [[100, 0, 0]])
	var seq_a: Array = []
	for _i in 10:
		seq_a.append(a._roll_rarity([0, 100, 0]))
	for _i in 10:
		seq_a.append(a._roll_rarity([100, 0, 0]))
	var seq_b: Array = []
	for _i in 10:
		seq_b.append(RunShopRoll._roll_rarity(b, [0, 100, 0]))
	for _i in 10:
		seq_b.append(RunShopRoll._roll_rarity(b, [100, 0, 0]))
	assert_eq(seq_a, seq_b, "宿主委托与 helper 直调 rng 序列一致")
