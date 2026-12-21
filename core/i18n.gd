class_name I18n
extends RefCounted

## 国际化读取层（core 层，不依赖 sim / view）。
## 文案表：data/i18n/index.json（默认语言 + 可用语言列表）+ data/i18n/<locale>.json：
##   { "schema_version": 1, "locale": "zh_CN", "name": "简体中文", "strings": { "key": "文案" } }
## 读取走 GameAssets.json（缓存 + 导出包安全）；当前语言缺 key 回退默认语言 zh_CN，
## 再缺就原样返回 key 并记入 missing_keys()（界面可见缺口，测试/巡检可断言）。
## 格式化占位符统一用 {name}：I18n.t("title.continue_summary", {"round": 3, "hearts": 5})。
## 运行时切换语言：I18n.set_locale("en_US")；目前只有 zh_CN 表，其它语言后补。
## 设计/边界见 docs/design/i18n.md。

const I18N_DIR := "res://data/i18n/"
const INDEX_PATH := "res://data/i18n/index.json"
const FALLBACK_LOCALE := "zh_CN"

static var _locale: String = ""
static var _tables: Dictionary = {}
static var _installed: Dictionary = {}
static var _missing: Dictionary = {}
static var _warned: Dictionary = {}


static func reset() -> void:
	## 测试隔离 / 热重载语言表时清缓存；当前语言回到默认。
	_locale = ""
	_tables.clear()
	_installed.clear()
	_missing.clear()
	_warned.clear()


static func default_locale() -> String:
	var index := GameAssets.json(INDEX_PATH)
	var value := str(index.get("default", ""))
	return value if value != "" else FALLBACK_LOCALE


static func available_locales() -> Array:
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
	var text := _lookup(locale(), key)
	if text == "":
		var fallback := _lookup(default_locale(), key)
		if fallback == "":
			_missing[key] = true
			_warn_once(key)
			return key
		text = fallback
	return _format(text, args)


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


static func _warn_once(key: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning("I18n: 缺文案 key「%s」（%s），已原样返回 key" % [key, locale()])
