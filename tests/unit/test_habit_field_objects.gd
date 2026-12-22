extends GutTest

## sim/habit_field_objects.gd（从 sim/habit_runtime.gd 迁出的习性系场上物：水洼 / 毛团 / token）直测 +
## habit_runtime 薄委托 / 字段契约。规则与原实现一致：不新开 public 入口、事件字段逐字不变、不碰 RNG。

const FIELD_OBJECTS_SCRIPT := preload("res://sim/habit_field_objects.gd")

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
	## 挂在战斗真实棋子上的独立 HabitRuntime：事件与伤害回调进本测数组（不干扰 Battle 自身状态）。
	_events = []
	_deals = []
	var habits := HabitRuntime.new()
	habits.setup(
		_catalog(),
		battle._lines,
		func(ev): _events.append(ev),
		func(_att, tgt, dmg): _deals.append({"target": tgt, "dmg": dmg})
	)
	habits.recompute()
	return habits


func _count(events: Array, type_name: String, effect: String = "") -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		if effect != "" and str(ev.get("effect", "")) != effect:
			continue
		n += 1
	return n


func _last(events: Array, type_name: String, effect: String = "") -> Dictionary:
	for i in range(events.size() - 1, -1, -1):
		var ev: Dictionary = events[i]
		if str(ev.get("type", "")) != type_name:
			continue
		if effect != "" and str(ev.get("effect", "")) != effect:
			continue
		return ev
	return {}


func test_register_puddle_records_cell_emits_and_wets_occupant_on_soggy_tier() -> void:
	## 湿漉漉 2 档：登记水洼（同格去重）、发 puddle 事件、同格占位单位湿 2 拍。
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.BACK_LEFT, "frog_raincoat"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_true(habits.active_tier(Battle.Side.PLAYER, "soggy") >= 2, "两只不同 soggy 单位 → 2 档")
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	habits.register_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 1, 2)
	assert_true(habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT))
	assert_false(habits._cell_has_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT))
	assert_eq(habits._puddles.size(), 1, "同格只记一次")
	var ev := _last(_events, "puddle")
	assert_eq(int(ev.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(ev.get("slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(int(ev.get("source_side", -9)), 1)
	assert_eq(int(ev.get("source_slot", -9)), 2)
	assert_true(otter.has_status("wet"), "占位单位被溅湿")
	assert_eq(otter._status_beats("wet"), 2)
	# 再登记同格：不重复记，但事件照发（原实现行为）
	habits.register_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(habits._puddles.size(), 1)
	assert_eq(_count(_events, "puddle"), 2)
	assert_eq(int(_last(_events, "puddle").get("source_side", -9)), -1)
	# 无 soggy 2 档协同 → 只登记不溅湿
	var solo := _battle([[Board.Slot.FRONT_LEFT, "otter_towel"]], [])
	var solo_habits := _runtime(solo)
	solo_habits.register_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_false(solo_habits._any_soggy_synergy())
	var solo_otter := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_false(solo_otter.has_status("wet"), "无协同不溅湿")


func test_apply_slip_consumes_raincoat_else_drowsy_wet_with_events() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "frog_raincoat"]],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	# 雨衣挡一次：清雨衣、不落犯困/湿
	otter.apply_status("raincoat", 2)
	habits._apply_slip(otter, otter)
	assert_false(otter.has_status("raincoat"))
	assert_false(otter.has_status("drowsy"))
	assert_false(otter.has_status("wet"))
	var cleared := _last(_events, "status_cleared")
	assert_eq(str(cleared.get("status", "")), "raincoat")
	assert_eq(int(cleared.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(_count(_events, "slip"), 0, "雨衣挡下不发 slip")
	# 第二次滑倒：犯困 1 拍 + 湿 2 拍 + slip / puddle_slip 事件（cell 是踩到的格子）
	habits._apply_slip(otter, hamster)
	assert_true(otter.has_status("drowsy"))
	assert_true(otter.has_status("wet"))
	assert_eq(otter._status_beats("drowsy"), 1)
	assert_eq(otter._status_beats("wet"), 2)
	var slip := _last(_events, "slip")
	assert_eq(int(slip.get("cell_side", -1)), Battle.Side.ENEMY, "cell 取 at_cell_of")
	assert_eq(int(slip.get("cell_slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(_count(_events, "habit", "puddle_slip"), 1)
	# null who 安全早退
	var before := _events.size()
	habits._apply_slip(null, otter)
	assert_eq(_events.size(), before, "null 不发事件")


func test_leave_puddle_try_slip_on_actor_and_slip_attacker_delegate() -> void:
	var battle := _battle(
		[
			[Board.Slot.FRONT_LEFT, "otter_towel"],
			[Board.Slot.BACK_LEFT, "frog_raincoat"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var frog := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	# 没水洼不滑
	habits._try_puddle_slip_on_actor(otter)
	assert_false(otter.has_status("drowsy"))
	# 离水洼（_leave_puddle 带 source 坐标）→ 站上去会滑倒
	habits._leave_puddle(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, otter)
	var puddle := _last(_events, "puddle")
	assert_eq(int(puddle.get("source_side", -9)), Battle.Side.PLAYER)
	assert_eq(int(puddle.get("source_slot", -9)), Board.Slot.FRONT_LEFT)
	habits._try_puddle_slip_on_actor(otter)
	assert_true(otter.has_status("drowsy") and otter.has_status("wet"))
	# 水洼在别格：actor 站别格不滑
	habits._try_puddle_slip_on_actor(frog)
	assert_false(frog.has_status("drowsy"), "水洼不在 frog 脚下")
	# _slip_attacker：attacker 非空才滑；null 安全
	habits._slip_attacker(hamster, otter)
	assert_true(hamster.has_status("drowsy") and hamster.has_status("wet"))
	var cleared := _last(_events, "slip")
	assert_eq(int(cleared.get("cell_slot", -1)), Board.Slot.FRONT_LEFT)
	var before := _events.size()
	habits._slip_attacker(null, otter)
	assert_eq(_events.size(), before)


func test_drop_fur_caps_per_side_and_emits_drop_events() -> void:
	var battle := _battle(
		[[Board.Slot.BACK_RIGHT, "snore_cotton"], [Board.Slot.FRONT_RIGHT, "corgi_wiggle"]],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	for i in 5:
		habits._drop_fur(corgi)
	var mine := 0
	for ball in habits._fur_balls:
		if int(ball["side"]) == Battle.Side.PLAYER:
			mine += 1
	assert_eq(mine, HabitRuntime.MAX_FUR_BALLS, "每侧最多 4 团")
	assert_eq(mine, HabitFieldObjects.MAX_FUR_BALLS, "常量别名同源")
	assert_eq(HabitRuntime.FUR_BLOCK_CAP, HabitFieldObjects.FUR_BLOCK_CAP)
	assert_eq(_count(_events, "fur_drop"), HabitRuntime.MAX_FUR_BALLS, "封顶后不再发 fur_drop")
	var ev := _last(_events, "fur_drop")
	assert_eq(int(ev.get("slot", -1)), Board.Slot.FRONT_RIGHT)
	assert_eq(str(ev.get("unit_id", "")), "corgi_wiggle")
	assert_eq(_count(_events, "habit", "drop_fur_on_hit"), HabitRuntime.MAX_FUR_BALLS)
	# 敌方侧额度独立
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	habits._drop_fur(hamster)
	assert_eq(habits._fur_balls.size(), HabitRuntime.MAX_FUR_BALLS + 1)


func test_try_fur_block_consumes_adjacent_ball_caps_amount_and_keeps_non_adjacent() -> void:
	## 毛茸茸 2 档 drop_fur_on_hit.blocks = 1；无该效果时回退 FUR_BLOCK_CAP（2）。
	var battle := _battle(
		[
			[Board.Slot.BACK_RIGHT, "snore_cotton"],
			[Board.Slot.FRONT_RIGHT, "corgi_wiggle"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	var snore := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	# 无毛团：原样返回
	assert_eq(habits._try_fur_block(corgi, 5), 5)
	# 邻格毛团挡 1 点（fluffy 2 档 blocks = 1），毛团消耗、发 fur_block / habit 事件
	habits._drop_fur(snore)
	assert_eq(habits._try_fur_block(corgi, 5), 4)
	assert_true(habits._fur_balls.is_empty(), "毛团挡一次即消耗")
	var ev := _last(_events, "fur_block")
	assert_eq(int(ev.get("from_slot", -1)), Board.Slot.BACK_RIGHT)
	assert_eq(int(ev.get("amount", -1)), 1)
	assert_eq(_count(_events, "habit", "drop_fur_on_hit"), 1 + 1, "掉落 + 挡伤各一次")
	var blocked := _last(_events, "habit", "drop_fur_on_hit")
	assert_true(bool(blocked.get("blocked", false)))
	# 伤害 ≤ 挡量：吸成 0
	habits._drop_fur(snore)
	assert_eq(habits._try_fur_block(corgi, 1), 0)
	# 非相邻格：毛团保留、伤害原样
	habits._drop_fur(snore)
	var battle2 := _battle(
		[
			[Board.Slot.BACK_RIGHT, "snore_cotton"],
			[Board.Slot.FRONT_LEFT, "otter_towel"],
		],
		[]
	)
	var habits2 := _runtime(battle2)
	var snore2 := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var otter := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	habits2._drop_fur(snore2)
	assert_false(habits2.adjacent_slots(Board.Slot.BACK_RIGHT).has(Board.Slot.FRONT_LEFT))
	assert_eq(habits2._try_fur_block(otter, 4), 4, "不相邻不挡")
	assert_eq(habits2._fur_balls.size(), 1, "不相邻不消耗毛团")
	# 无 fluffy 2 档效果 → 回退 FUR_BLOCK_CAP = 2
	var battle3 := _battle(
		[
			[Board.Slot.BACK_MIDDLE, "snore_cotton"],
			[Board.Slot.FRONT_LEFT, "otter_towel"],
		],
		[]
	)
	var habits3 := _runtime(battle3)
	var snore3 := battle3.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	var otter3 := battle3.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	habits3._drop_fur(snore3)
	assert_eq(habits3.active_tier(Battle.Side.PLAYER, "fluffy"), 0)
	assert_eq(habits3._try_fur_block(otter3, 5), 3, "回退上限 2")
	assert_eq(int(_last(_events, "fur_block").get("amount", -1)), 2)


func test_wool_wall_share_splits_half_over_fluffy_neighbors_and_emits() -> void:
	## 毛茸茸 4 档毛墙分摊：一半伤害均摊给相邻毛茸茸（余数给第一个），自己留剩下一半。
	var battle := _battle(
		[
			[Board.Slot.FRONT_RIGHT, "corgi_wiggle"],
			[Board.Slot.BACK_RIGHT, "snore_cotton"],
			[Board.Slot.BACK_MIDDLE, "sheep_cloud"],
			[Board.Slot.FRONT_LEFT, "hedgehog_yarn"],
		],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var habits := _runtime(battle)
	assert_true(habits.active_tier(Battle.Side.PLAYER, "fluffy") >= 4, "4 只不同 fluffy → 4 档")
	assert_true(habits.has_effect(Battle.Side.PLAYER, "wool_wall_share"))
	var target := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	# 相邻毛茸茸 3 只（FRONT_LEFT / BACK_RIGHT / BACK_MIDDLE）：share=2，each=0，余 2 → 第一只吃 2
	var remain := habits._wool_wall_share(target, 5, attacker)
	assert_eq(remain, 3, "自己留 3")
	assert_eq(_deals.size(), 1, "只发给有余数的第一只")
	assert_eq(int(_deals[0]["dmg"]), 2)
	assert_eq(_deals[0]["target"], battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT))
	var apply_ev := _last(_events, "habit", "wool_wall_share_apply")
	assert_eq(int(apply_ev.get("to_slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(int(apply_ev.get("amount", -1)), 2)
	var sum_ev := _last(_events, "habit", "wool_wall_share")
	assert_eq(int(sum_ev.get("shared", -1)), 2)
	assert_eq(int(sum_ev.get("remain", -1)), 3)
	# 没有相邻毛茸茸 → 不分摊、原样返回、不发事件
	var solo := _battle([[Board.Slot.FRONT_LEFT, "corgi_wiggle"]], [])
	var solo_habits := _runtime(solo)
	var solo_target := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(solo_habits._wool_wall_share(solo_target, 5, null), 5)
	assert_eq(_events.size(), 0)


func test_tokens_register_has_grow_max_consume_via_delegates() -> void:
	var battle := _battle([[Board.Slot.FRONT_LEFT, "otter_towel"]], [])
	var habits := _runtime(battle)
	habits._register_token("yarn", Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 1)
	assert_true(habits._has_token("yarn"))
	assert_true(habits._has_token("yarn", Battle.Side.PLAYER))
	assert_true(habits._has_token("yarn", Battle.Side.PLAYER, Board.Slot.FRONT_LEFT))
	assert_false(habits._has_token("yarn", Battle.Side.ENEMY), "侧过滤")
	assert_false(habits._has_token("yarn", Battle.Side.PLAYER, Board.Slot.BACK_LEFT), "格过滤")
	assert_false(habits._has_token("crumbs"))
	var reg := _last(_events, "yarn")
	assert_eq(int(reg.get("side", -1)), Battle.Side.PLAYER)
	assert_eq(int(reg.get("slot", -1)), Board.Slot.FRONT_LEFT)
	assert_eq(int(reg.get("size", -1)), 1)
	assert_eq(habits._token_max_size("yarn"), 1)
	assert_eq(habits._token_max_size("crumbs"), 0, "无该 token → 0")
	# 长大：size 递增并发 grown 事件
	assert_eq(habits._grow_token("yarn", 1), 2)
	var grown := _last(_events, "yarn")
	assert_true(bool(grown.get("grown", false)))
	assert_eq(int(grown.get("size", -1)), 2)
	assert_eq(habits._token_max_size("yarn"), 2)
	assert_eq(habits._token_max_size("crumbs"), 0)
	assert_eq(habits._grow_token("crumbs", 1), 0, "无此 token 不长")
	# 吃 token：按 kind + 侧过滤，其余保留
	habits._register_token("crumbs", Battle.Side.PLAYER, Board.Slot.BACK_LEFT, 1)
	assert_eq(habits._consume_tokens(["yarn"], Battle.Side.PLAYER), 1)
	assert_false(habits._has_token("yarn"))
	assert_true(habits._has_token("crumbs"), "未列入 kinds 的保留")
	assert_eq(habits._consume_tokens(["crumbs", "yarn"], Battle.Side.PLAYER), 1)
	assert_eq(habits._tokens.size(), 0)
	assert_eq(habits._consume_tokens(["crumbs"], Battle.Side.PLAYER), 0, "已空")
	# 对方侧 token 不被玩家吃
	habits._register_token("yarn", Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 1)
	assert_eq(habits._consume_tokens(["yarn"], Battle.Side.PLAYER), 0)
	assert_eq(habits._consume_tokens(["yarn"], Battle.Side.ENEMY), 1)


func test_habit_runtime_keeps_thin_delegates_and_moved_impls_gone() -> void:
	var battle := _battle([[Board.Slot.FRONT_LEFT, "otter_towel"]], [])
	var habits := battle._habits
	for name_kept in [
		"register_puddle",
		"_leave_puddle",
		"_cell_has_puddle",
		"_any_soggy_synergy",
		"_try_puddle_slip_on_actor",
		"_apply_slip",
		"_slip_attacker",
		"_drop_fur",
		"_try_fur_block",
		"_wool_wall_share",
		"_register_token",
		"_has_token",
		"_token_max_size",
		"_grow_token",
		"_consume_tokens",
	]:
		assert_true(habits.has_method(name_kept), "HabitRuntime.%s 保留薄委托" % name_kept)
	for pub in [
		"register_puddle",
		"leave_puddle",
		"cell_has_puddle",
		"any_soggy_synergy",
		"try_puddle_slip_on_actor",
		"apply_slip",
		"slip_attacker",
		"drop_fur",
		"try_fur_block",
		"wool_wall_share",
		"register_token",
		"has_token",
		"token_max_size",
		"grow_token",
		"consume_tokens",
	]:
		assert_true(_field_objects_has_method(pub), "HabitFieldObjects.%s 为迁出实现" % pub)
	var runtime_path := ProjectSettings.globalize_path("res://sim/habit_runtime.gd")
	var src := FileAccess.get_file_as_string(runtime_path)
	assert_ne(src, "", "读到 sim/habit_runtime.gd 源码")
	for gone in [
		"_puddles.append",
		"_puddles.has",
		"_fur_balls.append",
		"_fur_balls.remove_at",
		"_tokens.append",
		'token["size"]',
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 habit_runtime.gd：%s" % gone)
	for delegate in [
		"HabitFieldObjects.register_puddle(self",
		"HabitFieldObjects.apply_slip(self",
		"HabitFieldObjects.drop_fur(self",
		"HabitFieldObjects.wool_wall_share(self",
		"HabitFieldObjects.consume_tokens(self",
		"HabitFieldObjects.slip_attacker(self",
	]:
		assert_true(src.contains(delegate), "habit_runtime.gd 应委托：%s" % delegate)
	assert_true(habits._puddles.is_empty() and habits._fur_balls.is_empty())
	assert_true(habits._tokens.is_empty(), "场上物字段仍在 host 上（setup 清空）")


func _field_objects_has_method(method_name: String) -> bool:
	var objects_script: Script = FIELD_OBJECTS_SCRIPT
	for m in objects_script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false
