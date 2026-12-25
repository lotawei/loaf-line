extends GutTest

## story-copy-data-extract：view/story_copy.gd（399 行）的叙事数据加载 / 本地化查表块
## 拆到 view/story_copy_data.gd 后的行为契约。
## 只验证原样搬迁（读表结果 / story id 模板与覆写 / 薄委托同源 / 常量别名 / 源码红线）。

const HOST_SRC := "res://view/story_copy.gd"
const HELPER_SRC := "res://view/story_copy_data.gd"
const POOL_PATH := "res://data/roster/pool_24.json"
const HOST_MAX_LINES := 300
## 验收原估 helper ≤140 不可达：ending_of / lesson_of（本地化查表）一并迁入后原样搬迁即 164 行。
const HELPER_MAX_LINES := 170

const EN_CONTENT := {
	"habits": {"laoyoutiao": {"name": "Old Hand"}},
	"story":
	{
		"ending_run_clear_park_ranger": {"main": "Leaves rustled.", "sub": "Ranger: steady."},
		"lesson_run_clear": {"text": "Lesson: steady steps."},
		"beat_star3": {"speaker": "Trainer", "line": "Star 3! {name} stepped up."},
		"beat_round_open_1": {"line": "Take your time."},
		"beat_losing_streak_2": {"line": "Two losses, no shame."},
		"beat_match_point": {"line": "One more win."},
	},
}


func before_each() -> void:
	I18n.reset()
	StoryCopy.reset()


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _pool_ids() -> Array:
	var doc := GameAssets.json(POOL_PATH)
	var ids: Array = []
	for entry in doc.get("units", []):
		ids.append(str(entry))
	return ids


func test_read_dict_missing_and_real() -> void:
	assert_eq(StoryCopyData.read_dict("user://story_copy_data_no_such.json"), {}, "缺失路径返回 {}")
	assert_eq(StoryCopyData.read_dict("res://data/story/__not_there__.json"), {}, "缺失 res 文件返回 {}")
	var doc := StoryCopyData.read_dict("res://data/story/endings.json")
	assert_true(doc.has("endings"), "真实叙事表读回字典（含 endings）")
	assert_true(doc.has("lesson"), "真实叙事表读回字典（含 lesson）")


func test_load_roster_cards_events_baseline() -> void:
	var roster := StoryCopyData.load_roster()
	var pool_ids := _pool_ids()
	assert_eq(pool_ids.size(), 24, "24 池读表")
	for uid in pool_ids:
		assert_true(roster.has(str(uid)), "roster_lines 覆盖池内 %s" % str(uid))
		assert_ne(str(roster.get(str(uid), "")), "", "roster_lines %s 非空" % str(uid))
	var cards := StoryCopyData.load_cards()
	var catalog := _catalog()
	for hid in catalog.habit_ids():
		assert_true(cards.has(str(hid)), "habit_cards 覆盖习性 %s" % str(hid))
		assert_true((cards[str(hid)] as Dictionary).has("title"), "感悟卡有 title")
		assert_true((cards[str(hid)] as Dictionary).has("line"), "感悟卡有 line")
	var events := StoryCopyData.load_events()
	assert_eq(events.size(), 5, "5 件事件全读到（按 id 收表）")
	for event_id in ["box_delivery", "nap_bell", "catnip_tea", "shower", "treat_sale"]:
		assert_true(events.has(event_id), "事件 %s 在表" % event_id)
		var ev: Dictionary = events[event_id]
		assert_ne(str(ev.get("flavor_accept", "")), "", "事件 %s flavor_accept 非空" % event_id)
		assert_ne(str(ev.get("flavor_skip", "")), "", "事件 %s flavor_skip 非空" % event_id)


func test_load_tables_assembles_all_six() -> void:
	var tables := StoryCopyData.load_tables()
	for key in ["roster", "endings", "cards", "intro", "events", "beats"]:
		assert_true(tables.has(key), "load_tables 含 %s" % key)
	assert_eq(tables["roster"], StoryCopyData.load_roster(), "roster 同源")
	assert_eq(tables["cards"], StoryCopyData.load_cards(), "cards 同源")
	assert_eq(tables["events"], StoryCopyData.load_events(), "events 同源")
	var beats: Dictionary = tables["beats"]
	for key in ["round_open", "match_point", "losing_streak", "star3"]:
		assert_true(beats.has(key), "beats 含 %s" % key)
	assert_true(((tables["intro"] as Dictionary).get("leaders", {}) as Dictionary).size() >= 3)


func test_localize_beats_story_ids_and_overrides() -> void:
	var table := {
		"round_open":
		{
			"1": {"speaker": "我", "line": "开场一"},
			"3": {"line": "开场三"},
		},
		"match_point": {"speaker": "我", "line": "差一胜"},
		"losing_streak":
		[
			{"losses": 2, "line": "两连败"},
			{"losses": 3, "line": "三连败"},
			"junk",
		],
		"star3": {"speaker": "我", "line": "{name} 三星"},
	}
	StoryCopyData.localize_beats(table)
	assert_eq(str((table["round_open"] as Dictionary)["1"]["line"]), "开场一", "zh_CN 回退原文")
	assert_eq(str((table["round_open"] as Dictionary)["1"]["speaker"]), "我", "zh_CN speaker 原文")

	I18n.install_content("en_US", EN_CONTENT)
	assert_true(I18n.set_locale("en_US"), "注入 en_US 表后能切换")
	StoryCopyData.localize_beats(table)
	assert_eq(
		str((table["round_open"] as Dictionary)["1"]["line"]), "Take your time.", "round_open 覆写"
	)
	assert_eq(str((table["round_open"] as Dictionary)["1"]["speaker"]), "我", "缺译字段回退原文")
	assert_eq(str((table["round_open"] as Dictionary)["3"]["line"]), "开场三", "无覆写 key 回退原文")
	assert_eq(str((table["match_point"] as Dictionary)["line"]), "One more win.", "match_point 覆写")
	assert_eq(
		str((table["losing_streak"] as Array)[0]["line"]),
		"Two losses, no shame.",
		"losing_streak 覆写"
	)
	assert_eq(str((table["losing_streak"] as Array)[1]["line"]), "三连败", "losing_streak 缺译回退")
	assert_eq(str((table["star3"] as Dictionary)["speaker"]), "Trainer", "star3 speaker 覆写")
	assert_eq(
		str((table["star3"] as Dictionary)["line"]), "Star 3! {name} stepped up.", "star3 line 覆写"
	)

	var single := {"speaker": "我", "line": "一条"}
	StoryCopyData.localize_beat_entry(single, "beat_star3")
	assert_eq(str(single["speaker"]), "Trainer", "单条 story id 模板直接可覆写")
	StoryCopyData.localize_beat_entry("junk", "beat_star3")
	StoryCopyData.localize_beat_entry({"line": ""}, "beat_star3")
	assert_true(true, "非字典 / 空文本条目安全跳过不崩")


func test_ending_and_lesson_localization() -> void:
	var endings := StoryCopyData.read_dict("res://data/story/endings.json")
	var zh_clear := StoryCopyData.ending_of(endings, "park_ranger", true)
	assert_ne(str(zh_clear.get("main", "")), "", "zh 胜场结局有主句")
	assert_ne(str(zh_clear.get("sub", "")), "", "zh 胜场结局有副句")
	assert_eq(StoryCopyData.ending_of(endings, "no_such_leader", true), {}, "未知带队人返回 {}")
	assert_eq(StoryCopyData.ending_of({}, "park_ranger", true), {}, "空表返回 {}")
	assert_ne(StoryCopyData.lesson_of(endings, true), "", "zh 胜场总结句非空")
	assert_eq(StoryCopyData.lesson_of({}, false), "", "空表 lesson 返回空串")

	I18n.install_content("en_US", EN_CONTENT)
	assert_true(I18n.set_locale("en_US"), "切 en_US")
	var en_clear := StoryCopyData.ending_of(endings, "park_ranger", true)
	assert_eq(str(en_clear.get("main", "")), "Leaves rustled.", "结局主句覆写")
	assert_eq(str(en_clear.get("sub", "")), "Ranger: steady.", "结局副句覆写")
	var en_over := StoryCopyData.ending_of(endings, "park_ranger", false)
	assert_ne(str(en_over.get("main", "")), "", "败场结局缺译回退原文")
	assert_eq(StoryCopyData.lesson_of(endings, true), "Lesson: steady steps.", "总结句覆写")


func test_active_tier_and_habit_name() -> void:
	var catalog := _catalog()
	assert_eq(StoryCopyData.active_tier(catalog, "fluffy", 0), 0, "0 只未激活")
	assert_eq(StoryCopyData.active_tier(catalog, "fluffy", 1), 0, "1 只未达 2 档门槛")
	assert_eq(StoryCopyData.active_tier(catalog, "fluffy", 2), 2, "2 只到一档")
	assert_eq(StoryCopyData.active_tier(catalog, "fluffy", 3), 2, "3 只仍一档")
	assert_eq(StoryCopyData.active_tier(catalog, "fluffy", 4), 4, "4 只到二档")
	assert_eq(StoryCopyData.active_tier(catalog, "fluffy", 99), 4, "超量封顶最高档")
	assert_eq(str(StoryCopyData.habit_name(catalog, "fluffy")), "毛茸茸", "zh 习性名读表")
	assert_eq(str(StoryCopyData.habit_name(null, "fluffy")), "fluffy", "null catalog 回落 habit_id")

	I18n.install_content("en_US", EN_CONTENT)
	assert_true(I18n.set_locale("en_US"), "切 en_US")
	assert_eq(str(StoryCopyData.habit_name(catalog, "laoyoutiao")), "Old Hand", "习性名覆写")


func test_thin_delegates_same_source_and_const_aliases() -> void:
	assert_eq(StoryCopy.STORY_DIR, StoryCopyData.STORY_DIR, "STORY_DIR 别名同源")
	assert_eq(StoryCopy.EVENTS_DIR, StoryCopyData.EVENTS_DIR, "EVENTS_DIR 别名同源")
	assert_eq(StoryCopy.STORY_DIR, "res://data/story", "STORY_DIR 真值不变")
	assert_eq(StoryCopy.EVENTS_DIR, "res://data/events", "EVENTS_DIR 真值不变")
	var probe := "res://data/story/endings.json"
	assert_eq(StoryCopy._read_dict(probe), StoryCopyData.read_dict(probe), "_read_dict 薄委托同源")
	assert_eq(StoryCopy._load_roster(), StoryCopyData.load_roster(), "_load_roster 薄委托同源")
	assert_eq(StoryCopy._load_cards(), StoryCopyData.load_cards(), "_load_cards 薄委托同源")
	assert_eq(StoryCopy._load_events(), StoryCopyData.load_events(), "_load_events 薄委托同源")
	var a := StoryCopy.beats()
	var b: Dictionary = StoryCopyData.load_tables()["beats"]
	StoryCopyData.localize_beats(b)
	assert_eq(a, b, "beats() 经 _localize_beats 薄委托与 helper 直调一致")
	var catalog := _catalog()
	assert_eq(
		StoryCopy._active_tier(catalog, "fluffy", 4),
		StoryCopyData.active_tier(catalog, "fluffy", 4),
		"_active_tier 薄委托同源"
	)
	assert_eq(
		StoryCopy._habit_name(catalog, "fluffy"),
		StoryCopyData.habit_name(catalog, "fluffy"),
		"_habit_name 薄委托同源"
	)


func test_source_contract_and_line_budget() -> void:
	var host := FileAccess.get_file_as_string(HOST_SRC)
	var helper := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(host, "", "宿主源码可读")
	assert_ne(helper, "", "helper 源码可读")
	var host_lines := host.split("\n").size()
	var helper_lines := helper.split("\n").size()
	assert_lte(
		host_lines, HOST_MAX_LINES, "story_copy.gd ≤ %d 行（实 %d）" % [HOST_MAX_LINES, host_lines]
	)
	assert_lte(
		helper_lines,
		HELPER_MAX_LINES,
		"story_copy_data.gd ≤ %d 行（实 %d）" % [HELPER_MAX_LINES, helper_lines]
	)
	assert_true(helper.contains("class_name StoryCopyData"), "helper 声明 class_name")
	for line in helper.split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		var bare := line.replace("StoryCopyData", "")
		assert_false(bare.contains("StoryCopy"), "helper 代码行不反向引用宿主：%s" % line)
	for fn in [
		"static func read_dict(",
		"static func load_roster(",
		"static func load_cards(",
		"static func load_events(",
		"static func load_tables(",
		"static func localize_beats(",
		"static func localize_beat_entry(",
	]:
		assert_true(helper.contains(fn), "helper 提供 %s" % fn)
	assert_true(
		helper.contains("static func") and not helper.contains("\nfunc "), "helper 全 static"
	)
	for delegate in [
		"StoryCopyData.load_roster()",
		"StoryCopyData.load_cards()",
		"StoryCopyData.load_events()",
		"StoryCopyData.read_dict(path)",
		"StoryCopyData.localize_beats(table)",
		"StoryCopyData.localize_beat_entry(raw, story_id)",
		"StoryCopyData.load_tables()",
		"StoryCopyData.active_tier(catalog, habit_id, count)",
		"StoryCopyData.habit_name(catalog, habit_id)",
		"StoryCopyData.ending_of(_endings, leader_id, won)",
		"StoryCopyData.lesson_of(_endings, won)",
	]:
		assert_true(host.contains(delegate), "宿主薄委托调 %s" % delegate)
	for public_fn in [
		"static func reset()",
		"static func beats()",
		"static func roster_line(",
		"static func ending(",
		"static func lesson(",
		"static func habit_card(",
		"static func habit_snapshot(",
		"static func pick_habit_card(",
		"static func pick_bond_bonus(",
		"static func representative_unit(",
		"static func settle_line(",
		"static func event_flavor(",
		"static func intro_lines(",
	]:
		assert_true(host.contains(public_fn), "宿主保留 %s" % public_fn)
