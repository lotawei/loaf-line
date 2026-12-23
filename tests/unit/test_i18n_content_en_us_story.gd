extends GutTest

## 英文数据内容翻译切片 3（队列 `i18n-content-en-us-3`；切片 4 收尾后全量 412 字段）：
## 盘上 data/i18n/en_US/content.json 的 story 覆盖 80 字段（roster_line 24 + endings 12 + lesson 2 +
## bond_bonus 4 + habit_card 18 + intro 6 + beats 14）；切片 4 补齐其余 77 字段（leaders/events/tutorial/
## meta/combos/stages/daily），缺译回退由未知字段守护（不记 missing_keys）；zh_CN 逐字不变。
## 英文值非空、无中文残留、`{name}` 占位符与中文原文一致；I18nCoverage 412 = covered 412 + missing 0；
## 结算叙事屏 / 局中叙事节拍 / 开场白读到英文。

const EN_CONTENT_PATH := "res://data/i18n/en_US/content.json"
const CJK_RE := "[\\x{4e00}-\\x{9fff}]"
const PLACEHOLDER_RE := "\\{[a-zA-Z_]+\\}"
const STORY_ID_COUNT := 55
const STORY_FIELD_COUNT := 80


func before_each() -> void:
	GameAssets.clear_cache()
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()
	GameAssets.clear_cache()


func _placeholders(text: String) -> Array:
	var re := RegEx.new()
	re.compile(PLACEHOLDER_RE)
	var out: Array = []
	for found in re.search_all(text):
		var token := (found as RegExMatch).get_string(0)
		if not out.has(token):
			out.append(token)
	out.sort()
	return out


func _counts_by_kind(entries: Array) -> Dictionary:
	var counts: Dictionary = {}
	for raw in entries:
		var entry: Dictionary = raw
		var kind := str(entry.get("kind", ""))
		counts[kind] = int(counts.get(kind, 0)) + 1
	return counts


func _report_of(unit_ids: Array) -> Dictionary:
	var combatants: Array = []
	var uid := 1
	for unit_id in unit_ids:
		combatants.append({"uid": uid, "unit_id": str(unit_id), "slot": uid - 1, "damage_dealt": 1})
		uid += 1
	return {"combatants": combatants}


func _collect_texts(root: Node) -> Array:
	var out: Array = []
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and label.text != "":
			out.append(label.text)
	return out


func test_en_us_content_story_slice3_schema_and_counts() -> void:
	var doc := GameAssets.json(EN_CONTENT_PATH)
	assert_eq(int(doc.get("schema_version", 0)), 1)
	assert_eq(str(doc.get("locale", "")), "en_US")
	var content: Dictionary = doc.get("content", {})
	var story: Dictionary = content.get("story", {})
	assert_eq(story.size(), STORY_ID_COUNT, "story 55 个 id")
	var fields_total := 0
	for raw_id in story.keys():
		fields_total += (story[raw_id] as Dictionary).size()
	assert_eq(fields_total, STORY_FIELD_COUNT, "story 80 字段")
	var total := 0
	for raw_kind in content.keys():
		var entries: Dictionary = content[raw_kind]
		for raw_id in entries.keys():
			total += (entries[raw_id] as Dictionary).size()
	assert_eq(total, 412, "切片 1+2+3+4 总字段数 = 326 + 77")
	var kinds: Array = content.keys()
	kinds.sort()
	assert_eq(
		kinds,
		[
			"combos",
			"daily",
			"events",
			"habits",
			"items",
			"leaders",
			"meta",
			"skills",
			"stages",
			"stall",
			"story",
			"tutorial",
			"units",
		]
	)
	## 盘上 story 的 (id, field) 集合与 I18nCoverage 期望的 story 字段一一对应
	assert_true(I18n.set_locale("en_US"))
	var expected_story: Dictionary = {}
	for raw in I18nCoverage.expected_fields():
		var entry: Dictionary = raw
		if str(entry.get("kind", "")) != "story":
			continue
		var sid := str(entry.get("id", ""))
		if not expected_story.has(sid):
			expected_story[sid] = []
		(expected_story[sid] as Array).append(str(entry.get("field", "")))
	assert_eq(expected_story.size(), STORY_ID_COUNT, "I18nCoverage 期望 story 55 个 id")
	var disk_ids: Array = story.keys()
	disk_ids.sort()
	var expected_ids: Array = expected_story.keys()
	expected_ids.sort()
	assert_eq(disk_ids, expected_ids, "story 盘上 id 与缺译扫描期望完全一致")
	for sid in expected_ids:
		var got_fields: Array = (story[sid] as Dictionary).keys()
		got_fields.sort()
		var want_fields: Array = (expected_story[sid] as Array).duplicate()
		want_fields.sort()
		assert_eq(got_fields, want_fields, "story/%s 字段一致" % str(sid))


func test_en_us_story_values_non_empty_no_cjk_and_name_placeholder() -> void:
	var story: Dictionary = GameAssets.json(EN_CONTENT_PATH).get("content", {}).get("story", {})
	var cjk := RegEx.new()
	assert_eq(cjk.compile(CJK_RE), OK)
	var total := 0
	var placeholder_fields: Array = []
	for raw_id in story.keys():
		var sid := str(raw_id)
		var fields: Dictionary = story[raw_id]
		for raw_field in fields.keys():
			var field := str(raw_field)
			var key := "story/%s.%s" % [sid, field]
			assert_eq(typeof(fields[raw_field]), TYPE_STRING, "值必须是字符串：%s" % key)
			var text := str(fields[raw_field])
			assert_true(text.strip_edges() != "", "英文值非空：%s" % key)
			assert_null(cjk.search(text), "英文值不残留中文：%s" % key)
			var tokens := _placeholders(text)
			if not tokens.is_empty():
				placeholder_fields.append({"key": key, "tokens": tokens})
			total += 1
	assert_eq(total, STORY_FIELD_COUNT, "80 个 story 字段")
	assert_eq(placeholder_fields.size(), 1, "仅 beat_star3.line 带占位符")
	var only: Dictionary = placeholder_fields[0]
	assert_eq(str(only.get("key", "")), "story/beat_star3.line")
	assert_eq(only.get("tokens", []), ["{name}"], "占位符与中文原文 {name} 一致")
	var raw_beats: Dictionary = (
		JSON.parse_string(FileAccess.get_file_as_string("res://data/story/beats.json"))
		as Dictionary
	)
	assert_true(str(raw_beats["beats"]["star3"]["line"]).find("{name}") >= 0, "中文原文也带 {name}")


func test_coverage_412_split_into_326_covered_and_77_missing_by_kind() -> void:
	assert_true(I18n.set_locale("en_US"))
	var expected := I18nCoverage.expected_fields()
	assert_eq(expected.size(), 412)
	var summary := I18nCoverage.summary_for_current()
	assert_eq(int(summary.get("expected", 0)), 412)
	assert_eq(int(summary.get("covered", 0)), 412, "切片 4 收尾：412 全覆盖")
	var missing: Array = summary.get("missing", [])
	assert_eq(missing.size(), 0, "missing = 0")
	var covered_by_kind: Dictionary = {}
	for raw in expected:
		var entry: Dictionary = raw
		var kind := str(entry.get("kind", ""))
		if I18n.has_content(kind, str(entry.get("id", "")), str(entry.get("field", ""))):
			covered_by_kind[kind] = int(covered_by_kind.get(kind, 0)) + 1
		assert_false(
			(
				kind == "story"
				and not I18n.has_content(
					kind, str(entry.get("id", "")), str(entry.get("field", ""))
				)
			),
			"story 字段无缺译：%s" % I18nCoverage.format_entry(entry)
		)
	assert_eq(int(covered_by_kind.get("story", 0)), 80, "story 覆盖 80/80")
	assert_eq(int(covered_by_kind.get("leaders", 0)), 24, "leaders 覆盖 24/24（切片 4）")
	assert_eq(int(covered_by_kind.get("events", 0)), 23, "events 覆盖 23/23（切片 4）")
	assert_eq(int(covered_by_kind.get("tutorial", 0)), 11, "tutorial 覆盖 11/11（切片 4）")
	assert_eq(int(covered_by_kind.get("meta", 0)), 10, "meta 覆盖 10/10（切片 4）")
	assert_eq(int(covered_by_kind.get("combos", 0)), 8, "combos 覆盖 8/8（切片 4）")
	assert_eq(int(covered_by_kind.get("stages", 0)), 3, "stages 覆盖 3/3（切片 4）")
	assert_eq(int(covered_by_kind.get("daily", 0)), 1, "daily 覆盖 1/1（切片 4）")
	assert_eq(int(covered_by_kind.get("stall", 0)), 6, "stall 覆盖 6/6（摊位商品）")
	assert_eq(covered_by_kind.size(), 13, "13 个 kind 全部有覆写")
	assert_eq(missing.size(), 0, "无缺译")


func test_en_us_story_texts_from_disk_fallback_and_zh_restore() -> void:
	assert_eq(I18n.locale(), "zh_CN", "默认仍 zh_CN")
	assert_eq(StoryCopy.roster_line("otter_towel"), "湿了就湿了，我本来就是用来湿的。", "zh_CN 逐字回退原文")
	assert_true(I18n.set_locale("en_US"))
	assert_eq(
		StoryCopy.roster_line("otter_towel"),
		"Wet is wet—I was made to get wet anyway.",
		"赛后一句走 story.<unit_id>.roster_line"
	)
	var ending := StoryCopy.ending("bath_lifeguard", true)
	assert_eq(str(ending.get("main", "")), "The water has receded, and you're still standing.")
	assert_true(str(ending.get("sub", "")).begins_with("The bath lifeguard pats your shoulder"))
	var over := StoryCopy.ending("park_ranger", false)
	assert_eq(str(over.get("main", "")), "The last lamp still lit for you, too.")
	assert_eq(
		StoryCopy.lesson(true),
		"What this stop taught: walk each step steady, and the finish will come on its own."
	)
	assert_eq(
		StoryCopy.lesson(false),
		"What this stop taught: losing this match doesn't mean losing the whole road."
	)
	var card := StoryCopy.habit_card("nap")
	assert_eq(str(card.get("title", "")), "Yawn in Formation")
	assert_eq(str(card.get("line", "")), "Yawns are contagious—only by slowing down do we go far.")
	assert_eq(str(card.get("color", "")), "F5D15A", "color 不翻")
	assert_eq(StoryCopy.intro_lines("bath_lifeguard").size(), 2)
	assert_eq(
		str(StoryCopy.intro_lines("park_ranger")[0]),
		"The whistle hasn't sounded yet, and the leaves are already clapping for you."
	)
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var report := _report_of(["owl_tilt", "fox_envy", "snore_cotton", "capybara_drift"])
	var bond := StoryCopy.pick_bond_bonus(catalog, null, report)
	assert_eq(str(bond.get("habit_id", "")), "laoyoutiao")
	assert_eq(str(bond.get("name", "")), "Old Hand", "羁绊名走 habits.<id>.name")
	assert_eq(str(bond.get("text", "")), "A thicker skin makes the day less prickly.")
	var beats := StoryCopy.beats()
	assert_eq(str(beats["star3"].get("speaker", "")), "Trainer")
	assert_eq(
		str(beats["round_open"]["final"].get("line", "")), "Last stretch—just walk it steady."
	)
	assert_eq(
		str(beats["losing_streak"][1].get("line", "")),
		"Three losses in a row—don't force it; think about who needs a rest."
	)
	assert_eq(str(beats["match_point"].get("line", "")), "Win this one and you can call it a day.")
	assert_eq(
		StoryCopy.event_flavor("nap_bell", true),
		"At the first ring of the bell, the whole park dozed off.",
		"events 已翻（切片 4）：flavor_accept 读到英文"
	)
	assert_eq(
		I18n.content_text("events", "nap_bell", "no_such_field", "原中文"), "原中文", "未知字段逐字段回退中文原文"
	)
	assert_eq(I18n.missing_keys(), [], "内容覆写/回退不记界面 missing_keys")
	assert_true(I18n.set_locale("zh_CN"))
	assert_eq(StoryCopy.roster_line("otter_towel"), "湿了就湿了，我本来就是用来湿的。", "切回 zh_CN 恢复原文")
	assert_eq(I18n.missing_keys(), [])


func test_en_us_settle_panel_and_beats_show_english_story() -> void:
	assert_true(I18n.set_locale("en_US"))
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var report := _report_of(["owl_tilt", "fox_envy", "snore_cotton", "capybara_drift"])
	var run := RunLoop.new(catalog)
	run.start_run(1)
	assert_true(run.apply_leader("bath_lifeguard"))
	var panel := VBoxContainer.new()
	add_child_autofree(panel)
	StorySettlePanel.build(panel)
	StorySettlePanel.refresh(panel, run, catalog, RunLoop.Phase.SETTLE, report)
	var settle_texts := _collect_texts(panel)
	var quote_found := false
	for text in settle_texts:
		if (
			str(text).find(
				"When I can't figure it out, I tilt my head and look from another angle."
			)
			>= 0
		):
			quote_found = true
	assert_true(quote_found, "单场结算「赛后一句」（代表棋子 owl_tilt）英文：%s" % str(settle_texts))
	StorySettlePanel.refresh(panel, run, catalog, RunLoop.Phase.RUN_CLEAR, report)
	var texts := _collect_texts(panel)
	assert_true(texts.has("The water has receded, and you're still standing."), "结算屏英文结局主句")
	assert_true(
		(
			texts
			. has(
				"The bath lifeguard pats your shoulder: what lasts to the last moment isn't strength—it's a steady heart."
			)
		),
		"结算屏英文结局副句"
	)
	assert_true(
		texts.has(
			"What this stop taught: walk each step steady, and the finish will come on its own."
		),
		"结算屏英文总结"
	)
	assert_true(texts.has("Insight Card · Yawn in Formation"), "感悟卡外框走界面模板 + 标题英文：%s" % str(texts))
	assert_true(texts.has("Yawns are contagious—only by slowing down do we go far."), "感悟卡正文英文")
	assert_true(
		texts.has("Bond Bonus · Old Hand: A thicker skin makes the day less prickly."), "羁绊彩蛋整行英文"
	)
	## 局中叙事节拍：speaker/line 英文，star3 的 {name} 由 StoryBeats 用棋子英文名替换
	var beats := StoryCopy.beats()
	var star3_line := str(beats["star3"].get("line", ""))
	assert_true(star3_line.find("{name}") >= 0, "{name} 留给 StoryBeats 替换")
	var display := RunNames.unit(catalog, "otter_towel")
	assert_eq(display, "Otter Towel")
	assert_eq(
		star3_line.replace("{name}", display),
		"Otter Towel upgraded to three stars—now that's some serious presence.",
		"星升三星节拍英文 + 棋子名替换正确"
	)
	assert_eq(I18n.missing_keys(), [], "结算/节拍英文无界面缺 key")
