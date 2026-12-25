class_name UiThemeConfig
extends RefCounted

## UI 主题配置：从 data/ui/theme.json 读字号 / 字体 / 间距 / 圆角 / 柔和投影参数。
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
	## 扁平矢量皮肤：圆角半径（pill = 全圆角胶囊）
	"radius": {"xs": 4, "sm": 8, "md": 12, "lg": 16, "xl": 22, "pill": 999},
	## 柔和投影：blur = shadow_size 像素，offset_y = 向下偏移，alpha_pct = 透明度百分比
	"shadow":
	{
		"blur": 8,
		"offset_y": 2,
		"alpha_pct": 18,
		"small_blur": 4,
		"small_alpha_pct": 12,
	},
}
const _INT_GROUPS := ["font_size", "spacing", "radius", "shadow"]
const _MAX_VALUE := {"shadow": 100}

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
	if not GameAssets.exists(path):
		push_warning("UiThemeConfig: 缺少 %s，使用内置默认主题" % path)
		return merged
	var raw := GameAssets.json(path)
	if raw.is_empty():
		push_warning("UiThemeConfig: %s 不是合法 JSON 对象，使用内置默认主题" % path)
		return merged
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
			var minimum := 1 if group == "font_size" else (0 if group != "radius" else 1)
			if ivalue < minimum:
				push_warning(
					"UiThemeConfig: %s.%s=%d 过小，回退 %d" % [group, key, ivalue, int(dst[key])]
				)
				continue
			var ceiling := int(_MAX_VALUE.get(group, 9999))
			dst[key] = mini(ivalue, ceiling)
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


static func radius(token: String) -> int:
	## 圆角半径 token：xs/sm/md/lg/xl 阶梯，pill 为全圆角胶囊。
	var radii: Dictionary = data().get("radius", {})
	var fallback: Dictionary = DEFAULTS["radius"]
	if radii.has(token):
		return int(radii[token])
	push_warning("UiThemeConfig: 未知圆角 token「%s」，回退 md" % token)
	return int(fallback.get("md", 12))


static func shadow_blur() -> int:
	return _shadow_value("blur")


static func shadow_offset_y() -> int:
	return _shadow_value("offset_y")


static func shadow_alpha() -> float:
	return float(_shadow_value("alpha_pct")) / 100.0


static func shadow_small_blur() -> int:
	return _shadow_value("small_blur")


static func shadow_small_alpha() -> float:
	return float(_shadow_value("small_alpha_pct")) / 100.0


static func theme_sig() -> String:
	## 圆角 / 投影参数签名（UiArt 样式缓存键用，从 UiArt 原样迁入）：theme.json 的值一变，签名就变。
	return (
		"%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"
		% [
			radius("xs"),
			radius("sm"),
			radius("md"),
			radius("lg"),
			radius("xl"),
			radius("pill"),
			shadow_blur(),
			shadow_offset_y(),
			shadow_alpha() * 100.0,
			shadow_small_blur(),
			shadow_small_alpha() * 100.0,
		]
	)


static func _shadow_value(key: String) -> int:
	var shadow: Dictionary = data().get("shadow", {})
	var fallback: Dictionary = DEFAULTS["shadow"]
	if shadow.has(key):
		return int(shadow[key])
	push_warning("UiThemeConfig: 未知投影 token「%s」，回退默认" % key)
	return int(fallback[key])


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
