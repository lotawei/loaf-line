extends GutTest

## sim/philosophy_passives.gd（从 sim/philosophy_runtime.gd 迁出的处世哲学被动触发/伤害修正块）直测 +
## philosophy_runtime 薄委托契约：modify_incoming（福祸相依 / 过犹不及倍率）、note_karma_debt+on_beat_tick
## （结算与 cap）、enlighten 触发与 resolve_enlighten_end、roll_dodge / roll_whiff 5 拍轮转、
## attack_bonus（厚积薄发 / 以静制动 / 破罐破摔）、note_attack_resolved（习得性无助）、
## on_wuwei_lay_turn / _buff_misstep_swing。规则与原实现逐字一致，不改 view/data。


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


func _has_event(events: Array, type_name: String, key: String = "", value: Variant = null) -> bool:
	return _count_event(events, type_name, key, value) > 0


func _has_habit(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
	return false


func test_modify_incoming_fortune_alternates_and_over_work_multipliers() -> void:
	## 福祸相依：重击奇数次福（先加 2× 护盾）偶数次祸（×1.5）；DoT 不计。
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
	assert_eq(PhilosophyPassives.modify_incoming(host, enemy, pig, 4), 4, "第 1 次重击福：本次伤害不变")
	assert_eq(pig._shield_value(), 8, "先加 2×4 护盾")
	assert_eq(pig.fortune_parity, 1)
	assert_eq(PhilosophyPassives.modify_incoming(host, enemy, pig, 4), 6, "第 2 次重击祸：ceil(4×1.5)=6")
	assert_eq(pig.fortune_parity, 2)
	assert_eq(PhilosophyPassives.modify_incoming(host, enemy, pig, 4, true), 4, "DoT 不算重击")
	assert_eq(pig.fortune_parity, 2, "DoT 不推交替")
	assert_eq(PhilosophyPassives.modify_incoming(host, enemy, pig, 3), 3, "非重击（<阈值 4）不变")
	assert_eq(PhilosophyPassives.modify_incoming(host, enemy, pig, 0), 0, "raw 0 直接返回")
	assert_eq(PhilosophyPassives.modify_incoming(host, enemy, null, 5), 5, "target 为空直接返回")
	## 过犹不及：over_work 伤害 ×0.7（floor），over_hit 承伤 ×1.3（ceil）。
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
	assert_eq(PhilosophyPassives.modify_incoming(h2, a, w, 10), 7, "唯一最高输出 ×0.7")
	w.apply_status("over_hit", 2)
	assert_eq(PhilosophyPassives.modify_incoming(h2, a, w, 10), 10, "7 → ceil(7×1.3)=10")
	assert_eq(PhilosophyPassives.modify_incoming(h2, w, w, 10), 13, "自己打自己不吃 over_work，只吃 over_hit")


func test_note_karma_debt_on_beat_tick_settles_once_with_cap() -> void:
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
		]
	)
	var weasel := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	weasel.max_hp = 30
	weasel.hp = 30
	enemy.max_hp = 20
	enemy.hp = 20
	enemy.atk = 4
	var host := _host(battle)
	battle._beat = 1
	PhilosophyPassives.note_karma_debt(host, weasel, 6)
	battle._beat = 2
	PhilosophyPassives.note_karma_debt(host, weasel, 6)
	assert_eq(weasel.karma_debt, 12, "前 3 拍累计为债")
	battle._beat = 4
	PhilosophyPassives.note_karma_debt(host, weasel, 6)
	assert_eq(weasel.karma_debt, 12, "超出 window_beats 不再记债")
	PhilosophyPassives.on_beat_tick(host, 3)
	assert_false(weasel.karma_fired, "未到 settle_beat（4）不结算")
	PhilosophyPassives.on_beat_tick(host, 4)
	assert_true(weasel.karma_fired, "第 4 拍结算一次")
	assert_eq(weasel.karma_debt, 0, "结算后清零")
	assert_eq(enemy.hp, 10, "floor(12×1.2)=14 被 cap ceil(20×0.5)=10 截断")
	assert_eq(
		_count_event(battle.events(), "habit", "effect", "karma_debt"), 1, "发 karma_debt habit 事件"
	)
	PhilosophyPassives.on_beat_tick(host, 5)
	assert_eq(enemy.hp, 10, "不再二次结算")
	## 空债不计；未带 karma_debt 的单位不进入待结算表。
	var b2 := _battle([[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel"]])
	var h2 := _host(b2)
	var plain := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	PhilosophyPassives.note_karma_debt(h2, plain, 5)
	assert_eq(plain.karma_debt, 0, "无 karma_debt 技能不记债")
	PhilosophyPassives.on_beat_tick(h2, 4)
	assert_false(plain.karma_fired, "无技能单位不被结算")


func test_enlighten_trigger_and_resolve_end_front_true_damage() -> void:
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel"],
			[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "dolphin_grace"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "otter_towel"],
			[Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "otter_towel"],
		]
	)
	battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT).skill = _passive_skill()
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var dolphin := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var e_left := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var e_right := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	var e_back := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_RIGHT)
	dolphin.max_hp = 20
	dolphin.hp = 5
	ally.max_hp = 10
	ally.hp = 10
	for e in [e_left, e_right, e_back]:
		e.max_hp = 10
		e.hp = 10
		e.atk = 0
	var host := _host(battle)
	battle._deal_direct(e_left, ally, 99)
	assert_false(ally.is_alive(), "队友阵亡")
	assert_true(dolphin.has_status("enlighten"), "存活 ≤ 一半上阵 → 悟道")
	assert_eq(dolphin._status_beats("enlighten"), 2, "enlighten 2 拍")
	assert_eq(dolphin.hp, 20, "回满血")
	assert_true(dolphin.enlighten_used, "每场一次")
	assert_true(_has_event(battle.events(), "enlighten"))
	PhilosophyPassives.on_ally_faint_after(host, ally)
	assert_eq(_count_event(battle.events(), "enlighten"), 1, "二次扫描不重复触发")
	e_left._add_shield(2)
	e_right._add_shield(2)
	dolphin.hp = 10
	PhilosophyPassives.resolve_enlighten_end(host, dolphin)
	assert_eq(e_left.hp, 9, "敌方前排左 1 点真伤")
	assert_eq(e_right.hp, 9, "敌方前排右 1 点真伤")
	assert_eq(e_back.hp, 10, "后排不受影响")
	assert_eq(e_left._shield_value(), 2, "真伤无视护盾")
	assert_eq(dolphin.hp, 11, "结束时自回 1 血")


func test_roll_dodge_and_whiff_five_beat_cycle() -> void:
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "mole_blur"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
		]
	)
	var mole := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.atk = 0
	_host(battle)
	var expected := [false, true, false, true, false, false, true, false, true, false]
	for i in expected.size():
		assert_eq(PhilosophyPassives.roll_dodge(mole), bool(expected[i]), "第 %d 次闪避节律" % (i + 1))
	assert_eq(mole.dodge_counter, 10)
	for i in expected.size():
		assert_eq(PhilosophyPassives.roll_whiff(mole), bool(expected[i]), "第 %d 次打偏节律" % (i + 1))
	assert_eq(mole.whiff_counter, 10)
	assert_false(PhilosophyPassives.roll_dodge(null), "空目标不闪")
	assert_false(PhilosophyPassives.roll_whiff(null), "空角色不打偏")
	assert_false(PhilosophyPassives.roll_dodge(enemy), "无 blur_counter 技能不闪")
	assert_eq(enemy.dodge_counter, 0, "无技能不计数")


func test_attack_bonus_hoard_still_and_last_man() -> void:
	## 厚积薄发：攒满 actions 次行动后下一击 +bonus 并清零。
	var b1 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "squirrel_hoard"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
		]
	)
	var squirrel := b1.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var h1 := _host(b1)
	assert_eq(PhilosophyPassives.attack_bonus(h1, squirrel), 0, "未攒满无加伤")
	for _i in 4:
		PhilosophyPassives.on_own_action(h1, squirrel)
	assert_eq(squirrel.hoard_actions, 4, "第 4 次行动时攒满（actions+1）")
	assert_eq(PhilosophyPassives.attack_bonus(h1, squirrel), 2, "下一击 +2")
	assert_eq(squirrel.hoard_actions, 0, "触发后重新攒")
	assert_true(_has_habit(b1.events(), "hoard_charge"))
	## 以静制动：每跳 1 拍 +1 层（上限 cap=2），下次攻击按层加伤后清零。
	var b2 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "snail_wait"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
		]
	)
	var snail := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var h2 := _host(b2)
	for _i in 4:
		PhilosophyPassives.on_skip_tick(h2, snail)
	assert_eq(snail.still_skips, 2, "上限 cap=2")
	assert_eq(PhilosophyPassives.attack_bonus(h2, snail), 2, "2 层 ×1")
	assert_eq(snail.still_skips, 0, "攻击后清空")
	assert_true(_has_habit(b2.events(), "still_counter"))
	## 破罐破摔：hp ≤ 1/3 时普攻 +1；消耗池（塞翁失马）叠加。
	var b3 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "badger_grit"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
		]
	)
	var badger := b3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	badger.max_hp = 7
	badger.hp = 7
	var h3 := _host(b3)
	assert_eq(PhilosophyPassives.attack_bonus(h3, badger), 0, "满血无加伤")
	badger.hp = 2
	badger._add_attack_bonus(1)
	assert_eq(PhilosophyPassives.attack_bonus(h3, badger), 2, "残血 +1 与消耗池 +1 叠加")
	assert_eq(badger._attack_bonus_value(), 0, "消耗池已清零")
	assert_eq(PhilosophyPassives.attack_bonus(h3, null), 0, "空攻击者 0")


func test_note_attack_resolved_learned_helplessness_streak_cooldown_reset() -> void:
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
			[Battle.Side.ENEMY, Board.Slot.BACK_MIDDLE, "shiba_sigh"],
		]
	)
	var attacker := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	attacker.max_hp = 30
	attacker.hp = 30
	var host := _host(battle)
	PhilosophyPassives.note_attack_resolved(host, attacker, 1, false)
	PhilosophyPassives.note_attack_resolved(host, attacker, 2, false)
	assert_eq(host._helpless_streak[Battle.Side.PLAYER], 2, "连续 2 次未击杀")
	assert_false(attacker.has_status("hesitate"), "未满 3 次不犹豫")
	PhilosophyPassives.note_attack_resolved(host, attacker, 3, false)
	assert_true(attacker.has_status("hesitate"), "满 streak_needed=3 → 犹豫")
	assert_eq(attacker._status_beats("hesitate"), 1, "hesitate_beats=1")
	assert_eq(host._helpless_streak[Battle.Side.PLAYER], 0, "触发后计数清零")
	assert_true(_has_event(battle.events(), "status_applied", "source", "learned_helplessness"))
	assert_true(_has_habit(battle.events(), "learned_helplessness"))
	attacker.clear_status("hesitate")
	battle._beat = 4
	for beat in [4, 5, 6]:
		PhilosophyPassives.note_attack_resolved(host, attacker, beat, false)
	# 冷却：上次触发 beat=3，下一次到 beat 5 已满 2 拍冷却 → 触发。
	assert_true(attacker.has_status("hesitate"), "冷却满 2 拍后可再次触发")
	attacker.clear_status("hesitate")
	host._helpless_last_beat["%d:%d" % [attacker.side, attacker.slot]] = 10
	for _i in 3:
		PhilosophyPassives.note_attack_resolved(host, attacker, 11, false)
	assert_eq(host._helpless_streak[Battle.Side.PLAYER], 0, "冷却内仍清零计数")
	assert_false(attacker.has_status("hesitate"), "冷却内不重复施加犹豫")
	PhilosophyPassives.note_attack_resolved(host, attacker, 12, false)
	PhilosophyPassives.note_attack_resolved(host, attacker, 13, false)
	PhilosophyPassives.note_attack_resolved(host, attacker, 14, true)
	assert_eq(host._helpless_streak[Battle.Side.PLAYER], 0, "击杀重置该方计数")
	PhilosophyPassives.note_attack_resolved(host, attacker, 15, false)
	assert_eq(host._helpless_streak[Battle.Side.PLAYER], 1, "击杀后重新累计")
	PhilosophyPassives.note_attack_resolved(host, null, 16, false)
	assert_eq(host._helpless_streak[Battle.Side.PLAYER], 1, "空攻击者忽略")


func test_on_wuwei_lay_turn_and_buff_misstep_swing() -> void:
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
	PhilosophyPassives.on_wuwei_lay_turn(host, whale)
	assert_eq(ally._shield_value(), 1, "相邻友军 +ally_shield(1)")
	assert_eq(whale._shield_value(), 0, "1★ 无 self_shield 自身不加盾")
	assert_eq(whale._status_beats("wuwei_lay"), 1, "消耗 1 拍")
	PhilosophyPassives.on_wuwei_lay_turn(host, whale)
	assert_eq(ally._shield_value(), 2, "第 2 拍再 +1")
	assert_false(whale.has_status("wuwei_lay"), "2 拍后结束")
	assert_eq(whale._damage_reduce(), 0, "躺平减伤归零")
	assert_true(_has_event(battle.events(), "status_cleared", "status", "wuwei_lay"))
	PhilosophyPassives.on_wuwei_lay_turn(host, ally)
	assert_eq(ally._shield_value(), 2, "无 wuwei_lay 状态不触发")
	## 塞翁失马：己方阵亡 → 同阵营带 misstep_swing 的存活单位 +bonus 下次攻击。
	var b2 := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "pony_misstep"],
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus"],
		]
	)
	var pony := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var mate := b2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var h2 := _host(b2)
	assert_eq(pony._attack_bonus_value(), 0)
	PhilosophyPassives.buff_misstep_swing(h2, mate)
	assert_eq(pony._attack_bonus_value(), 1, "己方阵亡 +1")
	assert_eq(mate._attack_bonus_value(), 0, "无 misstep_swing 的友军不加")
	PhilosophyPassives.buff_misstep_swing(h2, mate)
	assert_eq(pony._attack_bonus_value(), 2, "可叠加")
	assert_true(_has_habit(b2.events(), "misstep_swing"))


func test_runtime_thin_delegates_and_source_contract() -> void:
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
		assert_true(host.has_method(kept), "PhilosophyRuntime.%s 保留薄委托" % kept)
	var runtime_src := FileAccess.get_file_as_string("res://sim/philosophy_runtime.gd")
	assert_ne(runtime_src, "", "读到 sim/philosophy_runtime.gd 源码")
	var runtime_lines := runtime_src.strip_edges().split("\n").size()
	assert_true(runtime_lines <= 280, "philosophy_runtime.gd ≤280 行（实际 %d）" % runtime_lines)
	for delegate in [
		"PhilosophyPassives.on_own_action(self, actor)",
		"PhilosophyPassives.on_skip_tick(self, actor)",
		"return PhilosophyPassives.attack_bonus(self, attacker)",
		"PhilosophyPassives.note_attack_resolved(self, attacker, beat, killed)",
		"PhilosophyPassives.on_wuwei_lay_turn(self, actor)",
		"return PhilosophyPassives.modify_incoming(self, attacker, target, raw, is_dot)",
		"PhilosophyPassives.account_damage(self, attacker, target, raw_incoming, no_ledger)",
		"PhilosophyPassives.on_beat_tick(self, beat)",
		"PhilosophyPassives.note_karma_debt(self, target, raw_incoming)",
		"PhilosophyPassives.on_ally_faint_after(self, fainted)",
		"PhilosophyPassives.resolve_enlighten_end(self, unit)",
		"return PhilosophyPassives.roll_dodge(target)",
		"return PhilosophyPassives.roll_whiff(actor)",
		"PhilosophyPassives.emit_bonus_habit(self, unit, effect_type, amount)",
	]:
		assert_true(runtime_src.contains(delegate), "runtime 应委托：%s" % delegate)
	for gone in [
		"actor.hoard_actions += 1",
		"target.karma_debt += raw_incoming",
		"target.fortune_parity += 1",
		'attacker.apply_status("hesitate", hesitate)',
		"var pending: Array = []",
		"func cycle_has",
		"func fortune_modify",
	]:
		assert_false(runtime_src.contains(gone), "迁出实现不应留在 runtime：%s" % gone)
	var helper_src := FileAccess.get_file_as_string("res://sim/philosophy_passives.gd")
	assert_true(helper_src.contains("class_name PhilosophyPassives"))
	for fn in [
		"static func on_own_action(",
		"static func on_skip_tick(",
		"static func attack_bonus(host",
		"static func note_attack_resolved(host",
		"static func on_wuwei_lay_turn(host",
		"static func modify_incoming(",
		"static func account_damage(",
		"static func on_beat_tick(host",
		"static func note_karma_debt(host",
		"static func on_ally_faint_after(host",
		"static func resolve_enlighten_end(host",
		"static func roll_dodge(",
		"static func roll_whiff(",
		"static func fortune_modify(host",
		"static func settle_karma(host",
		"static func trigger_enlighten(host",
		"static func find_aura_unit(host",
		"static func buff_misstep_swing(host",
		"static func emit_bonus_habit(host",
	]:
		assert_true(helper_src.contains(fn), "PhilosophyPassives.%s 为迁出实现" % fn)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(
			code.contains("PhilosophyRuntime"), "helper 代码不反向引用 PhilosophyRuntime：%s" % code
		)
