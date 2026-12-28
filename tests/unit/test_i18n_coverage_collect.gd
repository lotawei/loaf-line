extends GutTest

## i18n-coverage-collect-extract 契约：core/i18n_coverage.gd 的 data/ 采集器块迁到
## I18nCoverageCollect（core/i18n_coverage_collect.gd，全 static、入参只有路径/字典/输出数组、
## 只读 data/ 与 GameAssets、不反向引用 I18nCoverage）；宿主保留 expected_fields /
## missing_for_current / summary_for_current / format_entry / _compare_fields 与 4 个
## 同名 static 薄委托（_collect_expected / _add / _json / _json_ids），350 → ≤90 行（helper ≤300）。

const HOST_SRC := "res://core/i18n_coverage.gd"
const COLLECT_SRC := "res://core/i18n_coverage_collect.gd"

const COLLECT_METHODS: Array[String] = [
	"_collect_expected",
	"_collect_roster",
	"_collect_items",
	"_collect_habits",
	"_collect_events",
	"_collect_story",
	"_collect_beats",
	"_collect_leaders",
	"_collect_tutorial",
	"_collect_meta_and_daily",
	"_collect_combos",
	"_collect_stages",
	"_collect_stall",
	"_add",
	"_json",
	"_json_ids",
]

const DELEGATES: Array[String] = ["_collect_expected", "_add", "_json", "_json_ids"]

const KIND_COUNTS := {
	"combos": 8,
	"daily": 1,
	"events": 23,
	"habits": 54,
	"items": 48,
	"leaders": 24,
	"meta": 10,
	"skills": 120,
	"stages": 3,
	"stall": 6,
	"story": 80,
	"tutorial": 11,
	"units": 24,
}

const EXPECTED_SHA := "c00075a6e1eb8b4d3c898d0d52bda3aaa70df638bdb526eb1600bfaed82df471"


func before_each() -> void:
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func test_const_aliases_same_source() -> void:
	assert_eq(I18nCoverage.DATA_DIR, I18nCoverageCollect.DATA_DIR, "DATA_DIR 别名同源")
	assert_eq(I18nCoverage.DATA_DIR, "res://data/")
	assert_eq(I18nCoverage.SKILL_FIELDS, I18nCoverageCollect.SKILL_FIELDS, "SKILL_FIELDS 别名同源")
	assert_eq(I18nCoverage.SKILL_FIELDS, ["name", "trigger", "body", "star2", "star3"])


func test_collect_expected_matches_host_and_kind_counts_baseline() -> void:
	var raw := I18nCoverageCollect._collect_expected()
	assert_eq(raw.size(), 412, "原始采集条目 412 条（13 个 kind）")
	assert_eq(I18nCoverage._collect_expected(), raw, "宿主 _collect_expected 薄委托与 helper 同源")
	var expected := I18nCoverage.expected_fields()
	assert_eq(expected.size(), 412, "去重排序后仍 412 条")
	var counts: Dictionary = {}
	for entry in expected:
		var kind := str(entry["kind"])
		counts[kind] = int(counts.get(kind, 0)) + 1
	assert_eq(counts.size(), KIND_COUNTS.size(), "kind 个数基线")
	for kind in KIND_COUNTS.keys():
		assert_eq(int(counts.get(kind, -1)), int(KIND_COUNTS[kind]), "kind %s 计数基线" % str(kind))
	assert_eq(
		JSON.stringify(expected).sha256_text(),
		EXPECTED_SHA,
		"expected_fields() 全量 (kind,id,field) 清单 sha256 拆分前后一致"
	)


func test_json_and_json_ids_fallbacks() -> void:
	assert_eq(I18nCoverageCollect._json("res://data/zzz_no_such_file.json"), {}, "缺文件 → {}")
	assert_eq(I18nCoverageCollect._json_ids("res://data/zzz_no_such_dir"), [], "目录不存在 → []")
	assert_eq(I18nCoverageCollect._json_ids("res://data/items").size(), 12, "items 12 件")
	var roster_ids := I18nCoverageCollect._json_ids("res://data/roster")
	assert_eq(roster_ids, ["pool_24", "reserve"], "缺 id 回落文件名并按字典序")
	var pool := I18nCoverageCollect._json("res://data/roster/pool_24.json")
	assert_eq((pool.get("units", []) as Array).size(), 24, "读盘字典走 GameAssets")
	# 宿主薄委托同源
	assert_eq(I18nCoverage._json("res://data/roster/pool_24.json"), pool)
	assert_eq(I18nCoverage._json("res://data/zzz_no_such_file.json"), {})
	assert_eq(I18nCoverage._json_ids("res://data/roster"), roster_ids)
	assert_eq(I18nCoverage._json_ids("res://data/zzz_no_such_dir"), [])


func test_add_skips_empty_id_or_field_and_appends_entry() -> void:
	var out: Array = []
	I18nCoverageCollect._add(out, "units", "", "name")
	I18nCoverageCollect._add(out, "units", "capybara_drift", "")
	I18nCoverageCollect._add(out, "units", "", "")
	assert_eq(out.size(), 0, "空 id / 空 field 跳过")
	I18nCoverageCollect._add(out, "units", "capybara_drift", "name")
	assert_eq(out.size(), 1)
	assert_eq(out[0], {"kind": "units", "id": "capybara_drift", "field": "name"})
	I18nCoverageCollect._add(out, "skills", "blend_in", "body")
	assert_eq(out.size(), 2, "合法条目追加")
	assert_eq(out[1], {"kind": "skills", "id": "blend_in", "field": "body"})
	# kind 不守门（只守 id / field）
	var kindless: Array = []
	I18nCoverageCollect._add(kindless, "", "x", "name")
	assert_eq(kindless.size(), 1)
	# 宿主 _add 薄委托同源
	var host_out: Array = []
	I18nCoverage._add(host_out, "units", "capybara_drift", "name")
	I18nCoverage._add(host_out, "units", "", "name")
	assert_eq(host_out, [{"kind": "units", "id": "capybara_drift", "field": "name"}])


func test_en_us_summary_covered_equals_expected_baseline() -> void:
	assert_true(I18n.set_locale("en_US"))
	var summary := I18nCoverage.summary_for_current()
	assert_eq(str(summary.get("locale", "")), "en_US")
	assert_eq(int(summary.get("expected", 0)), 412)
	assert_eq(int(summary.get("covered", 0)), 412, "en_US 全覆盖")
	assert_eq((summary.get("missing", []) as Array).size(), 0)
	assert_eq(I18nCoverage.missing_for_current(), [])
	assert_eq(
		I18nCoverage.format_entry({"kind": "units", "id": "capybara_drift", "field": "name"}),
		"units/capybara_drift.name"
	)


func test_source_contract_thin_delegates_static_and_no_reverse_ref() -> void:
	var host_text := FileAccess.get_file_as_string(HOST_SRC)
	var collect_text := FileAccess.get_file_as_string(COLLECT_SRC)
	# 行数锁与薄委托逐条源码
	assert_lte(host_text.count("\n"), 90, "i18n_coverage.gd 必须 ≤90 行")
	assert_lte(collect_text.count("\n"), 150, "i18n_coverage_collect.gd 必须 ≤150 行")
	assert_true(
		host_text.find("return I18nCoverageCollect._collect_expected()") >= 0,
		"_collect_expected 薄委托"
	)
	assert_true(host_text.find("I18nCoverageCollect._add(out, kind, id, field)") >= 0, "_add 薄委托")
	assert_true(host_text.find("return I18nCoverageCollect._json(path)") >= 0, "_json 薄委托")
	assert_true(
		host_text.find("return I18nCoverageCollect._json_ids(dir_path)") >= 0, "_json_ids 薄委托"
	)
	for name in DELEGATES:
		assert_true(host_text.find("static func %s(" % name) >= 0, "宿主保留同名薄委托 %s" % name)
	for name in COLLECT_METHODS:
		assert_true(collect_text.find("static func %s(" % name) >= 0, "helper 需有 static %s" % name)
	# 宿主保留扫描主体、常量走别名、采集实现已迁出
	for fn in [
		"expected_fields",
		"missing_for_current",
		"summary_for_current",
		"format_entry",
		"_compare_fields"
	]:
		assert_true(host_text.find("static func %s(" % fn) >= 0, "宿主保留 %s" % fn)
	assert_true(host_text.find("I18nCoverageCollect.DATA_DIR") >= 0, "DATA_DIR 走别名")
	assert_true(host_text.find("I18nCoverageCollect.SKILL_FIELDS") >= 0, "SKILL_FIELDS 走别名")
	assert_true(host_text.find("pool_24.json") < 0, "data/ 遍历实现已迁出宿主")
	assert_true(collect_text.find("pool_24.json") >= 0, "data/ 遍历实现落 helper")
	assert_true(host_text.find("StallOffers") < 0, "_collect_stall 已迁出宿主")
	assert_true(collect_text.find("StallOffers.offers()") >= 0, "_collect_stall 留 helper")
	# helper 全 static、不反向引用宿主、不碰节点
	assert_true(collect_text.find("\nfunc ") < 0, "I18nCoverageCollect 只能有 static func")
	assert_true(collect_text.find("I18nCoverage.") < 0, "helper 不得反向引用 I18nCoverage")
	assert_true(collect_text.find("I18nCoverage(") < 0, "helper 不实例化 I18nCoverage")
	assert_true(collect_text.find("Node") < 0, "helper 不碰节点")
	assert_true(collect_text.find("class_name I18nCoverageCollect") >= 0, "helper class_name")
