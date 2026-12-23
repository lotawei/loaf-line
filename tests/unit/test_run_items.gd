extends GutTest

## sim/run_items.gd（从 sim/run_memory.gd 迁出的饰品发放 / 自动穿戴 / 散件佩戴块）直测 +
## run_memory.gd 薄委托 / 源码契约。规则与原实现一致：不新开 public 入口、不改规则语义、不碰 RNG。

const ITEMS_SCRIPT := preload("res://sim/run_items.gd")


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(19)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _place(run: RunLoop, unit_id: String, star: int, slot: int) -> void:
	run.debug("add_bench", {"unit_id": unit_id, "star": star, "skip_merge": true})
	run.place_from_bench(run.bench_count() - 1, slot)


func _add_bench(run: RunLoop, unit_id: String, star: int = 1) -> void:
	run.debug("add_bench", {"unit_id": unit_id, "star": star, "skip_merge": true})


func _loose_indices(run: RunLoop) -> Array:
	var out: Array = []
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "":
			out.append(i)
	return out


func _push_loose(run: RunLoop, item_id: String) -> int:
	## 直接放一枚纯饰品散件（绕过自动穿戴，用来直测手动佩戴守门）。
	(
		run
		. _bench
		. append(
			{
				"unit_id": "",
				"star": 0,
				"uid": 900,
				"item_id": item_id,
				"bandage": false,
				"mood_fed": false,
				"mood_yawned": false,
			}
		)
	)
	return run.bench_count() - 1


func test_make_item_offer_shape_matches_legacy_entry() -> void:
	var run := _loop()
	var offer: Dictionary = RunItems.make_item_offer(run._memory, "warm_pad")
	assert_eq(str(offer.get("item_id", "")), "warm_pad")
	assert_eq(str(offer.get("unit_id", "")), "", "饰品报价没有棋子")
	assert_eq(int(offer.get("star", -1)), 0)
	assert_false(bool(offer.get("sold", true)))
	assert_false(bool(offer.get("frozen", true)))
	assert_ne(str(offer.get("name", "")), "")
	assert_gt(int(offer.get("price", 0)), 0)
	assert_eq(offer, run._memory.make_item_offer("warm_pad"), "薄委托与迁出实现同源")


func test_receive_item_appends_loose_item_and_bumps_uid() -> void:
	var run := _loop()
	var uid_before := int(run._next_piece_uid)
	var result: Dictionary = run._memory.receive_item("bow")
	assert_false(bool(result.get("equipped", false)), "没有棋子时装不上")
	assert_eq(str(result.get("reason", "")), "no_unit")
	assert_eq(_loose_indices(run).size(), 1, "散件留在备战席")
	assert_eq(int(run.bench_piece(0).get("uid", -1)), uid_before, "散件吃当前 _next_piece_uid")
	assert_eq(int(run._next_piece_uid), uid_before + 1, "发一件就推一格 uid")
	assert_eq(str(run.bench_piece(0).get("unit_id", "")), "", "留住的是纯散件")
	var empty: Dictionary = run._memory.receive_item("")
	assert_eq(str(empty.get("reason", "")), "no_item", "空 item_id 直接拒")
	assert_eq(run.bench_count(), 1, "空 item_id 不往备战席塞")


func test_auto_equip_item_prefers_field_and_consumes_loose() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	_place(run, "sparrow_chorus", 2, Board.Slot.FRONT_RIGHT)
	var result: Dictionary = run._memory.receive_item("warm_pad")
	assert_true(bool(result.get("equipped", false)), "场上优先，直接穿上")
	assert_eq(str(result.get("target_side", "")), "field")
	assert_eq(int(result.get("target_index", -1)), Board.Slot.FRONT_RIGHT, "按战力降序挑场上棋子")
	assert_eq(str(result.get("unit_id", "")), "sparrow_chorus")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_RIGHT).get("item_id", "")), "warm_pad")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "")
	assert_eq(_loose_indices(run).size(), 0, "穿上后散件被消耗")


func test_auto_equip_item_bench_fallback_reports_current_index() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	_add_bench(run, "hamster_cheek", 1)
	_add_bench(run, "corgi_wiggle", 1)
	var result: Dictionary = run._memory.receive_item("lemon_slice")
	assert_eq(str(result.get("target_side", "")), "bench", "场上满槽退到备战席")
	assert_eq(str(result.get("unit_id", "")), "corgi_wiggle", "备战席也按战力降序：柯基 8 > 仓鼠 7")
	var target := int(result.get("target_index", -1))
	assert_eq(str(run.bench_piece(target).get("item_id", "")), "lemon_slice", "报给界面的是眼下位置")
	assert_eq(
		str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "dried_fish", "满槽棋子不被覆盖"
	)
	assert_eq(_loose_indices(run).size(), 0, "穿上后散件被消耗")


func test_auto_equip_item_all_full_not_loose_and_out_of_range() -> void:
	var run := _loop()
	assert_eq(str(run._memory.auto_equip_item(0).get("reason", "")), "no_item", "空备战席")
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"}))
	_add_bench(run, "hamster_cheek", 1)
	assert_true(run.debug("equip_bench_item", {"index": 0, "item_id": "old_box"}))
	var full: Dictionary = run._memory.receive_item("bow")
	assert_false(bool(full.get("equipped", false)), "有棋但全满时不该硬塞")
	assert_eq(str(full.get("reason", "")), "all_full")
	assert_eq(_loose_indices(run).size(), 1, "装不上就留在备战席等手点")
	assert_eq(str(run._memory.auto_equip_item(9).get("reason", "")), "no_item", "越界")
	var run2 := _loop()
	_add_bench(run2, "otter_towel", 1)
	assert_eq(
		str(RunItems.auto_equip_item(run2._memory, 0).get("reason", "")), "not_loose", "棋子不是散件"
	)


func test_equip_loose_item_on_field_guards_and_success() -> void:
	var run := _loop()
	_place(run, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	_place(run, "hamster_cheek", 1, Board.Slot.FRONT_RIGHT)
	assert_true(run.debug("equip_item", {"slot": Board.Slot.FRONT_RIGHT, "item_id": "dried_fish"}))
	var loose := _push_loose(run, "bow")
	assert_false(run._memory.equip_loose_item_on_field(loose, Board.Slot.BACK_RIGHT), "空格拒绝")
	assert_false(run._memory.equip_loose_item_on_field(loose, Board.Slot.FRONT_RIGHT), "已带饰品的棋子拒绝")
	assert_false(run._memory.equip_loose_item_on_field(loose, 99), "越界格拒绝")
	assert_true(run._memory.equip_loose_item_on_field(loose, Board.Slot.FRONT_LEFT), "空槽场上棋子可装")
	assert_eq(str(run.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "bow")
	assert_eq(_loose_indices(run).size(), 0, "装上后散件被消耗")
	var run2 := _loop()
	_place(run2, "otter_towel", 1, Board.Slot.FRONT_LEFT)
	_add_bench(run2, "hamster_cheek", 1)
	var piece_index := run2.bench_count() - 1
	assert_false(
		run2._memory.equip_loose_item_on_field(piece_index, Board.Slot.FRONT_LEFT), "非散件不能当饰品装"
	)
	assert_eq(str(run2.field_piece(Board.Slot.FRONT_LEFT).get("item_id", "")), "")


func test_equip_loose_item_on_bench_guards_and_success() -> void:
	var run := _loop()
	_add_bench(run, "otter_towel", 1)
	assert_true(run.debug("equip_bench_item", {"index": 0, "item_id": "dried_fish"}))
	_add_bench(run, "hamster_cheek", 1)
	var loose := _push_loose(run, "bow")
	assert_false(run._memory.equip_loose_item_on_bench(loose, loose), "同格拒绝")
	assert_false(run._memory.equip_loose_item_on_bench(loose, 0), "已带饰品的备战席棋子拒绝")
	assert_false(run._memory.equip_loose_item_on_bench(loose, 99), "越界拒绝")
	var other_loose := _push_loose(run, "mini_boots")
	assert_false(run._memory.equip_loose_item_on_bench(loose, other_loose), "目标是散件时拒绝")
	assert_true(run._memory.equip_loose_item_on_bench(loose, 1), "空槽备战席棋子可装")
	assert_eq(str(run.bench_piece(1).get("item_id", "")), "bow")
	assert_eq(str(run.bench_piece(1).get("unit_id", "")), "hamster_cheek", "装到目标棋子那格")
	assert_eq(
		str(run.bench_piece(run.bench_count() - 1).get("item_id", "")), "mini_boots", "别的散件不动"
	)


func test_run_memory_keeps_thin_delegates_and_source_contract() -> void:
	var memory: RunMemory = _loop()._memory
	for method_name in [
		"make_item_offer",
		"receive_item",
		"item_slots_used",
		"has_free_item_slot",
		"auto_equip_item",
		"equip_loose_item_on_field",
		"equip_loose_item_on_bench",
		"place_forced_item_offer",
		"_make_loose_item",
	]:
		assert_true(memory.has_method(method_name), "RunMemory.%s 保留薄委托" % method_name)
		assert_true(_items_has_method(method_name), "RunItems.%s 为迁出实现" % method_name)
	for private_name in [
		"_make_loose_item",
		"_equip_result",
		"_best_field_item_target",
		"_best_bench_item_target",
		"_has_any_item_candidate",
		"_is_loose_item",
	]:
		assert_true(_items_has_method(private_name), "RunItems.%s 迁出私有实现" % private_name)
	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://sim/run_memory.gd")
	)
	assert_ne(src, "", "读到 sim/run_memory.gd 源码")
	assert_true(src.count("\n") + 1 <= 470, "run_memory.gd 应降到 ≤470 行")
	for gone in [
		"var item: Dictionary = r._item_catalog.get_item(item_id)",
		'out["reason"] = "all_full"',
		"if not _is_loose_item(item):",
		"ShopRoller.place_forced_item_offer(r._shop",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 run_memory.gd：%s" % gone)
	for delegate in [
		"RunItems.make_item_offer(self",
		"RunItems.receive_item(self",
		"RunItems.item_slots_used(piece)",
		"RunItems.has_free_item_slot(piece)",
		"RunItems.auto_equip_item(self",
		"RunItems.equip_loose_item_on_field(self",
		"RunItems.equip_loose_item_on_bench(self",
		"RunItems.place_forced_item_offer(self",
	]:
		assert_true(src.contains(delegate), "run_memory.gd 应委托：%s" % delegate)
	var items_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://sim/run_items.gd")
	)
	assert_ne(items_src, "", "读到 sim/run_items.gd 源码")
	assert_false(items_src.contains("RunMemory"), "run_items.gd 不反向引用 RunMemory（避免 class_name 循环）")


func _items_has_method(method_name: String) -> bool:
	var script: Script = ITEMS_SCRIPT
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false
