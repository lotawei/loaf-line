extends GutTest

## i18n-coverage-collect-split 契约：core/i18n_coverage_collect.gd 的 story/beats 采集块迁到
## I18nCoverageStory（core/i18n_coverage_story.gd，全 static、入参只有路径/字典/输出数组、
## 只读 data/ 与 GameAssets、不反向引用 I18nCoverage / I18nCoverageCollect）；宿主保留
## _collect_story / _collect_beats / _add / _json 同名 static 薄委托（209 行，测锁 ≤210）；
## helper 110 行（测锁 ≤115）。

const COLLECT_SRC := "res://core/i18n_coverage_collect.gd"
const STORY_SRC := "res://core/i18n_coverage_story.gd"

const STORY_ALL_COUNT := 80
const STORY_ALL_SHA := "41057587f427c7b4c246dbede5ffdc91601fe83922fc08ffd4b7011a3fc1e3b2"
const STORY_ONLY_COUNT := 66
const STORY_ONLY_SHA := "47f4a1cd00eeeff05a56b365e7bf06a1755d09e25fdefede6eee73de16ab82a7"
const BEATS_COUNT := 14
const BEATS_SHA := "b6ecb91bd1d16607c506decf12575b034ccb100c2d21387d4b493bca9695c94a"

const STORY_METHODS: Array[String] = ["_collect_story", "_collect_beats", "_add", "_json"]


func before_each() -> void:
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func test_helper_story_fields_baseline() -> void:
	var out: Array = []
	I18nCoverageStory._collect_story(out)
	assert_eq(out.size(), STORY_ALL_COUNT, "story（含内嵌 beats）80 条")
	assert_eq(JSON.stringify(out).sha256_text(), STORY_ALL_SHA, "story 采集字段清单 sha256 拆分前后一致")
	var only: Array = []
	for entry in out:
		assert_eq(str(entry["kind"]), "story", "kind 恒为 story")
		if not str(entry["id"]).begins_with("beat_"):
			only.append(entry)
	assert_eq(only.size(), STORY_ONLY_COUNT, "非 beat story 本体 66 条")
	assert_eq(JSON.stringify(only).sha256_text(), STORY_ONLY_SHA, "story 本体 sha256 一致")


func test_helper_beats_fields_baseline() -> void:
	var out: Array = []
	I18nCoverageStory._collect_beats(out)
	assert_eq(out.size(), BEATS_COUNT, "beats 14 条")
	assert_eq(JSON.stringify(out).sha256_text(), BEATS_SHA, "beats 采集字段清单 sha256 拆分前后一致")
	var ids: Array = []
	for entry in out:
		ids.append(entry["id"])
	assert_true(ids.has("beat_round_open_1"), "round_open 键")
	assert_true(ids.has("beat_round_open_final"), "round_open final 键")
	assert_true(ids.has("beat_match_point"), "match_point")
	assert_true(ids.has("beat_losing_streak_2"), "losing_streak")
	assert_true(ids.has("beat_star3"), "star3")


func test_host_delegates_are_same_source() -> void:
	var h1: Array = []
	var s1: Array = []
	I18nCoverageCollect._collect_story(h1)
	I18nCoverageStory._collect_story(s1)
	assert_eq(h1, s1, "宿主 _collect_story 薄委托与 helper 同源")
	var h2: Array = []
	var s2: Array = []
	I18nCoverageCollect._collect_beats(h2)
	I18nCoverageStory._collect_beats(s2)
	assert_eq(h2, s2, "宿主 _collect_beats 薄委托与 helper 同源")
	var ha: Array = []
	var sa: Array = []
	I18nCoverageCollect._add(ha, "story", "x", "title")
	I18nCoverageStory._add(sa, "story", "x", "title")
	assert_eq(ha, sa, "宿主 _add 薄委托与 helper 同源")
	assert_eq(
		I18nCoverageCollect._json("res://data/roster/pool_24.json"),
		I18nCoverageStory._json("res://data/roster/pool_24.json"),
		"宿主 _json 薄委托与 helper 同源"
	)


func test_helper_json_and_add_fallbacks() -> void:
	assert_eq(I18nCoverageStory._json("res://data/zzz_no_such_file.json"), {}, "缺文件 → {}")
	var pool := I18nCoverageStory._json("res://data/roster/pool_24.json")
	assert_eq((pool.get("units", []) as Array).size(), 24, "读盘走 GameAssets")
	var out: Array = []
	I18nCoverageStory._add(out, "story", "", "title")
	I18nCoverageStory._add(out, "story", "x", "")
	assert_eq(out.size(), 0, "空 id / 空 field 跳过")
	I18nCoverageStory._add(out, "story", "x", "title")
	assert_eq(out, [{"kind": "story", "id": "x", "field": "title"}], "合法条目追加")


func test_source_contract_thin_delegates_static_and_no_reverse_ref() -> void:
	var host_text := FileAccess.get_file_as_string(COLLECT_SRC)
	var helper_text := FileAccess.get_file_as_string(STORY_SRC)
	assert_lte(host_text.count("\n"), 150, "i18n_coverage_collect.gd 必须 ≤150 行")
	assert_lte(helper_text.count("\n"), 115, "i18n_coverage_story.gd 必须 ≤115 行")
	for name in STORY_METHODS:
		assert_true(host_text.find("static func %s(" % name) >= 0, "宿主保留同名薄委托 %s" % name)
	assert_true(host_text.find("I18nCoverageStory._collect_story(out)") >= 0, "_collect_story 薄委托")
	assert_true(host_text.find("I18nCoverageStory._collect_beats(out)") >= 0, "_collect_beats 薄委托")
	assert_true(host_text.find("I18nCoverageStory._add(out, kind, id, field)") >= 0, "_add 薄委托")
	assert_true(host_text.find("return I18nCoverageStory._json(path)") >= 0, "_json 薄委托")
	for name in STORY_METHODS:
		assert_true(helper_text.find("static func %s(" % name) >= 0, "helper 需有 static %s" % name)
	assert_true(helper_text.find("story/roster_lines.json") >= 0, "story data/ 读取落 helper")
	assert_true(helper_text.find("story/beats.json") >= 0, "beats data/ 读取落 helper")
	assert_true(host_text.find("roster_lines.json") < 0, "story 采集实现已迁出宿主")
	assert_true(host_text.find("beats.json") < 0, "beats 采集实现已迁出宿主")
	assert_true(helper_text.find("\nfunc ") < 0, "I18nCoverageStory 只能有 static func")
	assert_true(helper_text.find("I18nCoverage.") < 0, "helper 不得反向引用 I18nCoverage")
	assert_true(helper_text.find("I18nCoverage(") < 0, "helper 不实例化 I18nCoverage")
	assert_true(helper_text.find("I18nCoverageCollect") < 0, "helper 不得反向引用 I18nCoverageCollect")
	assert_true(helper_text.find("Node") < 0, "helper 不碰节点")
	assert_true(helper_text.find("class_name I18nCoverageStory") >= 0, "helper class_name")
