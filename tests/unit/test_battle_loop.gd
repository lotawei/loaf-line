extends GutTest

## sim/battle_loop.gd（从 sim/battle.gd 迁出的开战/推进循环块）直测 + battle 薄委托契约：
## start（清字段/重排队列/重置 stats·focus/battle_start 事件）/ step（tick 事件/队列回绕/_queue_index）/
## run_until_end（上限 draw 与打满）/ force_finish（timeout 事件 + 血量判胜 + 幂等）/
## hp_total（排除阵亡与装死）/ beat_count / rebuild_queue（回合顺序）。行为与原私有实现逐字一致。

const BATTLE_SRC := "res://sim/battle.gd"
const HELPER_SRC := "res://sim/battle_loop.gd"
const SLOTS := [
	Board.Slot.FRONT_LEFT,
	Board.Slot.FRONT_RIGHT,
	Board.Slot.BACK_LEFT,
	Board.Slot.BACK_MIDDLE,
	Board.Slot.BACK_RIGHT,
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _build(player_ids: Array, enemy_ids: Array) -> Battle:
	var battle := Battle.new(_catalog())
	for i in player_ids.size():
		battle.place(Battle.Side.PLAYER, SLOTS[i], str(player_ids[i]))
	for i in enemy_ids.size():
		battle.place(Battle.Side.ENEMY, SLOTS[i], str(enemy_ids[i]))
	return battle


func _lineup_a() -> Battle:
	return _build(
		["otter_towel", "corgi_wiggle", "snore_cotton"],
		["possum_flop", "hamster_cheek", "sparrow_chorus"]
	)


func _has_event(events: Array, type_name: String, extra: Dictionary = {}) -> bool:
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		var ok := true
		for k in extra:
			if ev.get(k) != extra[k]:
				ok = false
				break
		if ok:
			return true
	return false


func _sha(text: String) -> String:
	return text.sha256_text()


func test_start_resets_fields_and_rebuilds_queue() -> void:
	var battle := _lineup_a()
	battle._beat = 99
	battle._finished = true
	battle._winner = &"player"
	battle._queue_index = 4
	battle._faint_serial = 7
	battle._current_actor = battle.get_combatant(Battle.Side.PLAYER, 0)
	battle._turn_attack = true
	battle._focus = [{"x": 1}, {"y": 2}]
	battle._events.append({"type": "stale"})
	battle.start()
	var events := battle.events()
	assert_eq(battle.beat_count(), 0, "start 清 _beat")
	assert_false(battle.is_finished(), "start 清 _finished")
	assert_eq(battle.winner(), &"", "start 清 _winner")
	assert_eq(battle._queue_index, 0, "start 重置 _queue_index")
	assert_eq(battle._faint_serial, 0, "start 重置 _faint_serial")
	assert_null(battle._current_actor, "start 清 _current_actor")
	assert_false(battle._turn_attack, "start 清 _turn_attack")
	assert_true(battle._started, "start 置 _started")
	assert_eq(battle._focus, [{}, {}], "start 清集火表")
	assert_false(_has_event(events, "stale"), "start 清旧事件")
	assert_true(_has_event(events, "battle_start"), "start 发 battle_start")
	assert_eq(
		int(battle.combatant_stats(Battle.Side.PLAYER, 0).get("actions", -1)), 0, "start 重置统计"
	)
	assert_eq(
		_sha(JSON.stringify(events)),
		"8b3e4fc2cd6a715d6ec6e6def83ab625bf6c20c51366fa31b0ccbe9660063a8a",
		"start 后事件序列基线"
	)
	assert_eq(
		_sha(JSON.stringify(battle._action_queue)),
		"59cd25ad8552a60acef32fd89ebe89c48a347ffbfaa81feaf85cad35296ae521",
		"start 重排后队列基线"
	)
	assert_eq(battle.hp_total(Battle.Side.PLAYER), 14, "开局我方总血")
	assert_eq(battle.hp_total(Battle.Side.ENEMY), 10, "开局敌方总血")
	# 薄委托与 BattleLoop.start 直调事件一致
	var via_delegate := battle.events()
	var b2 := _lineup_a()
	b2._beat = 5
	BattleLoop.start(b2)
	assert_eq(JSON.stringify(b2.events()), JSON.stringify(via_delegate), "start 薄委托与 helper 一致")


func test_step_ticks_and_queue_wraps() -> void:
	var battle := _lineup_a()
	battle.start()
	var steps := []
	var guard := 0
	while guard < 200:
		var more := battle.step()
		steps.append("%s|%d|%d" % [str(more), battle.beat_count(), battle._queue_index])
		if not more:
			break
		guard += 1
	assert_eq(steps.size(), 18, "A 阵容打完步数")
	assert_eq(battle.winner(), &"player", "A 阵容我方胜")
	assert_eq(battle.beat_count(), 18, "每步一拍")
	assert_eq(
		_sha(JSON.stringify(steps)),
		"abcf2b0a5357250d2feaf1d029605139cc45997ce825e4cb417dcde5eb46c4b3",
		"逐步 step 返回值/拍数/队列下标基线"
	)
	assert_eq(
		_sha(JSON.stringify(battle.events())),
		"b5facd37694a9c072836534257759d0cff2387ef2abd2fcb64941cc7f407e3bd",
		"打完事件序列基线"
	)
	assert_true(_has_event(battle.events(), "tick"), "step 发 tick 事件")
	# 队列回绕：第一拍队列下标从 0 → 1；打完一场后再 step 返回 false
	assert_false(battle.step(), "已结束再 step 返回 false")
	var b2 := _lineup_a()
	b2.start()
	assert_true(b2._action_queue.size() == 10, "五格双阵营各一条 = 10 项队列")
	assert_true(b2.step(), "第一步可行")
	assert_eq(b2._queue_index, 1, "步进后队列下标 +1")


func test_run_until_end_cap_draw_and_baselines() -> void:
	## 上限提前收段 → draw + battle_end(draw)（无 timeout 事件）
	var h := _lineup_a()
	var hw := h.run_until_end(2)
	assert_eq(hw, &"draw", "上限拍数耗尽判平")
	assert_eq(h.beat_count(), 2, "只推进 2 拍")
	assert_eq(
		JSON.stringify(h.events().slice(h.events().size() - 1)),
		'[{"type":"battle_end","winner":"draw"}]',
		"上限收段只发 battle_end(draw)"
	)
	assert_eq(h._queue_index, 2, "上限收段队列下标")
	assert_eq(
		_sha(JSON.stringify(h.events())),
		"80b01d2cb30d6fd0dbaf1d8637a2127fb225069944850a55e6bdb836828530f1",
		"上限 draw 事件序列基线"
	)
	## 打满 100 拍直到分胜负
	var b := _build(
		["shiba_sigh", "capybara_drift", "owl_tilt"], ["fox_envy", "whale_float", "snakehead_guard"]
	)
	assert_eq(b.run_until_end(100), &"player", "B 阵容我方胜")
	assert_eq(b.beat_count(), 24, "B 阵容拍数")
	assert_eq(
		_sha(JSON.stringify(b.events())),
		"8c9718ec2aca283aed60a62680a12d6acf3cdde58f03c3971ba7f6aed221c6a1",
		"B 阵容事件序列基线"
	)
	## 9 只（含习性连携）阵容
	var g := _build(
		["snore_cotton", "possum_flop", "hamster_cheek", "corgi_wiggle", "otter_towel"],
		["sparrow_chorus", "squirrel_hoard", "pony_misstep", "ostrich_cover"]
	)
	assert_eq(g.run_until_end(200), &"player", "G 阵容我方胜")
	assert_eq(g.beat_count(), 17, "G 阵容拍数")
	assert_eq(g._queue_index, 3, "G 阵容结束队列下标")
	assert_eq(
		_sha(JSON.stringify(g.events())),
		"aa24687f4e3c4c64803080753881994f6684b91977f9df16efcb32d444587901",
		"G 阵容事件序列基线"
	)
	## run_until_end 走薄委托与 helper 直调同结果
	var b2 := _build(
		["shiba_sigh", "capybara_drift", "owl_tilt"], ["fox_envy", "whale_float", "snakehead_guard"]
	)
	assert_eq(BattleLoop.run_until_end(b2, 100), &"player", "helper 直调同胜负")
	assert_eq(JSON.stringify(b2.events()), JSON.stringify(b.events()), "helper 直调事件一致")


func test_force_finish_timeout_and_winner() -> void:
	var c := _build(["otter_towel"], ["possum_flop"])
	c.start()
	c.step()
	c.step()
	assert_true(c.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT).is_alive(), "两拍后敌方还活着")
	assert_eq(c.force_finish(), &"player", "血量多的一方胜")
	assert_eq(c.hp_total(Battle.Side.PLAYER), 3, "我方剩余血")
	assert_eq(c.hp_total(Battle.Side.ENEMY), 2, "敌方剩余血")
	var tail: Array = []
	for ev in c.events():
		if str(ev.get("type", "")) == "timeout" or str(ev.get("type", "")) == "battle_end":
			tail.append(ev)
	assert_eq(
		JSON.stringify(tail),
		'[{"enemy_hp":2,"player_hp":3,"type":"timeout"},{"type":"battle_end","winner":"player"}]',
		"timeout 事件带双方剩余血 + battle_end"
	)
	assert_eq(
		_sha(JSON.stringify(c.events())),
		"7e73395e441c1e9e9af91c56b248edc720903b4ca78928d4ff1e7e8ce8c1c23f",
		"force_finish 事件序列基线"
	)
	# 幂等：已结束再调不改事件不改胜负
	assert_eq(c.force_finish(), &"player", "已结束再 force_finish 返回原胜者")
	assert_eq(
		_sha(JSON.stringify(c.events())),
		"7e73395e441c1e9e9af91c56b248edc720903b4ca78928d4ff1e7e8ce8c1c23f",
		"重复 force_finish 不追加事件"
	)


func test_hp_total_excludes_dead_and_play_dead() -> void:
	var e := _build(["otter_towel", "corgi_wiggle"], ["possum_flop"])
	e.start()
	var e0 := e.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var e2 := e.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	e0.max_hp = 10
	e0.hp = 10
	e2.max_hp = 10
	e2.hp = 10
	assert_eq(e.hp_total(Battle.Side.PLAYER), 20, "两只各 10 血")
	e2.enter_play_dead(2, 3)
	assert_eq(e.hp_total(Battle.Side.PLAYER), 10, "装死的不计入总血")
	e0.hp = 0
	e0.mark_fainted()
	assert_eq(e.hp_total(Battle.Side.PLAYER), 0, "阵亡的不计入总血")
	assert_eq(e.hp_total(Battle.Side.ENEMY), 4, "敌方满血")
	# beat_count 薄委托与 helper 同值
	assert_eq(BattleLoop.beat_count(e), e.beat_count(), "beat_count 薄委托同值")
	assert_eq(BattleLoop.hp_total(e, Battle.Side.ENEMY), 4, "hp_total helper 直调同值")


func test_rebuild_queue_order_baseline() -> void:
	var f := _build(["otter_towel", "corgi_wiggle"], ["possum_flop"])
	f._rebuild_queue()
	assert_eq(
		JSON.stringify(f._action_queue),
		(
			'[{"side":0,"slot":0},{"side":1,"slot":0},{"side":0,"slot":1},{"side":1,"slot":1},'
			+ '{"side":0,"slot":2},{"side":1,"slot":2},{"side":0,"slot":3},{"side":1,"slot":3},'
			+ '{"side":0,"slot":4},{"side":1,"slot":4}]'
		),
		"队列按 前左→前右→后左→后中→后右，双方交替"
	)
	var before_sha := _sha(JSON.stringify(f._action_queue))
	BattleLoop.rebuild_queue(f)
	assert_eq(_sha(JSON.stringify(f._action_queue)), before_sha, "build后重建幂等")
	assert_eq(BattleLoop.SIDE_PLAYER, Battle.Side.PLAYER, "SIDE_PLAYER 对齐 Battle.Side")
	assert_eq(BattleLoop.SIDE_ENEMY, Battle.Side.ENEMY, "SIDE_ENEMY 对齐 Battle.Side")


func test_delegates_and_source_contract() -> void:
	var battle_src := FileAccess.get_file_as_string(BATTLE_SRC)
	for delegate in [
		"BattleLoop.start(self)",
		"return BattleLoop.step(self)",
		"return BattleLoop.run_until_end(self, max_beats)",
		"return BattleLoop.beat_count(self)",
		"return BattleLoop.hp_total(self, side)",
		"return BattleLoop.force_finish(self)",
		"BattleLoop.rebuild_queue(self)",
	]:
		assert_true(battle_src.contains(delegate), "battle 应薄委托：%s" % delegate)
	for gone in [
		"BattleStats.reset_stats(_stats, _lines)",
		'"type": "battle_start"',
		"var guard := 0",
		'{"type": "timeout", "player_hp": player_hp, "enemy_hp": enemy_hp}',
		"for slot in _board.turn_order():",
	]:
		assert_false(battle_src.contains(gone), "迁出实现不应留在 battle.gd：%s" % gone)
	var lines := battle_src.split("\n")
	assert_lte(lines.size(), 361, "sim/battle.gd 行数红线 ≤360（实际 %d）" % lines.size())
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name BattleLoop"))
	for fn in [
		"static func start(",
		"static func step(",
		"static func run_until_end(",
		"static func beat_count(",
		"static func hp_total(",
		"static func force_finish(",
		"static func rebuild_queue(",
	]:
		assert_true(helper_src.contains(fn), "BattleLoop 缺少 %s" % fn)
	assert_lte(helper_src.split("\n").size(), 241, "sim/battle_loop.gd 行数 ≤240")
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("Battle."), "helper 代码不反向引用 Battle：%s" % code)
		assert_false(code.contains(": Battle"), "helper 不写 Battle 类型标注：%s" % code)
	for raw2 in helper_src.split("\n"):
		var code2 := str(raw2).strip_edges()
		if code2.begins_with("static func") or code2.begins_with("const "):
			continue
		assert_false(code2.begins_with("func "), "helper 函数必须全 static：%s" % code2)
