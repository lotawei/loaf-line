extends GutTest

## sim/habit_effects.gd 二分拆分（HabitHitEffects 受击结算 / HabitSkipEffects 跳过·连携）后的契约与行为基线：
## 薄委托 9 项同源、常量别名、源码契约（≤120 / ≤140 / ≤300 行、全 static、不反向引用、单向依赖 hit → skip）、
## 薄委托路径与 helper 直调逐值基线。原断言在 test_habit_effects.gd 不动（规则与原实现逐字一致）。

const EFFECTS_SRC := "res://sim/habit_effects.gd"
const HIT_SRC := "res://sim/habit_hit_effects.gd"
const SKIP_SRC := "res://sim/habit_skip_effects.gd"
const EFFECTS_SCRIPT := preload("res://sim/habit_effects.gd")
const HIT_SCRIPT := preload("res://sim/habit_hit_effects.gd")
const SKIP_SCRIPT := preload("res://sim/habit_skip_effects.gd")

const HIT_FUNCS := ["on_hit_resolved", "before_damage"]
const SKIP_FUNCS := [
	"on_faint",
	"try_cheat_death",
	"on_unit_skipped",
	"try_pass_buck",
	"try_join_attack",
	"side_has_item",
	"note_target_hit",
]

var _events: Array = []
var _deals: Array = []


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _battle(player: Array, enemy: Array) -> Battle:
	var battle := Battle.new(_catalog())
	for entry in player:
		battle.place(Battle.Side.PLAYER, int(entry[0]), str(entry[1]))
	for entry in enemy:
		battle.place(Battle.Side.ENEMY, int(entry[0]), str(entry[1]))
	battle.start()
	return battle


func _runtime(battle: Battle) -> HabitRuntime:
	_events = []
	_deals = []
	var habits := HabitRuntime.new()
	habits.setup(
		_catalog(),
		battle._lines,
		func(ev): _events.append(ev),
		func(att, tgt, dmg, _a = false, _b = false):
			_deals.append({"attacker": att, "target": tgt, "dmg": dmg}),
	)
	habits.recompute()
	return habits


func _grant(unit: Combatant, habit_id: String) -> void:
	if not unit.has_habit(habit_id):
		unit.habits.append(habit_id)


func _event_tags(events: Array) -> Array:
	## 事件摘要（避开 Combatant 对象引用，两次战斗之间可逐值比对）。
	var out: Array = []
	for ev in events:
		var s := "%s|%s" % [str(ev.get("type", "")), str(ev.get("effect", ""))]
		for k in [
			"side",
			"slot",
			"status",
			"source",
			"source_slot",
			"source_side",
			"amount",
			"reduce",
			"remaining",
			"hp",
			"beats",
			"from_side",
			"from_slot",
			"shield",
			"stretch",
			"blessed_slots",
			"reason",
			"damage",
		]:
			if ev.has(k):
				s += "|%s=%s" % [k, str(ev[k])]
		out.append(s)
	return out


func _call_hit(
	use_direct: bool,
	habits: HabitRuntime,
	attacker: Combatant,
	target: Combatant,
	amount: int,
	allow: bool
) -> void:
	if use_direct:
		HabitHitEffects.on_hit_resolved(habits, attacker, target, amount, allow)
	else:
		habits.on_hit_resolved(attacker, target, amount, allow)


func _call_before(
	use_direct: bool, habits: HabitRuntime, target: Combatant, amount: int, attacker: Combatant
) -> int:
	if use_direct:
		return HabitHitEffects.before_damage(habits, target, amount, attacker)
	return habits.before_damage(target, amount, attacker)


func _call_on_faint(use_direct: bool, habits: HabitRuntime, fainted: Combatant) -> void:
	if use_direct:
		HabitSkipEffects.on_faint(habits, fainted)
	else:
		habits.on_faint(fainted)


func _call_cheat(use_direct: bool, habits: HabitRuntime, target: Combatant) -> bool:
	if use_direct:
		return HabitSkipEffects.try_cheat_death(habits, target)
	return habits.try_cheat_death(target)


func _call_skipped(
	use_direct: bool, habits: HabitRuntime, actor: Combatant, reason: String
) -> void:
	if use_direct:
		HabitSkipEffects.on_unit_skipped(habits, actor, reason)
	else:
		habits.on_unit_skipped(actor, reason)


func _call_pass_buck(
	use_direct: bool, habits: HabitRuntime, attacker: Combatant, target: Combatant
) -> void:
	if use_direct:
		HabitSkipEffects.try_pass_buck(habits, attacker, target)
	else:
		habits._try_pass_buck(attacker, target)


func _call_join(
	use_direct: bool, habits: HabitRuntime, actor: Combatant, target: Combatant
) -> Array:
	if use_direct:
		return HabitSkipEffects.try_join_attack(habits, actor, target)
	return habits.try_join_attack(actor, target)


func _call_side_item(use_direct: bool, habits: HabitRuntime, side: int, item_id: String) -> bool:
	if use_direct:
		return HabitSkipEffects.side_has_item(habits, side, item_id)
	return habits._side_has_item(side, item_id)


func _call_note(
	use_direct: bool, habits: HabitRuntime, actor: Combatant, target: Combatant, beat: int
) -> void:
	if use_direct:
		HabitSkipEffects.note_target_hit(habits, actor, target, beat)
	else:
		habits.note_target_hit(actor, target, beat)


func _hash_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func _code_lines(src: String) -> Array:
	var out: Array = []
	for raw in src.split("\n"):
		var code := str(raw).strip_edges()
		if code == "" or code.begins_with("#"):
			continue
		out.append(code)
	return out


func _hit_trace(use_direct: bool) -> Array:
	## 受击半（HabitHitEffects）薄委托与 helper 直调的逐值轨迹。
	var trace: Array = []
	# 1) 毛茸茸 4 档：allow_fur_drop=false 仍打喷嚏、掉毛被门控；true 时掉毛 + 打喷嚏
	var b1 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "corgi_wiggle"],
			[Board.Slot.BACK_LEFT, "snore_cotton"],
			[Board.Slot.BACK_MIDDLE, "squirrel_hoard"],
			[Board.Slot.BACK_RIGHT, "badger_grit"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var h1 := _runtime(b1)
	var corgi := b1.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := b1.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	_call_hit(use_direct, h1, hamster, corgi, 1, false)
	_call_hit(use_direct, h1, hamster, corgi, 1, true)
	(
		trace
		. append(
			[
				h1._fur_balls.size(),
				hamster.has_status("miss_prone"),
				hamster._status_beats("miss_prone"),
				h1._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT),
			]
		)
	)
	trace.append(_event_tags(_events))
	# 2) 湿漉漉 2 档：受击留水洼 + 攻击者踩水滑倒、加湿
	var b2 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.BACK_LEFT, "whale_float"],
			[Board.Slot.BACK_RIGHT, "frog_raincoat"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var h2 := _runtime(b2)
	var otter := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var foe2 := b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	_call_hit(use_direct, h2, foe2, otter, 1, true)
	(
		trace
		. append(
			[
				h2._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT),
				foe2.has_status("drowsy"),
				foe2.has_status("wet"),
			]
		)
	)
	trace.append(_event_tags(_events))
	# 3) 老油条 4 档：受击甩锅走 HabitSkipEffects.try_pass_buck（hit → skip 单向依赖）+ 2 拍冷却
	var b3 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "owl_tilt"],
			[Board.Slot.FRONT_RIGHT, "fox_envy"],
			[Board.Slot.BACK_LEFT, "snore_cotton"],
			[Board.Slot.BACK_MIDDLE, "otter_towel"],
		],
		[[Board.Slot.BACK_RIGHT, "sparrow_chorus"]]
	)
	_grant(b3.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT), "laoyoutiao")
	_grant(b3.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "laoyoutiao")
	var h3 := _runtime(b3)
	var owl := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var sparrow := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	var beats: Array = []
	for beat in [10, 11, 12]:
		h3.set_beat(beat)
		_call_hit(use_direct, h3, sparrow, owl, 1, true)
		beats.append([beat, sparrow.has_status("hesitate"), sparrow._status_beats("hesitate")])
	trace.append(beats)
	trace.append(_event_tags(_events))
	# 4) before_damage 链：湿毛垫 −1 + 护盾吸收；null 目标原样返回
	var b4 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.FRONT_RIGHT, "squirrel_hoard"],
			[Board.Slot.BACK_LEFT, "whale_float"],
			[Board.Slot.BACK_MIDDLE, "snakehead_guard"],
			[Board.Slot.BACK_RIGHT, "corgi_wiggle"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var h4 := _runtime(b4)
	var c4 := b4.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var f4 := b4.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	c4.apply_status("wet", 2)
	c4._add_shield(2)
	var r1 := _call_before(use_direct, h4, c4, 5, f4)
	c4.clear_status("wet")
	c4._add_shield(1)
	var r2 := _call_before(use_direct, h4, c4, 5, f4)
	var r3 := _call_before(use_direct, h4, null, 4, f4)
	trace.append([r1, r2, r3, c4._shield_value()])
	# 5) 老油条 2 档厚脸皮：前 2 次各 −1，第 3 次原值
	var b5 := _battle(
		[
			[Board.Slot.BACK_LEFT, "owl_tilt"],
			[Board.Slot.BACK_RIGHT, "fox_envy"],
			[Board.Slot.BACK_MIDDLE, "otter_towel"],
		],
		[[Board.Slot.FRONT_LEFT, "sparrow_chorus"]]
	)
	var h5 := _runtime(b5)
	var owl5 := b5.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var foe5 := b5.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	(
		trace
		. append(
			[
				_call_before(use_direct, h5, owl5, 3, foe5),
				_call_before(use_direct, h5, owl5, 3, foe5),
				_call_before(use_direct, h5, owl5, 3, foe5),
			]
		)
	)
	trace.append(_event_tags(_events))
	return trace


func _skip_trace(use_direct: bool) -> Array:
	## 跳过·连携半（HabitSkipEffects）薄委托与 helper 直调的逐值轨迹。
	var trace: Array = []
	# 1) on_faint 贪吃 2 档回最残血友军 1 + side_has_item
	var b1 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.BACK_LEFT, "hamster_cheek"],
			[Board.Slot.BACK_RIGHT, "shiba_sigh"],
		],
		[]
	)
	var h1 := _runtime(b1)
	var ot := b1.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	ot.hp = maxi(1, ot.max_hp - 3)
	var before_hp := ot.hp
	_call_on_faint(use_direct, h1, null)
	(
		trace
		. append(
			[
				ot.hp - before_hp,
				_call_side_item(use_direct, h1, Battle.Side.PLAYER, "bell_collar"),
				_call_side_item(use_direct, h1, Battle.Side.ENEMY, "bell_collar"),
				h1._side_has_item(Battle.Side.PLAYER, "bell_collar"),
			]
		)
	)
	ot.set_item_id("bell_collar")
	(
		trace
		. append(
			[
				_call_side_item(use_direct, h1, Battle.Side.PLAYER, "bell_collar"),
				_call_side_item(use_direct, h1, Battle.Side.ENEMY, "bell_collar"),
			]
		)
	)
	trace.append(_event_tags(_events))
	# 2) try_cheat_death 天命人 2 档命硬 + 4 档后福（全队 1 次）+ 早退
	var b2 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "capybara_drift"],
			[Board.Slot.FRONT_RIGHT, "snakehead_guard"],
			[Board.Slot.BACK_LEFT, "weasel_karma"],
			[Board.Slot.BACK_MIDDLE, "pony_misstep"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var h2 := _runtime(b2)
	var capy := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var snake := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var weasel := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	capy.hp = 1
	var cheat1 := _call_cheat(use_direct, h2, capy)
	var cheat2 := _call_cheat(use_direct, h2, capy)
	snake.hp = 1
	var cheat3 := _call_cheat(use_direct, h2, snake)
	(
		trace
		. append(
			[
				cheat1,
				cheat2,
				cheat3,
				capy.hp,
				capy._stretch_ready,
				snake._shield_value(),
				weasel._shield_value(),
				_call_cheat(use_direct, h2, null),
				_call_cheat(
					use_direct, h2, b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
				),
			]
		)
	)
	trace.append(_event_tags(_events))
	# 3) on_unit_skipped 躺平学 3 档：护盾封顶 3、前排真伤封顶 2、hide/bath 不计
	var b3 := _battle(
		[
			[Board.Slot.BACK_LEFT, "whale_float"],
			[Board.Slot.BACK_RIGHT, "shiba_sigh"],
			[Board.Slot.BACK_MIDDLE, "otter_towel"],
		],
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.FRONT_RIGHT, "snore_cotton"],
			[Board.Slot.BACK_LEFT, "sparrow_chorus"],
		]
	)
	_grant(b3.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "tangpingxue")
	var h3 := _runtime(b3)
	var whale := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var front_l := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	front_l._add_shield(5)
	for _i in 5:
		_call_skipped(use_direct, h3, whale, "drowsy")
	var shield_after := whale._shield_value()
	_call_skipped(use_direct, h3, whale, "hide")
	_call_skipped(use_direct, h3, whale, "bath")
	_call_skipped(use_direct, h3, null, "drowsy")
	_call_skipped(use_direct, h3, front_l, "drowsy")
	trace.append([shield_after, whale._shield_value(), front_l._shield_value()])
	trace.append(_deals.map(func(d): return [d["dmg"], d["target"].slot, d["attacker"] == whale]))
	trace.append(_event_tags(_events))
	# 4) try_pass_buck 直调（2 拍冷却 + hesitate + status_applied / habit 事件）
	var b4 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "owl_tilt"],
			[Board.Slot.FRONT_RIGHT, "fox_envy"],
			[Board.Slot.BACK_LEFT, "snore_cotton"],
			[Board.Slot.BACK_MIDDLE, "otter_towel"],
		],
		[[Board.Slot.BACK_RIGHT, "sparrow_chorus"]]
	)
	_grant(b4.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT), "laoyoutiao")
	_grant(b4.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE), "laoyoutiao")
	var h4 := _runtime(b4)
	var owl := b4.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var sparrow := b4.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	var buck: Array = []
	for beat in [10, 11, 12]:
		h4.set_beat(beat)
		_call_pass_buck(use_direct, h4, sparrow, owl)
		buck.append([beat, sparrow.has_status("hesitate"), sparrow._status_beats("hesitate")])
	trace.append(buck)
	trace.append(_event_tags(_events))
	# 5) try_join_attack 凑热闹 2 档 + 铃铛项圈多拉一个并扫全场
	var b5 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "corgi_wiggle"],
			[Board.Slot.FRONT_RIGHT, "sparrow_chorus"],
			[Board.Slot.BACK_RIGHT, "snake_extra"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var h5 := _runtime(b5)
	var corgi := b5.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ham5 := b5.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var plain_slots: Array = []
	for j in _call_join(use_direct, h5, corgi, ham5):
		plain_slots.append(j.slot)
	corgi.set_item_id("bell_collar")
	var bell_slots: Array = []
	for j2 in _call_join(use_direct, h5, corgi, ham5):
		bell_slots.append(j2.slot)
	trace.append([plain_slots, bell_slots, _call_join(use_direct, h5, null, ham5).size()])
	# 6) note_target_hit 凑热闹 4 档：窗口内 3 个不同棋子 → 犯困 + 清表
	var b6 := _battle(
		[
			[Board.Slot.FRONT_LEFT, "corgi_wiggle"],
			[Board.Slot.FRONT_RIGHT, "sparrow_chorus"],
			[Board.Slot.BACK_LEFT, "fox_envy"],
			[Board.Slot.BACK_MIDDLE, "snake_extra"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var h6 := _runtime(b6)
	var c6 := b6.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var s6 := b6.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var f6 := b6.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var ham6 := b6.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	_call_note(use_direct, h6, c6, ham6, 5)
	_call_note(use_direct, h6, s6, ham6, 5)
	var before_stun := ham6.has_status("drowsy")
	_call_note(use_direct, h6, c6, ham6, 10)
	_call_note(use_direct, h6, s6, ham6, 10)
	_call_note(use_direct, h6, f6, ham6, 10)
	var key := "%d:%d" % [Battle.Side.ENEMY, Board.Slot.FRONT_LEFT]
	(
		trace
		. append(
			[
				before_stun,
				ham6.has_status("drowsy"),
				ham6._status_beats("drowsy"),
				h6._target_hits[key].is_empty(),
			]
		)
	)
	_call_note(use_direct, h6, null, ham6, 11)
	trace.append([ham6.has_status("drowsy")])
	trace.append(_event_tags(_events))
	return trace


func test_helpers_are_static_pure_and_within_line_limits() -> void:
	## 两半 helper 全 static、纯数据、≤ 行数上限；薄委托层 ≤120 行。
	var hit_src := FileAccess.get_file_as_string(HIT_SRC)
	var skip_src := FileAccess.get_file_as_string(SKIP_SRC)
	var effects_src := FileAccess.get_file_as_string(EFFECTS_SRC)
	assert_ne(hit_src, "", "读到 sim/habit_hit_effects.gd")
	assert_ne(skip_src, "", "读到 sim/habit_skip_effects.gd")
	assert_ne(effects_src, "", "读到 sim/habit_effects.gd")
	assert_true(hit_src.contains("class_name HabitHitEffects"), "hit helper class_name")
	assert_true(skip_src.contains("class_name HabitSkipEffects"), "skip helper class_name")
	assert_true(effects_src.contains("class_name HabitEffects"), "薄委托层 class_name 保留")
	for fn in HIT_FUNCS:
		assert_true(
			hit_src.contains("static func %s(" % fn), "HabitHitEffects.%s 实现在 hit helper" % fn
		)
	for fn in SKIP_FUNCS:
		assert_true(
			skip_src.contains("static func %s(" % fn), "HabitSkipEffects.%s 实现在 skip helper" % fn
		)
	for pair in [
		[HIT_SRC, hit_src, 140],
		[SKIP_SRC, skip_src, 300],
		[EFFECTS_SRC, effects_src, 120],
	]:
		var src: String = pair[1]
		var lines := src.strip_edges().split("\n").size()
		assert_true(lines <= int(pair[2]), "%s ≤%d 行（实际 %d）" % [pair[0], int(pair[2]), lines])
		assert_true(src.contains("\nextends RefCounted"), "纯 RefCounted")
		for code in _code_lines(src):
			assert_false(code.contains("HabitRuntime"), "不反向引用 HabitRuntime：%s" % code)
			assert_false(
				code.contains("get_tree(") or code.contains("add_child("), "不碰节点树：%s" % code
			)
			assert_false(
				code.contains("preload(") or code.contains("res://view/"), "不依赖 view：%s" % code
			)


func test_single_direction_dependency_hit_to_skip_without_cycles() -> void:
	## 单向依赖：hit helper 只复用 HabitSkipEffects.try_pass_buck；skip helper 不出现 HabitHitEffects；
	## 两半代码都不出现 HabitEffects（薄委托层）/ HabitRuntime（无 class_name 循环）。
	var hit_src := FileAccess.get_file_as_string(HIT_SRC)
	var skip_src := FileAccess.get_file_as_string(SKIP_SRC)
	var hit_to_skip := 0
	for code in _code_lines(hit_src):
		if code.contains("HabitSkipEffects."):
			hit_to_skip += 1
			assert_true(
				code.contains("HabitSkipEffects.try_pass_buck("),
				"hit helper 只允许复用 try_pass_buck：%s" % code
			)
		assert_false(code.contains("HabitEffects"), "hit helper 不引用薄委托层 HabitEffects：%s" % code)
	assert_eq(hit_to_skip, 1, "hit → skip 仅 on_hit_resolved 的甩锅一处")
	for code in _code_lines(skip_src):
		assert_false(code.contains("HabitHitEffects"), "skip helper 不引用 HabitHitEffects：%s" % code)
		assert_false(code.contains("HabitEffects"), "skip helper 不引用薄委托层 HabitEffects：%s" % code)
	var effects_src := FileAccess.get_file_as_string(EFFECTS_SRC)
	for code in _code_lines(effects_src):
		assert_false(code.contains("HabitRuntime"), "薄委托层不反向引用 HabitRuntime：%s" % code)
		assert_false(
			(
				code.contains("_add_shield(")
				or code.contains("_deal_damage")
				or code.contains("_emit(")
			),
			"迁出实现不应留在 habit_effects.gd：%s" % code
		)


func test_thin_delegates_cover_nine_functions_and_constant_alias() -> void:
	## 薄委托层保留 9 个同名 static 薄委托（2 → hit helper、7 → skip helper）与常量别名；
	## HabitRuntime 的调用路径不变，常量三处同源。
	var src := FileAccess.get_file_as_string(EFFECTS_SRC)
	for fn in HIT_FUNCS:
		assert_true(
			src.contains("static func %s(" % fn) and src.contains("HabitHitEffects.%s(" % fn),
			"薄委托 %s → HabitHitEffects" % fn
		)
		assert_true(_hash_method(EFFECTS_SCRIPT, fn), "HabitEffects.%s 存在" % fn)
		assert_true(_hash_method(HIT_SCRIPT, fn), "HabitHitEffects.%s 存在" % fn)
	for fn2 in SKIP_FUNCS:
		assert_true(
			src.contains("static func %s(" % fn2) and src.contains("HabitSkipEffects.%s(" % fn2),
			"薄委托 %s → HabitSkipEffects" % fn2
		)
		assert_true(_hash_method(EFFECTS_SCRIPT, fn2), "HabitEffects.%s 存在" % fn2)
		assert_true(_hash_method(SKIP_SCRIPT, fn2), "HabitSkipEffects.%s 存在" % fn2)
	assert_eq(HIT_FUNCS.size() + SKIP_FUNCS.size(), 9, "9 个同名 static 薄委托全覆盖")
	assert_true(
		src.contains("const LAY_FLAT_SKIP_REASONS := HabitSkipEffects.LAY_FLAT_SKIP_REASONS")
	)
	assert_eq(
		HabitRuntime.LAY_FLAT_SKIP_REASONS,
		HabitEffects.LAY_FLAT_SKIP_REASONS,
		"runtime ↔ HabitEffects 常量别名同源"
	)
	assert_eq(
		HabitEffects.LAY_FLAT_SKIP_REASONS,
		HabitSkipEffects.LAY_FLAT_SKIP_REASONS,
		"HabitEffects ↔ HabitSkipEffects 常量同源"
	)
	assert_eq(
		HabitSkipEffects.LAY_FLAT_SKIP_REASONS,
		["drowsy", "hesitate", "play_dead", "slipper", "lay_flat"],
		"跳过原因表原值（hide / bath 不计）"
	)
	var battle := _battle([[Board.Slot.FRONT_LEFT, "otter_towel"]], [])
	var habits := battle._habits
	for kept in [
		"on_hit_resolved",
		"before_damage",
		"on_faint",
		"try_cheat_death",
		"on_unit_skipped",
		"_try_pass_buck",
		"try_join_attack",
		"_side_has_item",
		"note_target_hit",
	]:
		assert_true(habits.has_method(kept), "HabitRuntime.%s 薄委托路径不变" % kept)


func test_hit_half_delegate_matches_helper_values() -> void:
	## 受击半：薄委托路径与 HabitHitEffects 直调逐值一致 + 关键基线。
	var via_delegate := _hit_trace(false)
	var via_helper := _hit_trace(true)
	assert_eq(via_delegate, via_helper, "受击半薄委托与 helper 逐值一致")
	assert_eq(via_delegate[0], [1, true, 1, false], "毛茸茸 4 档：1 团毛 / 打喷嚏 1 拍 / 前排无水洼")
	assert_eq(via_delegate[2], [true, true, true], "湿漉漉 2 档：水洼 + 攻击者犯困 + 湿")
	assert_eq(
		via_delegate[4],
		[[10, true, 1], [11, true, 1], [12, true, 1]],
		"甩锅：首次犹豫 1 拍，2 拍冷却内不再重挂（11 拍仍 1），12 拍再挂"
	)
	assert_eq(via_delegate[6], [2, 4, 4, 0], "湿毛垫 −1 + 护盾 2 → 2；不湿只吸护盾 1 → 4；null 原样")
	assert_eq(via_delegate[7], [2, 2, 3], "厚脸皮前 2 次各 −1，用尽后原值 3")


func test_skip_half_delegate_matches_helper_values() -> void:
	## 跳过·连携半：薄委托路径与 HabitSkipEffects 直调逐值一致 + 关键基线。
	var via_delegate := _skip_trace(false)
	var via_helper := _skip_trace(true)
	assert_eq(via_delegate, via_helper, "跳过·连携半薄委托与 helper 逐值一致")
	assert_eq(via_delegate[0], [1, false, false, false], "贪吃回 1 血；无饰品时 side_has_item 假")
	assert_eq(via_delegate[1], [true, false], "装上铃铛项圈后我方有、敌方无")
	assert_eq(
		via_delegate[3],
		[true, false, true, 1, true, 1, 1, false, false],
		"命硬：首次免死 → 伸懒腰 / 邻格天命人 +1 护盾 / 另一只各有一次 / 后福只 1 次 / null 与无习性 false"
	)
	assert_eq(via_delegate[5], [3, 3, 5], "躺平学护盾封顶 3（hide/bath/null/无习性不加）；敌方护盾未被测试回调动")
	assert_eq(
		via_delegate[6],
		[
			[1, Board.Slot.FRONT_LEFT, true],
			[1, Board.Slot.FRONT_RIGHT, true],
			[1, Board.Slot.FRONT_LEFT, true],
			[1, Board.Slot.FRONT_RIGHT, true]
		],
		"前排真伤 2 次封顶 × 两格 = 4 笔"
	)
	assert_eq(
		via_delegate[8],
		[[10, true, 1], [11, true, 1], [12, true, 1]],
		"try_pass_buck 直调：2 拍冷却 + hesitate 1 拍"
	)
	assert_eq(
		via_delegate[10],
		[[Board.Slot.FRONT_RIGHT], [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_RIGHT], 0],
		"凑热闹邻格拉 FRONT_RIGHT；铃铛项圈扫全场多拉 BACK_RIGHT"
	)
	assert_eq(via_delegate[11], [false, true, 1, true], "凑热闹 4 档窗口内 3 个不同棋子 → 犯困 1 拍 + 清表")
