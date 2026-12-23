extends GutTest

## 英文数据内容翻译切片 4（队列 `i18n-content-en-us-4`）：收尾余 77 字段
## （leaders 24 / events 23 / tutorial 11 / meta 10 / combos 8 / stages 3 / daily 1）。
## 盘上 data/i18n/en_US/content.json 13 个 kind 全量 412 字段；zh_CN 逐字不变；
## I18nCoverage 412 = covered 412 / missing 0；英文值非空、无中文残留、占位符与中文原文一致；
## en_US 下带队人屏/选关页/图鉴手记/商店事件条/引导/组合名/每日标题英文且 missing_keys() 空、切回 zh_CN 恢复。

const EN_CONTENT_PATH := "res://data/i18n/en_US/content.json"
const APP_SHELL_SCRIPT := preload("res://view/app_shell.gd")
const CJK_RE := "[\\x{4e00}-\\x{9fff}]"
const PLACEHOLDER_RE := "\\{[a-zA-Z_]+\\}"
const SLICE4_KINDS := {
	"leaders": 24,
	"events": 23,
	"tutorial": 11,
	"meta": 10,
	"combos": 8,
	"stages": 3,
	"daily": 1,
}
const NEW_FIELD_COUNT := 80


func before_each() -> void:
	GameAssets.clear_cache()
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()
	StageService.reset_for_tests()


func after_each() -> void:
	I18n.reset()
	StoryCopy.reset()
	RunNames.clear_cache()
	GameAssets.clear_cache()
	StageService.reset_for_tests()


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


func _raw_leader_text(id: String, field: String) -> String:
	var doc := GameAssets.json("res://data/leaders/" + id + ".json")
	if field == "name" or field == "passive":
		return str(doc.get(field, ""))
	var stages: Variant = doc.get("stages", [])
	if typeof(stages) == TYPE_ARRAY:
		for raw in stages:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var st: Dictionary = raw
			if field == "stage%d_name" % int(st.get("index", 0)):
				return str(st.get("name", ""))
			if field == "stage%d_text" % int(st.get("index", 0)):
				return str(st.get("text", ""))
	return ""


func _raw_tutorial_text(id: String, field: String) -> String:
	var steps: Variant = GameAssets.json("res://data/ui/tutorial.json").get("steps", [])
	if typeof(steps) != TYPE_ARRAY:
		return ""
	for raw in steps:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var step: Dictionary = raw
		var step_id := str(step.get("id", ""))
		if step_id == id:
			return str(step.get(field, ""))
		if step_id == "battle" and id.begins_with("battle."):
			var sub_key := id.trim_prefix("battle.")
			var stages: Variant = step.get("stages", {})
			if typeof(stages) == TYPE_DICTIONARY and (stages as Dictionary).has(sub_key):
				return str(((stages as Dictionary)[sub_key] as Dictionary).get(field, ""))
	return ""


func _raw_meta_text(id: String, field: String) -> String:
	var entries: Variant = GameAssets.json("res://data/meta/unlocks.json").get("entries", [])
	if typeof(entries) == TYPE_ARRAY:
		for raw in entries:
			if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == id:
				return str((raw as Dictionary).get(field, ""))
	return ""


func _raw_text(kind: String, id: String, field: String) -> String:
	## 切片 4 各 kind 的中文原文读取（用于占位符/内容对齐校验）。
	var out := ""
	if kind == "leaders":
		out = _raw_leader_text(id, field)
	elif kind == "events":
		out = str(GameAssets.json("res://data/events/" + id + ".json").get(field, ""))
	elif kind == "tutorial":
		out = _raw_tutorial_text(id, field)
	elif kind == "meta":
		out = _raw_meta_text(id, field)
	elif kind == "combos":
		out = str(GameAssets.json("res://data/combos/" + id + ".json").get(field, ""))
	elif kind == "stages":
		out = str(GameAssets.json("res://data/stages/runs/" + id + ".json").get(field, ""))
	elif kind == "daily":
		out = str(GameAssets.json("res://data/daily/daily.json").get(field, ""))
	return out


func _counts(entries: Array) -> Dictionary:
	var out: Dictionary = {}
	for raw in entries:
		var kind := str((raw as Dictionary).get("kind", ""))
		out[kind] = int(out.get(kind, 0)) + 1
	return out


func _leader_hooks() -> Dictionary:
	return {
		"on_back": func() -> void: pass,
		"on_depart": func(_id: String) -> void: pass,
		"on_continue": func() -> void: pass,
	}


func _stage_hooks() -> Dictionary:
	return {
		"on_back": func() -> void: pass,
		"on_depart": func(_id: String) -> void: pass,
	}


func test_slice4_schema_ids_and_field_counts_match_coverage() -> void:
	var doc := GameAssets.json(EN_CONTENT_PATH)
	var content: Dictionary = doc.get("content", {})
	var total := 0
	for raw_kind in content.keys():
		var entries: Dictionary = content[raw_kind]
		for raw_id in entries.keys():
			total += (entries[raw_id] as Dictionary).size()
	assert_eq(total, 412, "切片 4 收尾：13 个 kind 共 412 字段")
	for kind in SLICE4_KINDS.keys():
		var entries: Dictionary = content.get(kind, {})
		var fields := 0
		for raw_id in entries.keys():
			fields += (entries[raw_id] as Dictionary).size()
		assert_eq(fields, int(SLICE4_KINDS[kind]), "%s 字段数" % str(kind))
	var slice4_total := 0
	for kind in SLICE4_KINDS.keys():
		slice4_total += int(SLICE4_KINDS[kind])
	assert_eq(slice4_total, NEW_FIELD_COUNT, "切片 4 + battle_notice = 80 字段")
	## 盘上 (id, field) 集合与 I18nCoverage 期望的 7 个 kind 字段逐一对应
	assert_true(I18n.set_locale("en_US"))
	var expected: Dictionary = {}
	for raw in I18nCoverage.expected_fields():
		var entry: Dictionary = raw
		var kind := str(entry.get("kind", ""))
		if not SLICE4_KINDS.has(kind):
			continue
		var bundle := "%s/%s" % [kind, str(entry.get("id", ""))]
		if not expected.has(bundle):
			expected[bundle] = []
		(expected[bundle] as Array).append(str(entry.get("field", "")))
	var disk: Dictionary = {}
	for kind in SLICE4_KINDS.keys():
		for raw_id in (content.get(kind, {}) as Dictionary).keys():
			disk["%s/%s" % [str(kind), str(raw_id)]] = (content[kind][raw_id] as Dictionary).keys()
	var expected_bundles: Array = expected.keys()
	expected_bundles.sort()
	var disk_bundles: Array = disk.keys()
	disk_bundles.sort()
	assert_eq(disk_bundles, expected_bundles, "切片 4 盘上 (kind,id) 与缺译扫描期望完全一致")
	for bundle in expected_bundles:
		var got: Array = (disk[bundle] as Array).duplicate()
		got.sort()
		var want: Array = (expected[bundle] as Array).duplicate()
		want.sort()
		assert_eq(got, want, "%s 字段一致" % str(bundle))


func test_slice4_values_non_empty_no_cjk_and_placeholders_match_raw() -> void:
	var content: Dictionary = GameAssets.json(EN_CONTENT_PATH).get("content", {})
	var cjk := RegEx.new()
	assert_eq(cjk.compile(CJK_RE), OK)
	var total := 0
	var with_placeholder: Array = []
	for kind in SLICE4_KINDS.keys():
		var entries: Dictionary = content.get(kind, {})
		for raw_id in entries.keys():
			var fields: Dictionary = entries[raw_id]
			for raw_field in fields.keys():
				var field := str(raw_field)
				var key := "%s/%s.%s" % [str(kind), str(raw_id), field]
				assert_eq(typeof(fields[raw_field]), TYPE_STRING, "值必须是字符串：%s" % key)
				var text := str(fields[raw_field])
				assert_true(text.strip_edges() != "", "英文值非空：%s" % key)
				assert_null(cjk.search(text), "英文值不残留中文：%s" % key)
				var raw := _raw_text(str(kind), str(raw_id), field)
				assert_true(raw != "", "中文原文存在：%s" % key)
				assert_eq(_placeholders(text), _placeholders(raw), "占位符集合与中文原文一致：%s" % key)
				if not _placeholders(text).is_empty():
					with_placeholder.append(key)
				total += 1
	assert_eq(total, NEW_FIELD_COUNT, "80 个切片 4 字段")
	assert_eq(with_placeholder, ["tutorial/explain.text"], "仅引导最后一步带 {rounds} 占位符")
	assert_true(
		str((content["tutorial"]["explain"] as Dictionary).get("text", "")).find("{rounds}") >= 0,
		"引导文案保留 {rounds} 由 TutorialOverlay 填本关回合数"
	)


func test_coverage_412_fully_covered_with_zero_missing() -> void:
	assert_true(I18n.set_locale("en_US"))
	var expected := I18nCoverage.expected_fields()
	assert_eq(expected.size(), 412)
	var summary := I18nCoverage.summary_for_current()
	assert_eq(str(summary.get("locale", "")), "en_US")
	assert_eq(int(summary.get("expected", 0)), 412)
	assert_eq(int(summary.get("covered", 0)), 412, "13 个 kind 全覆盖")
	var missing: Array = summary.get("missing", [])
	assert_eq(missing.size(), 0, "missing = 0")
	assert_eq(I18nCoverage.missing_for_current(), [], "缺译清单为空")
	var covered_by_kind: Dictionary = {}
	for raw in expected:
		var entry: Dictionary = raw
		var kind := str(entry.get("kind", ""))
		if I18n.has_content(kind, str(entry.get("id", "")), str(entry.get("field", ""))):
			covered_by_kind[kind] = int(covered_by_kind.get(kind, 0)) + 1
	assert_eq(int(covered_by_kind.get("units", 0)), 24)
	assert_eq(int(covered_by_kind.get("items", 0)), 48)
	assert_eq(int(covered_by_kind.get("habits", 0)), 54)
	assert_eq(int(covered_by_kind.get("skills", 0)), 120)
	assert_eq(int(covered_by_kind.get("story", 0)), 80)
	assert_eq(int(covered_by_kind.get("leaders", 0)), 24)
	assert_eq(int(covered_by_kind.get("events", 0)), 23)
	assert_eq(int(covered_by_kind.get("tutorial", 0)), 11)
	assert_eq(int(covered_by_kind.get("meta", 0)), 10)
	assert_eq(int(covered_by_kind.get("combos", 0)), 8)
	assert_eq(int(covered_by_kind.get("stages", 0)), 3)
	assert_eq(int(covered_by_kind.get("daily", 0)), 1)
	assert_eq(covered_by_kind.size(), 13, "每类期望字段都有覆写")
	assert_eq(_counts(missing), {}, "无任何缺译 kind")
	assert_eq(I18n.missing_keys(), [], "盘上英文表零界面缺 key")


func test_en_us_leaders_stages_journal_events_combos_and_tutorial() -> void:
	assert_eq(I18n.locale(), "zh_CN", "默认仍 zh_CN")
	## zh_CN 逐字回退
	assert_eq(I18n.content_text("leaders", "park_ranger", "name", "公园巡查员"), "公园巡查员")
	assert_eq(I18n.content_text("events", "nap_bell", "name", "集体午睡铃"), "集体午睡铃")
	assert_eq(I18n.content_text("stages", "stage_1", "name", "午睡公园·第一站"), "午睡公园·第一站")
	assert_true(I18n.set_locale("en_US"))
	## 带队人屏：3 位领队名字/被动英文；阶段行与 tooltip 走 leaders.stage<N>_*
	var host := Control.new()
	add_child_autofree(host)
	var leader := LeaderScreen.new().build(host, _leader_hooks())
	assert_eq(
		(leader.find_child("LeaderName_park_ranger", true, false) as Label).text, "Park Ranger"
	)
	assert_eq(
		(leader.find_child("LeaderName_bath_lifeguard", true, false) as Label).text,
		"Bath Lifeguard"
	)
	assert_eq(
		(leader.find_child("LeaderName_warm_pad_keeper", true, false) as Label).text,
		"Warm Pad Keeper"
	)
	assert_true(
		(leader.find_child("LeaderPassive_park_ranger", true, false) as Label).text.contains(
			"Wiggle Tail"
		),
		"被动英文含技能英文名"
	)
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	var ranger := leaders.get_leader("park_ranger")
	var stage_line := SkillInfoCopy.leader_stage_line(ranger)
	assert_true(stage_line.contains("Skip the Warm-Up"), "阶段行英文 1：%s" % stage_line)
	assert_true(stage_line.contains("Patrol Support"), "阶段行英文 2：%s" % stage_line)
	assert_true(stage_line.contains("Full-Row Patrol"), "阶段行英文 3：%s" % stage_line)
	var tooltip := SkillInfoCopy.leader_stage_tooltip(ranger)
	assert_true(tooltip.contains("each gain +1 Shield"), "阶段 tooltip 英文：%s" % tooltip)
	## 选关页：三关英文名 + 锁定提示
	var screen := StageSelectScreen.new()
	var root := screen.build(host, _stage_hooks())
	screen.refresh({})
	assert_eq(
		(root.find_child("StageName_stage_1", true, false) as Label).text, "Nap Park · Stop 1"
	)
	assert_eq(
		(root.find_child("StageName_stage_2", true, false) as Label).text,
		"Sunset Riverbank · Stop 2"
	)
	assert_eq(
		(root.find_child("StageName_stage_1_hard", true, false) as Label).text,
		"Nap Park · Training Ground"
	)
	var lock2 := root.find_child("StageLock_stage_2", true, false) as Label
	assert_true(lock2.text.contains("Nap Park · Stop 1"), "锁定提示用英文前置关名：%s" % lock2.text)
	## 图鉴手记：已解锁条目 title/body 英文
	var meta := {"runs_cleared": 5, "runs_lost": 3, "runs_started": 8, "daily_cleared": 1}
	var collection := CollectionScreen.new().build(
		host, {"meta": meta, "on_back": func() -> void: pass}
	)
	(collection.find_child("BtnTab_journal", true, false) as Button).pressed.emit()
	assert_eq(
		(collection.find_child("JournalTitle_first_clear", true, false) as Label).text,
		"The First Journal"
	)
	assert_eq(
		(collection.find_child("JournalBody_first_clear", true, false) as Label).text,
		"The bell rang once, and you walked a whole line all the way to the end."
	)
	assert_eq(
		(collection.find_child("JournalTitle_lost_3", true, false) as Label).text, "Even Losers Eat"
	)
	## 商店事件条：事件名/摘要/接受跳过旁白英文
	var ev := GameAssets.json("res://data/events/nap_bell.json")
	assert_eq(RunDemoCopy.event_name(ev), "Group Nap Bell")
	assert_eq(
		RunDemoCopy.event_summary(ev),
		"Next battle, both sides stretch first: +1 damage on their next hit and they act half a beat late."
	)
	assert_eq(
		StoryCopy.event_flavor("nap_bell", false),
		"The bell rang three times; everyone rubbed their eyes and drifted apart anyway."
	)
	## 组合名：战斗日志表英文
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var names := RunNames.for_battle(catalog)
	assert_eq(str(names.get("box_squeeze", "")), "Box Squeeze")
	assert_eq(str(names.get("yawn_playdead", "")), "Yawn & Play Dead")
	## 引导：kicker/text/hint 英文 + {rounds} 替换成关卡回合数
	var overlay := TutorialOverlay.new()
	add_child_autofree(overlay)
	overlay.setup(null)
	overlay.show_step("buy", Rect2(0, 0, 10, 10))
	assert_eq(overlay._kicker_label.text, "Step 1 of 4")
	assert_eq(overlay._text_label.text, "Tap a unit card on the shelf to buy it")
	overlay.show_step("explain", Rect2(0, 0, 10, 10))
	assert_eq(overlay._kicker_label.text, "Step 4 of 4")
	assert_true(
		overlay._text_label.text.find("Survive 6 rounds to clear!") >= 0,
		"引导英文 {rounds} 已填：%s" % overlay._text_label.text
	)
	assert_eq(overlay._hint_label.text, "Tap anywhere to continue")
	var battle_step: Dictionary = overlay._step_by_id["battle"]
	var stages: Dictionary = battle_step.get("stages", {})
	var loc_pending := overlay._localized_copy(
		battle_step, overlay._merged_step(battle_step, stages["event_pending"]), "event_pending"
	)
	assert_eq(
		str(loc_pending.get("text", "")),
		"Tap “Skip” or “Accept” to resolve the event first",
		"battle.event_pending 子舞台英文"
	)
	var loc_shop := overlay._localized_copy(
		battle_step, overlay._merged_step(battle_step, stages["shop_go"]), "shop_go"
	)
	assert_eq(str(loc_shop.get("text", "")), "Tap “Start Round” to begin battle")
	## 每日挑战标题：content daily.title + en_US 模板
	assert_eq(
		APP_SHELL_SCRIPT.daily_button_text("2026-12-21", {}), "Daily Challenge · 12-21", "标题每日入口英文"
	)
	assert_eq(I18n.missing_keys(), [], "切片 4 屏英文零缺 key")
	## 切回 zh_CN 恢复原文
	assert_true(I18n.set_locale("zh_CN"))
	assert_eq(I18n.content_text("leaders", "park_ranger", "name", "公园巡查员"), "公园巡查员")
	assert_eq(I18n.content_text("events", "nap_bell", "name", "集体午睡铃"), "集体午睡铃")
	assert_eq(I18n.content_text("tutorial", "explain", "hint", "点任意处继续"), "点任意处继续")
	assert_eq(RunNames.for_battle(catalog).get("box_squeeze", ""), "纸箱挤挤乐", "切回中文组合名缓存重建")
	assert_eq(I18n.missing_keys(), [])
