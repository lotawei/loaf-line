extends GutTest

## 六只瘦循环棋子数据字段定齐，从 data/ 加载，不写死在系统里。


func test_lean_loop_roster_has_six_named_units_with_stats_and_skills() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var expected := [
		"snore_cotton",
		"possum_flop",
		"hamster_cheek",
		"corgi_wiggle",
		"otter_towel",
		"sparrow_chorus",
	]
	assert_eq(catalog.unit_ids().size(), 6, "瘦循环恰好六只棋子")
	for unit_id in expected:
		assert_true(catalog.has_unit(unit_id), "缺少棋子 %s" % unit_id)
		var unit: Dictionary = catalog.get_unit(unit_id)
		assert_true(unit.has("name"), "%s 要有中文名" % unit_id)
		assert_true(unit.has("atk"), "%s 要有攻" % unit_id)
		assert_true(unit.has("hp"), "%s 要有血" % unit_id)
		assert_true(unit.has("preferred_row"), "%s 要有站位偏好" % unit_id)
		assert_true(unit.has("habits"), "%s 要有习性标签" % unit_id)
		assert_true(unit.has("skill_id"), "%s 要有技能引用" % unit_id)
		assert_true(catalog.has_skill(unit["skill_id"]), "%s 技能数据缺失" % unit_id)


func test_lean_loop_stats_match_design_draft() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	assert_eq(catalog.get_unit("snore_cotton")["atk"], 2)
	assert_eq(catalog.get_unit("snore_cotton")["hp"], 5)
	assert_eq(catalog.get_unit("snore_cotton")["name"], "呼噜棉棉")
	assert_eq(catalog.get_unit("possum_flop")["atk"], 2)
	assert_eq(catalog.get_unit("possum_flop")["hp"], 4)
	assert_eq(catalog.get_unit("hamster_cheek")["atk"], 2)
	assert_eq(catalog.get_unit("hamster_cheek")["hp"], 3)
	assert_eq(catalog.get_unit("corgi_wiggle")["atk"], 2)
	assert_eq(catalog.get_unit("corgi_wiggle")["hp"], 4)
	assert_eq(catalog.get_unit("otter_towel")["atk"], 2)
	assert_eq(catalog.get_unit("otter_towel")["hp"], 5)
	assert_eq(catalog.get_unit("sparrow_chorus")["atk"], 3)
	assert_eq(catalog.get_unit("sparrow_chorus")["hp"], 3)
