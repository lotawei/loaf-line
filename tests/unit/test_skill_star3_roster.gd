extends GutTest

## 处世哲学 18 只 3★ 技能机制逐只契约：1★/2★ 与 3★ 的拍数 / 数值 / 目标 / 护盾差异，
## 外加 24 只池内棋子 by_star schema（2★ 不改机制）与 3★ 文案全部落地（无待实装前缀）。

const NEW18 := [
	"capybara_drift",
	"whale_float",
	"shiba_sigh",
	"owl_tilt",
	"fox_envy",
	"snakehead_guard",
	"beaver_grind",
	"raccoon_balance",
	"weasel_karma",
	"pig_fortune",
	"dolphin_grace",
	"mole_blur",
	"squirrel_hoard",
	"pony_misstep",
	"ostrich_cover",
	"badger_grit",
	"snake_extra",
	"snail_wait",
]

const STAR3_NEEDLES := {
	"capybara_drift": ["3 拍", "+1 护盾"],
	"whale_float": ["相邻友军每拍 +2 护盾", "自己额外 +1 护盾"],
	"shiba_sigh": ["连续 2 次", "犹豫 1 拍"],
	"owl_tilt": ["被控仍免疫", "1 点护盾"],
	"fox_envy": ["4 个目标行动", "第 2、4 次"],
	"snakehead_guard": ["35%", "护盾额外 +2"],
	"beaver_grind": ["×0.6", "×1.4"],
	"raccoon_balance": ["各 +1 护盾", "向上取整"],
	"weasel_karma": ["1.5", "70%"],
	"pig_fortune": ["30%", "3 倍伤害"],
	"dolphin_grace": ["2 点真伤", "自回 2 血"],
	"mole_blur": ["第 1、3、5 次"],
	"squirrel_hoard": ["2 次行动", "多打 3 点"],
	"pony_misstep": ["多打 2 点"],
	"ostrich_cover": ["1 点护盾", "多打 3 点"],
	"badger_grit": ["一半", "多打 2 点"],
	"snake_extra": ["+2", "犹豫 1 拍"],
	"snail_wait": ["最多攒 3 层"],
}


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _passive_skill() -> Dictionary:
	return {"id": "", "name": "测试被动", "trigger": "passive", "effects": []}


func _place(
	battle: Battle, catalog: UnitCatalog, side: int, slot: int, unit_id: String, star: int
) -> Combatant:
	var def := catalog.get_unit(unit_id)
	var skill := catalog.get_skill_for_star(str(def.get("skill_id", "")), star)
	battle.place_with_skill(side, slot, unit_id, -1, skill)
	var unit := battle.get_combatant(side, slot)
	unit.star = star
	return unit


func _place_passive(
	battle: Battle, catalog: UnitCatalog, side: int, slot: int, unit_id: String, star: int = 1
) -> Combatant:
	var def := catalog.get_unit(unit_id)
	var skill := catalog.get_skill_for_star(str(def.get("skill_id", "")), star)
	var passive := _passive_skill()
	if not str(skill.get("vfx", "")).is_empty():
		passive["vfx"] = skill["vfx"]
	battle.place_with_skill(side, slot, unit_id, -1, passive)
	return battle.get_combatant(side, slot)


func _count_ticks(events: Array, side: int, slot: int) -> int:
	var n := 0
	for ev in events:
		if (
			str(ev.get("type", "")) == "tick"
			and int(ev.get("side", -1)) == side
			and int(ev.get("slot", -1)) == slot
		):
			n += 1
	return n


func _step_until_turns(battle: Battle, side: int, slot: int, turns: int, limit: int = 80) -> void:
	for _i in limit:
		if _count_ticks(battle.events(), side, slot) >= turns:
			return
		if not battle.step():
			return
	assert_true(_count_ticks(battle.events(), side, slot) >= turns, "未在限制拍数内等到回合")


func _skips_for(events: Array, side: int, slot: int) -> Array:
	var out: Array = []
	for ev in events:
		if (
			str(ev.get("type", "")) == "skip"
			and int(ev.get("side", -1)) == side
			and int(ev.get("slot", -1)) == slot
		):
			out.append(str(ev.get("reason", "")))
	return out


func _count_skip_reason(events: Array, side: int, slot: int, reason: String) -> int:
	var n := 0
	for r in _skips_for(events, side, slot):
		if str(r) == reason:
			n += 1
	return n


func _has_event(events: Array, type_name: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == type_name:
			return true
	return false


func _has_habit(events: Array, effect_type: String) -> bool:
	for ev in events:
		if str(ev.get("type", "")) == "habit" and str(ev.get("effect", "")) == effect_type:
			return true
	return false


func _count_event_where(events: Array, type_name: String, key: String, value: String) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) == type_name and str(ev.get(key, "")) == value:
			n += 1
	return n


func test_capybara_drift_star3_blend_extends_to_3_and_grants_shield() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		var capy := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift", star
		)
		_place(battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "sloth_mochi", 1)
		_place(battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "tanuki_teahouse", 1)
		battle.start()
		battle.step()
		assert_eq(capy.atk, 3, "%d★ 和光同尘取全场平均 3" % star)
		assert_true(capy.has_status("blend"), "%d★ 进入 blend" % star)
		assert_eq(capy._status_beats("blend"), 2, "%d★ blend 2 拍" % star)
		assert_eq(capy._shield_value(), 0, "%d★ 无额外护盾" % star)
	var battle3 := Battle.new(catalog)
	var capy3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "capybara_drift", 3
	)
	_place(battle3, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "sloth_mochi", 1)
	_place(battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "tanuki_teahouse", 1)
	battle3.start()
	battle3.step()
	assert_eq(capy3.atk, 3, "3★ 平均值不变")
	assert_eq(capy3._status_beats("blend"), 3, "3★ blend 延长到 3 拍")
	assert_eq(capy3._shield_value(), 1, "3★ 平均后给自己 +1 护盾")
	assert_true(capy3.is_untargetable(), "3★ blend 期间仍不可被单体选中")


func test_whale_float_star3_lay_flat_shields_adjacent_more_and_self() -> void:
	var catalog := _catalog()
	for star in [1, 2, 3]:
		var battle := Battle.new(catalog)
		var whale := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "whale_float", star
		)
		var ally := _place_passive(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel"
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek"
		)
		enemy.atk = 0
		enemy.max_hp = 100
		enemy.hp = 100
		whale.max_hp = 40
		whale.hp = 40
		ally.max_hp = 40
		ally.hp = 40
		battle.start()
		battle.step()
		assert_true(whale.has_status("wuwei_lay"), "%d★ 进入躺平" % star)
		assert_eq(whale._status_beats("wuwei_lay"), 2, "%d★ 躺平 2 拍" % star)
		_step_until_turns(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 2)
		if star == 3:
			assert_eq(ally._shield_value(), 2, "3★ 相邻友军每拍 +2 护盾")
			assert_eq(whale._shield_value(), 1, "3★ 自己每拍额外 +1 护盾")
		else:
			assert_eq(ally._shield_value(), 1, "%d★ 相邻友军每拍 +1 护盾" % star)
			assert_eq(whale._shield_value(), 0, "%d★ 自己无额外护盾" % star)
		_step_until_turns(battle, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, 3)
		if star == 3:
			assert_eq(ally._shield_value(), 4, "3★ 2 拍共 +4 护盾")
			assert_eq(whale._shield_value(), 2, "3★ 自己 2 拍共额外 +2 护盾")
		else:
			assert_eq(ally._shield_value(), 2, "%d★ 2 拍共 +2 护盾" % star)
			assert_eq(whale._shield_value(), 0, "%d★ 自己仍无额外护盾" % star)
		assert_false(whale.has_status("wuwei_lay"), "%d★ 2 拍后结束" % star)


func test_shiba_sigh_star3_streak_two_hesitates_attacker() -> void:
	var catalog := _catalog()
	for star in [1, 2, 3]:
		var battle := Battle.new(catalog)
		var shiba := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "shiba_sigh", star
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton"
		)
		shiba.max_hp = 60
		shiba.hp = 60
		enemy.max_hp = 60
		enemy.hp = 60
		enemy.atk = 1
		battle.start()
		_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, 1)
		assert_false(enemy.has_status("hesitate"), "%d★ 第 1 次未击杀不触发" % star)
		_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, 2)
		if star == 3:
			assert_true(enemy.has_status("hesitate"), "3★ 连续 2 次未击杀 → 攻击者犹豫")
			assert_eq(enemy._status_beats("hesitate"), 1, "3★ 犹豫 1 拍")
			assert_true(_has_habit(battle.events(), "learned_helplessness"), "3★ 发 habit 事件")
			_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, 3)
			assert_true(
				_skips_for(battle.events(), Battle.Side.ENEMY, Board.Slot.BACK_RIGHT).has(
					"hesitate"
				),
				"3★ 犹豫吃掉下一拍行动"
			)
		else:
			assert_false(enemy.has_status("hesitate"), "%d★ 连续 2 次未击杀不触发" % star)
			_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, 3)
			assert_true(enemy.has_status("hesitate"), "%d★ 连续 3 次未击杀才犹豫" % star)


func test_owl_tilt_star3_keeps_immunity_and_opens_with_shield() -> void:
	var catalog := _catalog()
	var skill3 := catalog.get_skill_for_star("fool_immunity", 3)
	var start_effects: Array = skill3.get("start_effects", [])
	assert_eq(start_effects.size(), 1, "3★ 用通用 start_effects 挂开场护盾")
	assert_eq(str((start_effects[0] as Dictionary).get("type", "")), "grant_self_shield")
	assert_eq(int((start_effects[0] as Dictionary).get("amount", 0)), 1)
	for star in [1, 2, 3]:
		var battle := Battle.new(catalog)
		var owl := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "owl_tilt", star
		)
		_place_passive(battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek")
		battle.start()
		if star == 3:
			assert_eq(owl._shield_value(), 1, "3★ 开场顺手获得 1 点护盾")
		else:
			assert_eq(owl._shield_value(), 0, "%d★ 开场没有护盾" % star)
		assert_true(owl.has_fool_immunity(), "%d★ 仍带大智若愚免疫" % star)
		for status_name in ["drowsy", "hesitate", "lured", "miss_prone"]:
			owl.apply_status(status_name, 2)
			assert_false(owl.has_status(status_name), "%d★ 免疫 %s" % [star, status_name])
		assert_true(_has_event(battle.events(), "status_immune"), "%d★ 被控发免疫事件" % star)


func _curse_battle(catalog: UnitCatalog, star: int) -> Dictionary:
	var battle := Battle.new(catalog)
	battle.place_with_skill(
		Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "fox_envy", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", -1, _passive_skill()
	)
	battle.place_with_skill(
		Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "sparrow_chorus", -1, _passive_skill()
	)
	var fox := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_RIGHT)
	var holder := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var plain := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.BACK_LEFT)
	fox.atk = 0
	fox.max_hp = 60
	fox.hp = 60
	holder.set_item_id("bow")
	holder.max_hp = 50
	holder.hp = 50
	plain.max_hp = 50
	plain.hp = 50
	battle.start()
	var skill := catalog.get_skill_for_star("curse_envy", star)
	battle._skills._apply_effect(fox, (skill.get("effects", []) as Array)[0], null)
	return {"battle": battle, "holder": holder}


func test_fox_envy_star3_curse_lasts_four_actions_hesitates_on_two_and_four() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var run := _curse_battle(catalog, star)
		var battle: Battle = run["battle"]
		var holder: Combatant = run["holder"]
		assert_eq(holder._status_beats("envy_curse"), 3, "%d★ 诅咒 3 个目标行动" % star)
		_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 1, 40)
		assert_eq(holder.hp, 47, "%d★ 第 1 次行动掉 3 血" % star)
		_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 2, 40)
		assert_eq(holder.hp, 44, "%d★ 第 2 次行动再掉 3 血" % star)
		assert_eq(
			_count_skip_reason(
				battle.events(), Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hesitate"
			),
			1,
			"%d★ 仅第 2 次行动犹豫" % star
		)
		_step_until_turns(battle, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 3, 40)
		assert_eq(holder.hp, 41, "%d★ 第 3 次行动掉血后清除" % star)
		assert_false(holder.has_status("envy_curse"), "%d★ 第 3 次行动后诅咒清除" % star)
		assert_eq(
			_count_skip_reason(
				battle.events(), Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hesitate"
			),
			1,
			"%d★ 总共只犹豫 1 次" % star
		)
	var run3 := _curse_battle(catalog, 3)
	var battle3: Battle = run3["battle"]
	var holder3: Combatant = run3["holder"]
	assert_eq(holder3._status_beats("envy_curse"), 4, "3★ 诅咒延长到 4 个目标行动")
	assert_eq(holder3._envy_hesitate_ticks, [2, 4], "3★ 第 2、4 次行动犹豫")
	_step_until_turns(battle3, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 1, 40)
	assert_eq(holder3.hp, 47, "3★ 第 1 次行动掉 3 血")
	assert_eq(
		_count_skip_reason(battle3.events(), Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hesitate"),
		0,
		"3★ 第 1 次不犹豫"
	)
	_step_until_turns(battle3, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 2, 40)
	assert_eq(holder3.hp, 44, "3★ 第 2 次行动掉 3 血并犹豫")
	assert_eq(
		_count_skip_reason(battle3.events(), Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hesitate"),
		1,
		"3★ 第 2 次行动犹豫 1 拍"
	)
	_step_until_turns(battle3, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 3, 40)
	assert_eq(holder3.hp, 41, "3★ 第 3 次行动掉 3 血")
	assert_eq(
		_count_skip_reason(battle3.events(), Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hesitate"),
		1,
		"3★ 第 3 次不犹豫"
	)
	assert_true(holder3.has_status("envy_curse"), "3★ 第 3 次后诅咒仍在")
	_step_until_turns(battle3, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, 4, 40)
	assert_eq(holder3.hp, 38, "3★ 第 4 次行动掉 3 血")
	assert_false(holder3.has_status("envy_curse"), "3★ 第 4 次行动后诅咒清除")
	assert_eq(
		_count_skip_reason(battle3.events(), Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hesitate"),
		2,
		"3★ 第 4 次行动也犹豫 1 拍"
	)


func test_snakehead_guard_star3_takes_35_percent_and_bonus_two_shield() -> void:
	var catalog := _catalog()
	for star in [1, 2, 3]:
		var battle := Battle.new(catalog)
		var snake := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snakehead_guard", star
		)
		var ally := _place_passive(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek"
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "snore_cotton"
		)
		ally.max_hp = 20
		ally.hp = 20
		enemy.atk = 0
		battle.start()
		battle.step()
		if star == 3:
			assert_eq(ally.hp, 13, "3★ 抽 35%：floor(20*0.35)=7")
			assert_eq(snake._shield_value(), 9, "3★ 护盾 = 7 + 2")
		else:
			assert_eq(ally.hp, 14, "%d★ 抽 30%%：floor(20*0.3)=6" % star)
			assert_eq(snake._shield_value(), 7, "%d★ 护盾 = 6 + 1" % star)
		assert_true(_has_event(battle.events(), "hp_shift"), "%d★ 发 hp_shift" % star)


func _over_work_run(catalog: UnitCatalog, star: int) -> Dictionary:
	var battle := Battle.new(catalog)
	var beaver := _place(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "beaver_grind", star
	)
	var ally := _place_passive(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel"
	)
	var enemy := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "hamster_cheek"
	)
	for unit in [beaver, ally, enemy]:
		unit.max_hp = 40
		unit.hp = 40
	enemy.atk = 0
	battle.start()
	battle._beat = 2
	battle._apply_damage(beaver, enemy, 10)
	var hp_after_first := enemy.hp
	var work_on := beaver.has_status("over_work")
	var hit_on := enemy.has_status("over_hit")
	battle._apply_damage(beaver, enemy, 10)
	return {
		"hp_after_first": hp_after_first,
		"hp_after_second": enemy.hp,
		"work_on": work_on,
		"hit_on": hit_on,
	}


func test_beaver_grind_star3_over_work_multipliers_06_and_14() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var run := _over_work_run(catalog, star)
		assert_true(
			bool(run["work_on"]) and bool(run["hit_on"]), "%d★ 记账挂 over_work/over_hit" % star
		)
		assert_eq(int(run["hp_after_first"]), 30, "%d★ 首次 10 伤" % star)
		assert_eq(
			int(run["hp_after_second"]), 20, "%d★ 第二次 floor(10*0.7)=7 → ceil(7*1.3)=10" % star
		)
	var run3 := _over_work_run(catalog, 3)
	assert_true(bool(run3["work_on"]) and bool(run3["hit_on"]), "3★ 记账挂 over_work/over_hit")
	assert_eq(int(run3["hp_after_first"]), 30, "3★ 首次 10 伤")
	assert_eq(int(run3["hp_after_second"]), 21, "3★ 第二次 floor(10*0.6)=6 → ceil(6*1.4)=9")


func _link_run(catalog: UnitCatalog, star: int) -> Dictionary:
	var battle := Battle.new(catalog)
	var raccoon := _place(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "raccoon_balance", star
	)
	var otter := _place_passive(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "otter_towel"
	)
	var hamster := _place_passive(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "hamster_cheek"
	)
	var enemy := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "snore_cotton"
	)
	for unit in [raccoon, otter, hamster]:
		unit.max_hp = 40
	raccoon.hp = 30
	otter.hp = 20
	hamster.hp = 10
	enemy.max_hp = 40
	enemy.hp = 40
	enemy.atk = 0
	battle.start()
	var linked := not battle._links.is_empty()
	var open_shield_main := raccoon._shield_value()
	var open_shield_partner := hamster._shield_value()
	raccoon._absorb_with_shield(raccoon._shield_value())
	hamster._absorb_with_shield(hamster._shield_value())
	battle._apply_damage(enemy, raccoon, 5)
	var hp_after_5 := [raccoon.hp, hamster.hp]
	battle._apply_damage(enemy, raccoon, 1)
	var hp_after_1 := [raccoon.hp, hamster.hp]
	battle._heal_unit(raccoon, 5, {"source": "test"})
	var hp_after_heal := [raccoon.hp, hamster.hp]
	return {
		"linked": linked,
		"open_main": open_shield_main,
		"open_partner": open_shield_partner,
		"hp_after_5": hp_after_5,
		"hp_after_1": hp_after_1,
		"hp_after_heal": hp_after_heal,
	}


func test_raccoon_balance_star3_open_shields_and_rounds_both_halves_up() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var run := _link_run(catalog, star)
		assert_true(bool(run["linked"]), "%d★ 开场链接" % star)
		assert_eq(int(run["open_main"]), 0, "%d★ 开场无护盾" % star)
		assert_eq(int(run["open_partner"]), 0, "%d★ 伙伴开场无护盾" % star)
		assert_eq(run["hp_after_5"], [27, 8], "%d★ 伤害 5：主 ceil 3 / 伙伴 floor 2" % star)
		assert_eq(run["hp_after_1"], [26, 8], "%d★ 伤害 1：主 1 / 伙伴 0" % star)
		assert_eq(run["hp_after_heal"], [29, 10], "%d★ 治疗 5：主 3 / 伙伴 2" % star)
	var run3 := _link_run(catalog, 3)
	assert_true(bool(run3["linked"]), "3★ 开场链接")
	assert_eq(int(run3["open_main"]), 1, "3★ 链接方开场各 +1 护盾（主）")
	assert_eq(int(run3["open_partner"]), 1, "3★ 链接方开场各 +1 护盾（伙伴）")
	assert_eq(run3["hp_after_5"], [27, 7], "3★ 伤害 5：两半都向上取整 3/3")
	assert_eq(run3["hp_after_1"], [26, 6], "3★ 伤害 1：两半都向上取整 1/1")
	assert_eq(run3["hp_after_heal"], [29, 9], "3★ 治疗 5：两半都向上取整 3/3")


func _karma_run(catalog: UnitCatalog, star: int) -> Dictionary:
	var battle := Battle.new(catalog)
	var weasel := _place(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma", star
	)
	var front := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	var back := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.BACK_LEFT, "snore_cotton"
	)
	weasel.max_hp = 30
	weasel.hp = 30
	front.max_hp = 20
	front.hp = 20
	front.atk = 3
	back.max_hp = 20
	back.hp = 20
	back.atk = 5
	battle.start()
	weasel._add_shield(10)
	battle._beat = 1
	battle._apply_damage(front, weasel, 4)
	battle._beat = 3
	battle._apply_damage(front, weasel, 4)
	battle._skills.on_beat_tick(4)
	var debt_back_hp := back.hp
	var capped := Battle.new(catalog)
	var w2 := _place(
		capped, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "weasel_karma", star
	)
	var e2 := _place_passive(
		capped, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	w2.max_hp = 500
	w2.hp = 500
	e2.max_hp = 20
	e2.hp = 20
	capped.start()
	capped._beat = 2
	capped._apply_damage(e2, w2, 100)
	capped._skills.on_beat_tick(4)
	return {"debt_back_hp": debt_back_hp, "capped_hp": e2.hp}


func test_weasel_karma_star3_multiplier_15_and_cap_70_percent() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var run := _karma_run(catalog, star)
		assert_eq(int(run["debt_back_hp"]), 11, "%d★ 债 8 × 1.2 = 9 真伤" % star)
		assert_eq(int(run["capped_hp"]), 10, "%d★ 100 × 1.2 被 50%% 上限截到 10" % star)
	var run3 := _karma_run(catalog, 3)
	assert_eq(int(run3["debt_back_hp"]), 8, "3★ 债 8 × 1.5 = 12 真伤（低于 70% 上限 14）")
	assert_eq(int(run3["capped_hp"]), 6, "3★ 100 × 1.5 被 70% 上限截到 14")


func _fortune_run(catalog: UnitCatalog, star: int) -> Dictionary:
	var battle := Battle.new(catalog)
	var pig := _place(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "pig_fortune", star
	)
	var enemy := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	pig.max_hp = 10
	pig.hp = 10
	enemy.max_hp = 100
	enemy.hp = 100
	enemy.atk = 0
	battle.start()
	battle._beat = 2
	battle._apply_damage(enemy, pig, 3)
	var after_first := {"hp": pig.hp, "shield": pig._shield_value(), "parity": pig.fortune_parity}
	battle._apply_damage(enemy, pig, 3)
	var after_second := {"hp": pig.hp, "shield": pig._shield_value(), "parity": pig.fortune_parity}
	var fortunes: Array = []
	for ev in battle.events():
		if str(ev.get("type", "")) == "fortune":
			fortunes.append({"kind": str(ev.get("kind", "")), "shield": int(ev.get("shield", 0))})
	return {"first": after_first, "second": after_second, "fortunes": fortunes}


func test_pig_fortune_star3_heavy_threshold_30_and_bless_3x() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var run := _fortune_run(catalog, star)
		assert_eq(int((run["first"] as Dictionary)["hp"]), 7, "%d★ 3 伤未达 40%% 重击门槛" % star)
		assert_eq(int((run["first"] as Dictionary)["parity"]), 0, "%d★ 不交替" % star)
		assert_eq(int((run["first"] as Dictionary)["shield"]), 0, "%d★ 无护盾" % star)
		assert_eq(int((run["second"] as Dictionary)["hp"]), 4, "%d★ 两次 3 伤均不重击" % star)
		assert_true((run["fortunes"] as Array).is_empty(), "%d★ 无 fortune 事件" % star)
	var run3 := _fortune_run(catalog, 3)
	var first: Dictionary = run3["first"]
	assert_eq(int(first["hp"]), 10, "3★ 3 伤达到 30% 门槛，福盾先挡下")
	assert_eq(int(first["shield"]), 6, "3★ 福 = 3×3=9 护盾，挡 3 后余 6")
	assert_eq(int(first["parity"]), 1, "3★ 第 1 次重击记福")
	var second: Dictionary = run3["second"]
	assert_eq(int(second["parity"]), 2, "3★ 第 2 次重击记祸")
	assert_eq(int(second["hp"]), 10, "3★ 祸 ceil(3*1.5)=5 被余下 6 盾挡住")
	assert_eq(int(second["shield"]), 1, "3★ 福盾 9 挡 3 再挡 5，余 1")
	var fortunes: Array = run3["fortunes"]
	assert_eq(fortunes.size(), 2, "3★ 两次重击各发 fortune 事件")
	assert_eq(str((fortunes[0] as Dictionary)["kind"]), "bless")
	assert_eq(int((fortunes[0] as Dictionary)["shield"]), 9, "3★ 福盾 3 倍伤害")


func _enlighten_setup(catalog: UnitCatalog, star: int) -> Dictionary:
	var battle := Battle.new(catalog)
	var dolphin := _place(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "dolphin_grace", star
	)
	var ally := _place_passive(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	var left := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	var right := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "snore_cotton"
	)
	var back := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.BACK_RIGHT, "hamster_cheek"
	)
	dolphin.max_hp = 20
	dolphin.hp = 20
	ally.max_hp = 10
	ally.hp = 10
	for enemy in [left, right, back]:
		enemy.max_hp = 10
		enemy.hp = 10
		enemy.atk = 0
	battle.start()
	dolphin.hp = 5
	battle._deal_direct(left, ally, 99)
	return {"battle": battle, "dolphin": dolphin, "left": left, "right": right, "back": back}


func _resolve_enlighten(run: Dictionary) -> void:
	var battle: Battle = run["battle"]
	var dolphin: Combatant = run["dolphin"]
	var left: Combatant = run["left"]
	var right: Combatant = run["right"]
	dolphin.hp = 10
	dolphin.atk = 0
	left._add_shield(2)
	right._add_shield(2)
	for _i in 80:
		if not dolphin.has_status("enlighten"):
			break
		if battle.is_finished():
			break
		if not battle.step():
			break


func test_dolphin_grace_star3_enlighten_end_two_true_damage_and_heal_two() -> void:
	var catalog := _catalog()
	for star in [1, 2, 3]:
		var run := _enlighten_setup(catalog, star)
		var dolphin: Combatant = run["dolphin"]
		var left: Combatant = run["left"]
		var right: Combatant = run["right"]
		var back: Combatant = run["back"]
		assert_true(dolphin.has_status("enlighten"), "%d★ 队友倒下过半 → 悟道" % star)
		assert_eq(dolphin._status_beats("enlighten"), 2, "%d★ enlighten 2 拍" % star)
		assert_eq(dolphin.hp, 20, "%d★ 悟道回满血" % star)
		assert_true(dolphin.is_untargetable(), "%d★ 悟道期间不可被单体选中" % star)
		assert_true(dolphin.enlighten_used, "%d★ 每场一次" % star)
		_resolve_enlighten(run)
		assert_false(dolphin.has_status("enlighten"), "%d★ 2 拍后结束" % star)
		if star == 3:
			assert_eq(dolphin.hp, 12, "3★ 结束时自回 2 血")
			assert_eq(left.hp, 8, "3★ 敌方前排左 2 点真伤")
			assert_eq(right.hp, 8, "3★ 敌方前排右 2 点真伤")
		else:
			assert_eq(dolphin.hp, 11, "%d★ 结束时自回 1 血" % star)
			assert_eq(left.hp, 9, "%d★ 敌方前排左 1 点真伤" % star)
			assert_eq(right.hp, 9, "%d★ 敌方前排右 1 点真伤" % star)
		assert_eq(left._shield_value(), 2, "%d★ 真伤无视护盾" % star)
		assert_eq(right._shield_value(), 2, "%d★ 真伤无视护盾" % star)
		assert_eq(back.hp, 10, "%d★ 后排不受影响" % star)


func _blur_run(catalog: UnitCatalog, star: int) -> Dictionary:
	var battle := Battle.new(catalog)
	var mole := _place(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "mole_blur", star
	)
	var enemy := _place_passive(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	mole.max_hp = 30
	mole.hp = 30
	enemy.max_hp = 50
	enemy.hp = 50
	enemy.atk = 0
	battle.start()
	battle._beat = 2
	var landed: Array = []
	for _i in 5:
		landed.append(battle._apply_damage(enemy, mole, 2))
	var avoided := _count_event_where(battle.events(), "avoided", "unit_id", "mole_blur")
	var dodged_hp := mole.hp
	var atk_battle := Battle.new(catalog)
	var mole2 := _place(
		atk_battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "mole_blur", star
	)
	var target := _place_passive(
		atk_battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	target.max_hp = 50
	target.hp = 50
	target.atk = 0
	atk_battle.start()
	var whiffed: Array = []
	for _i in 5:
		var misses_before := _count_event_where(atk_battle.events(), "miss", "reason", "blur")
		atk_battle._perform_basic_attack(mole2)
		var misses_after := _count_event_where(atk_battle.events(), "miss", "reason", "blur")
		whiffed.append(misses_after > misses_before)
	return {
		"landed": landed,
		"avoided": avoided,
		"dodged_hp": dodged_hp,
		"whiffed": whiffed,
		"target_hp": target.hp,
		"whiff_counter": mole2.whiff_counter,
	}


func test_mole_blur_star3_cycle_five_takes_one_three_five() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var run := _blur_run(catalog, star)
		assert_eq(run["landed"], [true, false, true, false, true], "%d★ 受击第 2、4 次闪过" % star)
		assert_eq(int(run["avoided"]), 2, "%d★ 5 次受击闪 2 次" % star)
		assert_eq(int(run["dodged_hp"]), 24, "%d★ 命中 3 次 ×2" % star)
		assert_eq(run["whiffed"], [false, true, false, true, false], "%d★ 普攻第 2、4 次打偏" % star)
		assert_eq(int(run["target_hp"]), 44, "%d★ 命中 3 次 ×2" % star)
	var run3 := _blur_run(catalog, 3)
	assert_eq(run3["landed"], [false, true, false, true, false], "3★ 受击第 1、3、5 次闪过")
	assert_eq(int(run3["avoided"]), 3, "3★ 5 次受击闪 3 次")
	assert_eq(int(run3["dodged_hp"]), 26, "3★ 命中 2 次 ×2")
	assert_eq(run3["whiffed"], [true, false, true, false, true], "3★ 普攻第 1、3、5 次打偏")
	assert_eq(int(run3["target_hp"]), 46, "3★ 命中 2 次 ×2")
	assert_eq(int(run3["whiff_counter"]), 5, "3★ 普攻计数仍累计 5 次")


func test_squirrel_hoard_star3_charges_in_two_actions_and_bonus_three() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		var squirrel := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "squirrel_hoard", star
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
		)
		enemy.max_hp = 100
		enemy.hp = 100
		enemy.atk = 0
		battle.start()
		for _i in 3:
			battle._perform_action(squirrel)
		assert_eq(squirrel.hoard_actions, 3, "%d★ 3 次行动攒满" % star)
		assert_eq(enemy.hp, 91, "%d★ 前 3 次普攻 3 伤" % star)
		battle._perform_action(squirrel)
		assert_eq(squirrel.hoard_actions, 0, "%d★ 第 4 次出手后清零" % star)
		assert_eq(enemy.hp, 86, "%d★ 第 4 次 +2（3+2=5）" % star)
		assert_true(_has_habit(battle.events(), "hoard_charge"), "%d★ 发 habit 事件" % star)
	var battle3 := Battle.new(catalog)
	var squirrel3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "squirrel_hoard", 3
	)
	var enemy3 := _place_passive(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	enemy3.max_hp = 100
	enemy3.hp = 100
	enemy3.atk = 0
	battle3.start()
	battle3._perform_action(squirrel3)
	battle3._perform_action(squirrel3)
	assert_eq(squirrel3.hoard_actions, 2, "3★ 2 次行动就攒满")
	assert_eq(enemy3.hp, 94, "3★ 前 2 次普攻 3 伤")
	battle3._perform_action(squirrel3)
	assert_eq(squirrel3.hoard_actions, 0, "3★ 第 3 次出手后清零")
	assert_eq(enemy3.hp, 88, "3★ 第 3 次 +3（3+3=6）")
	assert_true(_has_habit(battle3.events(), "hoard_charge"), "3★ 发 habit 事件")
	battle3._perform_action(squirrel3)
	assert_eq(enemy3.hp, 85, "3★ 第 4 次回到普通 3 伤")


func test_pony_misstep_star3_ally_faint_grants_two_attack_bonus() -> void:
	var catalog := _catalog()
	for star in [1, 2, 3]:
		var battle := Battle.new(catalog)
		var pony := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "pony_misstep", star
		)
		var ally := _place_passive(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel"
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
		)
		enemy.max_hp = 100
		enemy.hp = 100
		enemy.atk = 0
		battle.start()
		battle._deal_direct(enemy, ally, 99)
		assert_true(ally.is_fainted(), "%d★ 己方单位阵亡" % star)
		if star == 3:
			assert_eq(pony._attack_bonus_value(), 2, "3★ 己方阵亡：下次普攻 +2")
			battle._perform_action(pony)
			assert_eq(enemy.hp, 95, "3★ 3+2=5 伤")
		else:
			assert_eq(pony._attack_bonus_value(), 1, "%d★ 己方阵亡：下次普攻 +1" % star)
			battle._perform_action(pony)
			assert_eq(enemy.hp, 96, "%d★ 3+1=4 伤" % star)
		assert_true(_has_habit(battle.events(), "misstep_swing"), "%d★ 发 habit 事件" % star)
		assert_eq(pony._attack_bonus_value(), 0, "%d★ 攻击后清空" % star)


func test_ostrich_cover_star3_bury_shield_and_bonus_three() -> void:
	var catalog := _catalog()
	for star in [1, 2, 3]:
		var battle := Battle.new(catalog)
		var ostrich := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "ostrich_cover", star
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
		)
		enemy.max_hp = 50
		enemy.hp = 50
		enemy.atk = 0
		battle.start()
		battle._resolve_actor_turn(ostrich)
		assert_true(ostrich.has_status("bury_head"), "%d★ 第 1 拍埋头" % star)
		assert_eq(enemy.hp, 50, "%d★ 埋头拍不造成伤害" % star)
		if star == 3:
			assert_eq(ostrich._shield_value(), 1, "3★ 埋头时额外获得 1 点护盾")
		else:
			assert_eq(ostrich._shield_value(), 0, "%d★ 埋头无护盾" % star)
		battle._resolve_actor_turn(ostrich)
		assert_false(ostrich.has_status("bury_head"), "%d★ 第 2 拍解除埋头" % star)
		if star == 3:
			assert_eq(enemy.hp, 44, "3★ 第 2 拍攻击 3+3=6")
			assert_eq(ostrich._shield_value(), 1, "3★ 埋头护盾保留")
		else:
			assert_eq(enemy.hp, 45, "%d★ 第 2 拍攻击 3+2=5" % star)
		assert_true(_has_habit(battle.events(), "head_in_sand"), "%d★ 发 habit 事件" % star)


func test_badger_grit_star3_half_hp_bonus_two() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		var badger := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "badger_grit", star
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
		)
		enemy.max_hp = 100
		enemy.hp = 100
		enemy.atk = 0
		badger.max_hp = 7
		badger.hp = 4
		battle.start()
		battle._perform_action(badger)
		assert_eq(enemy.hp, 97, "%d★ 4 血 > 7/3 不加伤" % star)
		badger.hp = 2
		battle._perform_action(badger)
		assert_eq(enemy.hp, 93, "%d★ 2 血 ≤ 7/3：3+1=4 伤" % star)
	var battle3 := Battle.new(catalog)
	var badger3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "badger_grit", 3
	)
	var enemy3 := _place_passive(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	enemy3.max_hp = 100
	enemy3.hp = 100
	enemy3.atk = 0
	badger3.max_hp = 7
	badger3.hp = 4
	battle3.start()
	battle3._perform_action(badger3)
	assert_eq(enemy3.hp, 97, "3★ 4 血 > 7/2 不加伤")
	badger3.hp = 3
	battle3._perform_action(badger3)
	assert_eq(enemy3.hp, 92, "3★ 3 血 ≤ 7/2：3+2=5 伤")
	badger3.hp = 4
	battle3._perform_action(badger3)
	assert_eq(enemy3.hp, 89, "3★ 回到 4 血（>7/2）后加伤消失")


func test_snake_extra_star3_plus_two_damage_hesitates_one_beat() -> void:
	var catalog := _catalog()
	for star in [1, 2, 3]:
		var battle := Battle.new(catalog)
		var snake := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snake_extra", star
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
		)
		enemy.max_hp = 100
		enemy.hp = 100
		enemy.atk = 0
		battle.start()
		battle._resolve_actor_turn(snake)
		if star == 3:
			assert_eq(enemy.hp, 96, "3★ 自身攻击 2 + 添足 2 = 4")
		else:
			assert_eq(enemy.hp, 97, "%d★ 自身攻击 2 + 添足 1 = 3" % star)
		assert_true(snake.has_status("hesitate"), "%d★ 自己下一拍犹豫" % star)
		assert_eq(snake._status_beats("hesitate"), 1, "%d★ 仍只犹豫 1 拍" % star)
		battle._resolve_actor_turn(snake)
		assert_true(
			_skips_for(battle.events(), Battle.Side.PLAYER, Board.Slot.FRONT_LEFT).has("hesitate"),
			"%d★ 下一拍跳过行动" % star
		)
		if star == 3:
			assert_eq(enemy.hp, 96, "3★ 犹豫拍不造成伤害")
		else:
			assert_eq(enemy.hp, 97, "%d★ 犹豫拍不造成伤害" % star)


func test_snail_wait_star3_cap_three_layers() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		var snail := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "snail_wait", star
		)
		var enemy := _place_passive(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
		)
		enemy.max_hp = 100
		enemy.hp = 100
		enemy.atk = 0
		battle.start()
		for _i in 4:
			battle._skip(snail, "drowsy")
		assert_eq(snail.still_skips, 2, "%d★ 最多攒 2 层" % star)
		battle._perform_action(snail)
		assert_eq(enemy.hp, 96, "%d★ 2+2=4 伤" % star)
		assert_eq(snail.still_skips, 0, "%d★ 攻击后清空" % star)
		assert_true(_has_habit(battle.events(), "still_counter"), "%d★ 发 habit 事件" % star)
	var battle3 := Battle.new(catalog)
	var snail3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "snail_wait", 3
	)
	var enemy3 := _place_passive(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel"
	)
	enemy3.max_hp = 100
	enemy3.hp = 100
	enemy3.atk = 0
	battle3.start()
	for _i in 4:
		battle3._skip(snail3, "drowsy")
	assert_eq(snail3.still_skips, 3, "3★ 最多攒 3 层")
	battle3._perform_action(snail3)
	assert_eq(enemy3.hp, 95, "3★ 2+3=5 伤")
	assert_eq(snail3.still_skips, 0, "3★ 攻击后清空")
	assert_true(_has_habit(battle3.events(), "still_counter"), "3★ 发 habit 事件")


func test_pool24_by_star_schema_and_star2_keeps_mechanics() -> void:
	var catalog := _catalog()
	var roster: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/roster/pool_24.json")
	)
	var units: Array = (roster as Dictionary).get("units", [])
	assert_eq(units.size(), 24)
	for raw_id in units:
		var unit_id := str(raw_id)
		var def := catalog.get_unit(unit_id)
		var skill_id := str(def.get("skill_id", ""))
		var base := catalog.get_skill(skill_id)
		var by_star: Variant = base.get("by_star", {})
		assert_true(typeof(by_star) == TYPE_DICTIONARY, "%s 应有 by_star" % unit_id)
		var morphs: Dictionary = by_star
		assert_true(morphs.has("3"), '%s 应有 by_star["3"]' % unit_id)
		assert_false(morphs.has("2"), '%s 2★ 只做表现，不写 by_star["2"]' % unit_id)
		var morph: Variant = morphs.get("3", {})
		assert_true(typeof(morph) == TYPE_DICTIONARY, '%s by_star["3"] 应为字典' % unit_id)
		var morph_effects: Variant = (morph as Dictionary).get("effects", [])
		assert_true(
			typeof(morph_effects) == TYPE_ARRAY and not (morph_effects as Array).is_empty(),
			'%s by_star["3"].effects 非空' % unit_id
		)
		var one := catalog.get_skill_for_star(skill_id, 1)
		var two := catalog.get_skill_for_star(skill_id, 2)
		var three := catalog.get_skill_for_star(skill_id, 3)
		assert_false(one.has("by_star"), "%s 1★ 合并后无 by_star" % unit_id)
		assert_false(three.has("by_star"), "%s 3★ 合并后无 by_star" % unit_id)
		assert_eq(one.get("effects"), base.get("effects"), "%s 1★ 用顶层 effects" % unit_id)
		assert_eq(two.get("effects"), base.get("effects"), "%s 2★ 不改机制" % unit_id)
		assert_eq(two.get("effects"), one.get("effects"), "%s 2★ 与 1★ 机制一致" % unit_id)
		assert_true(_skill_mechanics_differ(base, three), "%s 3★ 应改机制" % unit_id)
		assert_eq(int(three.get("star", 0)), 3, "%s 3★ 合并带 star=3" % unit_id)


func _skill_mechanics_differ(base: Dictionary, three: Dictionary) -> bool:
	for key in base.keys():
		if str(key) == "by_star":
			continue
		if not three.has(key):
			return true
		if three[key] != base[key]:
			return true
	for key2 in three.keys():
		if str(key2) == "star":
			continue
		if not base.has(key2):
			return true
	return false


func test_all_pool24_star3_copy_is_live_and_18_new_copy_matches_effects() -> void:
	var catalog := _catalog()
	var roster: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/roster/pool_24.json")
	)
	var units: Array = (roster as Dictionary).get("units", [])
	assert_eq(units.size(), 24)
	for raw_id in units:
		var unit_id := str(raw_id)
		var info := SkillInfoCopy.build(catalog, unit_id, 3, {})
		var star3 := str(info.get("star3", ""))
		assert_ne(star3, "", "%s 3★ 文案非空" % unit_id)
		assert_false(bool(info.get("star3_pending", false)), "%s 3★ 不应标待实装" % unit_id)
		assert_false(
			star3.begins_with(SkillInfoCopy.PENDING_STAR3_PREFIX), "%s 3★ 无待实装前缀" % unit_id
		)
		assert_true(star3.find(SkillInfoCopy.PENDING_STAR3_PREFIX) < 0, "%s 全文无待实装" % unit_id)
		assert_true(str(info.get("star2", "")).find("技能演出升级") >= 0, "%s 2★ 只说明演出升级" % unit_id)
	for unit_id in NEW18:
		assert_true(STAR3_NEEDLES.has(unit_id), "%s 在 18 只名单内" % unit_id)
		var info := SkillInfoCopy.build(catalog, unit_id, 3, {})
		var star3 := str(info.get("star3", ""))
		for needle in STAR3_NEEDLES[unit_id]:
			assert_true(
				star3.find(str(needle)) >= 0, "%s 3★ 文案应含「%s」：%s" % [unit_id, str(needle), star3]
			)
