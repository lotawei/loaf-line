extends GutTest

## sim/philosophy_effects.gd（从 sim/philosophy_runtime.gd 迁出的处世哲学主动效果 handler 块）直测 +
## philosophy_runtime 薄委托契约：blend_in（平均 atk / 已存在不刷新 / 3★ bonus_shield）/
## lay_flat（躺平 + 3★ self_shield）/ curse_envy（3★ hesitate_ticks / 不刷新 / 选饰品持有者）/
## sacrifice_shield（抽血护盾与无友军回退）/ head_in_sand（两拍循环 + 3★ bury_shield）/
## extra_step（伤害 + 犹豫）。规则与原实现逐字一致，不改 view/data。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _passive_skill() -> Dictionary:
	return {"id": "", "name": "测试被动", "trigger": "passive", "effects": []}


func _battle(entries: Array) -> Battle:
	var battle := Battle.new(_catalog())
	for e in entries:
		battle.place_with_skill(int(e[0]), int(e[1]), str(e[2]), -1, _passive_skill())
	return battle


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


func _blend_battle() -> Array:
	## 我方水豚 2 攻 + 树懒 4 攻、敌方 4 攻 → 平均 floor((2+4+4)/3)=3。
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift"],
			[Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "sloth_mochi"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "tanuki_teahouse"],
		]
	)
	battle.start()
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT]:
		var unit := battle.get_combatant(Battle.Side.PLAYER, slot)
		unit.max_hp = 40
		unit.hp = 40
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 40
	enemy.hp = 40
	return [
		battle,
		battle._skills._philosophy,
		battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT),
		enemy,
	]


func test_effect_blend_averages_atk_and_does_not_refresh() -> void:
	var ctx := _blend_battle()
	var battle: Battle = ctx[0]
	var host: RefCounted = ctx[1]
	var capy: Combatant = ctx[2]
	var effect := {"type": "blend_in", "beats": 2, "solo_shield": 1}
	PhilosophyEffects.effect_blend(host, capy, effect)
	assert_eq(capy.atk, 3, "全场存活 atk 平均 floor((2+4+4)/3)=3")
	assert_true(capy.has_status("blend"), "进入 blend")
	assert_eq(capy._status_beats("blend"), 2, "blend 2 拍")
	assert_eq(capy._blend_orig_atk, 2, "记下原 atk")
	assert_true(capy.is_untargetable(), "blend 期间不可被单体选中")
	assert_eq(_count_event(battle.events(), "blend"), 1, "发 1 次 blend 事件")
	# as_action 每回合都可重施：已处于 blend 时不刷新拍数、不重发事件、不重记原 atk
	capy._statuses["blend"] = 1
	PhilosophyEffects.effect_blend(host, capy, effect)
	assert_eq(capy._status_beats("blend"), 1, "已存在不刷新拍数")
	assert_eq(_count_event(battle.events(), "blend"), 1, "不重发 blend 事件")
	assert_eq(capy._blend_orig_atk, 2, "原 atk 不被覆盖")
	# 仅 1 只存活：不改 atk，改为自己 +solo_shield 护盾
	var solo := _battle([[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift"]])
	solo.start()
	var lone := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	PhilosophyEffects.effect_blend(solo._skills._philosophy, lone, effect)
	assert_eq(lone.atk, 2, "仅 1 只存活不改 atk")
	assert_eq(lone._shield_value(), 1, "改为自己 +1 护盾")
	assert_false(lone.has_status("blend"), "不进 blend")
	assert_true(
		_has_event(solo.events(), "shield_gain", "source", "blend_in_solo"), "source=blend_in_solo"
	)


func test_effect_blend_star3_bonus_shield_once() -> void:
	var ctx := _blend_battle()
	var battle: Battle = ctx[0]
	var host: RefCounted = ctx[1]
	var capy: Combatant = ctx[2]
	var plain := {"type": "blend_in", "beats": 2, "solo_shield": 1}
	PhilosophyEffects.effect_blend(host, capy, plain)
	assert_eq(capy._shield_value(), 0, "1★ 无 bonus_shield 不加盾")
	var ctx2 := _blend_battle()
	var battle2: Battle = ctx2[0]
	var host2: RefCounted = ctx2[1]
	var capy2: Combatant = ctx2[2]
	var star3 := {"type": "blend_in", "beats": 3, "solo_shield": 1, "bonus_shield": 1}
	PhilosophyEffects.effect_blend(host2, capy2, star3)
	assert_eq(capy2._shield_value(), 1, "3★ 平均值落地后 +1 护盾")
	assert_eq(capy2._status_beats("blend"), 3, "3★ blend 3 拍")
	assert_eq(
		_count_event(battle2.events(), "shield_gain", "source", "blend_in"), 1, "发 1 次 shield_gain"
	)
	# 重施早退：不再加第二次护盾
	PhilosophyEffects.effect_blend(host2, capy2, star3)
	assert_eq(capy2._shield_value(), 1, "重施不叠盾")
	assert_eq(_count_event(battle2.events(), "blend"), 1, "重施不重发 blend 事件")


func _skill_with(effects: Array) -> Dictionary:
	return {"id": "", "name": "测试主动", "trigger": "passive", "effects": effects}


func _lay_battle(effects: Array) -> Array:
	## 鲸鱼带指定 lay_flat 效果（on_wuwei_lay_turn 从技能表读 ally_shield / self_shield）。
	var battle := Battle.new(_catalog())
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "whale_float", -1, _skill_with(effects)
	)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", -1, _passive_skill()
	)
	battle.start()
	var whale := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	for unit in [whale, ally]:
		unit.max_hp = 40
		unit.hp = 40
	battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT).max_hp = 40
	return [battle, battle._skills._philosophy, whale, ally]


func test_effect_lay_flat_star3_self_shield_each_skip_tick() -> void:
	var star3_eff := {
		"type": "lay_flat", "beats": 2, "damage_reduce": 1, "ally_shield": 2, "self_shield": 1
	}
	var ctx := _lay_battle([star3_eff])
	var host: RefCounted = ctx[1]
	var whale: Combatant = ctx[2]
	var ally: Combatant = ctx[3]
	PhilosophyEffects.effect_lay_flat(host, whale, star3_eff)
	assert_true(whale.has_status("wuwei_lay"), "进入 wuwei_lay")
	assert_eq(whale._status_beats("wuwei_lay"), 2, "躺平 2 拍")
	assert_eq(whale._damage_reduce(), 1, "躺平期间减伤 +1")
	host.on_wuwei_lay_turn(whale)
	assert_eq(ally._shield_value(), 2, "3★ ally_shield=2：相邻友军 +2")
	assert_eq(whale._shield_value(), 1, "3★ self_shield=1：自己躺平每拍也 +1")
	assert_eq(whale._status_beats("wuwei_lay"), 1, "消耗 1 拍")
	host.on_wuwei_lay_turn(whale)
	assert_eq(ally._shield_value(), 4, "第 2 拍再 +2")
	assert_eq(whale._shield_value(), 2, "第 2 拍自己再 +1")
	assert_false(whale.has_status("wuwei_lay"), "2 拍后状态结束")
	assert_eq(whale._damage_reduce(), 0, "减伤归零")
	# 1★（无 self_shield）：自己不加盾，友军 +1
	var plain_eff := {"type": "lay_flat", "beats": 2, "damage_reduce": 1, "ally_shield": 1}
	var ctx1 := _lay_battle([plain_eff])
	var p_host: RefCounted = ctx1[1]
	var p_whale: Combatant = ctx1[2]
	var p_ally: Combatant = ctx1[3]
	PhilosophyEffects.effect_lay_flat(p_host, p_whale, plain_eff)
	p_host.on_wuwei_lay_turn(p_whale)
	assert_eq(p_ally._shield_value(), 1, "1★ 相邻友军 +1")
	assert_eq(p_whale._shield_value(), 0, "1★ 自己不加盾")


func test_effect_curse_star3_hesitate_ticks_and_no_refresh() -> void:
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "fox_envy"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
			[Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "sparrow_chorus"],
		]
	)
	var host: RefCounted = battle._skills._philosophy
	var fox := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var holder := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var plain := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	fox.atk = 0
	fox.max_hp = 60
	fox.hp = 60
	holder.max_hp = 50
	holder.hp = 50
	plain.max_hp = 50
	plain.hp = 50
	holder.set_item_id("bow")
	plain.atk = 9  # 不带饰品但 atk 更高：仍优先选饰品持有者
	battle.start()
	var star3 := {
		"type": "curse_envy",
		"beats": 4,
		"dot_pct_item": 0.06,
		"dot_pct_plain": 0.04,
		"hesitate_on_tick": 2,
		"hesitate_ticks": [2, 4],
		"hesitate_beats": 1,
	}
	var target: Combatant = PhilosophyEffects.effect_curse(host, fox, star3)
	assert_eq(target, holder, "优先选带饰品的敌人（即使 atk 更低）")
	assert_true(holder.has_status("envy_curse"), "目标进入 envy_curse")
	assert_eq(holder._status_beats("envy_curse"), 4, "3★ 4 拍")
	assert_eq(holder._envy_beats, 4)
	assert_almost_eq(holder._envy_pct, 0.06, 0.0001, "带饰品每拍 6%")
	assert_eq(holder._envy_hesitate_ticks, [2, 4], "3★ hesitate_ticks 落目标")
	assert_eq(holder._envy_hesitate_beats, 1)
	assert_false(plain.has_status("envy_curse"), "另一只不被诅咒")
	# 「已存在不刷新」：重施不改拍数与 tick 表
	PhilosophyEffects.effect_curse(
		host, fox, {"type": "curse_envy", "beats": 2, "hesitate_ticks": []}
	)
	assert_eq(holder._status_beats("envy_curse"), 4, "重施不刷新拍数")
	assert_eq(holder._envy_hesitate_ticks, [2, 4], "重施不刷 tick 表")
	assert_eq(
		_count_event(battle.events(), "status_applied", "status", "envy_curse"),
		1,
		"只发 1 次 status_applied(envy_curse)"
	)
	# 选目标 helper：去掉饰品后降级 atk 最高
	var pick := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "fox_envy"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
			[Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "sparrow_chorus"],
		]
	)
	pick.start()
	var p_fox := pick.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var p_front := pick.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var p_back := pick.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	p_front.atk = 1
	p_back.atk = 5
	assert_eq(
		PhilosophyEffects.select_curse_target(pick._skills._philosophy, p_fox),
		p_back,
		"无饰品 → 降级 atk 最高"
	)


func test_effect_sacrifice_shield_takes_and_fallback() -> void:
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snakehead_guard"],
			[Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek"],
			[Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton"],
		]
	)
	battle.start()
	var host: RefCounted = battle._skills._philosophy
	var snake := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var ally := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	ally.max_hp = 10
	ally.hp = 10
	var effect := {"type": "sacrifice_shield", "pct": 0.3, "bonus_shield": 1, "fallback_shield": 1}
	assert_eq(PhilosophyEffects.effect_sacrifice(host, snake, effect), snake, "返回 actor")
	assert_eq(ally.hp, 7, "抽最近友军 30%：floor(10*0.3)=3")
	assert_eq(snake._shield_value(), 4, "护盾 = 抽取 3 + bonus 1")
	assert_true(_has_event(battle.events(), "hp_shift", "source", "sacrifice_shield"), "发 hp_shift")
	assert_true(
		_has_event(battle.events(), "shield_gain", "source", "sacrifice_shield"), "发 shield_gain"
	)
	assert_eq(_has_event(battle.events(), "hit"), false, "抽血不走伤害管线（无 hit 事件）")
	# 3★：pct 0.35 / bonus 2
	var star3_battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snakehead_guard"],
			[Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek"],
			[Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton"],
		]
	)
	star3_battle.start()
	var s3_snake := star3_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var s3_ally := star3_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	s3_ally.max_hp = 20
	s3_ally.hp = 20
	PhilosophyEffects.effect_sacrifice(
		star3_battle._skills._philosophy,
		s3_snake,
		{"type": "sacrifice_shield", "pct": 0.35, "bonus_shield": 2, "fallback_shield": 1}
	)
	assert_eq(s3_ally.hp, 13, "3★ 抽 floor(20*0.35)=7")
	assert_eq(s3_snake._shield_value(), 9, "3★ 护盾 = 7 + 2")
	# 友军残血（≤1）→ 回退 +fallback_shield，友军不被抽死
	ally.hp = 1
	PhilosophyEffects.effect_sacrifice(host, snake, effect)
	assert_eq(ally.hp, 1, "友军至少留 1 血")
	assert_eq(snake._shield_value(), 5, "回退 +1 护盾")
	assert_true(
		_has_event(battle.events(), "shield_gain", "source", "sacrifice_shield_fallback"),
		"source=sacrifice_shield_fallback"
	)
	# 无友军 → 同样回退
	var solo := _battle([[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snakehead_guard"]])
	solo.start()
	var lone := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	PhilosophyEffects.effect_sacrifice(solo._skills._philosophy, lone, effect)
	assert_eq(lone._shield_value(), 1, "无友军给自己 +1 护盾")


func test_effect_head_in_sand_cycle_and_extra_step_hesitate() -> void:
	var battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "ostrich_cover"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
		]
	)
	battle.start()
	var host: RefCounted = battle._skills._philosophy
	var ostrich := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.max_hp = 50
	enemy.hp = 50
	enemy.atk = 0
	var bury := {"type": "head_in_sand", "beats": 1, "bonus_damage": 2, "bury_shield": 1}
	assert_eq(PhilosophyEffects.effect_head_in_sand(host, ostrich, bury), ostrich, "埋头拍返回 actor")
	assert_true(ostrich.has_status("bury_head"), "第 1 拍埋头")
	assert_eq(ostrich._status_beats("bury_head"), 1)
	assert_true(ostrich.is_untargetable(), "埋头期间不可被单体选中")
	assert_eq(ostrich._shield_value(), 1, "3★ bury_shield 埋头 +1 护盾")
	assert_eq(enemy.hp, 50, "埋头拍不造成伤害")
	# 第 2 拍：解除埋头并攻击对面前排 atk + bonus_damage
	var atk_before := ostrich.atk
	assert_eq(PhilosophyEffects.effect_head_in_sand(host, ostrich, bury), enemy, "出手拍返回目标")
	assert_false(ostrich.has_status("bury_head"), "第 2 拍解除埋头")
	assert_eq(enemy.hp, 50 - (atk_before + 2), "对面前排吃 atk+2")
	assert_true(_has_habit(battle.events(), "head_in_sand"), "发 head_in_sand habit 事件")
	# 第 3 拍再次埋头（不攻击）
	PhilosophyEffects.effect_head_in_sand(host, ostrich, bury)
	assert_true(ostrich.has_status("bury_head"), "循环再次埋头")
	assert_eq(enemy.hp, 50 - (atk_before + 2), "再次埋头不造成伤害")
	# 无目标：解除后不出伤也不崩
	var solo := _battle([[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "ostrich_cover"]])
	solo.start()
	var lone := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	PhilosophyEffects.effect_head_in_sand(solo._skills._philosophy, lone, bury)
	assert_true(lone.has_status("bury_head"), "无目标也先埋头")
	assert_eq(
		PhilosophyEffects.effect_head_in_sand(solo._skills._philosophy, lone, bury),
		lone,
		"无目标解除埋头返回 actor"
	)
	assert_false(lone.has_status("bury_head"))
	# extra_step：打对面前排 atk + bonus_damage，自己下一拍犹豫
	var snake_battle := _battle(
		[
			[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snake_extra"],
			[Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"],
		]
	)
	snake_battle.start()
	var s_host: RefCounted = snake_battle._skills._philosophy
	var snake := snake_battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var s_enemy := snake_battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	s_enemy.max_hp = 100
	s_enemy.hp = 100
	s_enemy.atk = 0
	var snake_atk := snake.atk
	assert_eq(
		PhilosophyEffects.effect_extra_step(
			s_host, snake, {"type": "extra_step", "bonus_damage": 1, "hesitate_beats": 1}
		),
		s_enemy,
		"返回攻击目标"
	)
	assert_eq(s_enemy.hp, 100 - (snake_atk + 1), "打 atk + 1")
	assert_true(snake.has_status("hesitate"), "自己下一拍犹豫")
	assert_eq(snake._status_beats("hesitate"), 1)
	assert_true(
		_has_event(snake_battle.events(), "status_applied", "source", "extra_step"),
		"发 status_applied(source=extra_step)"
	)
	# 无目标时不空挂犹豫
	var empty := _battle([[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snake_extra"]])
	empty.start()
	var e_snake := empty.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(
		PhilosophyEffects.effect_extra_step(
			empty._skills._philosophy,
			e_snake,
			{"type": "extra_step", "bonus_damage": 1, "hesitate_beats": 1}
		),
		e_snake,
		"无目标返回 actor"
	)
	assert_false(e_snake.has_status("hesitate"), "无目标不空挂犹豫")


func test_runtime_thin_delegates_and_source_contract() -> void:
	var battle := _battle([[Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift"]])
	var host: RefCounted = battle._skills._philosophy
	for kept in [
		"_effect_blend",
		"_effect_lay_flat",
		"_effect_curse",
		"_select_curse_target",
		"_effect_sacrifice",
		"_fallback_shield",
		"_nearest_ally",
		"_effect_head_in_sand",
		"_effect_extra_step",
		"_select_front_or_attack",
	]:
		assert_true(host.has_method(kept), "PhilosophyRuntime.%s 保留薄委托" % kept)
	var runtime_src := FileAccess.get_file_as_string("res://sim/philosophy_runtime.gd")
	assert_ne(runtime_src, "", "读到 sim/philosophy_runtime.gd 源码")
	var runtime_lines := runtime_src.strip_edges().split("\n").size()
	assert_true(runtime_lines <= 680, "philosophy_runtime.gd ≤680 行（实际 %d）" % runtime_lines)
	for delegate in [
		"PhilosophyEffects.effect_blend(self, actor, effect)",
		"PhilosophyEffects.effect_lay_flat(self, actor, effect)",
		"return PhilosophyEffects.effect_curse(self, actor, effect)",
		"return PhilosophyEffects.select_curse_target(self, actor)",
		"return PhilosophyEffects.effect_sacrifice(self, actor, effect)",
		"PhilosophyEffects.fallback_shield(self, actor, fallback)",
		"return PhilosophyEffects.nearest_ally(self, actor)",
		"return PhilosophyEffects.effect_head_in_sand(self, actor, effect)",
		"return PhilosophyEffects.effect_extra_step(self, actor, effect)",
		"return PhilosophyEffects.select_front_or_attack(self, actor)",
	]:
		assert_true(runtime_src.contains(delegate), "runtime 应委托：%s" % delegate)
	for gone in [
		"actor._blend_orig_atk = before",
		"target._envy_hesitate_ticks.append(int(tick))",
		'"amount": -take',
		"var bury_shield := int(effect.get(",
		"func select_curse_target",
	]:
		assert_false(runtime_src.contains(gone), "迁出实现不应留在 runtime：%s" % gone)
	var helper_src := FileAccess.get_file_as_string("res://sim/philosophy_effects.gd")
	assert_true(helper_src.contains("class_name PhilosophyEffects"))
	for fn in [
		"static func effect_blend(host",
		"static func effect_lay_flat(host",
		"static func effect_curse(host",
		"static func select_curse_target(host",
		"static func effect_sacrifice(host",
		"static func fallback_shield(host",
		"static func nearest_ally(host",
		"static func effect_head_in_sand(host",
		"static func effect_extra_step(host",
		"static func select_front_or_attack(host",
	]:
		assert_true(helper_src.contains(fn), "PhilosophyEffects.%s 为迁出实现" % fn)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(
			code.contains("PhilosophyRuntime"), "helper 代码不反向引用 PhilosophyRuntime：%s" % code
		)
