class_name StarBadge
extends Control

## 棋子星级徽章（纯表现，扁平矢量无描边）：1★ 柠檬黄底单星 / 2★ 银底双星 / 3★ 琥珀金底三星 + 高光星芒。
## 画在既有 VBoxContainer/Star 标签里：标签文本仍保留「★N」兼容旧判定，字形颜色由棋盘构建处设成透明，
## 画面完全交给本节点。所有配色/星数/星尺寸/高光参数来自 data/vfx/star_badge.json；缺表回退默认，不崩。

const TABLE_PATH := "res://data/vfx/star_badge.json"
const NODE_NAME := "StarBadge"
const MAX_STARS := 3
const DEFAULT_RADIUS := 6.0
const DEFAULT_BADGE_HEIGHT_RATIO := 0.9
const DEFAULT_STAR_INNER_RATIO := 0.46
const DEFAULT_STAR_GAP := 1.0

static var _table: Dictionary = {}
static var _table_loaded := false

var star := 1


static func attach(label: Label) -> StarBadge:
	if label == null or not is_instance_valid(label):
		return null
	var badge := label.get_node_or_null(NODE_NAME) as StarBadge
	if badge != null:
		return badge
	badge = StarBadge.new()
	badge.name = NODE_NAME
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_child(badge)
	return badge


static func sync(label: Label, star_value: int) -> StarBadge:
	var badge := attach(label)
	if badge == null:
		return null
	badge.star = clampi(star_value, 1, MAX_STARS)
	badge.queue_redraw()
	return badge


static func of(label: Label) -> StarBadge:
	if label == null or not is_instance_valid(label):
		return null
	return label.get_node_or_null(NODE_NAME) as StarBadge


static func clear_cache() -> void:
	_table = {}
	_table_loaded = false


static func table() -> Dictionary:
	if _table_loaded:
		return _table
	_table_loaded = true
	_table = _fallback_table()
	if not FileAccess.file_exists(TABLE_PATH):
		return _table
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	if text.strip_edges() == "":
		return _table
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _table
	_table = _normalize(parsed)
	return _table


static func spec_for(star_value: int) -> Dictionary:
	var tiers: Variant = table().get("tiers", {})
	if typeof(tiers) != TYPE_DICTIONARY:
		return {}
	var entry: Variant = (tiers as Dictionary).get(str(clampi(star_value, 1, MAX_STARS)), null)
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	return entry


static func _fallback_table() -> Dictionary:
	return {
		"radius": DEFAULT_RADIUS,
		"badge_height_ratio": DEFAULT_BADGE_HEIGHT_RATIO,
		"star_inner_ratio": DEFAULT_STAR_INNER_RATIO,
		"star_gap": DEFAULT_STAR_GAP,
		"tiers":
		{
			"1": _normalize_tier({}, 1),
			"2": _normalize_tier({}, 2),
			"3": _normalize_tier({}, 3),
		},
	}


static func _normalize(raw: Dictionary) -> Dictionary:
	var raw_tiers: Variant = raw.get("tiers", {})
	var tiers_in: Dictionary = raw_tiers if typeof(raw_tiers) == TYPE_DICTIONARY else {}
	var tiers_out: Dictionary = {}
	for star in [1, 2, 3]:
		var entry: Variant = tiers_in.get(str(star), {})
		var dict: Dictionary = entry if typeof(entry) == TYPE_DICTIONARY else {}
		tiers_out[str(star)] = _normalize_tier(dict, star)
	return {
		"radius": clampf(float(raw.get("radius", DEFAULT_RADIUS)), 0.0, 12.0),
		"badge_height_ratio":
		clampf(float(raw.get("badge_height_ratio", DEFAULT_BADGE_HEIGHT_RATIO)), 0.5, 1.0),
		"star_inner_ratio":
		clampf(float(raw.get("star_inner_ratio", DEFAULT_STAR_INNER_RATIO)), 0.3, 0.7),
		"star_gap": clampf(float(raw.get("star_gap", DEFAULT_STAR_GAP)), 0.0, 4.0),
		"tiers": tiers_out,
	}


static func _normalize_tier(entry: Dictionary, star: int) -> Dictionary:
	var defaults := _tier_defaults(star)
	return {
		"bg": _color_of(entry.get("bg", defaults["bg"]), defaults["bg"]),
		"bg_hi": _color_of(entry.get("bg_hi", defaults["bg_hi"]), defaults["bg_hi"]),
		"star_color":
		_color_of(entry.get("star_color", defaults["star_color"]), defaults["star_color"]),
		"star_count": clampi(int(entry.get("star_count", star)), 1, MAX_STARS),
		"star_size": clampf(float(entry.get("star_size", defaults["star_size"])), 4.0, 20.0),
		"highlight": bool(entry.get("highlight", star == 3)),
		"highlight_color":
		_color_of(
			entry.get("highlight_color", defaults["highlight_color"]), defaults["highlight_color"]
		),
		"highlight_alpha":
		clampf(float(entry.get("highlight_alpha", 0.8 if star == 3 else 0.0)), 0.0, 1.0),
		"sparkle": bool(entry.get("sparkle", star == 3)),
		"sparkle_color": _color_of(entry.get("sparkle_color", Color.WHITE), Color.WHITE),
	}


static func _tier_defaults(star: int) -> Dictionary:
	match star:
		2:
			return {
				"bg": Color("BCC6D2"),
				"bg_hi": Color("E6EBF2"),
				"star_color": Color.WHITE,
				"star_size": 10.6,
				"highlight_color": Color.WHITE,
			}
		3:
			return {
				"bg": Color("F0A52F"),
				"bg_hi": Color("FFD766"),
				"star_color": Color("FFFCEB"),
				"star_size": 9.4,
				"highlight_color": Color("FFF5BD"),
			}
		_:
			return {
				"bg": Color("F5D15A"),
				"bg_hi": Color("FFE88F"),
				"star_color": Color("FFFDF2"),
				"star_size": 12.0,
				"highlight_color": Color("FFF8CC"),
			}


static func _color_of(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	var text := str(value).strip_edges()
	if text == "" or not Color.html_is_valid(text):
		return fallback
	return Color.from_string(text, fallback)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	var cfg := table()
	var tiers: Variant = cfg.get("tiers", {})
	if typeof(tiers) != TYPE_DICTIONARY:
		return
	var spec: Dictionary = (tiers as Dictionary).get(str(clampi(star, 1, MAX_STARS)), {})
	if spec.is_empty():
		return
	var height := size.y * float(cfg["badge_height_ratio"])
	var rect := Rect2(0.5, (size.y - height) * 0.5, size.x - 1.0, height)
	var radius := float(cfg["radius"])
	_draw_round(rect, spec["bg"], radius)
	if bool(spec["highlight"]):
		var hi_h := maxf(height * 0.24, 3.0)
		var hi := Rect2(rect.position.x + 3.0, rect.position.y + 1.8, rect.size.x * 0.5, hi_h)
		_draw_round(
			hi, Color(spec["highlight_color"], float(spec["highlight_alpha"])), radius * 0.5
		)
	if bool(spec["sparkle"]):
		var spark_center := Vector2(rect.end.x - 7.0, rect.position.y + 5.4)
		_draw_star(spark_center, 3.1, 0.3, Color(spec["sparkle_color"], 0.95))
	_draw_star_row(rect, spec, cfg)


func _draw_star_row(rect: Rect2, spec: Dictionary, cfg: Dictionary) -> void:
	var count := clampi(int(spec["star_count"]), 1, MAX_STARS)
	var star_size := float(spec["star_size"])
	var gap := float(cfg["star_gap"])
	var inner := float(cfg["star_inner_ratio"])
	var total := float(count) * star_size + gap * float(count - 1)
	var cy := rect.position.y + rect.size.y * 0.5 + 0.3
	var cx := rect.position.x + (rect.size.x - total) * 0.5 + star_size * 0.5
	for i in count:
		_draw_star(
			Vector2(cx + float(i) * (star_size + gap), cy),
			star_size * 0.52,
			inner,
			spec["star_color"]
		)


func _draw_star(center: Vector2, outer: float, inner_ratio: float, color: Color) -> void:
	if outer <= 0.2 or color.a <= 0.001:
		return
	var pts := PackedVector2Array()
	for i in 10:
		var radius := outer if i % 2 == 0 else outer * inner_ratio
		var angle := -PI * 0.5 + float(i) * PI / 5.0
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(pts, color)


func _draw_round(rect: Rect2, color: Color, radius: float) -> void:
	if rect.size.x <= 0.5 or rect.size.y <= 0.5 or color.a <= 0.001:
		return
	var box := StyleBoxFlat.new()
	box.bg_color = color
	var r := int(round(radius))
	box.corner_radius_top_left = r
	box.corner_radius_top_right = r
	box.corner_radius_bottom_left = r
	box.corner_radius_bottom_right = r
	box.anti_aliasing = true
	draw_style_box(box, rect)
