extends GutTest

## 六种习性系伤数据字段定齐，从 data/habits 加载。


func test_six_habits_loaded_with_tiers_and_effects() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var expected := ["nap", "glutton", "fluffy", "soggy", "lively", "playdead"]
	assert_eq(catalog.habit_ids().size(), 6, "应有六种习性系伤")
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


func _tier_counts(catalog: UnitCatalog, habit_id: String) -> Array:
	var out: Array = []
	for tier in catalog.get_habit(habit_id).get("tiers", []):
		out.append(int(tier["count"]))
	out.sort()
	return out
