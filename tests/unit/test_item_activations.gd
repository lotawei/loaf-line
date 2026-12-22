extends GutTest

## sim/item_activations.gd（从 sim/run_memory.gd 迁出的开场饰品 / 事件道具激活块）直测 +
## RunMemory 薄委托 / 字段契约。规则与原实现一致：不新开 public 入口、事件字段逐字不变、不碰 RNG。

const ACTIVATIONS_SCRIPT := preload("res://sim/item_activations.gd")


func _loop() -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(19)
	return run


func _skip(run: RunLoop) -> void:
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())


func _place_and_battle(run: RunLoop, layout: Array) -> void:
	## layout: [[slot, unit_id, item_id?], ...] → 上阵、装备、开战（先跳过事件）。
	_skip(run)
	for entry in layout:
		run.debug("add_bench", {"unit_id": str(entry[1]), "star": 1})
	var placed := 0
	for entry in layout:
		run.place_from_bench(0, int(entry[0]))
		if entry.size() >= 3:
			assert_true(run.debug("equip_item", {"slot": int(entry[0]), "item_id": str(entry[2])}))
		placed += 1
	assert_eq(placed, layout.size())
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())


func _count(events: Array, type_name: String, key: String = "", value: String = "") -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		if key != "" and str(ev.get(key, "")) != value:
			continue
		n += 1
	return n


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


func test_dried_fish_direct_helper_heals_lowest_adjacent_and_feeds_glutton() -> void:
	## 小鱼干：相邻友军里挑血最少/装死的喂 1 血；贪吃被喂记 mood + 下回合零食折扣。
	var run := _loop()
	_place_and_battle(
		run,
		[
			[Board.Slot.FRONT_LEFT, "otter_towel", "dried_fish"],
			[Board.Slot.FRONT_RIGHT, "hamster_cheek"],
			[Board.Slot.BACK_RIGHT, "sparrow_chorus"],
		]
	)
	var battle := run.battle()
	var owner := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var fed := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var far := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	fed.hp = fed.max_hp - 1
	far.hp = far.max_hp - 1
	## 清掉开场那次的残留，直接调 helper 证明它自己写 mood / 零食标记
	var piece: Dictionary = run._field[Board.Slot.FRONT_RIGHT]
	piece["mood_fed"] = false
	run._field[Board.Slot.FRONT_RIGHT] = piece
	run._force_snack_next_shop = false
	run._snack_price_bonus = 0
	var before := battle.events().size()
	ItemActivations.activate_dried_fish(run._memory, owner)
	assert_eq(fed.hp, fed.max_hp, "相邻友军回 1 血")
	assert_eq(far.hp, far.max_hp - 1, "非相邻友军不回血")
	assert_eq(
		_count_from(battle.events(), before, "heal", "skill_id", "dried_fish"), 1, "发 heal 事件"
	)
	assert_true(
		bool(run.field_piece(Board.Slot.FRONT_RIGHT).get("mood_fed", false)),
		"贪吃被喂写回 r._field 的 piece mood_fed"
	)
	assert_true(run._force_snack_next_shop, "贪吃被喂 → 下回合必刷零食")
	assert_eq(run._snack_price_bonus, -1, "零食便宜 1 金")


func test_park_bench_direct_helper_and_adjacent_slots() -> void:
	## 公园长椅：相邻友军各回 1 血、自己少 1 血（保底 1）；邻格表与原实现一致，RunMemory 留薄委托。
	var run := _loop()
	_place_and_battle(
		run,
		[
			[Board.Slot.FRONT_LEFT, "otter_towel", "park_bench"],
			[Board.Slot.FRONT_RIGHT, "hamster_cheek"],
			[Board.Slot.BACK_RIGHT, "sparrow_chorus"],
		]
	)
	var battle := run.battle()
	var owner := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var far := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	ally.hp = ally.max_hp - 1
	far.hp = far.max_hp - 1
	owner.hp = owner.max_hp
	var before := battle.events().size()
	ItemActivations.activate_park_bench(run._memory, owner)
	assert_eq(ally.hp, ally.max_hp, "相邻友军回 1 血")
	assert_eq(far.hp, far.max_hp - 1, "非相邻友军不回血")
	assert_eq(owner.hp, owner.max_hp - 1, "自己少 1 血")
	assert_eq(
		_count_from(battle.events(), before, "heal", "skill_id", "park_bench"),
		1,
		"发 park_bench 治疗事件"
	)
	assert_eq(
		_count_from(battle.events(), before, "hp_shift", "source", "park_bench"),
		1,
		"发 park_bench 少血事件"
	)
	assert_eq(
		ItemActivations._adjacent_slots_for(Board.Slot.FRONT_LEFT),
		[Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE]
	)
	assert_eq(
		ItemActivations._adjacent_slots_for(Board.Slot.FRONT_RIGHT),
		[Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE]
	)
	assert_eq(
		ItemActivations._adjacent_slots_for(Board.Slot.BACK_LEFT),
		[Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE]
	)
	assert_eq(
		ItemActivations._adjacent_slots_for(Board.Slot.BACK_MIDDLE),
		[Board.Slot.BACK_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
	)
	assert_eq(
		ItemActivations._adjacent_slots_for(Board.Slot.BACK_RIGHT),
		[Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]
	)
	assert_eq(ItemActivations._adjacent_slots_for(99), [], "越界格 → 空数组")
	assert_eq(
		run._memory._adjacent_slots_for(Board.Slot.BACK_MIDDLE),
		ItemActivations._adjacent_slots_for(Board.Slot.BACK_MIDDLE),
		"RunMemory._adjacent_slots_for 薄委托同名同值"
	)


func test_morning_fan_direct_helper_marks_stretch_and_drowsy() -> void:
	## 晨练扇：伸懒腰就绪 + 犯困 1 拍，发 stretch / drowsy 两条 status_applied（source=morning_fan）。
	var run := _loop()
	_place_and_battle(run, [[Board.Slot.FRONT_LEFT, "otter_towel", "morning_fan"]])
	var battle := run.battle()
	var unit := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	unit._stretch_ready = false
	unit._statuses.erase("drowsy")
	var before := battle.events().size()
	ItemActivations.activate_morning_fan(run._memory, unit)
	assert_true(unit._stretch_ready, "伸懒腰就绪")
	assert_true(unit.has_status("drowsy"), "犯困 1 拍")
	assert_eq(
		_count_from(battle.events(), before, "status_applied", "source", "morning_fan"),
		2,
		"stretch + drowsy 两条事件"
	)
	assert_eq(
		_count_from(battle.events(), before, "status_applied", "status", "stretch"),
		1,
		"发 stretch 事件"
	)


func test_opening_item_old_box_hides_and_passive_trinket_noop() -> void:
	## activate_opening_item 分派：旧纸箱钻箱（不扑击）+ hide 事件；bell_collar 等战斗钩子饰品开场空转。
	var run := _loop()
	_place_and_battle(
		run,
		[
			[Board.Slot.FRONT_LEFT, "possum_flop", "old_box"],
			[Board.Slot.FRONT_RIGHT, "otter_towel", "bell_collar"],
		]
	)
	var battle := run.battle()
	var boxed := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(boxed.is_untargetable(), "开场已钻箱")
	assert_eq(_count(battle.events(), "hide", "source", "old_box"), 1, "开场只发一次 hide")
	var passive := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var before := battle.events().size()
	ItemActivations.activate_opening_item(run._memory, passive)
	assert_eq(battle.events().size(), before, "bell_collar 开场无事件")
	assert_true(passive._statuses.is_empty(), "bell_collar 开场不加状态")
	passive.set_item_id("old_box")
	ItemActivations.activate_opening_item(run._memory, passive)
	assert_true(passive.is_untargetable(), "直调 old_box 分支钻箱")
	assert_false(passive.hide_pounces(), "旧纸箱起身不扑击")
	assert_eq(_count_from(battle.events(), before, "hide", "source", "old_box"), 1)


func test_yarn_ball_direct_helper_registers_token_and_grows_with_glutton() -> void:
	## 毛线球：登记 yarn token 1、向前一格缠脚 drowsy 1；同侧有贪吃则 grow +1。
	var run := _loop()
	_place_and_battle(run, [[Board.Slot.BACK_LEFT, "hamster_cheek", "yarn_ball"]])
	var battle := run.battle()
	var habits := battle._habits
	var unit := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	habits._tokens.clear()
	var before := battle.events().size()
	ItemActivations.activate_opening_item(run._memory, unit)
	assert_true(
		habits._has_token("yarn", Battle.Side.PLAYER, Board.Slot.BACK_LEFT), "登记 yarn token"
	)
	assert_eq(habits._token_max_size("yarn"), 2, "同侧有贪吃 → grow +1")
	assert_eq(
		_count_from(battle.events(), before, "status_applied", "source", "yarn_ball"), 1, "缠脚事件"
	)
	var target_a := ItemActivations._yarn_forward_target(run._memory, unit)
	var target_b := run._memory._yarn_forward_target(unit)
	assert_true(target_a != null, "向前取到目标")
	assert_eq(target_a, target_b, "RunMemory._yarn_forward_target 委托一致")


func test_warm_pad_direct_helper_only_nap_units() -> void:
	## 暖垫：只有午睡习性单位开场拿护盾 1 + 午睡被；其他单位空转。
	var run := _loop()
	_place_and_battle(
		run,
		[
			[Board.Slot.FRONT_LEFT, "snore_cotton", "warm_pad"],
			[Board.Slot.FRONT_RIGHT, "otter_towel", "bell_collar"],
		]
	)
	var battle := run.battle()
	var nap_unit := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var other := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	nap_unit._shield = 0
	nap_unit._statuses.erase("nap_blanket")
	var before := battle.events().size()
	ItemActivations.activate_warm_pad(run._memory, nap_unit)
	assert_eq(nap_unit._shield, 1, "午睡单位 +1 护盾")
	assert_true(nap_unit.has_status("nap_blanket"), "午睡被状态")
	assert_eq(
		_count_from(battle.events(), before, "status_applied", "source", "warm_pad"), 1, "暖垫事件"
	)
	other._shield = 0
	var before_other := battle.events().size()
	ItemActivations.activate_warm_pad(run._memory, other)
	assert_eq(other._shield, 0, "非午睡单位不加盾")
	assert_false(other.has_status("nap_blanket"), "非午睡单位不挂午睡被")
	assert_eq(battle.events().size(), before_other, "非午睡单位无事件")


func test_run_memory_keeps_thin_delegates_and_moved_impls_gone() -> void:
	var run := _loop()
	var memory: RunMemory = run._memory
	for method_name in [
		"activate_opening_item",
		"activate_dried_fish",
		"activate_park_bench",
		"activate_morning_fan",
		"activate_yarn_ball",
		"_yarn_forward_target",
		"activate_warm_pad",
		"_adjacent_slots_for",
	]:
		assert_true(memory.has_method(method_name), "RunMemory.%s 保留薄委托" % method_name)
		assert_true(
			_item_activations_has_method(method_name), "ItemActivations.%s 为迁出实现" % method_name
		)
	var path := ProjectSettings.globalize_path("res://sim/run_memory.gd")
	var src := FileAccess.get_file_as_string(path)
	assert_ne(src, "", "读到 sim/run_memory.gd 源码")
	assert_true(src.count("\n") + 1 <= 700, "run_memory.gd 应降到 ≤700 行")
	for gone in [
		"match item:",
		'"source": "yarn_ball"',
		'"source": "morning_fan"',
		'"source": "warm_pad"',
		'"source": "old_box"',
		"_select_enemy_front(owner.side",
		'(piece as Dictionary)["mood_fed"] = true',
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 run_memory.gd：%s" % gone)
	for delegate in [
		"ItemActivations.activate_opening_item(self",
		"ItemActivations.activate_dried_fish(self",
		"ItemActivations.activate_park_bench(self",
		"ItemActivations.activate_morning_fan(self",
		"ItemActivations.activate_yarn_ball(self",
		"ItemActivations._yarn_forward_target(self",
		"ItemActivations.activate_warm_pad(self",
		"ItemActivations._adjacent_slots_for(slot)",
	]:
		assert_true(src.contains(delegate), "run_memory.gd 应委托：%s" % delegate)


func _item_activations_has_method(method_name: String) -> bool:
	var script: Script = ACTIVATIONS_SCRIPT
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false
