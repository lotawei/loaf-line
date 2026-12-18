extends GutTest

## 叙事数据（data/story + data/events flavor）：
## roster_lines 覆盖 24 只池内棋子、endings 覆盖胜/败×3 带队人、habit_cards 覆盖 9 条习性、
## intro 3 位带队人、5 件事件都有 flavor_accept/skip 且机制字段一字未动；全部 JSON 可解析。

const STORY_DIR := "res://data/story"
const EVENTS_DIR := "res://data/events"
const POOL_PATH := "res://data/roster/pool_24.json"
const STAGE_PATH := "res://data/stages/runs/stage_1.json"
const BADGES_PATH := "res://data/ui/habit_badges.json"
const LEADERS := ["bath_lifeguard", "park_ranger", "warm_pad_keeper"]
const ROSTER_MAX_CHARS := 28
const CARD_TITLE_MAX_CHARS := 8
const CARD_LINE_MAX_CHARS := 24

## 事件的机制字段（id/name/summary/accept_cost/effect 一字未动；enabled 随 5 事件全开改 true；flavor 是纯文案）。
const EVENT_MECHANICS := {
	"box_delivery":
	{
		"name": "纸箱到货",
		"summary": "商店出现旧纸箱（2 金）：开场钻进纸箱，1 拍内不可被选为目标（代价：少动一拍）。",
		"accept_cost": 1,
		"effect": "deliver_old_box",
		"enabled": true,
	},
	"nap_bell":
	{
		"name": "集体午睡铃",
		"summary": "下一场双方开场先伸懒腰：下一击 +1 伤，晚半拍出手。",
		"accept_cost": 1,
		"effect": "both_stretch",
		"enabled": true,
	},
	"catnip_tea":
	{
		"name": "猫薄荷茶",
		"summary": "本场午睡哈欠必触发，但开场晚半拍。",
		"accept_cost": 1,
		"effect": "nap_yawn_guaranteed_late",
		"enabled": true,
	},
	"shower":
	{
		"name": "阵雨",
		"summary": "全场开局带「湿」，毛茸茸的掉毛变沉，湿毛海绵线路预热。",
		"accept_cost": 1,
		"effect": "open_wet_all",
		"enabled": true,
	},
	"treat_sale":
	{
		"name": "小鱼干打折",
		"summary": "贪吃单位本回合购买省 1 金。",
		"accept_cost": 1,
		"effect": "glutton_discount_1",
		"enabled": true,
	},
}
const ALLOWED_EVENT_KEYS := [
	"id",
	"name",
	"summary",
	"accept_cost",
	"effect",
	"enabled",
	"battle_notice",
	"flavor_accept",
	"flavor_skip",
	"state",
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _json(path: String) -> Dictionary:
	assert_true(FileAccess.file_exists(path), "缺文件 %s" % path)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "%s 须是 JSON 对象" % path)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


func _pool_units() -> Array:
	var doc := _json(POOL_PATH)
	var units: Variant = doc.get("units", [])
	assert_eq(typeof(units), TYPE_ARRAY)
	return units as Array if typeof(units) == TYPE_ARRAY else []


func test_story_json_files_parse_and_have_schema_version() -> void:
	for name in ["roster_lines.json", "endings.json", "habit_cards.json", "intro.json"]:
		var doc := _json(STORY_DIR.path_join(name))
		assert_eq(int(doc.get("schema_version", 0)), 1, "%s 应有 schema_version=1" % name)


func test_roster_lines_cover_24_pool_units_unique_and_short() -> void:
	var doc := _json(STORY_DIR.path_join("roster_lines.json"))
	var lines: Variant = doc.get("lines", [])
	assert_eq(typeof(lines), TYPE_ARRAY)
	if typeof(lines) != TYPE_ARRAY:
		return
	var pool := _pool_units()
	assert_eq(pool.size(), 24, "池子应是 24 只")
	var seen_ids: Array = []
	var seen_texts: Array = []
	for entry in lines:
		assert_eq(typeof(entry), TYPE_DICTIONARY, "每条应是对象")
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		var unit_id := str(item.get("unit_id", ""))
		var text := str(item.get("text", ""))
		assert_true(unit_id != "", "unit_id 不能为空")
		assert_true(pool.has(unit_id), "%s 不在 pool_24" % unit_id)
		assert_false(seen_ids.has(unit_id), "%s 重复" % unit_id)
		assert_false(seen_texts.has(text), "文案重复：%s" % text)
		assert_true(text != "", "%s 文案不能为空" % unit_id)
		assert_true(text.find("\n") < 0, "%s 应是单行短句" % unit_id)
		assert_true(
			text.length() <= ROSTER_MAX_CHARS,
			"%s 文案 %d 字超过 %d：%s" % [unit_id, text.length(), ROSTER_MAX_CHARS, text]
		)
		seen_ids.append(unit_id)
		seen_texts.append(text)
	assert_eq(lines.size(), 24, "应正好 24 条")
	for unit_id in pool:
		assert_true(seen_ids.has(str(unit_id)), "池内 %s 缺赛后一句" % str(unit_id))


func test_endings_cover_win_and_lose_for_all_three_leaders() -> void:
	var doc := _json(STORY_DIR.path_join("endings.json"))
	var endings: Variant = doc.get("endings", {})
	assert_eq(typeof(endings), TYPE_DICTIONARY)
	if typeof(endings) != TYPE_DICTIONARY:
		return
	var table: Dictionary = endings
	for bucket in ["run_clear", "run_over"]:
		assert_true(table.has(bucket), "缺结局分组 %s" % bucket)
		var by_leader: Variant = table.get(bucket, {})
		assert_eq(typeof(by_leader), TYPE_DICTIONARY)
		if typeof(by_leader) != TYPE_DICTIONARY:
			continue
		for leader_id in LEADERS:
			var raw: Variant = (by_leader as Dictionary).get(leader_id, {})
			assert_eq(typeof(raw), TYPE_DICTIONARY, "%s/%s 缺主副句" % [bucket, leader_id])
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = raw
			assert_true(str(item.get("main", "")) != "", "%s/%s 缺 main" % [bucket, leader_id])
			assert_true(str(item.get("sub", "")) != "", "%s/%s 缺 sub" % [bucket, leader_id])
	var lessons: Variant = doc.get("lesson", {})
	assert_eq(typeof(lessons), TYPE_DICTIONARY)
	if typeof(lessons) == TYPE_DICTIONARY:
		for bucket in ["run_clear", "run_over"]:
			assert_true(str((lessons as Dictionary).get(bucket, "")) != "", "缺 %s 总结句" % bucket)
	var bonds: Variant = doc.get("bond_bonus", [])
	assert_eq(typeof(bonds), TYPE_ARRAY)
	if typeof(bonds) == TYPE_ARRAY:
		var bonus: Array = bonds
		assert_gte(bonus.size(), 3, "彩蛋句 3~4 条")
		assert_lte(bonus.size(), 4, "彩蛋句 3~4 条")
		var catalog := _catalog()
		var seen: Array = []
		for entry in bonus:
			var item: Dictionary = entry
			var habit_id := str(item.get("habit_id", ""))
			assert_true(catalog.has_habit(habit_id), "彩蛋 habit_id 不存在：%s" % habit_id)
			assert_false(seen.has(habit_id), "彩蛋 habit_id 重复：%s" % habit_id)
			assert_gte(int(item.get("min_tier", 0)), 2, "彩蛋档位至少 2 档")
			assert_true(str(item.get("text", "")) != "", "彩蛋句不能为空")
			seen.append(habit_id)


func test_habit_cards_cover_all_nine_habits_with_limits_and_palette() -> void:
	var catalog := _catalog()
	var doc := _json(STORY_DIR.path_join("habit_cards.json"))
	var cards: Variant = doc.get("cards", {})
	assert_eq(typeof(cards), TYPE_DICTIONARY)
	if typeof(cards) != TYPE_DICTIONARY:
		return
	var table: Dictionary = cards
	var habit_ids := catalog.habit_ids()
	assert_eq(habit_ids.size(), 9, "应有 9 条习性")
	var badges: Dictionary = _json(BADGES_PATH).get("habits", {})
	for habit_id in habit_ids:
		var raw: Variant = table.get(habit_id, {})
		assert_eq(typeof(raw), TYPE_DICTIONARY, "%s 缺感悟卡" % habit_id)
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var card: Dictionary = raw
		var title := str(card.get("title", ""))
		var line := str(card.get("line", ""))
		assert_true(title != "", "%s 缺标题" % habit_id)
		assert_true(line != "", "%s 缺感悟" % habit_id)
		assert_true(
			title.length() <= CARD_TITLE_MAX_CHARS, "%s 标题超 %d 字" % [habit_id, CARD_TITLE_MAX_CHARS]
		)
		assert_true(
			line.length() <= CARD_LINE_MAX_CHARS, "%s 感悟超 %d 字" % [habit_id, CARD_LINE_MAX_CHARS]
		)
		var color := str(card.get("color", ""))
		var badge_color := str((badges.get(habit_id, {}) as Dictionary).get("color", ""))
		assert_true(badge_color != "", "%s 缺现有徽章色" % habit_id)
		assert_eq(color, badge_color, "%s 图标色应沿用 habit_badges 现有色板" % habit_id)
	assert_eq(table.size(), 9, "感悟卡正好 9 张")


func test_intro_has_two_lines_per_leader() -> void:
	var doc := _json(STORY_DIR.path_join("intro.json"))
	var leaders: Variant = doc.get("leaders", {})
	assert_eq(typeof(leaders), TYPE_DICTIONARY)
	if typeof(leaders) != TYPE_DICTIONARY:
		return
	for leader_id in LEADERS:
		var raw: Variant = (leaders as Dictionary).get(leader_id, {})
		assert_eq(typeof(raw), TYPE_DICTIONARY, "%s 缺开场" % leader_id)
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lines: Variant = (raw as Dictionary).get("lines", [])
		assert_eq(typeof(lines), TYPE_ARRAY)
		if typeof(lines) != TYPE_ARRAY:
			continue
		assert_eq((lines as Array).size(), 2, "%s 开场应 2 句" % leader_id)
		for line in lines:
			assert_true(str(line) != "", "%s 开场句不能为空" % leader_id)


func test_event_flavors_present_and_mechanics_unchanged() -> void:
	var catalog := ShopEventCatalog.new()
	catalog.load_all()
	var ids := catalog.all_ids()
	assert_eq(ids.size(), 5, "应有 5 件事件")
	assert_eq(
		catalog.enabled_ids(),
		["box_delivery", "catnip_tea", "nap_bell", "shower", "treat_sale"],
		"五条事件全部启用"
	)
	for event_id in ids:
		var ev: Dictionary = catalog.get_event(event_id)
		var expect: Dictionary = EVENT_MECHANICS.get(event_id, {})
		assert_false(expect.is_empty(), "测试表缺 %s" % event_id)
		assert_eq(str(ev.get("name", "")), str(expect.get("name", "")), "%s name 变了" % event_id)
		assert_eq(
			str(ev.get("summary", "")), str(expect.get("summary", "")), "%s summary 变了" % event_id
		)
		assert_eq(
			int(ev.get("accept_cost", -1)),
			int(expect.get("accept_cost", -2)),
			"%s accept_cost 变了" % event_id
		)
		assert_eq(
			str(ev.get("effect", "")), str(expect.get("effect", "")), "%s effect 变了" % event_id
		)
		assert_eq(
			bool(ev.get("enabled", false)),
			bool(expect.get("enabled", false)),
			"%s enabled 变了" % event_id
		)
		var accept_flavor := str(ev.get("flavor_accept", ""))
		var skip_flavor := str(ev.get("flavor_skip", ""))
		assert_true(accept_flavor != "", "%s 缺 flavor_accept" % event_id)
		assert_true(skip_flavor != "", "%s 缺 flavor_skip" % event_id)
		assert_ne(accept_flavor, skip_flavor, "%s 接受/跳过旁白不能一样" % event_id)
		for key in ev.keys():
			assert_true(ALLOWED_EVENT_KEYS.has(str(key)), "%s 出现未知字段 %s" % [event_id, str(key)])
	var stage := _json(STAGE_PATH)
	var events_cfg: Dictionary = stage.get("events", {})
	assert_eq(
		events_cfg.get("enabled", []),
		["box_delivery", "nap_bell", "catnip_tea", "shower", "treat_sale"],
		"stage_1 开启全部 5 个事件"
	)
	assert_eq(int(events_cfg.get("per_round", -1)), 1, "stage_1 per_round 不动")


func test_story_copy_reads_data_and_event_flavors() -> void:
	StoryCopy.reset()
	var catalog := _catalog()
	for unit_id in _pool_units():
		assert_true(StoryCopy.roster_line(str(unit_id)) != "", "StoryCopy 读不到 %s" % str(unit_id))
	assert_eq(StoryCopy.roster_line("bogus_unit"), "")
	for leader_id in LEADERS:
		for won in [true, false]:
			var ending := StoryCopy.ending(leader_id, won)
			assert_true(str(ending.get("main", "")) != "", "%s/%s 结局读不到" % [leader_id, str(won)])
	assert_true(StoryCopy.ending("bogus_leader", true).is_empty())
	assert_true(StoryCopy.lesson(true) != "" and StoryCopy.lesson(false) != "")
	for habit_id in catalog.habit_ids():
		var card := StoryCopy.habit_card(habit_id)
		assert_true(str(card.get("title", "")) != "", "StoryCopy 读不到 %s 感悟卡" % habit_id)
		assert_eq(StoryCopy.intro_lines("bogus_leader").size(), 0, "未知带队人不崩")
	assert_eq(StoryCopy.intro_lines("warm_pad_keeper").size(), 2)
	for event_id in EVENT_MECHANICS.keys():
		assert_true(
			StoryCopy.event_flavor(str(event_id), true) != "", "%s flavor_accept 读不到" % event_id
		)
		assert_true(
			StoryCopy.event_flavor(str(event_id), false) != "", "%s flavor_skip 读不到" % event_id
		)
	assert_eq(StoryCopy.event_flavor("bogus_event", true), "")
