class_name HpBarFx
extends Control

## 战斗血条伤害反馈的覆盖层（纯表现，不改 sim）：画在既有 ProgressBar 之上，
## 只负责三件事——延迟掉血的浅色残影段、受击瞬间前景条白闪、Hp 文本放大/闪色的参数源。
## 所有数字与颜色来自 data/vfx/hp_feedback.json；缺文件/坏字段回退安全默认，不崩。

const TABLE_PATH := "res://data/vfx/hp_feedback.json"
const NODE_NAME := "BarFx"
const MIN_LAG_SEC := 0.25
const MAX_LAG_SEC := 0.45
const MIN_CATCHUP_SEC := 0.05
const MAX_CATCHUP_SEC := 0.5
const MIN_FLASH_MS := 40
const MAX_FLASH_MS := 250
const MIN_POP_MS := 60
const MAX_POP_MS := 300
const MIN_POP_SCALE := 0.0
const MAX_POP_SCALE := 1.35
const DEFAULT_DAMAGE_LAG_SEC := 0.28
const DEFAULT_CATCHUP_SEC := 0.22
const DEFAULT_TRAIL_COLOR := Color("FFFDF5")
const DEFAULT_FLASH_COLOR := Color("FFFFFF")
const DEFAULT_POP_DAMAGE_COLOR := Color("FF8C9E")
const DEFAULT_POP_HEAL_COLOR := Color("9EE88B")

static var _config: Dictionary = {}
static var _config_loaded := false

## 0~1：当前前景条比例（新血量）与残影条比例（旧血量，会随时间追平）
var value_ratio := 1.0
var trail_ratio := 1.0
var flash := 0.0
var _box: StyleBoxFlat = null


static func config() -> Dictionary:
	if _config_loaded:
		return _config
	_config_loaded = true
	_config = _normalize({})
	if not FileAccess.file_exists(TABLE_PATH):
		return _config
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	if text.strip_edges() == "":
		return _config
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _config
	_config = _normalize(parsed)
	return _config


static func clear_cache() -> void:
	_config = {}
	_config_loaded = false


static func _normalize(raw: Dictionary) -> Dictionary:
	return {
		"damage_lag_sec":
		clampf(float(raw.get("damage_lag_sec", DEFAULT_DAMAGE_LAG_SEC)), MIN_LAG_SEC, MAX_LAG_SEC),
		"catchup_sec":
		clampf(
			float(raw.get("catchup_sec", DEFAULT_CATCHUP_SEC)), MIN_CATCHUP_SEC, MAX_CATCHUP_SEC
		),
		"trail_color": _color_of(raw.get("trail_color", DEFAULT_TRAIL_COLOR), DEFAULT_TRAIL_COLOR),
		"trail_alpha": clampf(float(raw.get("trail_alpha", 0.96)), 0.0, 1.0),
		"bar_flash_color":
		_color_of(raw.get("bar_flash_color", DEFAULT_FLASH_COLOR), DEFAULT_FLASH_COLOR),
		"bar_flash_alpha": clampf(float(raw.get("bar_flash_alpha", 0.88)), 0.0, 1.0),
		"bar_flash_ms": clampi(int(raw.get("bar_flash_ms", 140)), MIN_FLASH_MS, MAX_FLASH_MS),
		"hp_pop_scale": clampf(float(raw.get("hp_pop_scale", 1.18)), MIN_POP_SCALE, MAX_POP_SCALE),
		"hp_pop_ms": clampi(int(raw.get("hp_pop_ms", 150)), MIN_POP_MS, MAX_POP_MS),
		"hp_pop_damage_color":
		_color_of(
			raw.get("hp_pop_damage_color", DEFAULT_POP_DAMAGE_COLOR), DEFAULT_POP_DAMAGE_COLOR
		),
		"hp_pop_heal_color":
		_color_of(raw.get("hp_pop_heal_color", DEFAULT_POP_HEAL_COLOR), DEFAULT_POP_HEAL_COLOR),
		"corner_radius": clampf(float(raw.get("corner_radius", 2.0)), 0.0, 8.0),
	}


static func _color_of(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	var text := str(value).strip_edges()
	if text == "" or not Color.html_is_valid(text):
		return fallback
	return Color.from_string(text, fallback)


static func of(panel: Control) -> HpBarFx:
	if panel == null or not is_instance_valid(panel):
		return null
	return panel.get_node_or_null("VBoxContainer/%s" % NODE_NAME) as HpBarFx


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)


func apply(value: float, trail: float, flash_alpha: float) -> void:
	var next_value := clampf(value, 0.0, 1.0)
	var next_trail := clampf(maxf(trail, next_value), 0.0, 1.0)
	var next_flash := clampf(flash_alpha, 0.0, 1.0)
	if (
		is_equal_approx(next_value, value_ratio)
		and is_equal_approx(next_trail, trail_ratio)
		and is_equal_approx(next_flash, flash)
	):
		return
	value_ratio = next_value
	trail_ratio = next_trail
	flash = next_flash
	queue_redraw()


func clear_state() -> void:
	value_ratio = 0.0
	trail_ratio = 0.0
	flash = 0.0
	queue_redraw()


func _style() -> StyleBoxFlat:
	if _box != null:
		return _box
	_box = StyleBoxFlat.new()
	var radius := int(round(float(config().get("corner_radius", 2.0))))
	_box.corner_radius_top_left = radius
	_box.corner_radius_top_right = radius
	_box.corner_radius_bottom_left = radius
	_box.corner_radius_bottom_right = radius
	_box.anti_aliasing = true
	return _box


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var cfg := config()
	if trail_ratio > value_ratio + 0.0005:
		_draw_segment(
			value_ratio, trail_ratio, Color(cfg["trail_color"], float(cfg["trail_alpha"]))
		)
	if flash > 0.001 and value_ratio > 0.0005:
		_draw_segment(0.0, value_ratio, Color(cfg["bar_flash_color"], flash))


func _draw_segment(from_ratio: float, to_ratio: float, color: Color) -> void:
	var x0 := clampf(from_ratio, 0.0, 1.0) * size.x
	var x1 := clampf(to_ratio, 0.0, 1.0) * size.x
	if x1 - x0 <= 0.25:
		return
	var box := _style()
	box.bg_color = color
	draw_style_box(box, Rect2(x0, 0.0, x1 - x0, size.y))
