extends GutTest

## 英文数据内容翻译切片 2（队列 `i18n-content-en-us-2`）：
## 盘上 data/i18n/en_US/content.json 的 skills 覆盖池内 24 个技能 × name|trigger|body|star2|star3 = 120 字段；
## 切片 4 收尾后 13 个 kind 全覆盖（余 leaders/events/tutorial/meta/combos/stages/daily 已补）；
## 缺译回退契约由未知字段守护（不记 missing_keys）、zh_CN 逐字不变；
## 英文值非空、无中文残留、`{atk}` 等占位符与中文原文一致；I18nCoverage 412 = covered 412 + missing 0；
## 图鉴 / 技能说明面板 / 战斗日志三处显示口读到英文，`{atk}` 数值由调用方传。

const EN_CONTENT_PATH := "res://data/i18n/en_US/content.json"
const CJK_RE := "[\\x{4e00}-\\x{9fff}]"
const PLACEHOLDER_RE := "\\{[a-zA-Z_]+\\}"
const SKILL_FIELDS := ["name", "trigger", "body", "star2", "star3"]
const STAR2_EN := "Skill presentation upgrade: the cast banner and skill effects are more eye-catching."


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


func _pool_skill_map() -> Dictionary:
	## unit_id → skill_id（池内 24 只）
	var out: Dictionary = {}
	for raw in (
		JSON.parse_string(FileAccess.get_file_as_string("res://data/roster/pool_24.json"))
		as Dictionary
	)["units"]:
		var uid := str(raw)
		var def: Dictionary = (
			JSON.parse_string(FileAccess.get_file_as_string("res://data/units/%s.json" % uid))
			as Dictionary
		)
		out[uid] = str(def.get("skill_id", ""))
	return out


func _counts_by_kind(entries: Array) -> Dictionary:
	var counts: Dictionary = {}
	for raw in entries:
		var entry: Dictionary = raw
		var kind := str(entry.get("kind", ""))
		counts[kind] = int(counts.get(kind, 0)) + 1
	return counts


func _collect_texts(root: Node) -> Array:
	var out: Array = []
	for node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label != null and label.text != "":
			out.append(label.text)
	for node in root.find_children("*", "RichTextLabel", true, false):
		var rtl := node as RichTextLabel
		if rtl != null and rtl.text != "":
			out.append(rtl.text)
	return out


func _raw_lean(unit_id: String, field: String) -> String:
	return str((SkillInfoCopy.LEAN_SKILL.get(unit_id, {}) as Dictionary).get(field, ""))


func test_en_us_content_skills_slice2_schema_and_counts() -> void:
	var doc := GameAssets.json(EN_CONTENT_PATH)
	assert_eq(int(doc.get("schema_version", 0)), 1)
	assert_eq(str(doc.get("locale", "")), "en_US")
	var content: Dictionary = doc.get("content", {})
	var skills: Dictionary = content.get("skills", {})
	assert_eq(skills.size(), 24, "池内 24 个技能全部翻译")
	var total := 0
	for raw_kind in content.keys():
		var entries: Dictionary = content[raw_kind]
		for raw_id in entries.keys():
			total += (entries[raw_id] as Dictionary).size()
	assert_eq(total, 412, "切片 1+2+3+4 总字段数 = 326 + 77")
	var raw_skills: Array = []
	for raw_skill_id in skills.keys():
		var fields: Dictionary = skills[raw_skill_id]
		var keys: Array = fields.keys()
		keys.sort()
		var expected: Array = SKILL_FIELDS.duplicate()
		expected.sort()
		assert_eq(keys, expected, "技能字段固定为 name/trigger/body/star2/star3：%s" % str(raw_skill_id))
		assert_eq(str(fields.get("star2", "")), STAR2_EN, "2★ 共用一句演出升级英文")
		raw_skills.append(str(raw_skill_id))
	var pool_skill_ids: Array = _pool_skill_map().values()
	for sid in pool_skill_ids:
		assert_true(raw_skills.has(str(sid)), "池内技能 %s 有英文条目" % str(sid))


func test_en_us_skill_values_non_empty_no_cjk_and_placeholders_match() -> void:
	var skills: Dictionary = GameAssets.json(EN_CONTENT_PATH).get("content", {}).get("skills", {})
	var cjk := RegEx.new()
	assert_eq(cjk.compile(CJK_RE), OK)
	var by_skill_unit: Dictionary = {}
	for raw_uid in _pool_skill_map().keys():
		by_skill_unit[str(_pool_skill_map()[raw_uid])] = str(raw_uid)
	var total := 0
	var atk_skill_count := 0
	for raw_skill_id in skills.keys():
		var sid := str(raw_skill_id)
		var fields: Dictionary = skills[raw_skill_id]
		var uid := str(by_skill_unit.get(sid, ""))
		assert_true(uid != "", "英文条目必须对应池内技能：%s" % sid)
		for field in SKILL_FIELDS:
			var key := "skills/%s.%s" % [sid, field]
			assert_eq(typeof(fields.get(field)), TYPE_STRING, "值必须是字符串：%s" % key)
			var text := str(fields.get(field, ""))
			assert_true(text.strip_edges() != "", "英文值非空：%s" % key)
			assert_null(cjk.search(text), "英文值不残留中文：%s" % key)
			total += 1
		for field in ["body", "star3"]:
			var zh := _raw_lean(uid, field)
			assert_true(zh != "", "中文原文存在：%s/%s.%s" % [uid, sid, field])
			assert_eq(
				_placeholders(str(fields.get(field, ""))),
				_placeholders(zh),
				"占位符集合与中文原文一致：%s.%s" % [sid, field]
			)
		if _placeholders(str(fields.get("body", ""))).has("{atk}"):
			atk_skill_count += 1
	assert_eq(total, 120, "120 个技能字段")
	assert_eq(atk_skill_count, 1, "仅湿毛巾正文带 {atk} 占位符")
	assert_true(
		str((skills["wet_towel"] as Dictionary).get("body", "")).find("{atk}") >= 0, "湿毛巾正文保留 {atk}"
	)


func test_coverage_412_split_into_246_covered_and_157_missing_by_kind() -> void:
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
	assert_eq(int(covered_by_kind.get("units", 0)), 24)
	assert_eq(int(covered_by_kind.get("items", 0)), 48)
	assert_eq(int(covered_by_kind.get("habits", 0)), 54)
	assert_eq(int(covered_by_kind.get("skills", 0)), 120, "skills 覆盖 120/120")
	assert_eq(int(covered_by_kind.get("story", 0)), 80, "story 覆盖 80/80（切片 3）")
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


func test_en_us_skill_texts_from_disk_with_atk_fallback_and_zh_restore() -> void:
	assert_eq(I18n.locale(), "zh_CN")
	assert_eq(I18n.content_text("skills", "yawn", "name", "打哈欠"), "打哈欠", "zh_CN 逐字回退原数据文本")
	assert_true(I18n.set_locale("en_US"))
	assert_eq(I18n.content_text("skills", "yawn", "name", "打哈欠"), "Yawn")
	assert_eq(I18n.content_text("skills", "yawn", "trigger", "普攻之后"), "After basic attack")
	assert_eq(I18n.content_text("skills", "yawn", "star2", "技能演出升级：施放横幅与技能特效更醒目。"), STAR2_EN)
	assert_eq(
		I18n.content_text("skills", "yawn", "star3", "原中文"),
		"The yawn spreads to the enemy's entire front row; gains 1 Shield."
	)
	assert_eq(
		I18n.content_text("skills", "wet_towel", "body", "原中文", {"atk": 5}),
		(
			"On its turn, swings a wet towel at one front enemy for damage equal to"
			+ " its own ATK and leaves a puddle there. Current damage 5."
		),
		"body 的 {atk} 由调用方传入"
	)
	assert_eq(
		I18n.content_text("events", "nap_bell", "name", "集体午睡铃"), "Group Nap Bell", "events 已翻英文"
	)
	assert_eq(I18n.content_text("events", "nap_bell", "no_such_field", "原中文"), "原中文", "未知字段逐字段回退")
	assert_eq(I18n.missing_keys(), [], "内容覆写/回退不记界面 missing_keys")
	assert_true(I18n.set_locale("zh_CN"))
	assert_false(I18n.has_content("skills", "yawn", "name"))
	assert_eq(I18n.content_text("skills", "yawn", "name", "打哈欠"), "打哈欠", "切回 zh_CN 恢复原文")
	assert_eq(I18n.missing_keys(), [])


func test_en_us_skill_copy_in_collection_panel_and_battle_feed() -> void:
	assert_true(I18n.set_locale("en_US"))
	var catalog := UnitCatalog.new()
	catalog.load_all()
	## 图鉴：技能名 + 正文 + 2★/3★ 全英文，{atk} 数值由 build() 传入
	var host := Control.new()
	add_child_autofree(host)
	var root := CollectionScreen.new().build(
		host, {"meta": {"runs_cleared": 1}, "on_back": func() -> void: pass}
	)
	var skill_label := root.find_child("UnitSkill_otter_towel_1", true, false) as Label
	assert_not_null(skill_label)
	assert_true(skill_label.text.begins_with("1★ Wet Towel: "), skill_label.text)
	assert_true(skill_label.text.find("Current damage 2.") >= 0, "1★ 攻击 2 代入 {atk}")
	var star3_label := root.find_child("UnitSkill_otter_towel_3", true, false) as Label
	assert_not_null(star3_label)
	assert_true(star3_label.text.begins_with("3★ Swings the towel twice"), star3_label.text)
	## 技能说明面板：模型 + 面板标签全英文
	var model := SkillInfoCopy.build(catalog, "otter_towel", 1)
	assert_eq(str(model.get("skill_name", "")), "Wet Towel")
	assert_eq(str(model.get("skill_trigger", "")), "On its turn (instead of basic attack)")
	assert_true(str(model.get("skill_body", "")).find("Current damage 2.") >= 0)
	assert_eq(str(model.get("star2", "")), STAR2_EN)
	assert_false(bool(model.get("star3_pending", true)), "3★ 已实装不挂待实装前缀")
	var panel := SkillInfoPanel.new()
	add_child_autofree(panel)
	panel.show_model(model, "readonly")
	var joined := "\n".join(_collect_texts(panel))
	assert_true(joined.find("Skill · Wet Towel") >= 0, "面板技能标题英文：%s" % joined)
	assert_true(joined.find("Trigger: On its turn (instead of basic attack)") >= 0)
	assert_true(joined.find("Current damage 2.") >= 0, "面板正文英文含代入数值")
	assert_true(joined.find("2★ " + STAR2_EN) >= 0)
	assert_true(joined.find("3★ Swings the towel twice") >= 0)
	## 战斗日志：skill 行与 RunNames 缓存按语言取英文技能名
	var names := RunNames.for_battle(catalog)
	assert_eq(str(names.get("wet_towel", "")), "Wet Towel")
	var feed_line := RunDemoBattleFeed.format_event(
		{"type": "skill", "unit_id": "otter_towel", "skill_id": "wet_towel"}, names
	)
	assert_true(feed_line.find("Otter Towel") >= 0, feed_line)
	assert_true(feed_line.find("Wet Towel") >= 0, feed_line)
	assert_eq(str(names.get("yawn", "")), "Yawn")
	assert_eq(I18n.missing_keys(), [], "图鉴/面板/日志英文无界面缺 key")
