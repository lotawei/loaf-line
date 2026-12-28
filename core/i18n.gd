class_name I18n
extends RefCounted

## 国际化读取层（core 层，不依赖 sim / view）。
## 文案表：data/i18n/index.json（默认语言 + 可用语言列表）+ data/i18n/<locale>.json：
##   { "schema_version": 1, "locale": "zh_CN", "name": "简体中文", "strings": { "key": "文案" } }
## 读取走 GameAssets.json（缓存 + 导出包安全）；当前语言缺 key 回退默认语言 zh_CN，
## 再缺就原样返回 key 并记入 missing_keys()（界面可见缺口，测试/巡检可断言）。
## 格式化占位符统一用 {name}：I18n.t("title.continue_summary", {"round": 3, "hearts": 5})。
## 运行时切换语言：I18n.set_locale("en_US")；盘上已有 zh_CN / en_US 两份界面文案表，加新语言见 data/i18n/README.md。
## 数据内容文本（棋子/技能/饰品/事件/故事/引导…）不写进界面文案表，而是覆写表：
##   data/i18n/<locale>/content.json = {schema_version, locale, content: {<kind>: {<id>: {<field>: "..."}}}}
##   查表 I18n.content_text(kind, id, field, fallback, args)：当前语言缺译/空串/表坏 → 原样返回调用方给的原数据文本
##   （不记 missing_keys()、不 warn、不吞字）；数值/名字由调用方经 args 传入，只翻模板不翻数字。
## 设计/边界见 docs/design/i18n.md。

const I18N_DIR := "res://data/i18n/"
const INDEX_PATH := "res://data/i18n/index.json"
const FALLBACK_LOCALE := "zh_CN"

static var _locale: String = ""
static var _tables: Dictionary = {}
static var _installed: Dictionary = {}
static var _content_tables: Dictionary = {}
static var _content_installed: Dictionary = {}
static var _missing: Dictionary = {}
static var _warned: Dictionary = {}
static var _locales_override: Array = []


static func reset() -> void:
	## 测试隔离 / 热重载语言表时清缓存；当前语言回到默认。
	_locale = ""
	_tables.clear()
	_installed.clear()
	_content_tables.clear()
	_content_installed.clear()
	_missing.clear()
	_warned.clear()
	_locales_override.clear()


static func default_locale() -> String:
	var index := GameAssets.json(INDEX_PATH)
	var value := str(index.get("default", ""))
	return value if value != "" else FALLBACK_LOCALE


static func override_available_locales_for_tests(locales: Array) -> void:
	## 测试隔离 / 单语言画面回归：非空时 available_locales() 只返回这份名单；传 [] 取消（reset() 也会清）。
	_locales_override = locales.duplicate()


static func available_locales() -> Array:
	if not _locales_override.is_empty():
		return _locales_override.duplicate()
	var index := GameAssets.json(INDEX_PATH)
	var out: Array = []
	var raw: Variant = index.get("locales", [])
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			var locale_id := str(item)
			if locale_id != "" and not out.has(locale_id):
				out.append(locale_id)
	var fallback := default_locale()
	if not out.has(fallback):
		out.append(fallback)
	for key in _installed.keys():
		var installed_id := str(key)
		if not out.has(installed_id):
			out.append(installed_id)
	return out


static func locale() -> String:
	if _locale == "":
		_locale = default_locale()
	return _locale


static func locale_name(locale_id: String) -> String:
	## 语言自称（设置页语言选项显示名）：优先读该语言表 name 字段；
	## 运行时注入表没有顶层 name，认表内 "locale.name" 条目；都没有回退 locale id（不吞字）。
	if locale_id == "":
		return ""
	if _installed.has(locale_id):
		var label := _lookup(locale_id, "locale.name")
		return label if label != "" else locale_id
	var path := I18N_DIR + locale_id + ".json"
	if not GameAssets.exists(path):
		return locale_id
	var doc := GameAssets.json(path)
	var value := str(doc.get("name", ""))
	return value if value != "" else locale_id


static func set_locale(locale_id: String) -> bool:
	## 切到有文案表的语言；表不存在返回 false 且保持当前语言。
	if not _has_table(locale_id):
		return false
	_locale = locale_id
	return true


static func install_table(locale_id: String, strings: Dictionary) -> void:
	## 运行时注入语言包（测试 / 后续热更语言包用）；优先于 data/i18n/<locale>.json。
	if locale_id == "":
		return
	_installed[locale_id] = strings.duplicate(true)
	_tables.erase(locale_id)


static func has(key: String) -> bool:
	return _lookup(locale(), key) != "" or _lookup(default_locale(), key) != ""


static func t(key: String, args: Dictionary = {}) -> String:
	## 取文案并替换 {name} 占位符；缺 key 原样返回 key（不崩、不吞字）。
	return t_in(locale(), key, args)


static func t_in(locale_id: String, key: String, args: Dictionary = {}) -> String:
	## 取指定语言文案（不切换当前语言）：先该语言，缺 key 回退默认语言 zh_CN，再缺原样返回 key。
	## 供 core 里要同时产出多语言文本的纯函数（如 DailyShare 分享文案）使用。
	var loc := locale_id if locale_id != "" else locale()
	var text := _lookup(loc, key)
	if text == "":
		var fallback := _lookup(default_locale(), key)
		if fallback == "":
			_missing[key] = true
			_warn_once(key)
			return key
		text = fallback
	return _format(text, args)


static func content_text(
	kind: String, id: String, field: String, fallback: String, args: Dictionary = {}
) -> String:
	## 数据内容文本覆写查表：当前语言有非空覆写 → 用覆写（可带 {name} 占位符）；
	## 缺译 / 空串 / 非字符串 / 表坏 → 原样用 fallback（调用方给的原数据文本），不记 missing_keys()。
	var override_text := _content_lookup(locale(), kind, id, field)
	var template := override_text if override_text != "" else fallback
	return _format(template, args)


static func has_content(kind: String, id: String, field: String) -> bool:
	## 当前语言对 (kind, id, field) 是否有非空内容文本覆写。
	return _content_lookup(locale(), kind, id, field) != ""


static func install_content(locale_id: String, content: Dictionary) -> void:
	## 运行时注入某语言的内容文本覆写表（测试 / 后续热更语言包）；优先于 data/i18n/<locale>/content.json。
	if locale_id == "":
		return
	_content_installed[locale_id] = content.duplicate(true)
	_content_tables.erase(locale_id)


static func content_path(locale_id: String) -> String:
	## 内容文本覆写表路径约定：data/i18n/<locale>/content.json
	return I18N_DIR + locale_id + "/content.json"


static func missing_keys() -> Array:
	var out: Array = _missing.keys()
	out.sort()
	return out


static func _format(template: String, args: Dictionary) -> String:
	if args.is_empty():
		return template
	var out := template
	for raw_key in args.keys():
		out = out.replace("{%s}" % str(raw_key), str(args[raw_key]))
	return out


static func _lookup(locale_id: String, key: String) -> String:
	if key == "":
		return ""
	var table := _table_for(locale_id)
	var value: Variant = table.get(key, null)
	if typeof(value) != TYPE_STRING:
		return ""
	return str(value)


static func _has_table(locale_id: String) -> bool:
	if locale_id == "":
		return false
	if _installed.has(locale_id):
		return true
	var index := GameAssets.json(INDEX_PATH)
	var raw: Variant = index.get("locales", [])
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			if str(item) == locale_id:
				return true
	return GameAssets.exists(I18N_DIR + locale_id + ".json")


static func _table_for(locale_id: String) -> Dictionary:
	if locale_id == "":
		return {}
	if _installed.has(locale_id):
		var injected: Variant = _installed[locale_id]
		if typeof(injected) == TYPE_DICTIONARY:
			return injected as Dictionary
		return {}
	if _tables.has(locale_id):
		var cached: Variant = _tables[locale_id]
		if typeof(cached) == TYPE_DICTIONARY:
			return cached as Dictionary
		return {}
	var doc := GameAssets.json(I18N_DIR + locale_id + ".json")
	var raw: Variant = doc.get("strings", {})
	var table: Dictionary = {}
	if typeof(raw) == TYPE_DICTIONARY:
		table = raw as Dictionary
	_tables[locale_id] = table
	return table


static func _content_lookup(locale_id: String, kind: String, id: String, field: String) -> String:
	if locale_id == "" or kind == "" or id == "" or field == "":
		return ""
	var table := _content_for(locale_id)
	var by_kind: Variant = table.get(kind, null)
	if typeof(by_kind) != TYPE_DICTIONARY:
		return ""
	var entry: Variant = (by_kind as Dictionary).get(id, null)
	if typeof(entry) != TYPE_DICTIONARY:
		return ""
	var value: Variant = (entry as Dictionary).get(field, null)
	if typeof(value) != TYPE_STRING:
		return ""
	return str(value)


static func _content_for(locale_id: String) -> Dictionary:
	if _content_installed.has(locale_id):
		var injected: Variant = _content_installed[locale_id]
		if typeof(injected) == TYPE_DICTIONARY:
			return injected as Dictionary
		return {}
	if _content_tables.has(locale_id):
		var cached: Variant = _content_tables[locale_id]
		if typeof(cached) == TYPE_DICTIONARY:
			return cached as Dictionary
		return {}
	var table: Dictionary = {}
	var path := content_path(locale_id)
	if GameAssets.exists(path):
		var doc := GameAssets.json(path)
		var raw: Variant = doc.get("content", {})
		if typeof(raw) == TYPE_DICTIONARY:
			table = raw as Dictionary
	_content_tables[locale_id] = table
	return table


static func _warn_once(key: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning("I18n: 缺文案 key「%s」（%s），已原样返回 key" % [key, locale()])
