class_name I18nCoverage
extends RefCounted

## 缺译扫描（core 层，只读 data/ 与 I18n.has_content，不改状态、不写盘）。
## 遍历已接线的数据内容文本字段（约定见 docs/design/i18n.md §4.7 / §4.8），
## 用 I18n.has_content 判断当前语言缺失的 (kind, id, field) 清单；
## 发布前检查用：CLI 见 scripts/i18n_content_scan.gd。
## data/ 采集器在 I18nCoverageCollect（core/i18n_coverage_collect.gd）。
## 注意：zh_CN 原文就在 data/*.json，本来不需要 content.json；该工具面向其它语言。

const DATA_DIR := I18nCoverageCollect.DATA_DIR
const SKILL_FIELDS := I18nCoverageCollect.SKILL_FIELDS


static func expected_fields() -> Array:
	## 全部应覆写的字段：[{kind, id, field}]，去重并按 kind/id/field 排序。
	var seen: Dictionary = {}
	for entry in _collect_expected():
		var key := "%s|%s|%s" % [entry["kind"], entry["id"], entry["field"]]
		if not seen.has(key):
			seen[key] = entry
	var out: Array = seen.values()
	out.sort_custom(_compare_fields)
	return out


static func missing_for_current() -> Array:
	## 当前语言缺译（无 I18n.has_content）的字段清单。
	var out: Array = []
	for entry in expected_fields():
		if not I18n.has_content(str(entry["kind"]), str(entry["id"]), str(entry["field"])):
			out.append(entry)
	return out


static func summary_for_current() -> Dictionary:
	## {locale, expected, covered, missing: [{kind, id, field}]}
	var expected := expected_fields()
	var missing := missing_for_current()
	return {
		"locale": I18n.locale(),
		"expected": expected.size(),
		"covered": expected.size() - missing.size(),
		"missing": missing,
	}


static func format_entry(entry: Dictionary) -> String:
	return "%s/%s.%s" % [entry.get("kind", ""), entry.get("id", ""), entry.get("field", "")]


static func _compare_fields(a: Dictionary, b: Dictionary) -> bool:
	var ka := format_entry(a)
	var kb := format_entry(b)
	return ka < kb


static func _collect_expected() -> Array:
	return I18nCoverageCollect._collect_expected()


static func _add(out: Array, kind: String, id: String, field: String) -> void:
	I18nCoverageCollect._add(out, kind, id, field)


static func _json(path: String) -> Dictionary:
	return I18nCoverageCollect._json(path)


static func _json_ids(dir_path: String) -> Array:
	return I18nCoverageCollect._json_ids(dir_path)
