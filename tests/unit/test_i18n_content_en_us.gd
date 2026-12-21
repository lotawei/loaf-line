extends GutTest

## 英文数据内容翻译切片 1+2+3（队列 `i18n-content-en-us-1` / `-2` / `-3`）：
## 盘上 data/i18n/en_US/content.json 覆盖 units(24 name) + items(12×4=48) + habits(9×6=54) +
## skills(24×5=120) + story(80) 共 326 字段；
## 其余 kind 留空按约定回退中文原文（不记 missing_keys）、zh_CN 逐字不变；
## 英文值非空、无中文残留、占位符与中文原文一致；I18nCoverage 403 = covered 326 + missing 77。

const EN_CONTENT_PATH := "res://data/i18n/en_US/content.json"
const CJK_RE := "[\\x{4e00}-\\x{9fff}]"
const PLACEHOLDER_RE := "\\{[a-zA-Z_]+\\}"
const TRANSLATED_KINDS := ["units", "items", "habits", "skills", "story"]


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


func _expect_keys_per_kind(entries: Array) -> Dictionary:
	var counts: Dictionary = {}
	for raw in entries:
		var entry: Dictionary = raw
		var kind := str(entry.get("kind", ""))
		counts[kind] = int(counts.get(kind, 0)) + 1
	return counts


func _raw_field(kind: String, id: String, field: String) -> String:
	var path := "res://data/%s/%s.json" % [kind, id]
	if not GameAssets.exists(path):
		return ""
	var doc := GameAssets.json(path)
	if not doc.has(field):
		return ""
	return str(doc.get(field, ""))


func test_en_us_content_schema_has_only_slice1_kinds() -> void:
	var doc := GameAssets.json(EN_CONTENT_PATH)
	assert_eq(int(doc.get("schema_version", 0)), 1, "schema_version = 1")
	assert_eq(str(doc.get("locale", "")), "en_US")
	var content: Variant = doc.get("content", {})
	assert_true(typeof(content) == TYPE_DICTIONARY, "content 是字典")
	var kinds: Array = (content as Dictionary).keys()
	kinds.sort()
	var expected_kinds := TRANSLATED_KINDS.duplicate()
	expected_kinds.sort()
	assert_eq(
		kinds, expected_kinds, "切片 1+2+3 只翻 units / items / habits / skills / story，其余 kind 留空"
	)
	assert_eq((content as Dictionary).get("units", {}).size(), 24)
	assert_eq((content as Dictionary).get("items", {}).size(), 12)
	assert_eq((content as Dictionary).get("habits", {}).size(), 9)
	assert_eq((content as Dictionary).get("skills", {}).size(), 24)
	assert_eq((content as Dictionary).get("story", {}).size(), 55, "story 55 个 id（24+6+2+4+9+3+7）")


func test_en_us_content_values_non_empty_plain_and_no_placeholders() -> void:
	var content: Dictionary = GameAssets.json(EN_CONTENT_PATH).get("content", {})
	var cjk := RegEx.new()
	assert_eq(cjk.compile(CJK_RE), OK)
	var total := 0
	for raw_kind in content.keys():
		var kind := str(raw_kind)
		var entries: Dictionary = content[raw_kind]
		for raw_id in entries.keys():
			var id := str(raw_id)
			var fields: Dictionary = entries[raw_id]
			for raw_field in fields.keys():
				var key := "%s/%s.%s" % [kind, id, str(raw_field)]
				assert_eq(typeof(fields[raw_field]), TYPE_STRING, "值必须是字符串：%s" % key)
				var text := str(fields[raw_field])
				assert_true(text.strip_edges() != "", "英文值非空：%s" % key)
				assert_null(cjk.search(text), "英文值不残留中文：%s" % key)
				var raw := _raw_field(kind, id, str(raw_field))
				if raw != "":
					assert_eq(_placeholders(text), _placeholders(raw), "占位符集合与中文原文一致：%s" % key)
				total += 1
	assert_eq(total, 326, "切片 1+2+3 翻译字段总数 = 24 + 48 + 54 + 120 + 80")


func test_coverage_403_split_into_126_covered_and_277_missing_by_kind() -> void:
	assert_true(I18n.set_locale("en_US"))
	var expected := I18nCoverage.expected_fields()
	assert_eq(expected.size(), 403)
	var summary := I18nCoverage.summary_for_current()
	assert_eq(str(summary.get("locale", "")), "en_US")
	assert_eq(int(summary.get("expected", 0)), 403)
	assert_eq(int(summary.get("covered", 0)), 326, "covered = 24 + 48 + 54 + skills 120 + story 80")
	var missing: Array = summary.get("missing", [])
	assert_eq(missing.size(), 77, "missing = 403 - 326")
	var covered_by_kind: Dictionary = {}
	for raw in expected:
		var entry: Dictionary = raw
		var kind := str(entry.get("kind", ""))
		if I18n.has_content(kind, str(entry.get("id", "")), str(entry.get("field", ""))):
			covered_by_kind[kind] = int(covered_by_kind.get(kind, 0)) + 1
	assert_eq(int(covered_by_kind.get("units", 0)), 24, "units 覆盖 24/24")
	assert_eq(int(covered_by_kind.get("items", 0)), 48, "items 覆盖 48/48")
	assert_eq(int(covered_by_kind.get("habits", 0)), 54, "habits 覆盖 54/54")
	assert_eq(int(covered_by_kind.get("skills", 0)), 120, "skills 覆盖 120/120")
	assert_eq(int(covered_by_kind.get("story", 0)), 80, "story 覆盖 80/80")
	assert_eq(covered_by_kind.size(), 5, "其它 kind 一个字段都不翻")
	var missing_by_kind := _expect_keys_per_kind(missing)
	assert_false(missing_by_kind.has("units"), "units 无缺译")
	assert_false(missing_by_kind.has("items"), "items 无缺译")
	assert_false(missing_by_kind.has("habits"), "habits 无缺译")
	assert_false(missing_by_kind.has("skills"), "skills 无缺译")
	assert_false(missing_by_kind.has("story"), "story 无缺译")
	assert_eq(int(missing_by_kind.get("leaders", 0)), 24, "leaders 24 仍缺")
	assert_eq(int(missing_by_kind.get("events", 0)), 20, "events 20 仍缺")


func test_en_us_reads_disk_content_and_zh_cn_restores_raw_text() -> void:
	assert_eq(I18n.locale(), "zh_CN", "默认仍 zh_CN")
	assert_false(
		GameAssets.exists(I18n.content_path("zh_CN")), "zh_CN 原文在 data/*.json，不建 content.json"
	)
	assert_false(I18n.has_content("units", "otter_towel", "name"))
	assert_eq(I18n.content_text("units", "otter_towel", "name", "水獭毛巾"), "水獭毛巾", "zh_CN 逐字回退原数据文本")
	assert_true(I18n.set_locale("en_US"))
	assert_true(I18n.has_content("units", "snore_cotton", "name"))
	assert_eq(I18n.content_text("units", "snore_cotton", "name", "呼噜棉棉"), "Snore Cotton")
	assert_eq(
		I18n.content_text("items", "yarn_ball", "benefit", "开场向前滚一格"),
		"Rolls forward one slot at the start"
	)
	assert_eq(
		I18n.content_text("items", "warm_pad", "cost", ""), "No downside", "原 cost 为空的饰品也有非空译文"
	)
	assert_eq(
		I18n.content_text("habits", "soggy", "tier2_name", "留水洼"),
		"Slippery Puddle",
		"羁绊档位嵌套字段拍平为 tier<count>_name"
	)
	var tier3_desc := I18n.content_text("habits", "soggy", "tier3_desc", "原中文", {})
	assert_true(
		tier3_desc.begins_with("At battle start, sprays the two front enemies with Wet"), tier3_desc
	)
	assert_true(tier3_desc.find("Wet Fluffy units take 1 less damage") >= 0, tier3_desc)
	assert_eq(I18n.content_text("events", "nap_bell", "name", "集体午睡铃"), "集体午睡铃", "未翻 kind 回退原数据文本")
	assert_eq(I18n.missing_keys(), [], "数据内容覆写/回退都不记界面 missing_keys")
	assert_true(I18n.set_locale("zh_CN"))
	assert_false(I18n.has_content("units", "snore_cotton", "name"))
	assert_eq(I18n.content_text("units", "snore_cotton", "name", "呼噜棉棉"), "呼噜棉棉", "切回 zh_CN 恢复原文")
	assert_eq(I18n.missing_keys(), [])


func test_en_us_collection_and_skill_panel_show_translated_names_with_chinese_fallback() -> void:
	assert_true(I18n.set_locale("en_US"))
	var host := Control.new()
	add_child_autofree(host)
	var root := CollectionScreen.new().build(
		host, {"meta": {"runs_cleared": 1}, "on_back": func() -> void: pass}
	)
	var unit_name := root.find_child("UnitName_otter_towel", true, false) as Label
	assert_not_null(unit_name)
	assert_eq(unit_name.text, "Otter Towel", "棋子名走 en_US content.json")
	var habit_label := root.find_child("UnitHabit_otter_towel", true, false) as Label
	assert_not_null(habit_label)
	assert_true(habit_label.text.find("Soggy") >= 0, "棋子卡羁绊名英文：%s" % habit_label.text)
	var skill_label := root.find_child("UnitSkill_otter_towel_1", true, false) as Label
	assert_not_null(skill_label)
	assert_true(
		skill_label.text.find("Wet Towel") >= 0, "技能名走 en_US content.json：%s" % skill_label.text
	)
	assert_true(
		skill_label.text.find("Current damage 2.") >= 0, "技能正文英文含 {atk} 数值：%s" % skill_label.text
	)
	(root.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	var item_name := root.find_child("ItemName_yarn_ball", true, false) as Label
	assert_not_null(item_name)
	assert_eq(item_name.text, "Yarn Ball")
	var benefit := root.find_child("ItemBenefit_yarn_ball", true, false) as Label
	assert_not_null(benefit)
	assert_eq(benefit.text, "Rolls forward one slot at the start")
	(root.find_child("BtnTab_habits", true, false) as Button).pressed.emit()
	var h_name := root.find_child("HabitName_soggy", true, false) as Label
	assert_not_null(h_name)
	assert_eq(h_name.text, "Soggy")
	var h_desc := root.find_child("HabitDesc_soggy", true, false) as Label
	assert_not_null(h_desc)
	assert_eq(h_desc.text, "Leaves a wet trail wherever it goes; even the air feels damp.")
	var tier1 := root.find_child("HabitTier_soggy_1", true, false) as Label
	assert_not_null(tier1)
	assert_true(tier1.text.find("Shake It Off") >= 0, "3 档名英文：%s" % tier1.text)
	## 技能说明面板：数据模型也读盘上英文（棋子名/饰品名/技能名·触发·正文·2★·3★）
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var model := SkillInfoCopy.build(catalog, "otter_towel", 1, {"item_id": "yarn_ball"})
	assert_eq(str(model.get("name", "")), "Otter Towel")
	assert_eq(str(model.get("item_name", "")), "Yarn Ball")
	assert_eq(str(model.get("item_summary", "")).find("Rolls forward one slot"), 0)
	assert_eq(str((model.get("habits", [])[0] as Dictionary).get("name", "")), "Soggy")
	assert_eq(str(model.get("skill_name", "")), "Wet Towel")
	assert_eq(str(model.get("skill_trigger", "")), "On its turn (instead of basic attack)")
	assert_true(str(model.get("skill_body", "")).find("Current damage 2.") >= 0)
	assert_eq(
		str(model.get("star2", "")),
		"Skill presentation upgrade: the cast banner and skill effects are more eye-catching."
	)
	assert_true(str(model.get("star3", "")).begins_with("Swings the towel twice"))
	assert_eq(I18n.missing_keys(), [], "图鉴/面板英文无界面缺 key")
