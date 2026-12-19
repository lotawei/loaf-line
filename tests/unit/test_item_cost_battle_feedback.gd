extends GutTest

## 战斗里饰品代价真的发生时：沿现有提示条弹一次，每局每件同一只最多 1 次，2.5s 淡出。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _settle() -> void:
	for _i in 4:
		await get_tree().process_frame


func _start_battle_with_item(unit_id: String, item_id: String) -> Node:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": unit_id, "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": item_id})
	demo._on_fight()
	await _settle()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.BATTLE, "应进入战斗相位")
	return demo


func _puddle_event(battle: Battle, side: int, slot: int) -> Dictionary:
	for ev in battle.events():
		if (
			str(ev.get("type", "")) == "puddle"
			and int(ev.get("side", -1)) == side
			and int(ev.get("slot", -1)) == slot
		):
			return ev
	return {}


func test_mini_boots_puddle_cost_triggers_toast_once_and_fades() -> void:
	## 水獭穿迷你雨靴：湿漉漉行动后必留水洼 → puddle 事件（自己留的）。
	var demo := await _start_battle_with_item("otter_towel", "mini_boots")
	var run: RunLoop = demo._run
	var battle: Battle = run.battle()
	var mover: Combatant = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	mover.apply_status("wet", 3)
	var toast: ItemEquipToast = demo._toast
	assert_false(toast.is_active(), "开场不应提前弹代价提示")
	var guard := 0
	while toast.line_text() == "" and guard < 12 and not battle.is_finished():
		guard += 1
		if not run.step_battle():
			demo._playback.drain_events()
			break
		demo._playback.drain_events()
	assert_true(toast.is_active(), "迷你雨靴留水洼应弹出代价提示")
	assert_eq(toast.line_text(), "迷你雨靴：走路留下水洼")
	var ev := _puddle_event(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_false(ev.is_empty(), "前提：事件流里有真实的 puddle 信号")
	## 2.5 秒后消失
	toast.tick(ItemEquipToast.HOLD_SEC + 0.1)
	assert_false(toast.is_active(), "2.5 秒后淡出")
	assert_false(toast.visible)
	## 同一只同一件本局只弹一次：再喂同一条事件也不弹
	demo._playback.present_event(ev)
	assert_false(toast.is_active(), "同一只同一件本局最多弹一次")


func test_small_quilt_drowsy_cost_signal_shows_toast() -> void:
	## 小被子被哈欠：回血但仍会犯困 1 拍（status_applied drowsy source=small_quilt）。
	var demo := await _start_battle_with_item("hamster_cheek", "small_quilt")
	var run: RunLoop = demo._run
	var battle: Battle = run.battle()
	var unit: Combatant = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	battle._skills._apply_drowsy_with_items(unit, 1)
	demo._playback.drain_events()
	var toast: ItemEquipToast = demo._toast
	assert_true(toast.is_active(), "小被子被哈欠的真实事件应触发提示")
	assert_eq(toast.line_text(), "小被子：回了一口血，还是犯了困")


func test_park_bench_hp_cost_signal_shows_toast() -> void:
	## 公园长椅：开场自己少 1 血（hp_shift source=park_bench）。
	var demo := await _start_battle_with_item("otter_towel", "park_bench")
	demo._playback.drain_events()
	var toast: ItemEquipToast = demo._toast
	assert_true(toast.is_active(), "公园长椅代价应触发提示")
	assert_eq(toast.line_text(), "公园长椅：让座让到自己少 1 血")


func test_morning_fan_drowsy_cost_signal_shows_toast() -> void:
	## 晨练扇：开场先伸懒腰再犯困 1 拍（status_applied drowsy source=morning_fan）。
	var demo := await _start_battle_with_item("hamster_cheek", "morning_fan")
	demo._playback.drain_events()
	var toast: ItemEquipToast = demo._toast
	assert_true(toast.is_active(), "晨练扇代价应触发提示")
	assert_eq(toast.line_text(), "晨练扇：伸完懒腰先犯困 1 拍")


func test_bow_extra_absorb_cost_signal_shows_toast() -> void:
	## 蝴蝶结：前排挨打时柯基多吸一轮 → 多扛一份伤害（item_proc bow）。
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.BACK_LEFT)
	run.debug("equip_item", {"slot": Board.Slot.BACK_LEFT, "item_id": "bow"})
	demo._on_fight()
	await _settle()
	var battle: Battle = run.battle()
	var attacker: Combatant = battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	if attacker == null:
		battle.place_with_skill(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", 5, {})
		attacker = battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	attacker.atk = 4
	var front: Combatant = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	battle._apply_damage(attacker, front, 4)
	demo._playback.drain_events()
	## 本拍含 tail_guard 的 skill 事件：drain_events 会先进前摇，flush_cast 才把命中/代价落到表现层。
	demo._playback.flush_cast()
	var toast: ItemEquipToast = demo._toast
	assert_true(toast.is_active(), "蝴蝶结多承伤应触发提示")
	assert_eq(toast.line_text(), "蝴蝶结：柯基多扛了一份伤害")
