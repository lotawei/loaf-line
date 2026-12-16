extends GutTest

## 九种习性系伤数据字段定齐，从 data/habits 加载（六条旧习性 + 三条处世哲学羁绊）。


func test_nine_habits_loaded_with_tiers_and_effects() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var expected := [
		"nap",
		"glutton",
		"fluffy",
		"soggy",
		"lively",
		"playdead",
		"laoyoutiao",
		"tianmingren",
		"tangpingxue",
	]
	assert_eq(catalog.habit_ids().size(), 9, "应有九种习性系伤（含三条哲学羁绊）")
	for habit_id in expected:
		assert_true(catalog.has_habit(habit_id), "缺少系伤 %s" % habit_id)
		var habit: Dictionary = catalog.get_habit(habit_id)
		assert_eq(str(habit.get("habit", "")), habit_id)
		assert_true(habit.has("name"), "%s 要有中文名" % habit_id)
		assert_true(habit.has("tiers"), "%s 要有阈值表" % habit_id)
		var tiers: Array = habit["tiers"]
		assert_gte(tiers.size(), 2, "%s 至少低/高两档阈值" % habit_id)
		for tier in tiers:
			assert_true(int(tier.get("count", 0)) >= 2, "%s 阈值 count 至少 2" % habit_id)
			assert_true(tier.has("effects"), "%s 档位要有 effects" % habit_id)
			assert_gt((tier["effects"] as Array).size(), 0)


func test_habit_thresholds_match_design() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	assert_eq(_tier_counts(catalog, "nap"), [2, 4])
	assert_eq(_tier_counts(catalog, "glutton"), [2, 3])
	assert_eq(_tier_counts(catalog, "fluffy"), [2, 4])
	assert_eq(_tier_counts(catalog, "soggy"), [2, 3])
	assert_eq(_tier_counts(catalog, "lively"), [2, 4])
	assert_eq(_tier_counts(catalog, "playdead"), [2, 3])
	assert_eq(_tier_counts(catalog, "laoyoutiao"), [2, 4])
	assert_eq(_tier_counts(catalog, "tianmingren"), [2, 4])
	assert_eq(_tier_counts(catalog, "tangpingxue"), [2, 3])


func test_every_habit_tier_has_name_and_desc_from_data() -> void:
	## 9 条羁绊每条 tier 都要有中文 name/desc；desc 必须玩家可读（无代码词/秒/强弱评分），
	## 且 SkillInfoCopy 的 tier2 文案直接来自 data/habits（不再硬编码）。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var code_word := RegEx.new()
	code_word.compile("[A-Za-z]+_[A-Za-z_]+")
	for habit_id in catalog.habit_ids():
		var habit: Dictionary = catalog.get_habit(habit_id)
		assert_false(str(habit.get("blurb", "")).strip_edges().is_empty(), "%s 缺少 blurb" % habit_id)
		for tier in habit.get("tiers", []):
			var name := str(tier.get("name", "")).strip_edges()
			var desc := str(tier.get("desc", "")).strip_edges()
			assert_false(name.is_empty(), "%s %d 档缺少 name" % [habit_id, int(tier.get("count", 0))])
			assert_false(desc.is_empty(), "%s %d 档缺少 desc" % [habit_id, int(tier.get("count", 0))])
			assert_null(code_word.search(name), "%s 档位名出现代码词：%s" % [habit_id, name])
			assert_null(code_word.search(desc), "%s 档位 desc 出现代码词：%s" % [habit_id, desc])
			assert_true(desc.find("秒") < 0, "%s 档位 desc 出现非拍子制「秒」" % habit_id)
			assert_true(
				desc.find("强") < 0 and desc.find("弱") < 0, "%s 档位 desc 不做强弱评分：%s" % [habit_id, desc]
			)
	var info := SkillInfoCopy.build(catalog, "owl_tilt", 1, {})
	var found_nap := false
	for h in info.get("habits", []):
		if str((h as Dictionary).get("id", "")) != "nap":
			continue
		found_nap = true
		var low := (catalog.get_habit("nap")["tiers"] as Array)[0] as Dictionary
		assert_eq(str((h as Dictionary).get("tier2", "")), "2 件：%s" % str(low["desc"]))
	assert_true(found_nap, "猫头鹰歪头应带 nap 习性")


func _tier_counts(catalog: UnitCatalog, habit_id: String) -> Array:
	var out: Array = []
	for tier in catalog.get_habit(habit_id).get("tiers", []):
		out.append(int(tier["count"]))
	out.sort()
	return out
