extends SceneTree

## 缺译扫描 CLI：遍历已接线的数据内容文本字段，用 I18n.has_content 列出缺口。
## 用法：
##   "$GODOT_BIN" --headless --path . -s scripts/i18n_content_scan.gd -- --locale=en_US
##   "$GODOT_BIN" --headless --path . -s scripts/i18n_content_scan.gd -- --locale=zh_CN --json
## 选项：--locale=<id>（默认 en_US；运行时注入空界面文案表以便切换，不写盘）、
##       --json（机器可读输出）、--strict（有缺译时 exit 1）、--limit=N（最多打印 N 条）。


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var locale := "en_US"
	var as_json := false
	var strict := false
	var limit := 20
	for arg in OS.get_cmdline_user_args():
		var text := str(arg)
		if text.begins_with("--locale="):
			locale = text.substr("--locale=".length())
		elif text == "--json":
			as_json = true
		elif text == "--strict":
			strict = true
		elif text.begins_with("--limit="):
			var raw := text.substr("--limit=".length())
			if raw.is_valid_int():
				limit = maxi(int(raw), 0)
	if not I18n.set_locale(locale):
		I18n.install_table(locale, {})
		if not I18n.set_locale(locale):
			print("[i18n_scan] 无法切到语言：%s" % locale)
			quit(2)
			return
	var report := I18nCoverage.summary_for_current()
	var missing: Array = report.get("missing", [])
	if as_json:
		print(JSON.stringify(report))
	else:
		print(
			(
				"[i18n_scan] locale=%s expected=%d covered=%d missing=%d"
				% [
					str(report.get("locale", locale)),
					int(report.get("expected", 0)),
					int(report.get("covered", 0)),
					missing.size(),
				]
			)
		)
		for i in missing.size():
			if limit > 0 and i >= limit:
				print("[i18n_scan] ... 还有 %d 条（--limit=%d）" % [missing.size() - i, limit])
				break
			print("[i18n_scan] MISSING %s" % I18nCoverage.format_entry(missing[i]))
	quit(1 if strict and not missing.is_empty() else 0)
