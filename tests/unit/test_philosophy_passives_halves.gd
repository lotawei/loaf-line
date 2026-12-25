extends GutTest

## sim/philosophy_passives.gd 二分拆分（PhilosophyActionHooks 行动钩子 / PhilosophyKarma 被动伤害修正）
## 后的契约与行为基线：薄委托同源、逐值基线、源码契约（全 static / 不反向引用 / 行数上限）。
## 规则与原实现逐字一致（原断言在 test_philosophy_passives.gd / test_philosophy_skills.gd 不动）。

const PASSIVES_SRC := "res://sim/philosophy_passives.gd"
const HOOKS_SRC := "res://sim/philosophy_action_hooks.gd"
const KARMA_SRC := "res://sim/philosophy_karma.gd"

const HOOKS_FUNCS := [
	"on_own_action",
	"on_skip_tick",
	"attack_bonus",
	"note_attack_resolved",
	"on_wuwei_lay_turn",
	"skill_effect_param",
	"find_skill_effect",
	"find_aura_unit",
	"buff_misstep_swing",
	"emit_bonus_habit",
]

const KARMA_FUNCS := [
	"modify_incoming",
	"account_damage",
	"on_beat_tick",
	"note_karma_debt",
	"settle_karma",
	"fortune_modify",
	"on_ally_faint_after",
	"trigger_enlighten",
	"resolve_enlighten_end",
	"roll_dodge",
	"roll_whiff",
	"cycle_has",
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _passive_skill() -> Dictionary:
	return {"id": "", "name": "测试被动", "trigger": "passive", "effects": []}


func _battle(entries: Array) -> Battle:
	var battle := Battle.new(_catalog())
	for e in entries:
		battle.place(int(e[0]), int(e[1]), str(e[2]))
	return battle


func _host(battle: Battle) -> RefCounted:
	battle.start()
	return battle._skills._philosophy


func _count_event(events: Array, type_name: String, key: String = "", value: Variant = null) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		if key != "" and ev.get(key) != value:
			continue
		n += 1
	return n


func _has_habit(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
	return false


func _code_lines(src: String) -> Array:
	## 去掉注释行与空行，只留代码（源码契约断言不把说明注释算成引用）。
	var out: Array = []
	for raw in src.split("\n"):
		var code := str(raw).strip_edges()
		if code == "" or code.begins_with("#"):
			continue
		out.append(code)
	return out


func test_helpers_are_static_pure_and_do_not_reference_runtime() -> void:
	var hooks_src := FileAccess.get_file_as_string(HOOKS_SRC)
	var karma_src := FileAccess.get_file_as_string(KARMA_SRC)
	var passives_src := FileAccess.get_file_as_string(PASSIVES_SRC)
	assert_ne(hooks_src, "", "读到 sim/philosophy_action_hooks.gd 源码")
	assert_ne(karma_src, "", "读到 sim/philosophy_karma.gd 源码")
	assert_true(hooks_src.contains("class_name PhilosophyActionHooks"), "helper class_name 保留")
	assert_true(karma_src.contains("class_name PhilosophyKarma"), "helper class_name 保留")
	for fn in HOOKS_FUNCS:
		assert_true(
			hooks_src.contains("static func %s(" % fn), "PhilosophyActionHooks.%s 实现在新 helper" % fn
		)
	for fn in KARMA_FUNCS:
		assert_true(
			karma_src.contains("static func %s(" % fn), "PhilosophyKarma.%s 实现在新 helper" % fn
		)
	for pair in [
		[HOOKS_SRC, hooks_src, 240], [KARMA_SRC, karma_src, 340], [PASSIVES_SRC, passives_src, 120]
	]:
		var src: String = pair[1]
		var lines := src.strip_edges().split("\n").size()
		assert_true(lines <= int(pair[2]), "%s ≤%d 行（实际 %d）" % [pair[0], int(pair[2]), lines])
		for code in _code_lines(src):
			assert_false(
				code.contains("PhilosophyRuntime"), "helper 代码不反向引用 PhilosophyRuntime：%s" % code
			)
			assert_false(
				code.contains("get_tree(") or code.contains("add_child("), "helper 不碰节点树：%s" % code
			)
			assert_false(
				code.contains("preload(") or code.contains("res://view/"),
				"helper 不依赖 view：%s" % code
			)
		assert_true(src.contains("\nextends RefCounted"), "helper 纯 RefCounted")


func test_two_halves_do_not_reference_each_other_backwards() -> void:
	## 单向依赖：karma 只复用 action hooks 的纯读 find_skill_effect 与 buff_misstep_swing；
	## action hooks 代码里不出现 PhilosophyKarma（无 class_name 循环）。
	var hooks_src := FileAccess.get_file_as_string(HOOKS_SRC)
	var karma_src := FileAccess.get_file_as_string(KARMA_SRC)
	var hooks_refs := 0
	var karma_refs: Array = []
	for code in _code_lines(karma_src):
		if code.contains("PhilosophyKarma") and not code.begins_with("class_name "):
			karma_refs.append(code)
		if code.contains("PhilosophyActionHooks."):
			hooks_refs += 1
			assert_true(
				(
					code.contains("PhilosophyActionHooks.find_skill_effect(")
					or code.contains("PhilosophyActionHooks.buff_misstep_swing(")
				),
				"karma 只允许复用 find_skill_effect / buff_misstep_swing：%s" % code
			)
	assert_true(hooks_refs >= 2, "karma 复用 action hooks 的 find_skill_effect / buff_misstep_swing")
	for code in _code_lines(hooks_src):
		assert_false(code.contains("PhilosophyKarma"), "action hooks 不引用 PhilosophyKarma：%s" % code)
	assert_true(karma_refs.is_empty(), "helper 自身不出现 PhilosophyKarma 符号")
	var passives_src := FileAccess.get_file_as_string(PASSIVES_SRC)
	for code in _code_lines(passives_src):
		assert_false(code.contains("PhilosophyRuntime"), "薄委托层不反向引用 runtime：%s" % code)
		assert_false(
			(
				code.contains("_add_shield(")
				or code.contains("karma_debt +=")
				or code.contains("+= 1")
			),
			"迁出实现不应留在 philosophy_passives.gd：%s" % code
		)


func test_thin_delegates_cover_all_22_functions() -> void:
	var src := FileAccess.get_file_as_string(PASSIVES_SRC)
	assert_true(src.contains("class_name PhilosophyPassives"), "薄委托层保留 class_name")
	for fn in HOOKS_FUNCS:
		assert_true(
			src.contains("PhilosophyActionHooks.%s(" % fn), "薄委托 %s → PhilosophyActionHooks" % fn
		)
	for fn in KARMA_FUNCS:
		assert_true(src.contains("PhilosophyKarma.%s(" % fn), "薄委托 %s → PhilosophyKarma" % fn)
	assert_eq(HOOKS_FUNCS.size() + KARMA_FUNCS.size(), 22, "22 个同名 static 薄委托全覆盖")
	var battle := _battle([[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift"]])
	var host: RefCounted = battle._skills._philosophy
	for kept in [
		"on_own_action",
		"on_skip_tick",
		"attack_bonus",
		"note_attack_resolved",
		"on_wuwei_lay_turn",
		"_skill_effect_param",
		"_find_skill_effect",
		"modify_incoming",
		"account_damage",
		"on_beat_tick",
		"note_karma_debt",
		"on_ally_faint_after",
		"resolve_enlighten_end",
		"roll_dodge",
		"roll_whiff",
		"_cycle_has",
		"_fortune_modify",
		"_settle_karma",
		"_trigger_enlighten",
		"_find_aura_unit",
		"_buff_misstep_swing",
		"_emit_bonus_habit",
	]:
		assert_true(host.has_method(kept), "PhilosophyRuntime.%s 薄委托路径不变" % kept)


func test_action_hooks_delegates_match_helper_behavior() -> void:
	## 同一输入下 PhilosophyPassives 薄委托与 PhilosophyActionHooks 逐值一致（厚积薄发 / 以静制动 / 塞翁失马）。
	var rows: Array = []
	for use_helper in [false, true]:
		var b := _battle(
			[
				[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "squirrel_hoard"],
				[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "snail_wait"],
				[Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "pony_misstep"],
				[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
			]
		)
		var sq := b.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
		var snail := b.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
		var pony := b.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
		var h := _host(b)
		for _i in 4:
			if use_helper:
				PhilosophyActionHooks.on_own_action(h, sq)
				PhilosophyActionHooks.on_skip_tick(h, snail)
			else:
				PhilosophyPassives.on_own_action(h, sq)
				PhilosophyPassives.on_skip_tick(h, snail)
		var bonus_a: int = (
			PhilosophyActionHooks.attack_bonus(h, sq)
			if use_helper
			else PhilosophyPassives.attack_bonus(h, sq)
		)
		var bonus_b: int = (
			PhilosophyActionHooks.attack_bonus(h, snail)
			if use_helper
			else PhilosophyPassives.attack_bonus(h, snail)
		)
		if use_helper:
			PhilosophyActionHooks.buff_misstep_swing(h, sq)
		else:
			PhilosophyPassives.buff_misstep_swing(h, sq)
		rows.append(
			[bonus_a, bonus_b, pony._attack_bonus_value(), sq.hoard_actions, snail.still_skips]
		)
	assert_eq(rows[0], rows[1], "薄委托与 helper 结果逐值一致")
	assert_eq(rows[0], [2, 2, 1, 0, 0], "厚积薄发 +2 / 以静制动 2 层 +2 / 塞翁失马 +1")


func test_karma_delegates_match_helper_behavior() -> void:
	## 同一输入下 PhilosophyPassives 薄委托与 PhilosophyKarma 逐值一致（福祸相依 / 天道好轮回 / 难得糊涂）。
	var rows: Array = []
	for use_helper in [false, true]:
		var b := _battle(
			[
				[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "pig_fortune"],
				[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "weasel_karma"],
			]
		)
		var pig := b.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
		var weasel := b.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
		pig.max_hp = 10
		pig.hp = 10
		weasel.max_hp = 30
		weasel.hp = 30
		var h := _host(b)
		b._beat = 2
		var first: int = (
			PhilosophyKarma.modify_incoming(h, weasel, pig, 4)
			if use_helper
			else PhilosophyPassives.modify_incoming(h, weasel, pig, 4)
		)
		var shield := pig._shield_value()
		var second: int = (
			PhilosophyKarma.modify_incoming(h, weasel, pig, 4)
			if use_helper
			else PhilosophyPassives.modify_incoming(h, weasel, pig, 4)
		)
		var dodge_a: bool = (
			PhilosophyKarma.roll_dodge(pig) if use_helper else PhilosophyPassives.roll_dodge(pig)
		)
		var dodge_b: bool = (
			PhilosophyKarma.roll_dodge(pig) if use_helper else PhilosophyPassives.roll_dodge(pig)
		)
		rows.append(
			[first, shield, second, pig.fortune_parity, dodge_a, dodge_b, pig.dodge_counter]
		)
	assert_eq(rows[0], rows[1], "薄委托与 helper 结果逐值一致")
	assert_eq(rows[0], [4, 8, 6, 2, false, false, 0], "福 4/护盾 8 → 祸 6 → 无技能不闪不计数")


func test_karma_value_baselines_fortune_karma_and_blur_cycle() -> void:
	## 福祸相依：奇数次福（+2× 护盾）偶数次祸（×1.5），DoT 不计；过犹不及 ×0.7 / ×1.3。
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "pig_fortune"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
		]
	)
	var pig := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	pig.max_hp = 10
	pig.hp = 10
	enemy.max_hp = 100
	enemy.hp = 100
	var host := _host(battle)
	battle._beat = 2
	assert_eq(PhilosophyKarma.modify_incoming(host, enemy, pig, 4), 4, "第 1 次重击福不变")
	assert_eq(pig._shield_value(), 8, "先加 2×4 护盾")
	assert_eq(PhilosophyKarma.modify_incoming(host, enemy, pig, 4), 6, "第 2 次重击祸 ceil(4×1.5)")
	assert_eq(PhilosophyKarma.modify_incoming(host, enemy, pig, 4, true), 4, "DoT 不算重击")
	assert_eq(PhilosophyKarma.modify_incoming(host, enemy, pig, 3), 3, "非重击不变")
	assert_eq(PhilosophyKarma.modify_incoming(host, enemy, pig, 0), 0, "raw 0 直接返回")
	assert_eq(PhilosophyKarma.modify_incoming(host, enemy, null, 5), 5, "target 空直接返回")
	## 过犹不及倍率（读 PhilosophyLedger.param）。
	var b2 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
		]
	)
	var w := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var a := b2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var h2 := _host(b2)
	a.apply_status("over_work", 2)
	assert_eq(PhilosophyKarma.modify_incoming(h2, a, w, 10), 7, "唯一最高输出 ×0.7")
	w.apply_status("over_hit", 2)
	assert_eq(PhilosophyKarma.modify_incoming(h2, a, w, 10), 10, "7 → ceil(7×1.3)")
	assert_eq(PhilosophyKarma.modify_incoming(h2, w, w, 10), 13, "自打只吃 over_hit")
	## 天道好轮回：前 3 拍记债，第 4 拍结算一次并按 cap 截断；击杀/越窗不计。
	var b3 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
		]
	)
	var weasel := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var victim := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	weasel.max_hp = 30
	weasel.hp = 30
	victim.max_hp = 20
	victim.hp = 20
	victim.atk = 4
	var h3 := _host(b3)
	b3._beat = 1
	PhilosophyKarma.note_karma_debt(h3, weasel, 6)
	b3._beat = 2
	PhilosophyKarma.note_karma_debt(h3, weasel, 6)
	assert_eq(weasel.karma_debt, 12, "前 3 拍累计为债")
	b3._beat = 4
	PhilosophyKarma.note_karma_debt(h3, weasel, 6)
	assert_eq(weasel.karma_debt, 12, "超出 window_beats 不再记债")
	PhilosophyKarma.on_beat_tick(h3, 3)
	assert_false(weasel.karma_fired, "未到 settle_beat 不结算")
	PhilosophyKarma.on_beat_tick(h3, 4)
	assert_true(weasel.karma_fired, "第 4 拍结算一次")
	assert_eq(victim.hp, 10, "floor(12×1.2)=14 被 cap ceil(20×0.5)=10 截断")
	assert_eq(
		_count_event(b3.events(), "habit", "effect", "karma_debt"), 1, "发 karma_debt habit 事件"
	)
	PhilosophyKarma.on_beat_tick(h3, 5)
	assert_eq(victim.hp, 10, "不再二次结算")
	## 难得糊涂：5 拍轮转第 2/4 次招架；无技能不计数。
	var b4 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "mole_blur"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
		]
	)
	var mole := b4.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var plain := b4.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	plain.atk = 0
	_host(b4)
	var expected := [false, true, false, true, false, false, true, false, true, false]
	for i in expected.size():
		assert_eq(PhilosophyKarma.roll_dodge(mole), bool(expected[i]), "第 %d 次闪避节律" % (i + 1))
		assert_eq(PhilosophyKarma.roll_whiff(mole), bool(expected[i]), "第 %d 次打偏节律" % (i + 1))
	assert_eq(PhilosophyKarma.cycle_has([2, 4], 4), true, "cycle_has 命中")
	assert_eq(PhilosophyKarma.cycle_has("bad", 4), false, "非数组返回 false")
	assert_false(PhilosophyKarma.roll_dodge(null), "空目标不闪")
	assert_false(PhilosophyKarma.roll_whiff(plain), "无 blur_counter 不打偏")
	assert_eq(plain.whiff_counter, 0, "无技能不计数")


func test_action_hooks_value_baselines_wuwei_hoard_misstep_enlighten() -> void:
	## 无为而治躺平每拍给相邻友军 +1 护盾并消耗 1 拍；厚积薄发 / 以静制动 / 破罐破摔逐值。
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "whale_float"],
			[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
		]
	)
	var whale := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	for u in [whale, ally]:
		u.max_hp = 40
		u.hp = 40
	var host := _host(battle)
	whale.apply_status("wuwei_lay", 2)
	whale._lay_damage_reduce = 1
	PhilosophyActionHooks.on_wuwei_lay_turn(host, whale)
	assert_eq(ally._shield_value(), 1, "相邻友军 +ally_shield(1)")
	assert_eq(whale._shield_value(), 0, "1★ 无 self_shield 自身不加盾")
	assert_eq(whale._status_beats("wuwei_lay"), 1, "消耗 1 拍")
	PhilosophyActionHooks.on_wuwei_lay_turn(host, whale)
	assert_eq(ally._shield_value(), 2, "第 2 拍再 +1")
	assert_false(whale.has_status("wuwei_lay"), "2 拍后结束")
	assert_eq(whale._damage_reduce(), 0, "躺平减伤归零")
	## 破罐破摔：hp ≤ 1/3 时普攻 +1；消耗池叠加。
	var b2 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "badger_grit"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
		]
	)
	var badger := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	badger.max_hp = 7
	badger.hp = 7
	var h2 := _host(b2)
	assert_eq(PhilosophyActionHooks.attack_bonus(h2, badger), 0, "满血无加伤")
	badger.hp = 2
	badger._add_attack_bonus(1)
	assert_eq(PhilosophyActionHooks.attack_bonus(h2, badger), 2, "残血 +1 与消耗池 +1 叠加")
	assert_eq(PhilosophyActionHooks.attack_bonus(h2, null), 0, "空攻击者 0")
	## 上善若水：己方阵亡存活 ≤ 一半 → 悟道回满 + 2 拍；结束对敌方前排各 1 真伤 + 自回 1。
	var b3 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel"],
			[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "dolphin_grace"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "otter_towel"],
			[Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "otter_towel"],
		]
	)
	b3.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT).skill = _passive_skill()
	var mate := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var dolphin := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var e_left := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var e_right := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	var e_back := b3.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	dolphin.max_hp = 20
	dolphin.hp = 5
	mate.max_hp = 10
	mate.hp = 10
	for e in [e_left, e_right, e_back]:
		e.max_hp = 10
		e.hp = 10
		e.atk = 0
	var h3 := _host(b3)
	b3._deal_direct(e_left, mate, 99)
	assert_false(mate.is_alive(), "队友阵亡")
	assert_true(dolphin.has_status("enlighten"), "存活 ≤ 一半上阵 → 悟道")
	assert_eq(dolphin.hp, 20, "回满血")
	assert_true(dolphin.enlighten_used, "每场一次")
	PhilosophyKarma.on_ally_faint_after(h3, mate)
	assert_eq(_count_event(b3.events(), "enlighten"), 1, "二次扫描不重复触发")
	e_left._add_shield(2)
	e_right._add_shield(2)
	dolphin.hp = 10
	PhilosophyKarma.resolve_enlighten_end(h3, dolphin)
	assert_eq(e_left.hp, 9, "敌方前排左 1 点真伤")
	assert_eq(e_right.hp, 9, "敌方前排右 1 点真伤")
	assert_eq(e_back.hp, 10, "后排不受影响")
	assert_eq(e_left._shield_value(), 2, "真伤无视护盾")
	assert_eq(dolphin.hp, 11, "结束时自回 1 血")
	assert_eq(
		_count_event(b3.events(), "heal", "source", "enlighten"),
		2,
		"trigger_enlighten 与 resolve 各发一次 heal"
	)
	assert_false(_has_habit(b3.events(), "learned_helplessness"), "无该羁绊不杂发 habit")
