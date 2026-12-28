extends GutTest

## i18n-coverage-collect-extras-split 契约：core/i18n_coverage_collect.gd 的 leaders / tutorial /
## meta_and_daily 采集块与 _json_ids 迁到 I18nCoverageExtras（core/i18n_coverage_extras.gd，
## 全 static、入参只有路径/字典/输出数组、只读 data/ 与 GameAssets、不反向引用
## I18nCoverage / I18nCoverageCollect / I18nCoverageStory）；宿主保留 4 个同名 static 薄委托
## （136 行，测锁 ≤150）；helper 104 行（测锁 ≤135）。

const COLLECT_SRC := "res://core/i18n_coverage_collect.gd"
const EXTRAS_SRC := "res://core/i18n_coverage_extras.gd"

const LEADERS_COUNT := 24
const LEADERS_SHA := "fcc7939bcf1636c267d35787e149e2105f34a86fa4dfda5e23f616432d0c8bad"
const TUTORIAL_COUNT := 11
const TUTORIAL_SHA := "4b233aecc0e22a0395abf981c3c29ea42a87fc329254f0a86e43b249805ccc7f"
const META_COUNT := 11
const META_SHA := "4f97687693418cec5dbf75da23f475e101f6072ced853d4d4385fe470f3764c3"

const EXTRAS_METHODS: Array[String] = [
	"_collect_leaders",
	"_collect_tutorial",
	"_collect_meta_and_daily",
	"_json_ids",
	"_add",
	"_json",
]
const DELEGATES: Array[String] = [
	"_collect_leaders", "_collect_tutorial", "_collect_meta_and_daily", "_json_ids"
]


func before_each() -> void:
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func test_helper_leaders_fields_baseline() -> void:
	var out: Array = []
	I18nCoverageExtras._collect_leaders(out)
	assert_eq(out.size(), LEADERS_COUNT, "leaders 24 条（3 位带队人 × name/passive/三阶段 name·text）")
	assert_eq(JSON.stringify(out).sha256_text(), LEADERS_SHA, "leaders 采集字段清单 sha256 拆分前后一致")
	var keys: Array = []
	for entry in out:
		assert_eq(str(entry["kind"]), "leaders", "kind 恒为 leaders")
		keys.append("%s.%s" % [str(entry["id"]), str(entry["field"])])
	assert_true(keys.has("park_ranger.stage2_text"), "阶段键 stage<index>_text")
	assert_true(keys.has("warm_pad_keeper.passive"), "passive 字段")
	assert_true(keys.has("bath_lifeguard.name"), "name 字段")


func test_helper_tutorial_fields_baseline() -> void:
	var out: Array = []
	I18nCoverageExtras._collect_tutorial(out)
	assert_eq(out.size(), TUTORIAL_COUNT, "tutorial 11 条（步骤本体 + stages 子舞台覆写）")
	assert_eq(JSON.stringify(out).sha256_text(), TUTORIAL_SHA, "tutorial 采集字段清单 sha256 拆分前后一致")
	var keys: Array = []
	for entry in out:
		assert_eq(str(entry["kind"]), "tutorial", "kind 恒为 tutorial")
		keys.append("%s.%s" % [str(entry["id"]), str(entry["field"])])
	assert_true(keys.has("buy.kicker"), "步骤本体 kicker")
	assert_true(keys.has("battle.event_pending.text"), "stages 子舞台 id = step_id.key")
	assert_true(keys.has("explain.hint"), "hint 字段")


func test_helper_meta_and_daily_baseline() -> void:
	var out: Array = []
	I18nCoverageExtras._collect_meta_and_daily(out)
	assert_eq(out.size(), META_COUNT, "meta 10 条 + daily 1 条")
	assert_eq(JSON.stringify(out).sha256_text(), META_SHA, "meta + daily 采集字段清单 sha256 拆分前后一致")
	var kinds: Array = []
	for entry in out:
		kinds.append(str(entry["kind"]))
	assert_eq(kinds.count("meta"), 10, "meta 10 条")
	assert_eq(kinds.count("daily"), 1, "daily 1 条")
	var has_daily := false
	for entry in out:
		if (
			str(entry["kind"]) == "daily"
			and str(entry["id"]) == "daily_challenge"
			and str(entry["field"]) == "title"
		):
			has_daily = true
	assert_true(has_daily, "daily title 条目")


func test_host_delegates_are_same_source() -> void:
	var h1: Array = []
	var e1: Array = []
	I18nCoverageCollect._collect_leaders(h1)
	I18nCoverageExtras._collect_leaders(e1)
	assert_eq(h1, e1, "宿主 _collect_leaders 薄委托与 helper 同源")
	var h2: Array = []
	var e2: Array = []
	I18nCoverageCollect._collect_tutorial(h2)
	I18nCoverageExtras._collect_tutorial(e2)
	assert_eq(h2, e2, "宿主 _collect_tutorial 薄委托与 helper 同源")
	var h3: Array = []
	var e3: Array = []
	I18nCoverageCollect._collect_meta_and_daily(h3)
	I18nCoverageExtras._collect_meta_and_daily(e3)
	assert_eq(h3, e3, "宿主 _collect_meta_and_daily 薄委托与 helper 同源")
	assert_eq(
		I18nCoverageCollect._json_ids("res://data/leaders"),
		I18nCoverageExtras._json_ids("res://data/leaders"),
		"宿主 _json_ids 薄委托与 helper 同源"
	)


func test_helper_json_ids_and_json_fallbacks() -> void:
	assert_eq(I18nCoverageExtras._json("res://data/zzz_no_such_file.json"), {}, "缺文件 → {}")
	var pool := I18nCoverageExtras._json("res://data/roster/pool_24.json")
	assert_eq((pool.get("units", []) as Array).size(), 24, "读盘走 GameAssets")
	assert_eq(I18nCoverageExtras._json_ids("res://data/zzz_no_such_dir"), [], "目录不存在 → []")
	assert_eq(
		I18nCoverageExtras._json_ids("res://data/leaders"),
		["bath_lifeguard", "park_ranger", "warm_pad_keeper"],
		"leaders 目录按 doc.id 字典序"
	)
	assert_eq(
		I18nCoverageExtras._json_ids("res://data/roster"), ["pool_24", "reserve"], "缺 id 回落文件名"
	)
	var out: Array = []
	I18nCoverageExtras._add(out, "leaders", "", "name")
	I18nCoverageExtras._add(out, "leaders", "x", "")
	assert_eq(out.size(), 0, "_add 空 id / 空 field 跳过")
	I18nCoverageExtras._add(out, "leaders", "x", "name")
	assert_eq(out, [{"kind": "leaders", "id": "x", "field": "name"}], "_add 合法条目追加")


func test_source_contract_thin_delegates_static_and_no_reverse_ref() -> void:
	var host_text := FileAccess.get_file_as_string(COLLECT_SRC)
	var helper_text := FileAccess.get_file_as_string(EXTRAS_SRC)
	assert_lte(host_text.count("\n"), 150, "i18n_coverage_collect.gd 必须 ≤150 行")
	assert_lte(helper_text.count("\n"), 135, "i18n_coverage_extras.gd 必须 ≤135 行")
	for name in DELEGATES:
		assert_true(host_text.find("static func %s(" % name) >= 0, "宿主保留同名薄委托 %s" % name)
	assert_true(
		host_text.find("I18nCoverageExtras._collect_leaders(out)") >= 0, "_collect_leaders 薄委托"
	)
	assert_true(
		host_text.find("I18nCoverageExtras._collect_tutorial(out)") >= 0, "_collect_tutorial 薄委托"
	)
	assert_true(
		host_text.find("I18nCoverageExtras._collect_meta_and_daily(out)") >= 0,
		"_collect_meta_and_daily 薄委托"
	)
	assert_true(
		host_text.find("return I18nCoverageExtras._json_ids(dir_path)") >= 0, "_json_ids 薄委托"
	)
	for name in EXTRAS_METHODS:
		assert_true(helper_text.find("static func %s(" % name) >= 0, "helper 需有 static %s" % name)
	assert_true(helper_text.find("ui/tutorial.json") >= 0, "tutorial data/ 读取落 helper")
	assert_true(helper_text.find("meta/unlocks.json") >= 0, "meta data/ 读取落 helper")
	assert_true(helper_text.find('"leaders/"') >= 0, "leaders data/ 读取落 helper")
	assert_true(host_text.find("ui/tutorial.json") < 0, "tutorial 采集实现已迁出宿主")
	assert_true(host_text.find("meta/unlocks.json") < 0, "meta 采集实现已迁出宿主")
	assert_true(host_text.find("leaders/") < 0, "leaders 采集实现已迁出宿主")
	assert_true(host_text.find("DirAccess.open") < 0, "_json_ids 实现已迁出宿主")
	assert_true(helper_text.find("\nfunc ") < 0, "I18nCoverageExtras 只能有 static func")
	assert_true(helper_text.find("I18nCoverage.") < 0, "helper 不得反向引用 I18nCoverage")
	assert_true(helper_text.find("I18nCoverageCollect") < 0, "helper 不得反向引用 I18nCoverageCollect")
	assert_true(helper_text.find("I18nCoverageStory") < 0, "helper 不得反向引用 I18nCoverageStory")
	assert_true(helper_text.find("Node") < 0, "helper 不碰节点")
	assert_true(helper_text.find("class_name I18nCoverageExtras") >= 0, "helper class_name")
