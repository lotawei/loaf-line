class_name I18nResidualScan
extends RefCounted

## 视图层硬编码中文残留扫描（只读）：遍历 `view/**/*.gd`，抽出**非注释**字符串字面量里含
## CJK 的行，并按 `data/i18n/residual_whitelist.json` 分类（约定见 docs/design/i18n.md §4.18）：
##   whitelisted —— 白名单文件（诊断日志 / 调试页 / 数据默认文案 fallback / 字体覆盖测试清单 / zh 着色关键词）
##   i18n_call   —— 该行已走 `I18n.t` / `I18n.content_text`（中文只是 fallback 或传入的默认文本）
##   hardcoded   —— 真静态硬编码（必须为 0；要显示就进双表 key + 两语言对齐）
## CLI：scripts/i18n_residual_scan.gd（--json / --all / --strict）。

const VIEW_DIR := "res://view"
const WHITELIST_PATH := "res://data/i18n/residual_whitelist.json"


static func scan(
	view_dir: String = VIEW_DIR, whitelist_path: String = WHITELIST_PATH
) -> Dictionary:
	var whitelist := load_whitelist(whitelist_path)
	var entries: Dictionary = whitelist.get("files", {})
	var hits: Array = []
	for file in _gd_files(view_dir):
		var rel := _rel_path(file)
		var text := FileAccess.get_file_as_string(file)
		var lines := text.split("\n")
		var entry: Dictionary = entries.get(rel, {})
		for i in lines.size():
			var literals := cjk_literals(lines[i])
			if literals.is_empty():
				continue
			var line_text := lines[i].strip_edges()
			var kind := classify_line(line_text, entry)
			var reason := str(entry.get("reason", "")) if kind == "whitelisted" else ""
			(
				hits
				. append(
					{
						"file": rel,
						"line": i + 1,
						"text": line_text,
						"literals": literals,
						"kind": kind,
						"reason": reason,
					}
				)
			)
	var out := {
		"hits": hits,
		"hardcoded": [],
		"whitelisted": [],
		"i18n_call": [],
		"counts": {"total": hits.size(), "hardcoded": 0, "whitelisted": 0, "i18n_call": 0},
	}
	for h in hits:
		var k := str(h["kind"])
		(out[k] as Array).append(h)
		out["counts"][k] = int(out["counts"][k]) + 1
	return out


static func classify_line(line_text: String, whitelist_entry: Dictionary) -> String:
	## 白名单文件 → whitelisted；该行已调 I18n.t/content_text → i18n_call；否则 hardcoded。
	if not whitelist_entry.is_empty():
		return "whitelisted"
	if line_text.find("I18n.") >= 0:
		return "i18n_call"
	return "hardcoded"


static func load_whitelist(path: String = WHITELIST_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"files": {}}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"files": {}}
	var raw: Variant = (parsed as Dictionary).get("files", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return {"files": {}}
	return {"files": raw}


static func cjk_literals(line: String) -> Array:
	## 单行内字符串字面量（"..." / '...'）含 CJK 的内容列表；`#` 之后的注释不算。
	var out: Array = []
	var i := 0
	var n := line.length()
	var quote := ""
	var buf := ""
	while i < n:
		var ch := line[i]
		if quote == "":
			if ch == "#":
				break
			if ch == '"' or ch == "'":
				quote = ch
				buf = ""
			i += 1
			continue
		if ch == "\\":
			buf += ch
			if i + 1 < n:
				buf += line[i + 1]
			i += 2
			continue
		if ch == quote:
			if has_cjk(buf):
				out.append(buf)
			quote = ""
			buf = ""
			i += 1
			continue
		buf += ch
		i += 1
	return out


static func has_cjk(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0x4E00 and c <= 0x9FFF:
			return true
	return false


static func format_hit(hit: Dictionary) -> String:
	return "%s:%d  %s" % [hit.get("file", ""), int(hit.get("line", 0)), hit.get("text", "")]


static func report_text(report: Dictionary) -> String:
	var c: Dictionary = report.get("counts", {})
	return (
		"[residual_scan] hits=%d whitelisted=%d i18n_call=%d hardcoded=%d"
		% [
			int(c.get("total", 0)),
			int(c.get("whitelisted", 0)),
			int(c.get("i18n_call", 0)),
			int(c.get("hardcoded", 0)),
		]
	)


static func _rel_path(file: String) -> String:
	return file.trim_prefix("res://")


static func _gd_files(dir_path: String) -> Array:
	## 递归收集 .gd，按路径排序（输出稳定，便于基线与测试）。
	var out: Array = []
	_collect_gd(dir_path, out)
	out.sort()
	return out


static func _collect_gd(dir_path: String, out: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child := dir_path.path_join(name)
		if dir.current_is_dir():
			_collect_gd(child, out)
		elif name.ends_with(".gd"):
			out.append(child)
		name = dir.get_next()
	dir.list_dir_end()
