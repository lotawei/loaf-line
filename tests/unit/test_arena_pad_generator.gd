extends GutTest

## 回归：敌方土墩与我方草墩走同一个代码生成器（ArenaPadsDraw），只按 arena_layout.json
## 的 pad_art.sides 覆盖参数 + pad_art.colors 换配色；底图只负责草地/栅栏，不烘焙任何土墩。


func test_enemy_and_player_use_same_generator_with_json_side_params() -> void:
	var pads := ArenaPadsDraw.new()
	add_child_autofree(pads)
	assert_eq(pads.pad_count("enemy"), 5, "敌方 5 个土墩由 ArenaPadsDraw 生成")
	assert_eq(pads.pad_count("player"), 5, "我方 5 个草墩由同一个 ArenaPadsDraw 生成")
	var enemy_specs: Array = pads.pad_specs("enemy")
	var player_specs: Array = pads.pad_specs("player")
	assert_eq(str((enemy_specs[0] as Dictionary)["side"]), "enemy")
	assert_eq(str((player_specs[0] as Dictionary)["side"]), "player")
	for spec in enemy_specs + player_specs:
		assert_true((spec as Dictionary).has("center"), "草墩中心来自 JSON 站位")
		assert_true((spec as Dictionary).has("half"), "草墩半轴来自 JSON 站位")


func test_side_params_and_colors_live_in_arena_layout_json() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(ArenaLayout.PATH))
	assert_true(raw is Dictionary, "arena_layout.json 可解析")
	if not (raw is Dictionary):
		return
	var art: Dictionary = (raw as Dictionary).get("pad_art", {}) as Dictionary
	var sides: Dictionary = art.get("sides", {}) as Dictionary
	assert_true(sides.has("enemy") and sides.has("player"), "pad_art.sides 同时给敌我参数")
	var colors: Dictionary = art.get("colors", {}) as Dictionary
	assert_true(colors.has("enemy") and colors.has("player"), "pad_art.colors 同时给敌我配色")
	var enemy_art := ArenaLayout.pad_art_for("enemy")
	var player_art := ArenaLayout.pad_art_for("player")
	assert_eq(int(enemy_art["wall_px"]), 15, "敌方土墩壁厚来自 JSON")
	assert_eq(int(player_art["wall_px"]), 13, "我方草墩壁厚来自 JSON")
	assert_ne(int(enemy_art["wall_px"]), int(player_art["wall_px"]), "敌我参数可以不同")
	assert_eq(int(enemy_art["blade_count"]), 9, "敌方草叶数量来自 JSON")
	assert_eq(int(player_art["blade_count"]), 14, "我方草叶数量来自 JSON")
	assert_eq(int(enemy_art["seed"]), int(player_art["seed"]), "敌我共用同一 seed 基准")
	var enemy_top := str(((enemy_art["colors"] as Dictionary)["enemy"] as Dictionary)["top"])
	var player_top := str(((player_art["colors"] as Dictionary)["player"] as Dictionary)["top"])
	assert_ne(enemy_top, player_top, "棕土墩 vs 绿草墩配色不同")
	assert_eq(
		str(((enemy_art["colors"] as Dictionary)["enemy"] as Dictionary)["wall"]),
		"#8A603E",
		"敌方土色来自 JSON"
	)
	assert_eq(
		str(((player_art["colors"] as Dictionary)["player"] as Dictionary)["top"]),
		"#8CC061",
		"我方草色来自 JSON"
	)
