extends GutTest

## sim/skill_status_effects.gd（从 sim/skill_runtime.gd 迁出的状态 / 姿态类 effect handler）直测 +
## skill_runtime._apply_effect 分发契约。行为与原 _effect_* 私有实现一致：
## 落状态、发事件、不改 RNG、不碰伤害 / 治疗 / 目标选择 helper。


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


func _find_event(events: Array, type_name: String) -> Dictionary:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return ev
	return {}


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


func test_miss_prone_applies_status_and_skips_dead_or_null_target() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]], [[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var hamster := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var mark := battle.events().size()
	var ret := SkillStatusEffects.miss_prone(battle, {"beats": 2}, hamster)
	assert_eq(ret, hamster, "返回 context_target")
	assert_true(hamster.has_status("miss_prone"))
	assert_eq(hamster._status_beats("miss_prone"), 2)
	var ev := _find_event(battle.events_since(mark), "status_applied")
	assert_eq(str(ev.get("status", "")), "miss_prone")
	assert_eq(int(ev.get("beats", 0)), 2)
	assert_eq(int(ev.get("slot", -1)), Board.Slot.FRONT_LEFT)
	# null / 阵亡目标不落状态也不发事件
	var mark2 := battle.events().size()
	assert_eq(SkillStatusEffects.miss_prone(battle, {"beats": 2}, null), null)
	hamster.hp = 0
	assert_eq(SkillStatusEffects.miss_prone(battle, {"beats": 2}, hamster), hamster)
	assert_eq(battle.events_since(mark2).size(), 0, "阵亡目标不落状态")


func test_miss_prone_row_hits_both_alive_enemy_front_slots() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]],
		[[Board.Slot.FRONT_LEFT, "corgi_wiggle"], [Board.Slot.FRONT_RIGHT, "hamster_cheek"]]
	)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var front_l := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var front_r := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	var mark := battle.events().size()
	SkillStatusEffects.miss_prone_row(battle, otter, {"beats": 3})
	assert_true(front_l.has_status("miss_prone"))
	assert_true(front_r.has_status("miss_prone"))
	assert_eq(front_r._status_beats("miss_prone"), 3)
	var events := battle.events_since(mark)
	var applied := 0
	for ev in events:
		if str(ev.get("type", "")) == "status_applied":
			applied += 1
	assert_eq(applied, 2, "两个前排各发一条 status_applied")


func test_raincoat_gives_front_ally_raincoat_and_emits() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "hamster_cheek"]],
		[[Board.Slot.FRONT_LEFT, "corgi_wiggle"]]
	)
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var mark := battle.events().size()
	var ret := SkillStatusEffects.raincoat(battle, actor, {"slip_immunity": 2})
	assert_eq(ret, front, "雨衣落到前排友军")
	assert_true(front.has_status("raincoat"))
	assert_eq(front._status_beats("raincoat"), 2)
	var ev := _find_event(battle.events_since(mark), "status_applied")
	assert_eq(str(ev.get("status", "")), "raincoat")
	assert_eq(int(ev.get("beats", 0)), 2, "事件 beats 读 slip_immunity")
	assert_eq(int(ev.get("side", -1)), Battle.Side.PLAYER)


func test_lure_marks_only_enemies_with_habit() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]],
		[[Board.Slot.FRONT_LEFT, "corgi_wiggle"], [Board.Slot.BACK_LEFT, "panda_dumpling"]]
	)
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var corgi := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var panda := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	SkillStatusEffects.lure(battle, actor, {"habit": "glutton", "beats": 2})
	assert_true(panda.has_status("lured"), "带 glutton 的敌人被引")
	assert_eq(panda._status_beats("lured"), 2)
	assert_false(corgi.has_status("lured"), "不带该习性的敌人不受影响")


func test_mark_focus_targets_lowest_hp_enemy_and_emits_focus() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]],
		[
			[Board.Slot.FRONT_LEFT, "corgi_wiggle"],
			[Board.Slot.FRONT_RIGHT, "hamster_cheek"],
			[Board.Slot.BACK_LEFT, "panda_dumpling"],
		]
	)
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var panda := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	panda.hp = 1
	var mark := battle.events().size()
	SkillStatusEffects.mark_focus(battle, actor, {"beats": 1})
	var focus: Dictionary = battle._focus[Battle.Side.PLAYER]
	assert_eq(int(focus.get("slot", -1)), Board.Slot.BACK_LEFT, "全场血最低优先")
	assert_eq(int(focus.get("side", -1)), Battle.Side.ENEMY)
	var ev := _find_event(battle.events_since(mark), "focus")
	assert_eq(int(ev.get("target_slot", -1)), Board.Slot.BACK_LEFT)
	assert_eq(int(ev.get("slot", -1)), Board.Slot.FRONT_LEFT)


func test_hide_enters_hide_and_squeezed_by_lively_ally_or_bell_collar() -> void:
	var solo := _battle(
		[[Board.Slot.FRONT_LEFT, "cat_box"]], [[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var cat := solo.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var mark := solo.events().size()
	SkillStatusEffects.hide(solo, cat, {"beats": 2, "squeeze_burst_beats": 1})
	assert_true(cat._is_hidden(), "进入躲藏")
	assert_false(cat._is_squeezed(), "无热闹邻居也不戴铃铛 → 不被挤")
	assert_true(_has_event(solo.events_since(mark), "hide"))
	assert_false(_has_event(solo.events_since(mark), "item_proc"))
	# 有热闹（lively）邻居 → 被挤 + box_squeeze 组合
	var packed := _battle(
		[[Board.Slot.FRONT_LEFT, "cat_box"], [Board.Slot.FRONT_RIGHT, "corgi_wiggle"]],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var cat2 := packed.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	packed._combos._fired.erase("box_squeeze")  # 开场已挤过一次：清掉 fired 观察本次触发
	var mark2 := packed.events().size()
	SkillStatusEffects.hide(packed, cat2, {"beats": 2, "squeeze_burst_beats": 1})
	assert_true(cat2._is_squeezed(), "相邻 lively 友军 → 被挤")
	assert_true(
		_has_event(packed.events_since(mark2), "combo", {"combo_id": "box_squeeze"}),
		"被挤触发 box_squeeze"
	)
	# 铃铛项圈代价：即使没邻居也被挤 + item_proc
	var bell := _battle(
		[[Board.Slot.FRONT_LEFT, "cat_box"]], [[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var cat3 := bell.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	cat3.set_item_id("bell_collar")
	var mark3 := bell.events().size()
	SkillStatusEffects.hide(bell, cat3, {"beats": 2, "squeeze_burst_beats": 1})
	assert_true(cat3._is_squeezed(), "铃铛项圈 → 被挤")
	var events3 := bell.events_since(mark3)
	assert_true(_has_event(events3, "item_proc", {"item_id": "bell_collar"}))
	assert_true(_has_event(events3, "combo", {"combo_id": "box_squeeze"}))


func test_mail_shields_front_ally_and_hangs_actor() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "sugar_glider_mail"]],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var shield_before := front._shield_value()
	var ret := SkillStatusEffects.mail(battle, actor, {"shield": 2, "hang": true})
	assert_eq(ret, front, "信送到前排友军")
	assert_eq(front._shield_value(), shield_before + 2)
	assert_true(actor._is_hanging(), "送信者挂起")
	var no_hang := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "sugar_glider_mail"]],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var actor2 := no_hang.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	SkillStatusEffects.mail(no_hang, actor2, {"shield": 1, "hang": false})
	assert_false(actor2._is_hanging(), "hang=false 不挂起")


func test_bath_and_hug_apply_pose_statuses() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "seal_bathtub"], [Board.Slot.FRONT_RIGHT, "koala_pillow"]],
		[[Board.Slot.FRONT_LEFT, "hamster_cheek"]]
	)
	var bather := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var koala := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var mark := battle.events().size()
	SkillStatusEffects.bath(battle, bather, {"damage_reduce": 2, "on_hit_puddle_enemy_row": true})
	assert_true(bather._is_bathing(), "进入洗澡姿态")
	assert_true(_has_event(battle.events_since(mark), "bath"))
	# 抱睡：自己 + 相邻友军都困 + 护盾 + 午睡被；stretch_hugged 记号给被抱者
	var koala_shield := koala._shield_value()
	SkillStatusEffects.hug(battle, koala, {"sleep_beats": 2, "shield": 1, "stretch_hugged": true})
	assert_true(koala.has_status("drowsy"))
	assert_true(bather.has_status("drowsy"))
	assert_eq(bather._status_beats("drowsy"), 2)
	assert_eq(koala._status_beats("nap_blanket"), 1)
	assert_eq(bather._status_beats("nap_blanket"), 1)
	assert_eq(koala._shield_value(), koala_shield + 1)
	assert_true(bather._stretch_ready, "被抱者获得 stretch 记号")
	assert_true(
		_has_event(battle.events_since(mark), "hug", {"target_slot": Board.Slot.FRONT_LEFT})
	)


func test_apply_effect_dispatch_contract_and_moved_privates() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "sugar_glider_mail"]],
		[[Board.Slot.FRONT_LEFT, "corgi_wiggle"], [Board.Slot.BACK_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var front := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var actor := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	var panda := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	var corgi := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	# _apply_effect 分发与原私有实现等价（迁出后不再在 skill_runtime 上留同名私有函数）
	assert_eq(
		skills._apply_effect(actor, {"type": "deliver_mail", "shield": 1, "hang": true}, null),
		front
	)
	assert_true(actor._is_hanging())
	skills._apply_effect(actor, {"type": "miss_prone", "beats": 1}, corgi)
	assert_true(corgi.has_status("miss_prone"))
	skills._apply_effect(actor, {"type": "miss_prone_row", "beats": 1}, null)
	assert_true(corgi.has_status("miss_prone"))
	skills._apply_effect(
		actor, {"type": "lure_enemies_with_habit", "habit": "glutton", "beats": 1}, null
	)
	assert_true(panda.has_status("lured"))
	skills._apply_effect(actor, {"type": "grant_raincoat", "slip_immunity": 1}, null)
	assert_true(front.has_status("raincoat"))
	assert_eq(skills._apply_effect(actor, {"type": "hide_in_box", "beats": 2}, null), actor)
	assert_true(actor._is_hidden())
	assert_eq(skills._apply_effect(actor, {"type": "bath", "damage_reduce": 2}, null), actor)
	assert_true(actor._is_bathing())
	assert_eq(skills._apply_effect(actor, {"type": "hug_adjacent", "sleep_beats": 1}, null), actor)
	assert_eq(skills._apply_effect(actor, {"type": "mark_focus", "beats": 1}, null), actor)
	assert_false(int(battle._focus[Battle.Side.PLAYER].get("slot", -1)) == -1, "mark_focus 已写入焦点")
	for moved in [
		"_effect_miss_prone", "_effect_hide", "_effect_mail", "_nearest_ally", "_effect_bath"
	]:
		assert_false(skills.has_method(moved), "%s 已迁到 SkillStatusEffects" % moved)
	assert_eq(SkillStatusEffects.nearest_ally(battle, panda), corgi, "nearest_ally 静态可直调")
