extends GutTest

## 六只精益棋 3 星技能按官方改模（通用效果数据，不为单只角色写死 sim 分支）。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _place_star3(battle: Battle, side: int, slot: int, unit_id: String) -> Combatant:
	var catalog := _catalog()
	var def := catalog.get_unit(unit_id)
	var skill := catalog.get_skill_for_star(str(def.get("skill_id", "")), 3)
	battle.place_with_skill(side, slot, unit_id, -1, skill)
	var unit := battle.get_combatant(side, slot)
	## 手动拉到接近 3 星面板，避免本测依赖 RunLoop 倍率
	unit.atk = maxi(1, int(round(float(int(def.get("atk", 1))) * 4.2)))
	unit.max_hp = maxi(1, int(round(float(int(def.get("hp", 1))) * 4.2)))
	unit.hp = unit.max_hp
	return unit


func test_snore_cotton_3_yawn_hits_enemy_front_row_and_self_shield() -> void:
	var battle := Battle.new(_catalog())
	_place_star3(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snore_cotton")
	## 敌方也按 3 星血量摆，避免被 3 星普攻秒杀导致哈欠测不到
	_place_star3(battle, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel")
	_place_star3(battle, Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "hamster_cheek")
	battle.start()
	battle.step()
	var left := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var right := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	assert_true(left != null and left.has_status("drowsy"), "大哈欠应传给对面前左")
	assert_true(right != null and right.has_status("drowsy"), "大哈欠应传给对面整排")
	var self_unit := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_gte(self_unit._shield_value(), 1, "打哈欠时掉睡觉毛当护盾")


func test_possum_3_scares_misser_into_hesitate() -> void:
	var battle := Battle.new(_catalog())
	var possum := _place_star3(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	possum.enter_play_dead(2, 1)
	battle.start()
	## 给敌方挂 miss_prone，轮到它时打空
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.apply_status("miss_prone", 1)
	## 推进到敌方行动
	for _i in 6:
		if battle.is_finished():
			break
		battle.step()
		if _has_status_ev(battle.events(), "hesitate"):
			break
	assert_true(
		_has_status_ev(battle.events(), "hesitate") or enemy.has_status("hesitate"), "打空应被吓到犹豫"
	)


func test_hamster_3_heals_two_and_self() -> void:
	var battle := Battle.new(_catalog())
	_place_star3(battle, Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "hamster_cheek")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop")
	battle.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "otter_towel")
	battle.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus")
	battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).hp = 1
	battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT).hp = 1
	var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	hamster.hp = maxi(1, hamster.max_hp - 2)
	battle.start()
	var heals := 0
	for ev in battle.events():
		if str(ev.get("type", "")) == "heal":
			heals += 1
	assert_gte(heals, 3, "一次能分给两只，而且自己也偷吃一口")


func test_corgi_3_guards_two_front_and_can_reflect() -> void:
	var skill := _catalog().get_skill_for_star("tail_guard", 3)
	var effects: Array = skill.get("effects", [])
	var ok := false
	for e in effects:
		if str(e.get("type", "")) == "redirect_hit":
			assert_gte(int(e.get("front_allies", 1)), 2, "能同时给两只前排摇尾巴")
			assert_gt(float(e.get("reflect_ratio", 0)), 0.0, "吸来的伤害再甩回去一小部分")
			ok = true
	assert_true(ok, "3 星摇尾巴应改模")


func test_otter_3_swings_twice_and_self_cover() -> void:
	var skill := _catalog().get_skill_for_star("wet_towel", 3)
	var effects: Array = skill.get("effects", [])
	var damage_count := 0
	var self_cover := false
	for e in effects:
		var t := str(e.get("type", ""))
		if t == "damage_enemy_front":
			damage_count += 1
		if t == "grant_self_damage_reduce":
			self_cover = true
	assert_eq(damage_count, 2, "毛巾来回甩两次")
	assert_true(self_cover, "甩回来给自己盖上减伤一拍")


func test_sparrow_3_distracts_enemy_front_row() -> void:
	var battle := Battle.new(_catalog())
	_place_star3(battle, Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus")
	_place_star3(battle, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop")
	_place_star3(battle, Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "hamster_cheek")
	## 降敌方攻击，拉长对局直到麻雀出手
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var e := battle.get_combatant(Battle.Side.ENEMY, slot)
		e.atk = 1
	battle.start()
	for _i in 40:
		battle.step()
		if battle.is_finished():
			break
		var left := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
		var right := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
		if (
			left != null
			and right != null
			and left.has_status("miss_prone")
			and right.has_status("miss_prone")
		):
			assert_true(true, "三重唱应干扰对面整排")
			return
	assert_true(false, "三重唱应干扰对面整排")


func _has_status_ev(events: Array, status: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "status_applied" and str(ev.get("status", "")) == status:
			return true
	return false
