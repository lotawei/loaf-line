extends GutTest

## 技能 1/2/3★ 分层：by_star 数据改模（旧 6 3★ 机制）+ 2★ 只升级表现不改机制
## + 2★/3★ 横幅徽章与配方 tier_scale + 未实装 18 只文案前缀。

const OLD6 := [
	"snore_cotton", "possum_flop", "hamster_cheek", "corgi_wiggle", "otter_towel", "sparrow_chorus"
]
const PENDING18 := [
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


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _place(
	battle: Battle, catalog: UnitCatalog, side: int, slot: int, unit_id: String, star: int
) -> Combatant:
	var def := catalog.get_unit(unit_id)
	var skill := catalog.get_skill_for_star(str(def.get("skill_id", "")), star)
	battle.place_with_skill(side, slot, unit_id, -1, skill)
	var unit := battle.get_combatant(side, slot)
	unit.star = star
	return unit


func _has_status_ev(events: Array, status: String, side: int = -1, slot: int = -1) -> bool:
	for ev in events:
		if str(ev.get("type", "")) != "status_applied":
			continue
		if str(ev.get("status", "")) != status:
			continue
		if side >= 0 and int(ev.get("side", -1)) != side:
			continue
		if slot >= 0 and int(ev.get("slot", -1)) != slot:
			continue
		return true
	return false


func _heal_count(events: Array, side: int = -1, slot: int = -1) -> int:
	var n := 0
	for ev in events:
		if str(ev.get("type", "")) != "heal":
			continue
		if side >= 0 and int(ev.get("side", -1)) != side:
			continue
		if slot >= 0 and int(ev.get("slot", -1)) != slot:
			continue
		n += 1
	return n


func test_by_star_schema_1_and_2_star_unchanged_3_star_overrides() -> void:
	var catalog := _catalog()
	for unit_id in OLD6:
		var def := catalog.get_unit(unit_id)
		var skill_id := str(def.get("skill_id", ""))
		var base := catalog.get_skill(skill_id)
		var one := catalog.get_skill_for_star(skill_id, 1)
		var two := catalog.get_skill_for_star(skill_id, 2)
		var three := catalog.get_skill_for_star(skill_id, 3)
		assert_false(one.has("by_star"), "%s 1★ 合并后不应残留 by_star" % skill_id)
		assert_false(two.has("by_star"), "%s 2★ 合并后不应残留 by_star" % skill_id)
		assert_false(three.has("by_star"), "%s 3★ 合并后不应残留 by_star" % skill_id)
		assert_eq(one.get("effects"), base.get("effects"), "%s 1★ 用顶层 effects" % skill_id)
		assert_eq(two.get("effects"), base.get("effects"), "%s 2★ 不得改机制" % skill_id)
		assert_ne(three.get("effects"), base.get("effects"), "%s 3★ 应有 by_star 改模" % skill_id)
		assert_true(catalog.get_skill_for_star(skill_id, 0).get("effects") == base.get("effects"))


func test_only_old6_have_star3_morphs_in_pool24() -> void:
	var catalog := _catalog()
	var roster: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/roster/pool_24.json")
	)
	var units: Array = (roster as Dictionary).get("units", [])
	assert_eq(units.size(), 24)
	var implemented: Array = []
	for raw_id in units:
		var unit_id := str(raw_id)
		var def := catalog.get_unit(unit_id)
		var skill := catalog.get_skill(str(def.get("skill_id", "")))
		if SkillInfoCopy._has_star3_morph(skill):
			implemented.append(unit_id)
	implemented.sort()
	var expected := OLD6.duplicate()
	expected.sort()
	assert_eq(implemented, expected, "首批 3★ 机制只落旧 6，其余 18 只等数据补 by_star")


func test_snore_cotton_1_star_one_column_3_star_front_row_and_shield() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		var actor := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snore_cotton", star
		)
		var left := _place(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", star
		)
		var right := _place(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "hamster_cheek", star
		)
		left.max_hp = 30
		left.hp = 30
		right.max_hp = 30
		right.hp = 30
		battle.start()
		battle._skills.after_basic_attack(actor, left)
		assert_true(left.has_status("drowsy"), "%d★ 哈欠至少让同列前排犯困" % star)
		assert_false(right.has_status("drowsy"), "%d★ 哈欠不应传到整排" % star)
		assert_eq(actor._shield_value(), 0, "%d★ 哈欠不自带护盾" % star)
	var battle3 := Battle.new(catalog)
	var actor3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "snore_cotton", 3
	)
	var left3 := _place(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "otter_towel", 3
	)
	var right3 := _place(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "hamster_cheek", 3
	)
	left3.max_hp = 30
	left3.hp = 30
	right3.max_hp = 30
	right3.hp = 30
	battle3.start()
	battle3._skills.after_basic_attack(actor3, left3)
	assert_true(left3.has_status("drowsy") and right3.has_status("drowsy"), "3★ 哈欠传给对面前排整排")
	assert_gte(actor3._shield_value(), 1, "3★ 哈欠自己获得 1 点护盾")
	assert_true(
		_has_status_ev(battle3.events(), "drowsy", Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT)
	)


func test_possum_flop_1_and_2_star_do_not_scare_miss_3_star_wakes_and_hesitates() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		var possum := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop", star
		)
		var enemy := _place(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", star
		)
		battle.start()
		possum.enter_play_dead(2, 1)
		enemy.apply_status("miss_prone", 1)
		battle._perform_action(enemy)
		assert_true(possum.is_play_dead(), "%d★ 装死期间对面打空不应立刻起身" % star)
		assert_false(enemy.has_status("hesitate"), "%d★ 打空者不应犹豫" % star)
	var battle3 := Battle.new(catalog)
	var possum3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop", 3
	)
	var enemy3 := _place(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", 3
	)
	battle3.start()
	possum3.enter_play_dead(2, 1)
	enemy3.apply_status("miss_prone", 1)
	battle3._perform_action(enemy3)
	assert_false(possum3.is_play_dead(), "3★ 对面打空立刻起身")
	assert_eq(possum3.hp, 1, "3★ 起身带 1 点生命")
	assert_true(enemy3.has_status("hesitate"), "3★ 打空者犹豫 1 拍")
	assert_true(
		_has_status_ev(battle3.events(), "hesitate", Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	)
	var revived_scare := false
	for ev in battle3.events():
		if (
			str(ev.get("type", "")) == "revive"
			and str(ev.get("source", "")) == "scare"
			and str(ev.get("unit_id", "")) == "possum_flop"
		):
			revived_scare = true
	assert_true(revived_scare, "3★ 起身应发 revive(source=scare)")


func test_hamster_cheek_1_and_2_star_heal_one_3_star_heals_two_lowest_and_self() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		_place(battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "hamster_cheek", star)
		var ally_a := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop", 1
		)
		var ally_b := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "otter_towel", 1
		)
		var hamster := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
		ally_a.hp = 1
		ally_b.hp = 2
		hamster.max_hp = 10
		hamster.hp = 8
		battle.start()
		assert_eq(_heal_count(battle.events()), 1, "%d★ 分食只治疗 1 只" % star)
		assert_eq(ally_a.hp, 2, "%d★ 治疗最低队友 1" % star)
		assert_eq(ally_b.hp, 2, "%d★ 第二低队友不回血" % star)
		assert_eq(hamster.hp, 8, "%d★ 仓鼠自己不回血" % star)
	var battle3 := Battle.new(catalog)
	_place(battle3, catalog, Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE, "hamster_cheek", 3)
	var ally_a3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "possum_flop", 1
	)
	var ally_b3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "otter_towel", 1
	)
	var hamster3 := battle3.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_MIDDLE)
	ally_a3.hp = 1
	ally_b3.hp = 2
	hamster3.max_hp = 10
	hamster3.hp = 8
	battle3.start()
	assert_eq(_heal_count(battle3.events()), 3, "3★ 分食治疗两只队友 + 自己")
	assert_eq(ally_a3.hp, 2)
	assert_eq(ally_b3.hp, 3)
	assert_eq(hamster3.hp, 9, "3★ 仓鼠自己也回 1")


func test_corgi_wiggle_3_star_reflects_quarter_1_and_2_star_do_not() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var result := _corgi_hit(catalog, star, Board.Slot.FRONT_LEFT)
		assert_eq(result["front_lost"], 4, "%d★ 前排承受一半" % star)
		assert_eq(result["guard_lost"], 4, "%d★ 柯基吸走一半" % star)
		assert_eq(result["attacker_lost"], 0, "%d★ 不反伤" % star)
	var three := _corgi_hit(catalog, 3, Board.Slot.FRONT_LEFT)
	assert_eq(three["front_lost"], 4, "3★ 前排仍承受一半")
	assert_eq(three["guard_lost"], 4, "3★ 柯基仍吸走一半")
	assert_eq(three["attacker_lost"], 1, "3★ 把吸来伤害的 25% 甩回攻击者")
	var right := _corgi_hit(catalog, 3, Board.Slot.FRONT_RIGHT)
	assert_eq(right["front_lost"], 4, "3★ 第二只前排也被照顾")
	assert_eq(right["guard_lost"], 4, "3★ 第二只前排也由柯基承伤")
	assert_eq(right["attacker_lost"], 1, "3★ 第二只前排受击也反伤")


func _corgi_hit(catalog: UnitCatalog, star: int, hit_slot: int) -> Dictionary:
	var battle := Battle.new(catalog)
	var corgi := _place(
		battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_LEFT, "corgi_wiggle", star
	)
	var front := _place(battle, catalog, Battle.Side.PLAYER, hit_slot, "otter_towel", star)
	var attacker := _place(
		battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "sparrow_chorus", star
	)
	for unit in [corgi, front, attacker]:
		unit.max_hp = 40
		unit.hp = 40
	battle.start()
	var front_before := front.hp
	var guard_before := corgi.hp
	var attacker_before := attacker.hp
	battle._apply_damage(attacker, front, 8)
	return {
		"front_lost": front_before - front.hp,
		"guard_lost": guard_before - corgi.hp,
		"attacker_lost": attacker_before - attacker.hp,
	}


func test_otter_towel_3_star_swings_twice_and_keeps_cover_until_next_turn() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		var otter := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", star
		)
		var enemy := _place(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop", star
		)
		enemy.max_hp = 30
		enemy.hp = 30
		otter.atk = 2
		battle.start()
		battle._resolve_actor_turn_inner(otter)
		assert_eq(enemy.hp, 28, "%d★ 湿毛巾只甩一次" % star)
		assert_eq(otter._damage_reduce(), 0, "%d★ 湿毛巾不自带减伤" % star)
		assert_false(otter.has_status("towel_cover"))
	var battle3 := Battle.new(catalog)
	var otter3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "otter_towel", 3
	)
	var enemy3 := _place(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop", 3
	)
	enemy3.max_hp = 30
	enemy3.hp = 30
	otter3.atk = 2
	otter3.max_hp = 20
	otter3.hp = 20
	battle3.start()
	battle3._resolve_actor_turn_inner(otter3)
	assert_eq(enemy3.hp, 26, "3★ 湿毛巾来回甩两次（2×2）")
	assert_eq(otter3._damage_reduce(), 1, "3★ 湿毛巾给自己减伤 1")
	assert_true(otter3.has_status("towel_cover"), "3★ 盖巾持续 1 拍")
	var before := otter3.hp
	battle3._apply_damage(enemy3, otter3, 3)
	assert_eq(before - otter3.hp, 2, "盖巾期间受伤 3-1=2")
	## 到水獭下一次行动开始才收掉盖巾（中间敌方出手都吃减伤）。
	otter3.skill = {"id": "", "name": "测试被动", "trigger": "passive", "effects": []}
	battle3._resolve_actor_turn_inner(otter3)
	assert_false(otter3.has_status("towel_cover"), "水獭下一次行动开始收掉盖巾")
	assert_eq(otter3._damage_reduce(), 0)


func test_sparrow_chorus_1_and_2_star_hit_target_only_3_star_hits_front_row() -> void:
	var catalog := _catalog()
	for star in [1, 2]:
		var battle := Battle.new(catalog)
		var actor := _place(
			battle, catalog, Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus", star
		)
		var left := _place(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop", star
		)
		var right := _place(
			battle, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "hamster_cheek", star
		)
		battle.start()
		battle._skills.after_basic_attack(actor, left)
		assert_true(left.has_status("miss_prone"), "%d★ 合唱让刚打中的一只易空" % star)
		assert_false(right.has_status("miss_prone"), "%d★ 合唱不应影响整排" % star)
	var battle3 := Battle.new(catalog)
	var actor3 := _place(
		battle3, catalog, Battle.Side.PLAYER, Board.Slot.BACK_RIGHT, "sparrow_chorus", 3
	)
	var left3 := _place(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "possum_flop", 3
	)
	var right3 := _place(
		battle3, catalog, Battle.Side.ENEMY, Board.Slot.FRONT_RIGHT, "hamster_cheek", 3
	)
	battle3.start()
	battle3._skills.after_basic_attack(actor3, left3)
	assert_true(
		left3.has_status("miss_prone") and right3.has_status("miss_prone"), "3★ 三重唱让对面前排整排易空"
	)


func test_run_loop_places_starred_skill_and_records_combatant_star() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	assert(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 3})))
	var idx := -1
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) == "otter_towel":
			idx = i
			break
	assert_gte(idx, 0)
	assert(run.place_from_bench(idx, Board.Slot.FRONT_LEFT))
	assert(run.go_to_lineup())
	assert(run.begin_battle())
	var unit := run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_eq(unit.star, 3, "战斗单位记录棋子星级")
	assert_eq(unit.skill.get("effects", []).size(), 4, "RunLoop 应按 3★ 合并 by_star 技能")
	assert_eq(unit.skill.get("effects"), catalog.get_skill_for_star("wet_towel", 3).get("effects"))


func test_skill_info_panel_renders_1_2_3_star_rows() -> void:
	var catalog := _catalog()
	var panel := SkillInfoPanel.new()
	add_child_autofree(panel)
	await get_tree().process_frame
	panel.show_model(SkillInfoCopy.build(catalog, "otter_towel", 3, {}), "readonly")
	await get_tree().process_frame
	var one := panel.find_child("Star1Label", true, false) as Label
	var two := panel.find_child("Star2Label", true, false) as Label
	var three := panel.find_child("Star3Label", true, false) as Label
	assert_not_null(one)
	assert_not_null(two)
	assert_not_null(three)
	assert_eq(one.text, "1★ 基础效果")
	assert_true(two.text.begins_with("2★ 技能演出升级"))
	assert_true(three.text.begins_with("3★ 毛巾来回甩两次"))
	panel.show_model(SkillInfoCopy.build(catalog, "owl_tilt", 3, {}), "readonly")
	await get_tree().process_frame
	three = panel.find_child("Star3Label", true, false) as Label
	assert_not_null(three)
	assert_true(three.text.begins_with("（3★ 升级待实装）"), "未实装 3★ 文案带前缀")
	assert_false(three.text.begins_with("3★ 3★"), "待实装框不重复 3★")
	panel.close_panel()


func test_skill_banner_star_badge_only_for_2_and_3_star() -> void:
	var stage := CenterContainer.new()
	add_child_autofree(stage)
	var banner := SkillBanner.new()
	banner.build(stage, 1.0)
	banner.show_cast("打哈欠", 1)
	assert_eq(banner.cast_star(), 1)
	assert_false(banner.star_badge_visible(), "1★ 不显示星阶徽章")
	assert_not_null(banner.star_badge())
	banner.show_cast("打哈欠", 2)
	assert_true(banner.star_badge_visible(), "2★ 显示银徽章")
	assert_eq(banner.star_badge().star, 2)
	banner.show_cast("打哈欠", 3)
	assert_true(banner.star_badge_visible(), "3★ 显示金徽章")
	assert_eq(banner.star_badge().star, 3)
	banner.show_event_notice("开战事件")
	assert_false(banner.star_badge_visible(), "事件提示不挂星阶徽章")


func test_recipe_tier_scale_boosts_2_and_3_star_and_missing_scale_falls_back() -> void:
	VfxRecipe.clear_cache()
	var table := VfxTier.table()
	var yawn := VfxRecipe.load_recipe("skill_yawn")
	assert_false(yawn.is_empty(), "skill_yawn 配方应存在")
	var scale: Dictionary = yawn.get("tier_scale", {})
	assert_true(scale.has("tier3"), "池内元素配方应声明 3★ tier_scale")
	var spec2 := VfxTier.spec_in(table, 2, scale)
	assert_almost_eq(float(spec2["count_mult"]), 1.0, 0.001, "2★ 保持配方原样（演出档位由全局档 1★→2★ 体现）")
	var spec3 := VfxTier.spec_in(table, 3, scale)
	assert_almost_eq(float(spec3["count_mult"]), 1.5, 0.001)
	## 无 tier_scale 的配方（impact_burst）回退全局 tiers.json，不报错。
	var naked := VfxRecipe.load_recipe("impact_burst")
	assert_true((naked.get("tier_scale", {}) as Dictionary).is_empty())
	var fallback := VfxTier.scaled_recipe_in(naked, 2, table)
	var wedge_rays := 0
	for layer in fallback.get("layers", []):
		if str((layer as Dictionary).get("kind", "")) == "wedge":
			wedge_rays = int((layer as Dictionary).get("rays", 0))
	assert_eq(wedge_rays, 8, "缺 tier_scale 回退全局 tier2（厚楔 8 瓣原样）")
	var e1 := VfxLibrary.make("skill_yawn", Vector2.ZERO, Vector2(60, 0), Vector2(60, 0), 1)
	var e2 := VfxLibrary.make("skill_yawn", Vector2.ZERO, Vector2(60, 0), Vector2(60, 0), 2)
	var e3 := VfxLibrary.make("skill_yawn", Vector2.ZERO, Vector2(60, 0), Vector2(60, 0), 3)
	assert_lt(e1.life_sec(), e2.life_sec(), "2★ 比 1★ 演更久")
	assert_lt(e2.life_sec(), e3.life_sec(), "3★ 比 2★ 演更久")
	assert_gt(e3.layers().size(), e2.layers().size(), "3★ 多一层冲击")
	for effect in [e1, e2, e3]:
		effect.free()


func test_old6_star3_copy_matches_implemented_effects() -> void:
	var catalog := _catalog()
	var expect := {
		"snore_cotton": ["整排", "1 点护盾"],
		"possum_flop": ["打空", "立刻", "犹豫 1 拍"],
		"hamster_cheek": ["两只", "自己", "回 1"],
		"corgi_wiggle": ["两只前排", "25%", "甩回攻击者"],
		"otter_towel": ["两次", "自身攻击", "减伤 1"],
		"sparrow_chorus": ["三重唱", "整排", "易空 1 拍"],
	}
	for unit_id in OLD6:
		var info := SkillInfoCopy.build(catalog, unit_id, 3, {})
		var star3 := str(info.get("star3", ""))
		var skill_id := str(catalog.get_unit(unit_id).get("skill_id", ""))
		assert_true(
			SkillInfoCopy._has_star3_morph(catalog.get_skill(skill_id)), "%s 应有 3★ 改模" % unit_id
		)
		for needle in expect[unit_id]:
			assert_true(
				star3.find(str(needle)) >= 0, "%s 3★ 文案应含「%s」：%s" % [unit_id, needle, star3]
			)


func test_pending_star3_copy_is_marked_for_18_and_old6_is_live() -> void:
	var catalog := _catalog()
	assert_eq(PENDING18.size(), 18)
	var roster: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/roster/pool_24.json")
	)
	var units: Array = (roster as Dictionary).get("units", [])
	for raw_id in units:
		var unit_id := str(raw_id)
		var info := SkillInfoCopy.build(catalog, unit_id, 3, {})
		var star3 := str(info.get("star3", ""))
		var star2 := str(info.get("star2", ""))
		assert_true(star2.find("技能演出升级") >= 0, "%s 2★ 应有演出升级说明" % unit_id)
		if OLD6.has(unit_id):
			assert_false(bool(info.get("star3_pending", false)), "%s 3★ 已实装不应标待实装" % unit_id)
			assert_false(star3.begins_with(SkillInfoCopy.PENDING_STAR3_PREFIX))
			assert_ne(star3, "", "%s 3★ 文案非空" % unit_id)
		else:
			assert_true(PENDING18.has(unit_id), "%s 应在未实装名单里" % unit_id)
			assert_true(bool(info.get("star3_pending", false)), "%s 3★ 未实装应标 pending" % unit_id)
			assert_true(
				star3.begins_with(SkillInfoCopy.PENDING_STAR3_PREFIX), "%s 3★ 文案应有待实装前缀" % unit_id
			)
