class_name HabitBadge
extends RefCounted

## 习性小标：读 data/ui/habit_badges.json 的 glyph + color，画成无描边的小圆标。
## 只做展示，不决定规则；鼠标穿透，不影响卡片点击/长按区。

const CONFIG_PATH := "res://data/ui/habit_badges.json"
const FALLBACK_COLOR := "EAD3AE"
const FALLBACK_GLYPH := "·"

static var _config: Dictionary = {}
static var _loaded: bool = false


static func reset() -> void:
	_config = {}
	_loaded = false


static func spec(habit_id: String) -> Dictionary:
	if not _loaded:
		_load_config()
	var habits: Dictionary = _config.get("habits", {})
	var raw: Variant = habits.get(habit_id, {})
	if typeof(raw) != TYPE_DICTIONARY:
		return {"glyph": FALLBACK_GLYPH, "color": FALLBACK_COLOR}
	var d: Dictionary = raw
	return {
		"glyph": str(d.get("glyph", FALLBACK_GLYPH)),
		"color": str(d.get("color", FALLBACK_COLOR)),
	}


static func _load_config() -> void:
	_loaded = true
	if not FileAccess.file_exists(CONFIG_PATH):
		push_warning("HabitBadge: 缺少 %s，使用兜底配色" % CONFIG_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("HabitBadge: %s 不是合法 JSON 对象，使用兜底配色" % CONFIG_PATH)
		return
	_config = parsed


static func badge_color(habit_id: String, dim := false) -> Color:
	var col := Color(str(spec(habit_id)["color"]))
	if dim:
		col = Color(col.r, col.g, col.b, 0.55)
	return col


static func make_dot(habit_id: String, diameter: float = 20.0, dim := false) -> Label:
	var dot := Label.new()
	dot.name = "HabitDot_%s" % habit_id
	dot.text = str(spec(habit_id)["glyph"])
	dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dot.custom_minimum_size = Vector2(diameter, diameter)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_font_size_override("font_size", maxi(10, int(round(diameter * 0.56))))
	dot.add_theme_color_override("font_color", UiArt.COL_INK)
	var bg := badge_color(habit_id, dim)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(ceil(diameter * 0.5)))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 0.0
	sb.content_margin_right = 0.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	dot.add_theme_stylebox_override("normal", sb)
	dot.set_meta("habit_id", habit_id)
	return dot


static func make_row(habits: Array, diameter: float = 20.0, dim := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "HabitBadges"
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for hid in habits:
		var habit_id := str(hid)
		if habit_id == "":
			continue
		row.add_child(make_dot(habit_id, diameter, dim))
	return row


static func row_width(count: int, diameter: float, gap: float = 3.0) -> float:
	if count <= 0:
		return 0.0
	return count * diameter + (count - 1) * gap


static func pin_top_right(
	row: Control, width: float, height: float, right_inset: float, top: float
) -> void:
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 0.0
	row.anchor_bottom = 0.0
	row.offset_left = -right_inset - width
	row.offset_right = -right_inset
	row.offset_top = top
	row.offset_bottom = top + height


static func attach_to_sprite(
	sprite: TextureRect, unit_id: String, catalog: UnitCatalog, diameter: float = 15.0
) -> void:
	## 棋盘棋子：挂在 Sprite 左上角（星级在右上，血条在上方，不抢位）。
	var old := sprite.get_node_or_null("HabitBadges")
	if old != null:
		sprite.remove_child(old)
		old.queue_free()
	if unit_id == "" or catalog == null or not catalog.has_unit(unit_id):
		return
	var def: Dictionary = catalog.get_unit(unit_id)
	var habits: Array = def.get("habits", [])
	if habits.is_empty():
		return
	var row := make_row(habits, diameter)
	row.position = Vector2(1.0, 1.0)
	row.size = Vector2(row_width(habits.size(), diameter), diameter)
	sprite.add_child(row)
