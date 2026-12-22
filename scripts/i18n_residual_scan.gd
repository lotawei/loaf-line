extends SceneTree

## 视图层硬编码中文残留扫描 CLI（只读）：遍历 view/**/*.gd 非注释字符串字面量里的 CJK，
## 按 data/i18n/residual_whitelist.json 分类输出；hardcoded 必须为 0。
## 用法：
##   "$GODOT_BIN" --headless --path . -s scripts/i18n_residual_scan.gd
##   "$GODOT_BIN" --headless --path . -s scripts/i18n_residual_scan.gd -- --json --all
## 选项：--json（机器可读）、--all（连 whitelisted/i18n_call 一起列）、
##       --strict（有 hardcoded 时 exit 1）、--limit=N（最多列 N 条，0 = 不限）。


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var as_json := false
	var show_all := false
	var strict := false
	var limit := 40
	for arg in OS.get_cmdline_user_args():
		var text := str(arg)
		if text == "--json":
			as_json = true
		elif text == "--all":
			show_all = true
		elif text == "--strict":
			strict = true
		elif text.begins_with("--limit="):
			var raw := text.substr("--limit=".length())
			if raw.is_valid_int():
				limit = maxi(int(raw), 0)
	var report := I18nResidualScan.scan()
	var hardcoded: Array = report.get("hardcoded", [])
	if as_json:
		print(JSON.stringify(report))
	else:
		print(I18nResidualScan.report_text(report))
		_print_group("HARDCODED", hardcoded, limit)
		if show_all:
			_print_group("WHITELISTED", report.get("whitelisted", []), limit)
			_print_group("I18N_CALL", report.get("i18n_call", []), limit)
	quit(1 if strict and not hardcoded.is_empty() else 0)


func _print_group(label: String, items: Array, limit: int) -> void:
	for i in items.size():
		if limit > 0 and i >= limit:
			print("[residual_scan] ... %s 还有 %d 条（--limit=%d）" % [label, items.size() - i, limit])
			break
		print("[residual_scan] %s %s" % [label, I18nResidualScan.format_hit(items[i])])
