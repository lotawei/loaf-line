extends GutTest

const CODE_WORD := "[A-Za-z]+_[A-Za-z_]+"

## 角色技能说明文案：数值跟星级倍率，六只瘦循环对齐文案底稿，不改模拟规则。


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func test_star_multiplier_matches_run_loop() -> void:
	var run := RunLoop.new(_catalog())
	assert_almost_eq(SkillInfoCopy.star_multiplier(1), run._star_multiplier(1), 0.0001)
	assert_almost_eq(SkillInfoCopy.star_multiplier(2), run._star_multiplier(2), 0.0001)
	assert_almost_eq(SkillInfoCopy.star_multiplier(3), run._star_multiplier(3), 0.0001)


func test_hamster_one_star_stats_and_copy() -> void:
	var info := SkillInfoCopy.build(_catalog(), "hamster_cheek", 1, {})
	assert_eq(str(info.get("name", "")), "仓鼠腮帮")
	assert_eq(int(info.get("atk", -1)), 2)
	assert_eq(int(info.get("hp", -1)), 3)
	assert_eq(str(info.get("skill_name", "")), "分小鱼干")
	assert_true(str(info.get("skill_body", "")).find("治疗 1") >= 0)
	assert_true(str(info.get("skill_body", "")).find("生命最低") >= 0)
	assert_true(str(info.get("star3", "")).find("两只") >= 0)
	var ladder: Array = info.get("stat_ladder", [])
	assert_eq(ladder.size(), 3)
	assert_eq(int((ladder[0] as Dictionary).get("atk", -1)), 2)
	assert_eq(int((ladder[0] as Dictionary).get("hp", -1)), 3)
	assert_eq(int((ladder[1] as Dictionary).get("atk", -1)), 4)
	assert_eq(int((ladder[1] as Dictionary).get("hp", -1)), 6)
	assert_eq(int((ladder[2] as Dictionary).get("atk", -1)), 8)
	assert_eq(int((ladder[2] as Dictionary).get("hp", -1)), 13)


func test_otter_three_star_scaled_stats() -> void:
	var info := SkillInfoCopy.build(_catalog(), "otter_towel", 3, {})
	assert_eq(int(info.get("atk", -1)), 8)
	assert_eq(int(info.get("hp", -1)), 21)
	assert_eq(str(info.get("skill_name", "")), "湿毛巾")
	assert_true(str(info.get("skill_body", "")).find("等于自身攻击") >= 0)
	assert_true(str(info.get("skill_body", "")).find("当前伤害 8") >= 0)


func test_sparrow_miss_copy_says_must_miss() -> void:
	var info := SkillInfoCopy.build(_catalog(), "sparrow_chorus", 1, {})
	assert_eq(str(info.get("skill_name", "")), "合唱干扰")
	var body := str(info.get("skill_body", ""))
	assert_true(body.find("必定打空") >= 0, "麻雀按代码写必定打空，不要写更容易")
	assert_true(body.find("更容易") < 0)


func test_six_lean_units_have_full_fields() -> void:
	var catalog := _catalog()
	for unit_id in RunLoop.lean_unit_ids():
		var info := SkillInfoCopy.build(catalog, unit_id, 1, {})
		var def := catalog.get_unit(unit_id)
		assert_false(str(info.get("name", "")).is_empty(), unit_id)
		assert_false(str(info.get("skill_name", "")).is_empty(), unit_id)
		assert_false(str(info.get("skill_trigger", "")).is_empty(), unit_id)
		assert_false(str(info.get("skill_body", "")).is_empty(), unit_id)
		assert_false(str(info.get("star3", "")).is_empty(), unit_id)
		assert_gt((info.get("habits", []) as Array).size(), 0, unit_id)
		assert_eq(
			str(info.get("rarity_label", "")),
			SkillInfoCopy.rarity_label(str(def.get("rarity", "common"))),
			"稀有度标签按数据来：%s" % unit_id
		)
		## 习性 tier2 文案也得是中文（HABIT_TIER2 漏了会回退成原始 effect type）
		for h in info.get("habits", []):
			assert_false(
				_has_code_word(str((h as Dictionary).get("tier2", ""))),
				"%s 的习性说明出现代码词：%s" % [unit_id, str(h)]
			)
		## 商店/图鉴不出现的原始 effect type：_effect_phrase 不能漏到正文里
		for key in ["skill_trigger", "skill_body", "star3"]:
			assert_false(
				_has_code_word(str(info.get(key, ""))),
				"%s 的 %s 出现代码词：%s" % [unit_id, key, str(info.get(key, ""))]
			)
			assert_false(
				str(info.get(key, "")).find("秒") >= 0, "%s 的 %s 出现非拍子制说法「秒」" % [unit_id, key]
			)


func test_non_shop_unit_still_builds_from_data() -> void:
	## 其余 18 只不进商店池，但敌方/战斗可能出现：同一套字段从数据生成。
	var info := SkillInfoCopy.build(_catalog(), "penguin_slide", 2, {})
	assert_false(info.is_empty())
	assert_eq(str(info.get("name", "")), str(_catalog().get_unit("penguin_slide").get("name", "")))
	assert_false(str(info.get("skill_name", "")).is_empty())
	assert_eq(int(info.get("atk", -1)), SkillInfoCopy.scaled_stat(4, 2))


func test_battle_hp_shows_current_over_max() -> void:
	var info := SkillInfoCopy.build(_catalog(), "otter_towel", 2, {"hp_now": 7, "side_label": "我方"})
	assert_eq(int(info.get("atk", -1)), 4)
	assert_eq(int(info.get("hp", -1)), 10)
	assert_eq(int(info.get("hp_now", -1)), 7)
	assert_eq(str(info.get("side_label", "")), "我方")


func test_item_line_when_equipped() -> void:
	var info := SkillInfoCopy.build(_catalog(), "corgi_wiggle", 1, {"item_id": "bow"})
	assert_eq(str(info.get("item_name", "")), "蝴蝶结")
	assert_true(str(info.get("item_summary", "")).find("吸") >= 0)


func test_rarity_and_row_labels() -> void:
	assert_eq(SkillInfoCopy.rarity_label("common"), "常见")
	assert_eq(SkillInfoCopy.rarity_label("uncommon"), "少见")
	assert_eq(SkillInfoCopy.rarity_label("rare"), "稀有")
	var info := SkillInfoCopy.build(_catalog(), "otter_towel", 1, {})
	assert_eq(str(info.get("row_label", "")), "前")


func _has_code_word(text: String) -> bool:
	var re := RegEx.new()
	re.compile(CODE_WORD)
	return re.search(text) != null


func test_bow_summary_is_player_readable_chinese() -> void:
	var bow := SkillInfoCopy.build_item("bow", 2)
	var summary := str(bow.get("skill_body", ""))
	assert_true(summary.find("absorb_ratio") < 0, "蝴蝶结说明不要出现 absorb_ratio")
	assert_false(_has_code_word(summary), "蝴蝶结说明不要出现代码词：%s" % summary)
	assert_true(summary.find("多吸一次") >= 0)
	var worn := SkillInfoCopy.build(_catalog(), "corgi_wiggle", 1, {"item_id": "bow"})
	assert_true(str(worn.get("item_summary", "")).find("absorb_ratio") < 0, "戴蝴蝶结的棋子说明也不要代码词")


func test_all_item_summaries_have_no_code_words() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	var ids: Array = items.all_ids()
	assert_eq(ids.size(), 12)
	for item_id in ids:
		var info := SkillInfoCopy.build_item(str(item_id))
		for key in ["skill_body", "item_summary"]:
			var text := str(info.get(key, ""))
			assert_false(_has_code_word(text), "%s 的 %s 有代码词：%s" % [item_id, key, text])
		var worn := SkillInfoCopy.build(_catalog(), "corgi_wiggle", 1, {"item_id": str(item_id)})
		assert_false(_has_code_word(str(worn.get("item_summary", ""))), str(item_id))
