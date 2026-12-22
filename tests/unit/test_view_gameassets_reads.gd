extends GutTest

## view 层与 sim 余下的只读 JSON 读取已迁到 GameAssets.json：
## - 每个读取口都命中 GameAssets._json_cache（改盘后显式 GameAssets.clear_cache() 重读）；
## - 产出与直接读原表一致；缺失路径静默回落（不 push_error）；坏 JSON 返回 {} / 兜底值不崩。

const TMP_BAD := "user://view_reads_bad.json"
const TMP_FLIP := "user://view_reads_flip.json"
const TMP_MOD_DIR := "user://view_reads_mod_dir"
const TMP_FILES := [TMP_BAD, TMP_FLIP]


func before_each() -> void:
	GameAssets.clear_cache()
	_reset_view_caches()
	_cleanup()


func after_each() -> void:
	_reset_view_caches()
	GameAssets.clear_cache()
	_cleanup()


func _reset_view_caches() -> void:
	UiThemeConfig.reset()
	StarAura.clear_cache()
	StarBadge.clear_cache()
	VfxTier.clear_cache()
	HpBarFx.clear_cache()
	StoryCopy.reset()
	HabitBadge.reset()
	SkillCastTiming.clear_cache()
	ArenaLayout.reload()
	FloatNumberStyle.reset()
	UnitMotion.clear_cache()


func _cleanup() -> void:
	for path in TMP_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var abs_dir := ProjectSettings.globalize_path(TMP_MOD_DIR)
	if DirAccess.dir_exists_absolute(abs_dir):
		for file_name in DirAccess.get_files_at(abs_dir):
			DirAccess.remove_absolute(abs_dir.path_join(file_name))
		DirAccess.remove_absolute(abs_dir)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(f, "临时文件应可写：%s" % path)
	f.store_string(text)
	f.close()


func _raw(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_true(parsed is Dictionary, "直接读原表应是 JSON 对象：%s" % path)
	return parsed as Dictionary


func test_view_and_sim_reads_all_hit_game_assets_cache() -> void:
	UiFormalCopy.all_strings()
	StarAura.table()
	FloatNumberStyle.config()
	UiThemeConfig.load_data("res://data/ui/theme.json")
	SkillCastTiming.unit_for_skill("yawn")
	SkillCastTiming.family_for_skill("yawn")
	HpBarFx.config()
	UnitRig.anim_data("capybara_drift")
	VfxTier.table()
	StoryCopy.beats()
	HabitBadge.spec("nap")
	ArenaLayout.config()
	StarBadge.table()
	UnitMotion.config()
	UnitSprites.load_animation_meta("snore_cotton")
	Balance.load_tables(true)
	var catalog := UnitCatalog.new()
	catalog.load_all()
	RollModifierFactory.load_dir("res://data/roll_modifiers", catalog.unit_ids(), catalog)
	var cache: Dictionary = GameAssets._json_cache
	for path in [
		"res://data/habits/nap.json",
		"res://data/events/catnip_tea.json",
		"res://data/ui/habit_badges.json",
		"res://data/vfx/star_aura.json",
		"res://data/vfx/float_number.json",
		"res://data/ui/theme.json",
		"res://data/units/snore_cotton.json",
		"res://data/vfx/skill_yawn.json",
		"res://data/vfx/hp_feedback.json",
		"res://data/anim/capybara_drift.json",
		"res://data/vfx/tiers.json",
		"res://data/story/beats.json",
		"res://data/story/roster_lines.json",
		"res://data/ui/arena_layout.json",
		"res://data/vfx/star_badge.json",
		"res://data/vfx/flat_motion.json",
		"res://art/units/snore_cotton/animation.json",
		"res://data/balance/economy.json",
		"res://data/balance/tuning.json",
		"res://data/roll_modifiers/force_unit_ticket.json",
	]:
		assert_true(cache.has(path), "应经 GameAssets.json 读：%s" % path)


func test_migrated_outputs_match_raw_tables() -> void:
	var raw_beats: Dictionary = _raw("res://data/story/beats.json").get("beats", {})
	var beat_ids: Array = StoryCopy.beats().keys()
	var raw_ids: Array = raw_beats.keys()
	beat_ids.sort()
	raw_ids.sort()
	assert_eq(beat_ids, raw_ids, "叙事节拍 id 与原表一致")
	assert_eq(StarAura.table(), _raw("res://data/vfx/star_aura.json"), "星阶光环表与原表一致")
	assert_eq(ArenaLayout.config(), _raw("res://data/ui/arena_layout.json"), "棋盘布局与原表一致")
	assert_eq(
		UnitRig.anim_data("capybara_drift"),
		_raw("res://data/anim/capybara_drift.json"),
		"分件动画原始表与原表一致"
	)
	var badges := _raw("res://data/ui/habit_badges.json")
	assert_eq(
		str(HabitBadge.spec("nap")["color"]), str(badges["habits"]["nap"]["color"]), "习性小标配色与原表一致"
	)
	var anim_meta := UnitSprites.load_animation_meta("snore_cotton")
	assert_eq(anim_meta, _raw("res://art/units/snore_cotton/animation.json"), "旧像素动画表一致")
	assert_eq(
		Balance._read_json("res://data/balance/economy.json"),
		_raw("res://data/balance/economy.json"),
		"经济调参表一致"
	)


func test_missing_paths_fall_back_without_error() -> void:
	assert_eq(Balance._read_json("user://view_reads_no_such.json"), {}, "缺失调参表静默返回 {}")
	assert_eq(StoryCopy._read_dict("user://view_reads_no_such.json"), {}, "缺失叙事表返回 {}")
	assert_eq(UnitRig.anim_data("no_such_unit_zz"), {}, "缺失动画表返回 {}")
	assert_eq(StoryCopy._read_dict("res://data/story/__not_there__.json"), {}, "缺失文件返回 {}")
	var merged := UiThemeConfig.load_data("user://view_reads_no_such.json")
	assert_eq(int(merged["font_size"]["body"]), 16, "缺失主题回退内置默认")


func test_bad_json_returns_empty_and_clear_cache_rereads() -> void:
	_write(TMP_BAD, "{oops")
	assert_eq(Balance._read_json(TMP_BAD), {}, "坏 JSON 返回 {}")
	assert_push_error("GameAssets")
	GameAssets.clear_cache()
	_write(TMP_FLIP, '{"x": 1}')
	assert_eq(Balance._read_json(TMP_FLIP), {"x": 1.0}, "合法 JSON 正常读出")
	_write(TMP_FLIP, '{"x": 2}')
	assert_eq(Balance._read_json(TMP_FLIP), {"x": 1.0}, "未 clear_cache 时命中 GameAssets 缓存")
	GameAssets.clear_cache()
	assert_eq(Balance._read_json(TMP_FLIP), {"x": 2.0}, "clear_cache 后重读盘")


func test_ui_formal_copy_reads_habits_events_badges_via_game_assets() -> void:
	var strings := UiFormalCopy.all_strings()
	var habit := _raw("res://data/habits/nap.json")
	assert_true(strings.has(str(habit["name"])), "习性名应收进正式文案表")
	var event := _raw("res://data/events/catnip_tea.json")
	assert_true(strings.has(str(event["name"])), "事件名应收进正式文案表")
	var badges := _raw("res://data/ui/habit_badges.json")
	var glyph := str(badges["habits"]["nap"]["glyph"])
	assert_true(strings.has(glyph), "习性小标 glyph 应收进正式文案表")
	var cache: Dictionary = GameAssets._json_cache
	assert_true(cache.has("res://data/habits/nap.json"), "习性读取走 GameAssets")
	assert_true(cache.has("res://data/events/catnip_tea.json"), "事件读取走 GameAssets")
	assert_true(cache.has("res://data/ui/habit_badges.json"), "小标配置读取走 GameAssets")


func test_roll_modifier_factory_load_dir_reports_bad_json_through_game_assets() -> void:
	var abs_dir := ProjectSettings.globalize_path(TMP_MOD_DIR)
	assert_eq(DirAccess.make_dir_recursive_absolute(abs_dir), OK, "临时目录应可建")
	_write(TMP_MOD_DIR.path_join("bad.json"), "{oops")
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var result := RollModifierFactory.load_dir(TMP_MOD_DIR, catalog.unit_ids(), catalog)
	assert_push_error("GameAssets")
	assert_eq(result["modifiers"], [], "坏 JSON 不产出 modifier")
	assert_eq(result["errors"].size(), 1, "坏 JSON 记一条错误")
	assert_true(str(result["errors"][0]).contains("bad.json: 不是 JSON 对象"), "错误文案保持原契约")
	var cache: Dictionary = GameAssets._json_cache
	assert_true(cache.has("user://view_reads_mod_dir/bad.json"), "load_dir 读取走 GameAssets")
