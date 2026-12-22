extends GutTest

## sim/run_merge.gd（从 sim/run_loop.gd 迁出的升星合成块）直测 + RunLoop 薄委托 / 源码契约。
## 规则与原实现一致：不新增 public 入口、不新增 RunLoop public 方法、不改 RNG 调用顺序 / 规则语义。


func _loop(seed_value: int = 7) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _piece(run: RunLoop, unit_id: String, star: int = 1, item_id: String = "") -> Dictionary:
	var p := run._make_piece(unit_id, star)
	if item_id != "":
		p["item_id"] = item_id
	return p


func test_merge_once_two_copies_into_star_two() -> void:
	var run := _loop()
	var uid0: int = run._next_piece_uid
	run._bench.append(_piece(run, "corgi_wiggle", 1))
	run._bench.append(_piece(run, "corgi_wiggle", 1))
	assert_eq(run.bench_count(), 2)
	assert_true(RunMerge.merge_once(run), "helper 直调 2 合 1")
	assert_eq(run.bench_count(), 1, "两只合成一只")
	var merged := run.bench_piece(0)
	assert_eq(str(merged.get("unit_id", "")), "corgi_wiggle")
	assert_eq(int(merged.get("star", 0)), 2, "升到 2★")
	assert_eq(int(merged.get("uid", 0)), uid0 + 2, "合成体走 _make_piece 递增 uid")
	assert_eq(run._next_piece_uid, uid0 + 3, "uid 计数器推进 3 次（2 张旧 + 1 张新）")
	assert_false(RunMerge.merge_once(run), "只剩一张不再合并")


func test_merge_three_star_needs_four_copies_and_caps() -> void:
	## 2 合 1：4 张 1★ → 1 张 3★（2×1★→2★，2×2★→3★）
	var run := _loop()
	for i in 4:
		run._bench.append(_piece(run, "otter_towel", 1))
	RunShopActions.try_merge(run)
	assert_eq(run.bench_count(), 1, "4 张合 1 张 3★")
	assert_eq(int(run.bench_piece(0).get("star", 0)), 3)
	## 3★ 封顶：两只 3★ 不再合并
	run._bench.append(_piece(run, "sparrow_chorus", 3))
	run._bench.append(_piece(run, "sparrow_chorus", 3))
	var before: int = run.bench_count()
	assert_false(RunMerge.merge_once(run), "3★ 封顶不合成")
	assert_eq(run.bench_count(), before, "两只 3★ 原样保留")


func test_merge_inherits_first_item_and_returns_extra_loose_item() -> void:
	var run := _loop()
	run._bench.append(_piece(run, "corgi_wiggle", 1, "bandage"))
	run._bench.append(_piece(run, "corgi_wiggle", 1, "dried_fish"))
	var uid_extra: int = run._next_piece_uid
	assert_true(RunMerge.merge_once(run))
	assert_eq(run.bench_count(), 2, "合成体 + 溢出的 1 件纯饰品")
	## 原实现先 append 多余饰品再落合成体 → 散件在前、合成体在后（顺序逐字保留）
	var merged: Dictionary = {}
	var loose: Dictionary = {}
	for i in run.bench_count():
		var b := run.bench_piece(i)
		if str(b.get("unit_id", "")) == "":
			loose = b
		else:
			assert_eq(str(b.get("unit_id", "")), "corgi_wiggle")
			merged = b
	assert_eq(int(merged.get("star", 0)), 2)
	assert_eq(str(merged.get("item_id", "")), "bandage", "继承第一件饰品")
	assert_eq(str(loose.get("unit_id", "")), "", "多余饰品是纯饰品散件")
	assert_eq(int(loose.get("star", -1)), 0)
	assert_eq(str(loose.get("item_id", "")), "dried_fish", "多余饰品回备战席")
	assert_eq(int(merged.get("uid", 0)), uid_extra, "合成体 uid 走 _next_piece_uid")
	assert_eq(int(loose.get("uid", 0)), uid_extra + 1, "溢出散件 uid 紧随其后")
	assert_eq(run._next_piece_uid, uid_extra + 2, "每件新棋子递增一次 uid")
	assert_eq(RunShopActions.is_loose_item(loose), true, "散件仍是 loose item")


func test_merge_field_priority_and_bench_full_overflow_to_field() -> void:
	## 场上有同名同星 → 合成体落回场上那个格（多个取第一格）
	var run := _loop()
	run._field[Board.Slot.BACK_MIDDLE] = _piece(run, "otter_towel", 1)
	run._bench.append(_piece(run, "otter_towel", 1))
	assert_true(RunMerge.merge_once(run))
	assert_eq(run.bench_count(), 0, "备战那张被吃掉")
	assert_eq(int(run.field_piece(Board.Slot.BACK_MIDDLE).get("star", 0)), 2, "合成体落回场上格")
	assert_true(run._field[Board.Slot.FRONT_LEFT] == null, "不占其它格")
	## 两格场上同名同星 → 落 take_field[0]（低位格）
	var run2 := _loop()
	run2._field[Board.Slot.BACK_MIDDLE] = _piece(run2, "hamster_cheek", 1)
	run2._field[Board.Slot.FRONT_LEFT] = _piece(run2, "hamster_cheek", 1)
	assert_true(RunMerge.merge_once(run2))
	assert_eq(int(run2.field_piece(Board.Slot.FRONT_LEFT).get("star", 0)), 2, "落第一格")
	assert_true(run2._field[Board.Slot.BACK_MIDDLE] == null, "另一格清空")
	## 备战席满且无场上份 → 走 _receive_piece 落到第一个空场位
	var run3 := _loop()
	var bench_cap := RunEconomy.bench_slot_count()
	for i in bench_cap - 2:
		run3._bench.append(_piece(run3, "snore_cotton", 3))
	run3._bench.append(_piece(run3, "snore_cotton", 1))
	run3._bench.append(_piece(run3, "snore_cotton", 1))
	assert_eq(run3.bench_count(), bench_cap, "备战席已满")
	assert_true(RunMerge.merge_once(run3))
	assert_eq(run3.bench_count(), bench_cap - 1, "两张被吃掉 + 合成体回备战（腾出的 2 格）")
	var merged3 := run3.bench_piece(bench_cap - 2)
	assert_eq(int(merged3.get("star", 0)), 2, "合成体落备战席末位")
	assert_eq(str(merged3.get("unit_id", "")), "snore_cotton")
	assert_eq(run3.field_unit_id(Board.Slot.FRONT_LEFT), "", "备战席满也先回备战、不占场")


func test_run_loop_thin_delegate_and_source_contract() -> void:
	var loop_src := FileAccess.get_file_as_string("res://sim/run_loop.gd")
	var lines := loop_src.split("\n")
	assert_lte(lines.size(), 880, "run_loop.gd 迁出后 ≤880 行")
	assert_true(loop_src.contains("func _merge_once() -> bool:"), "同名薄委托保留")
	assert_true(loop_src.contains("RunMerge.merge_once(self)"), "委托调 RunMerge")
	assert_false(loop_src.contains("inherited_items"), "合成实现已迁出 run_loop")
	assert_false(loop_src.contains("merge_copies()"), "合成实现已迁出 run_loop（无 merge_copies 调用）")
	## 薄委托直调仍生效
	var run := _loop()
	run._bench.append(_piece(run, "corgi_wiggle", 1))
	run._bench.append(_piece(run, "corgi_wiggle", 1))
	assert_true(run._merge_once(), "run_loop._merge_once 薄委托生效")
	assert_eq(int(run.bench_piece(0).get("star", 0)), 2)
	## helper 不反向引用 RunLoop（避免 class_name 循环）
	var helper_src := FileAccess.get_file_as_string("res://sim/run_merge.gd")
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("RunLoop"), "helper 代码不反向引用 RunLoop：%s" % code)
	assert_true(helper_src.contains("class_name RunMerge"))
	assert_true(helper_src.contains("static func merge_once(host) -> bool:"))
	assert_true(helper_src.contains("const MAX_STAR := 3"), "MAX_STAR 独立声明不引用 RunLoop")
