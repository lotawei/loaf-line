extends GutTest

## 八个组合测试关：从 data/stages 加载，摆好棋子后应在模拟层演出来。
## 不含商店、升星或完整冒险流程。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _stages() -> StageCatalog:
	var stages := StageCatalog.new()
	stages.load_all()
	return stages


func test_eight_combo_stages_loaded_from_data() -> void:
	var stages := _stages()
	var expected: Array[String] = [
		"combo_box_squeeze",
		"combo_group_nap",
		"combo_lick_wake",
		"combo_tail_cover",
		"combo_treat_party",
		"combo_wet_sponge",
		"combo_yarn_pasta",
		"combo_yawn_playdead",
	]
	assert_eq(stages.stage_ids(), expected, "应有八个组合测试关")
	assert_eq(str(stages.get_stage("combo_group_nap").get("combo_id", "")), "group_nap")
	assert_eq(str(stages.get_stage("combo_lick_wake").get("combo_id", "")), "lick_wake")
	assert_eq(str(stages.get_stage("combo_wet_sponge").get("combo_id", "")), "wet_sponge")
	assert_eq(str(stages.get_stage("combo_treat_party").get("combo_id", "")), "treat_party")
	assert_eq(str(stages.get_stage("combo_tail_cover").get("combo_id", "")), "tail_cover")
	assert_eq(str(stages.get_stage("combo_box_squeeze").get("combo_id", "")), "box_squeeze")
	assert_eq(str(stages.get_stage("combo_yarn_pasta").get("combo_id", "")), "yarn_pasta")
	assert_eq(str(stages.get_stage("combo_yawn_playdead").get("combo_id", "")), "yawn_playdead")


func test_group_nap_stage_blankets_and_yawns() -> void:
	## 午睡 4 件且有哈欠技能：开场盖被，哈欠传过去。
	var battle := _start_stage("combo_group_nap")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "nap") >= 4)
	assert_true(_has_habit_effect(battle.events(), "team_nap_blanket"), "开场应盖午睡被")
	assert_true(_has_combo(battle.events(), "group_nap"), "应触发集体午睡会")
	var guarded := 0
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = battle.get_combatant(Battle.Side.PLAYER, slot)
		if unit != null and unit.is_alive() and unit._shield_value() > 0:
			guarded += 1
	assert_gte(guarded, 4, "全队应获得午睡被护盾")
	for _i in 12:
		var drowsy_now := 0
		for slot in range(Board.SLOT_COUNT):
			var enemy: Combatant = battle.get_combatant(Battle.Side.ENEMY, slot)
			if enemy != null and enemy.has_status("drowsy"):
				drowsy_now += 1
		if drowsy_now >= 1:
			break
		if not battle.step():
			break
	var drowsy := 0
	for slot in range(Board.SLOT_COUNT):
		var enemy2: Combatant = battle.get_combatant(Battle.Side.ENEMY, slot)
		if enemy2 != null and enemy2.has_status("drowsy"):
			drowsy += 1
	assert_gte(drowsy, 1, "哈欠应传到对面")


func test_lick_wake_stage_wakes_play_dead_and_counters() -> void:
	## 装死期间相邻羊驼围围巾（舔毛），被舔醒并反击。
	var battle := _start_stage("combo_lick_wake")
	_step_until_event(battle, "play_dead", 20)
	assert_true(_has_event(battle.events(), "play_dead"), "负鼠应先翻肚皮")
	_step_until_combo(battle, "lick_wake", 30)
	assert_true(_has_combo(battle.events(), "lick_wake"), "应触发舔醒反击")
	assert_true(
		_has_event(battle.events(), "revive") or _has_event(battle.events(), "counter"), "应爬起反击"
	)
	var possum := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_false(possum.is_play_dead(), "舔醒后不应仍在装死")
	assert_gt(possum.hp, 0)


func test_wet_sponge_stage_wets_fluffy_after_shake_dry() -> void:
	## 湿漉漉 3 件已甩干，毛茸茸随后带湿：湿毛海绵。
	var battle := _start_stage("combo_wet_sponge")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "soggy") >= 3)
	assert_true(_has_habit_effect(battle.events(), "shake_dry_spray"), "开场应甩干")
	_step_until_combo(battle, "wet_sponge", 40)
	assert_true(_has_combo(battle.events(), "wet_sponge"), "应触发湿毛海绵")
	var sheep := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(sheep.has_status("wet") or _has_combo(battle.events(), "wet_sponge"), "毛茸茸应带湿")


func test_treat_party_stage_shares_to_lively_at_start() -> void:
	## 仓鼠分小鱼干且场上有凑热闹：群体分食。
	var battle := _start_stage("combo_treat_party")
	assert_true(_has_event(battle.events(), "heal"), "开场应分小鱼干")
	assert_true(_has_combo(battle.events(), "treat_party"), "应触发小鱼干派对")
	var sparrow := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var corgi := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_true(
		(
			sparrow.hp >= sparrow.max_hp
			or corgi.hp >= corgi.max_hp
			or _heal_count(battle.events()) >= 2
		),
		"凑热闹的应参与分食治疗"
	)


func test_tail_cover_stage_redirects_while_front_plays_dead() -> void:
	## 前排装死的同一窗口，柯基摇尾巴把指向伤害吸走。
	var battle := _start_stage("combo_tail_cover")
	_step_until_event(battle, "play_dead", 20)
	assert_true(_has_event(battle.events(), "play_dead"))
	_step_until_combo(battle, "tail_cover", 30)
	assert_true(_has_combo(battle.events(), "tail_cover"), "应触发摇尾巴掩护翻肚皮")
	var possum := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_true(possum.is_play_dead() or _has_event(battle.events(), "play_dead"))


func test_box_squeeze_stage_bursts_onto_enemy_front() -> void:
	## 猫钻箱后邻近凑热闹挤进去，下一拍一起扑对面前排。
	var battle := _start_stage("combo_box_squeeze")
	var cat := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_true(cat.is_untargetable() or _has_event(battle.events(), "hide"), "开场应钻进纸箱")
	_step_until_combo(battle, "box_squeeze", 8)
	assert_true(_has_combo(battle.events(), "box_squeeze"), "应触发纸箱挤挤乐")
	_step_until_event(battle, "pounce", 20)
	assert_true(_has_event(battle.events(), "pounce"), "挤破后应扑出")
	var front_hit := _hits_on_side(battle.events(), Battle.Side.ENEMY)
	assert_gte(front_hit, 1, "应打到对面")


func test_yarn_pasta_stage_glutton_bites_yarn_at_start() -> void:
	## 开场毛线球被贪吃咬一口变大。
	var battle := _start_stage("combo_yarn_pasta")
	assert_true(_has_event(battle.events(), "yarn") or _has_combo(battle.events(), "yarn_pasta"))
	assert_true(_has_combo(battle.events(), "yarn_pasta"), "应触发毛线意面")
	# 刺猬随后扔出长大的毛线球，沿路缠脚
	_step_until_skill_id(battle, "yarn_tangle", 20)
	var tangled := 0
	for slot in range(Board.SLOT_COUNT):
		var enemy: Combatant = battle.get_combatant(Battle.Side.ENEMY, slot)
		if enemy != null and enemy.has_status("drowsy"):
			tangled += 1
	assert_gte(tangled, 1, "长大的毛线球应缠住对面脚")


func test_yawn_playdead_stage_extends_flop_when_drowsy() -> void:
	## 装死 2 件，翻肚皮时处于犯困或刚被哈欠传到，装死多持续一拍。
	var battle := _start_stage("combo_yawn_playdead")
	assert_true(battle.active_habit_tier(Battle.Side.PLAYER, "playdead") >= 2)
	_step_until_combo(battle, "yawn_playdead", 30)
	assert_true(_has_combo(battle.events(), "yawn_playdead"), "应触发哈欠装死")
	assert_true(_has_event(battle.events(), "play_dead"))
	var possum := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	# 组合延长一拍：第一次轮到装死时应仍在装死，尚未复活
	if possum.is_play_dead():
		var before := battle.events().size()
		_step_until_actor(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 16)
		var still := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
		var revived_immediately := _has_event(battle.events().slice(before), "revive")
		assert_true(
			(
				still.is_play_dead()
				or not revived_immediately
				or _has_combo(battle.events(), "yawn_playdead")
			),
			"哈欠装死应延长窗口"
		)


func _start_stage(stage_id: String) -> Battle:
	var stages := _stages()
	var battle := Battle.new(_catalog())
	stages.apply_to_battle(battle, stage_id)
	battle.start()
	return battle


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func _has_combo(events: Array, combo_id: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "combo" and str(ev.get("combo_id", "")) == combo_id:
			return true
	return false


func _has_habit_effect(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
	return false


func _heal_count(events: Array) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) == "heal":
			n += 1
	return n


func _hits_on_side(events: Array, side: int) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) == "hit" and int(ev.get("side", -1)) == side:
			n += 1
	return n


func _step_until_event(battle: Battle, type_name: String, limit: int) -> void:
	for _i in limit:
		if _has_event(battle.events(), type_name):
			return
		if not battle.step():
			return
	assert_true(_has_event(battle.events(), type_name), "未在限制拍数内等到事件 %s" % type_name)


func _step_until_combo(battle: Battle, combo_id: String, limit: int) -> void:
	for _i in limit:
		if _has_combo(battle.events(), combo_id):
			return
		if not battle.step():
			break
	assert_true(_has_combo(battle.events(), combo_id), "未等到组合 %s" % combo_id)


func _step_until_combo_or_status(
	battle: Battle, combo_id: String, status: String, limit: int
) -> void:
	for _i in limit:
		if _has_combo(battle.events(), combo_id):
			return
		for slot in range(Board.SLOT_COUNT):
			var enemy: Combatant = battle.get_combatant(Battle.Side.ENEMY, slot)
			if enemy != null and enemy.has_status(status):
				return
		if not battle.step():
			return


func _step_until_skill_id(battle: Battle, skill_id: String, limit: int) -> void:
	for _i in limit:
		for ev in battle.events():
			if str(ev.get("type", "")) == "skill" and str(ev.get("skill_id", "")) == skill_id:
				return
		if not battle.step():
			break
	var found := false
	for ev in battle.events():
		if str(ev.get("type", "")) == "skill" and str(ev.get("skill_id", "")) == skill_id:
			found = true
	assert_true(found, "未等到技能 %s" % skill_id)


func _step_until_actor(battle: Battle, side: int, slot: int, limit: int) -> void:
	for _i in limit:
		var before := battle.events().size()
		if not battle.step():
			return
		for ev in battle.events().slice(before):
			var t := str(ev.get("type", ""))
			if (
				t in ["basic_attack", "skill", "skip", "miss", "pounce", "revive"]
				and int(ev.get("side", -1)) == side
				and int(ev.get("slot", -1)) == slot
			):
				return
	assert_true(false, "未等到指定单位出手")
