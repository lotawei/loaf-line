class_name UiThemeConfig
extends RefCounted

## UI 主题配置：从 data/ui/theme.json 读字号 / 字体 / 间距 / 像素边参数。
## 缺文件、坏 JSON、缺字段时逐项回退内置默认并 push_warning，界面不崩。
## 改 JSON 即可全局改 UI，不用改 view/*.gd。

const THEME_PATH := "res://data/ui/theme.json"
const BASE_THEME_PATH := "res://view/ui_theme.tres"
const DEFAULTS := {
	"font_family": "res://fonts/cjk_ui_font.tres",
	"font_size":
	{
		"title": 40,
		"h1": 30,
		"h2": 24,
		"body": 16,
		"caption": 13,
		"small": 12,
		"number": 26,
	},
	"spacing": {"xs": 4, "sm": 8, "md": 12, "lg": 16, "xl": 24},
	"edge": {"thickness": 1, "shadow": 2},
	"corner_step": 2,
}
const _INT_GROUPS := ["font_size", "spacing", "edge"]

static var _data: Dictionary = {}
static var _loaded: bool = false


static func reset() -> void:
	## 测试用：清空缓存，下次访问重新读 JSON。
	_data = {}
	_loaded = false


static func reload(path := THEME_PATH) -> void:
	_data = load_data(path)
	_loaded = true


static func data() -> Dictionary:
	if not _loaded:
		reload()
	return _data


static func use_data(overrides: Dictionary) -> void:
	## 测试 / 运行时临时覆盖：在默认值上深合并一层，不改磁盘文件。
	var merged := DEFAULTS.duplicate(true)
	_merge_overrides(merged, overrides)
	_data = merged
	_loaded = true


static func load_data(path: String) -> Dictionary:
	## 纯函数：读 JSON 并逐字段校验回退，返回合并后的完整配置。
	var merged := DEFAULTS.duplicate(true)
	if not FileAccess.file_exists(path):
		push_warning("UiThemeConfig: 缺少 %s，使用内置默认主题" % path)
		return merged
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_warning("UiThemeConfig: %s 不是合法 JSON 对象，使用内置默认主题" % path)
		return merged
	var raw: Dictionary = parsed
	var family := str(raw.get("font_family", ""))
	if family == "":
		push_warning("UiThemeConfig: 缺少 font_family，回退 %s" % DEFAULTS["font_family"])
	else:
		merged["font_family"] = family
	for group in _INT_GROUPS:
		var raw_group: Variant = raw.get(group, null)
		if not raw_group is Dictionary:
			push_warning("UiThemeConfig: 缺少 %s，整组回退内置默认" % group)
			continue
		var src: Dictionary = raw_group
		var dst: Dictionary = merged[group]
		for key in dst.keys():
			if not src.has(key):
				push_warning("UiThemeConfig: 缺少 %s.%s，回退 %d" % [group, key, int(dst[key])])
				continue
			var value: Variant = src[key]
			if not (value is int or value is float):
				push_warning("UiThemeConfig: %s.%s 不是数字，回退 %d" % [group, key, int(dst[key])])
				continue
			var ivalue := int(value)
			var minimum := 1 if group == "font_size" else 0
			if ivalue < minimum:
				push_warning(
					"UiThemeConfig: %s.%s=%d 过小，回退 %d" % [group, key, ivalue, int(dst[key])]
				)
				continue
			dst[key] = ivalue
	if not raw.has("corner_step"):
		push_warning("UiThemeConfig: 缺少 corner_step，回退 %d" % int(DEFAULTS["corner_step"]))
	else:
		var step: Variant = raw["corner_step"]
		if step is int or step is float:
			merged["corner_step"] = maxi(int(step), 0)
		else:
			push_warning("UiThemeConfig: corner_step 不是数字，回退内置默认")
	return merged


static func _merge_overrides(dst: Dictionary, overrides: Dictionary) -> void:
	for key in overrides.keys():
		var value: Variant = overrides[key]
		if value is Dictionary and dst.get(key, null) is Dictionary:
			var sub: Dictionary = dst[key]
			var src: Dictionary = value
			for subkey in src.keys():
				sub[subkey] = src[subkey]
		else:
			dst[key] = value


static func font_family() -> String:
	return str(data().get("font_family", DEFAULTS["font_family"]))


static func font_size(token: String) -> int:
	var sizes: Dictionary = data().get("font_size", {})
	var fallback: Dictionary = DEFAULTS["font_size"]
	if sizes.has(token):
		return int(sizes[token])
	push_warning("UiThemeConfig: 未知字号 token「%s」，回退 body" % token)
	return int(fallback.get("body", 16))


static func spacing(token: String) -> int:
	var spaces: Dictionary = data().get("spacing", {})
	var fallback: Dictionary = DEFAULTS["spacing"]
	if spaces.has(token):
		return int(spaces[token])
	push_warning("UiThemeConfig: 未知间距 token「%s」，回退 sm" % token)
	return int(fallback.get("sm", 8))


static func edge_thickness() -> int:
	var edge: Dictionary = data().get("edge", {})
	return int(edge.get("thickness", DEFAULTS["edge"]["thickness"]))


static func edge_shadow() -> int:
	var edge: Dictionary = data().get("edge", {})
	return int(edge.get("shadow", DEFAULTS["edge"]["shadow"]))


static func corner_step() -> int:
	return int(data().get("corner_step", DEFAULTS["corner_step"]))


static func load_font(path := "") -> Font:
	## 按 JSON 的 font_family 取字体；路径缺失/加载失败回退 Theme 自带字体并告警。
	var font_path := path if path != "" else font_family()
	if ResourceLoader.exists(font_path):
		var res: Resource = load(font_path)
		if res is Font:
			return res as Font
	push_warning("UiThemeConfig: 字体 %s 不存在，回退 Theme 默认字体" % font_path)
	var base: Theme = load(BASE_THEME_PATH) as Theme
	if base != null and base.default_font != null:
		return base.default_font
	return ThemeDB.fallback_font


static func build_theme() -> Theme:
	## 以 ui_theme.tres 为底，叠上 JSON 里的字体、正文字号、行距。
	var base: Theme = load(BASE_THEME_PATH) as Theme
	var theme: Theme = base.duplicate(true) if base != null else Theme.new()
	theme.default_font = load_font()
	theme.default_font_size = font_size("body")
	theme.set_font("font", "Label", theme.default_font)
	theme.set_font("font", "Button", theme.default_font)
	theme.set_font("normal_font", "RichTextLabel", theme.default_font)
	theme.set_constant("line_spacing", "Label", spacing("xs"))
	theme.set_constant("line_separation", "RichTextLabel", spacing("xs"))
	return theme


static func apply_to(root: Control) -> void:
	if root == null:
		return
	root.theme = build_theme()
