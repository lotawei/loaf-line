extends GutTest

## catalog 读取已迁到 GameAssets.json：数据产出零差异、走 GameAssets 缓存（改盘后显式 clear_cache）、
## 缺失路径先 exists 再读不报错、坏 JSON 返回 {}（GameAssets 只 push_error 一次）。

const TMP_BAD_JSON := "user://catalog_gameassets_bad.json"
const TMP_NON_DICT_JSON := "user://catalog_gameassets_nondict.json"
const TMP_PATHS := [TMP_BAD_JSON, TMP_NON_DICT_JSON]


func before_each() -> void:
	GameAssets.clear_cache()
	_remove_tmp_files()


func after_each() -> void:
	GameAssets.clear_cache()
	_remove_tmp_files()


func _remove_tmp_files() -> void:
	for path in TMP_PATHS:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_tmp(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file, "临时文件应可写：%s" % path)
	file.store_string(text)
	file.close()


func test_unit_catalog_loads_through_game_assets_cache() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	assert_true(
		GameAssets._json_cache.has("res://data/units/snore_cotton.json"), "棋子定义应经 GameAssets.json 读"
	)
	assert_true(
		GameAssets._json_cache.has("res://data/skills/yawn.json"), "技能定义应经 GameAssets.json 读"
	)
	assert_true(
		GameAssets._json_cache.has("res://data/habits/nap.json"), "习性定义应经 GameAssets.json 读"
	)
	assert_eq(str(catalog.get_unit("snore_cotton").get("name", "")), "呼噜棉棉")
	assert_eq(int(catalog.get_unit("snore_cotton").get("atk", -1)), 2)
	assert_eq(catalog.unit_ids().size(), 42)
	assert_eq(catalog.habit_ids().size(), 9)


func test_other_catalogs_load_through_game_assets_cache() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	var events := ShopEventCatalog.new()
	events.load_all()
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	var combos := ComboCatalog.new()
	combos.load_all()
	assert_true(
		GameAssets._json_cache.has("res://data/items/bandage.json"), "饰品应经 GameAssets.json 读"
	)
	assert_true(
		GameAssets._json_cache.has("res://data/events/nap_bell.json"), "事件应经 GameAssets.json 读"
	)
	assert_true(
		GameAssets._json_cache.has("res://data/leaders/park_ranger.json"), "带队人应经 GameAssets.json 读"
	)
	assert_true(
		GameAssets._json_cache.has("res://data/combos/group_nap.json"), "组合应经 GameAssets.json 读"
	)
	assert_eq(items.all_ids().size(), 12, "data/items 全量 12 件（含 old_box）")
	assert_eq(events.all_ids().size(), 5)
	assert_eq(leaders.all_ids().size(), 3)
	assert_eq(combos.combo_ids().size(), 8)
	assert_true(leaders.has_leader("park_ranger"))
	assert_true(combos.has_combo("group_nap"))
	assert_eq(str(leaders.get_leader("park_ranger").get("id", "")), "park_ranger")


func test_catalog_outputs_match_direct_game_assets_json() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var raw_unit := GameAssets.json("res://data/units/snore_cotton.json")
	var unit := catalog.get_unit("snore_cotton")
	assert_eq(str(unit.get("id", "")), str(raw_unit.get("id", "")))
	assert_eq(str(unit.get("name", "")), str(raw_unit.get("name", "")))
	assert_eq(unit.get("habits", []), raw_unit.get("habits", []))
	assert_eq(int(unit.get("hp", -1)), int(raw_unit.get("hp", -1)))
	var raw_skill := GameAssets.json("res://data/skills/yawn.json")
	assert_eq(catalog.get_skill("yawn"), raw_skill, "技能定义与直接读表一致")
	var events := ShopEventCatalog.new()
	events.load_all()
	assert_eq(events.get_event("nap_bell"), GameAssets.json("res://data/events/nap_bell.json"))
	var items := ItemCatalog.new()
	items.load_all()
	assert_eq(items.get_item("bandage"), GameAssets.json("res://data/items/bandage.json"))


func test_roster_catalog_uses_game_assets_and_clear_cache_rereads() -> void:
	var pool := RosterCatalog.pool_ids("pool_24")
	assert_eq(pool.size(), 24)
	assert_true(
		GameAssets._json_cache.has("res://data/roster/pool_24.json"), "池子表应经 GameAssets.json 读"
	)
	var reserve := RosterCatalog.reserve_ids()
	assert_gt(reserve.size(), 0)
	assert_true(GameAssets._json_cache.has("res://data/roster/reserve.json"))
	GameAssets.clear_cache()
	assert_eq(RosterCatalog.pool_ids("pool_24"), pool, "clear_cache 后重读结果一致")
	assert_true(GameAssets._json_cache.has("res://data/roster/pool_24.json"))


func test_missing_paths_return_empty_without_errors() -> void:
	assert_eq(UnitCatalog.new()._read_json("res://data/units/__no_such_unit__.json"), {})
	assert_eq(ComboCatalog.new()._read_json("res://data/combos/__no_such_combo__.json"), {})
	assert_eq(RosterCatalog.pool_ids("__no_such_pool__"), [])
	assert_eq(get_errors().size(), 0, "缺失文件先 exists 再读，不应 push_error")


func test_bad_json_returns_empty_dictionary() -> void:
	_write_tmp(TMP_BAD_JSON, "{oops")
	assert_eq(UnitCatalog.new()._read_json(TMP_BAD_JSON), {})
	assert_push_error("GameAssets")
	GameAssets.clear_cache()
	_write_tmp(TMP_NON_DICT_JSON, "[1, 2]")
	assert_eq(ComboCatalog.new()._read_json(TMP_NON_DICT_JSON), {})
	assert_push_error("根节点不是字典")
