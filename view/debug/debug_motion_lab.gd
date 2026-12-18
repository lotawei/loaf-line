extends BaseScene

## 分件动作调试台（仅 debug）：池内 24 只棋子 4×6 整页列出，每格一份 UnitRig
## 循环演五态（idle → attack → skill → hit → faint → 回 idle），也可单态循环。
## 页面自己用 _process 统一步进全部 rig（rig.advance(dt_ms * speed)），
## 暂停 / 倍速 / 状态模式 / 家族筛选只在本页生效，不碰 Engine.time_scale。
## 数据链路：data/roster/pool_24.json → data/anim/<unit>.json（UnitRig）+ data/units /
## data/skills / data/vfx（家族筛选与调试特效页同源）。

const ROSTER_PATH := "res://data/roster/pool_24.json"
const UNITS_DIR := "res://data/units"
const SKILLS_DIR := "res://data/skills"
const VFX_DIR := "res://data/vfx"
const FAMILY_ORDER := ["all", "water", "fire", "ice", "smoke", "mist", "poison", "stun", "mixed"]
const FAMILY_SHORT := {
	"all": "全部",
	"water": "水",
	"fire": "火",
	"ice": "冰",
	"smoke": "烟",
	"mist": "雾",
	"poison": "毒",
	"stun": "眩晕",
	"mixed": "混合",
}
const FAMILY_TAG := {
	"water": "水 WATER",
	"fire": "火 FIRE",
	"ice": "冰 ICE",
	"smoke": "烟 SMOKE",
	"mist": "雾 MIST",
	"poison": "毒 POISON",
	"stun": "眩晕 STUN",
	"mixed": "混合 MIXED",
}
const FAMILY_COLOR := {
	"water": Color("2A96CC"),
	"fire": Color("E2562A"),
	"ice": Color("45CFEA"),
	"smoke": Color("A2958A"),
	"mist": Color("5FC4C8"),
	"poison": Color("B7D62A"),
	"stun": Color("F2A51E"),
	"mixed": Color("EE8640"),
}
const MODES := ["cycle", "idle", "attack", "skill", "hit", "faint"]
const MODE_SHORT := {
	"cycle": "五态循环",
	"idle": "idle",
	"attack": "attack",
	"skill": "skill",
	"hit": "hit",
	"faint": "faint",
}
const COLS := 4
const ROWS := 6
const CELL_W := 168.0
const CELL_H := 220.0
const CELL_GAP := 8.0
const CELL_SIZE := Vector2(168.0, 220.0)
const MARGIN_X := 12.0
const GRID_TOP := 158.0
## 棋子中心在格内的位置（PadArt 的 TOKEN_CENTER 与这里同源）
const TOKEN_OFFSET := Vector2(84.0, 56.0)
const TOKEN_PX := 104.0
## 五态循环里 idle 的展示时长（anim 的 idle 周期 1200~3600ms，统一取 900ms 更好看）
const IDLE_SHOW_MS := 900.0
## faint hold 末帧停留 500ms 后 reset 回 idle
const FAINT_HOLD_MS := 500.0
## 状态摘要里的固定星级字样（动作调试不看星级）
const STAR_NOTE := "2★ 无关"
const SPEED_X2 := 2.0


## 一格：扁平圆角卡（_draw 画卡片 + 家族色条）+ 圆形草地垫 + 104px 棋子（内含 UnitRig）+ 四行字。
class LabCell:
	extends Control

	const ORDER: Array[StringName] = [
		&"idle",
		&"attack",
		&"skill",
		&"hit",
		&"faint",
	]
	const ACTION_NAME := {
		"idle": "待机",
		"attack": "攻击",
		"skill": "技能",
		"hit": "受击",
		"faint": "倒地",
	}
	const STATE_COLOR := {
		"idle": Color("6A4338"),
		"attack": Color("B4561F"),
		"skill": Color("3A7A8C"),
		"hit": Color("9C3446"),
		"faint": Color("9A8378"),
	}

	var info: Dictionary = {}
	var rig: UnitRig = null
	var sprite: TextureRect = null
	var state_label: Label = null
	var state: StringName = &"idle"
	var elapsed_ms := 0.0
	var mode := "cycle"

	func _draw() -> void:
		draw_style_box(UiArt.card_style(), Rect2(Vector2.ZERO, size))
		## 家族色条：四行字上方的胶囊色带（两端圆头 + 中段矩形，无描边）
		var bar: Color = info.get("family_color", UiArt.COL_ACCENT)
		draw_circle(Vector2(58.5, 141.5), 2.5, bar)
		draw_circle(Vector2(109.5, 141.5), 2.5, bar)
		draw_rect(Rect2(58.5, 139.0, 51.0, 5.0), bar)

	func phase_limit() -> float:
		var durations: Dictionary = info.get("durations", {})
		match str(state):
			"faint":
				return float(durations.get("faint", 1.0)) + float(info.get("hold_ms", 500.0))
			_:
				return maxf(float(durations.get(str(state), 1.0)), 1.0)

	func enter(state_name: StringName) -> void:
		state = state_name
		elapsed_ms = 0.0
		if rig != null and is_instance_valid(rig):
			rig.play(state, true)
		_update_text()

	func step(ms: float) -> void:
		var remaining := ms
		var guard := 0
		while remaining > 0.0 and guard < 512:
			guard += 1
			var limit := phase_limit()
			var left := limit - elapsed_ms
			if remaining < left:
				elapsed_ms += remaining
				if rig != null and is_instance_valid(rig):
					rig.advance(remaining)
				remaining = 0.0
			else:
				if rig != null and is_instance_valid(rig):
					rig.advance(maxf(left, 0.0))
				remaining -= maxf(left, 0.0)
				elapsed_ms = limit
				_next_phase()
		_update_text()

	func _next_phase() -> void:
		if mode == "cycle":
			var idx := ORDER.find(state)
			enter(ORDER[(idx + 1) % ORDER.size()])
		else:
			enter(state)

	func _update_text() -> void:
		if state_label == null:
			return
		var limit := int(round(phase_limit()))
		var elapsed := mini(roundi(elapsed_ms), limit)
		var key := str(state)
		state_label.text = "%s %s %d/%dms" % [key, str(ACTION_NAME.get(key, key)), elapsed, limit]
		var col: Color = STATE_COLOR.get(key, UiArt.COL_WOOD_DK)
		state_label.add_theme_color_override("font_color", col)


## 圆形草地垫 + 脚下软影：与调试特效页同一套代码绘制底座（棋子本体在 Sprite 上由 UnitRig 画）。
class PadArt:
	extends Control

	const TOKEN_CENTER := Vector2(84.0, 56.0)
	const PAD_CENTER := Vector2(84.0, 92.0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		draw_circle(PAD_CENTER, 54.0, Color("#8FB168"))
		draw_circle(PAD_CENTER + Vector2(-2.0, -2.0), 47.0, Color("#A6C47E"))
		draw_circle(PAD_CENTER + Vector2(-5.0, -6.0), 32.0, Color("#B4D08C"))
		for i in 8:
			var ang := TAU * float(i) / 8.0 + 0.3
			var base := PAD_CENTER + Vector2(cos(ang) * 42.0, sin(ang) * 42.0 * 0.9)
			var tip := base + Vector2(cos(ang) * 8.0, -10.0 - 2.5 * float(i % 3))
			draw_line(base, tip, Color("#7FA35A"), 2.4, true)
		var shadow := PackedVector2Array()
		for i in 24:
			var a := TAU * float(i) / 24.0
			shadow.append(TOKEN_CENTER + Vector2(cos(a) * 30.0, sin(a) * 9.0 + 46.0))
		draw_colored_polygon(shadow, Color(0.12, 0.18, 0.08, 0.22))


var _cells: Array = []
var _cells_by_unit: Dictionary = {}
var _btn_back: Button = null
var _btn_replay: Button = null
var _btn_pause: Button = null
var _btn_speed: Button = null
var _btn_modes: Dictionary = {}
var _btn_families: Dictionary = {}
var _status_label: Label = null
var _mode: String = "cycle"
var _family: String = "all"
var _speed: float = 1.0
var _paused: bool = false


func _ready() -> void:
	super._ready()
	_apply_route_params()
	_build_ui()
	_build_cells()
	_add_footer()
	_sync_controls()
	replay_all()
	print("DebugMotionLab ready cells=%d family=%s mode=%s" % [_cells.size(), _family, _mode])


func _process(delta: float) -> void:
	if _paused or _cells.is_empty():
		return
	if is_inside_tree() and get_tree().paused:
		return
	_advance(delta * 1000.0 * _speed)


func _on_route_exit() -> void:
	## 释放所有 rig（UnitRig 是 Sprite 子节点，随格子一起销毁；这里显式停掉模拟时钟）。
	_paused = true
	for cell in _cells:
		var lab_cell := cell as LabCell
		lab_cell.elapsed_ms = 0.0
		lab_cell.rig = null
	_cells.clear()
	_cells_by_unit.clear()


# —— 供测试 / 调试接口（不依赖真实时间）——


func cell_count() -> int:
	return _cells.size()


func cell_unit_ids() -> Array[String]:
	var out: Array[String] = []
	for cell in _cells:
		out.append(str((cell as LabCell).info.get("unit_id", "")))
	return out


func visible_cells() -> int:
	var shown := 0
	for cell in _cells:
		if (cell as LabCell).visible:
			shown += 1
	return shown


func cell_info(unit_id: String) -> Dictionary:
	if not _cells_by_unit.has(unit_id):
		return {}
	return ((_cells_by_unit[unit_id] as LabCell).info as Dictionary).duplicate(true)


func rig_for(unit_id: String) -> UnitRig:
	if not _cells_by_unit.has(unit_id):
		return null
	return (_cells_by_unit[unit_id] as LabCell).rig


func state_of(unit_id: String) -> String:
	if not _cells_by_unit.has(unit_id):
		return ""
	return str((_cells_by_unit[unit_id] as LabCell).state)


func elapsed_of(unit_id: String) -> float:
	if not _cells_by_unit.has(unit_id):
		return 0.0
	return (_cells_by_unit[unit_id] as LabCell).elapsed_ms


func mode() -> String:
	return _mode


func family() -> String:
	return _family


func speed() -> float:
	return _speed


func is_paused() -> bool:
	return _paused


## 状态模式："cycle"（五态循环）/ idle / attack / skill / hit / faint（单态循环）。
func set_mode(value: String) -> void:
	var wanted := _normalize_mode(value)
	if wanted == "":
		return
	_mode = wanted
	_sync_controls()
	replay_all()


## 家族筛选："all" 或 FAMILY_SHORT 里的家族名；隐藏非匹配格。
func set_family(value: String) -> void:
	var wanted := value.strip_edges().to_lower()
	if wanted == "":
		wanted = "all"
	if not FAMILY_SHORT.has(wanted):
		return
	_family = wanted
	_apply_family_visibility()
	_sync_controls()


func replay_all() -> void:
	## 全部格重置回当前模式的起始状态并从 0ms 重新开始（隐藏格也重置，再显示时从头播）。
	var start_state := _start_state()
	for cell in _cells:
		var lab_cell := cell as LabCell
		lab_cell.mode = _mode
		lab_cell.enter(start_state)


func set_paused(paused: bool) -> void:
	_paused = paused
	if _btn_pause != null:
		_btn_pause.text = "继续" if paused else "暂停"


func set_speed(value: float) -> void:
	_speed = SPEED_X2 if value > 1.5 else 1.0
	_sync_controls()


## 手动推进页面时间轴 ms 毫秒（暂停时不推进）；单测靠它精确走五态 / 单态循环。
func step_ms(ms: float) -> void:
	if _paused or ms <= 0.0:
		return
	if is_inside_tree() and get_tree().paused:
		return
	_advance(ms)


func _advance(ms: float) -> void:
	for cell in _cells:
		var lab_cell := cell as LabCell
		if not lab_cell.visible:
			continue
		lab_cell.mode = _mode
		lab_cell.step(ms)


func _start_state() -> StringName:
	if _mode == "cycle":
		return UnitRig.STATE_IDLE
	return StringName(_mode)


func _normalize_mode(value: String) -> String:
	var wanted := value.strip_edges().to_lower()
	if wanted == "five" or wanted == "loop" or wanted == "五态循环":
		wanted = "cycle"
	if MODES.has(wanted):
		return wanted
	return ""


# —— 搭建 UI ——


func _make_label(
	parent: Node,
	node_name: String,
	text: String,
	pos: Vector2,
	label_size: Vector2,
	font_size_px: int,
	color: Color
) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.position = pos
	label.size = label_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = false
	label.add_theme_font_size_override("font_size", font_size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _make_button(node_name: String, text: String, kind: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	UiArt.style_button(btn, kind)
	return btn


func _make_row_button(
	parent: Control, node_name: String, text: String, kind: String, height: float
) -> Button:
	var btn := _make_button(node_name, text, kind)
	btn.custom_minimum_size = Vector2(0.0, height)
	parent.add_child(btn)
	return btn


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.name = "PaperBg"
	bg.color = UiArt.COL_PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_btn_back = _make_button("BtnBack", "返回", "paper")
	_btn_back.position = Vector2(12.0, 8.0)
	_btn_back.size = Vector2(84.0, 34.0)
	_btn_back.custom_minimum_size = Vector2(84.0, 34.0)
	_btn_back.add_theme_font_size_override("font_size", 14)
	add_child(_btn_back)
	_btn_back.pressed.connect(_on_back_pressed)

	var title := _make_label(
		self,
		"LabTitle",
		"分件动作调试台 · 24 只",
		Vector2(104.0, 4.0),
		Vector2(316.0, 42.0),
		22,
		UiArt.COL_OUTLINE
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_status_label = _make_label(
		self, "LabStatus", "", Vector2(420.0, 6.0), Vector2(288.0, 38.0), 12, UiArt.COL_WOOD_DK
	)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var controls := HBoxContainer.new()
	controls.name = "ControlRow"
	controls.position = Vector2(12.0, 46.0)
	controls.size = Vector2(696.0, 34.0)
	controls.add_theme_constant_override("separation", 6)
	add_child(controls)
	_btn_replay = _make_row_button(controls, "BtnReplayAll", "重播全部", "primary", 34.0)
	_btn_replay.custom_minimum_size = Vector2(96.0, 34.0)
	_btn_pause = _make_row_button(controls, "BtnPause", "暂停", "paper", 34.0)
	_btn_pause.custom_minimum_size = Vector2(70.0, 34.0)
	_btn_speed = _make_row_button(controls, "BtnSpeed", "速度 1×", "paper", 34.0)
	_btn_speed.custom_minimum_size = Vector2(92.0, 34.0)
	for btn in [_btn_replay, _btn_pause, _btn_speed]:
		(btn as Button).add_theme_font_size_override("font_size", 13)
	_btn_replay.pressed.connect(replay_all)
	_btn_pause.pressed.connect(_on_pause_pressed)
	_btn_speed.pressed.connect(_on_speed_pressed)

	var hint := _make_label(
		controls,
		"LabHint",
		"UnitRig 分件实机 · 五态循环 / 单态循环",
		Vector2.ZERO,
		Vector2(360.0, 34.0),
		11,
		UiArt.COL_GREY
	)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var mode_row := HBoxContainer.new()
	mode_row.name = "ModeRow"
	mode_row.position = Vector2(12.0, 84.0)
	mode_row.size = Vector2(696.0, 30.0)
	mode_row.add_theme_constant_override("separation", 5)
	add_child(mode_row)
	var mode_title := _make_label(
		mode_row, "ModeLabel", "状态模式", Vector2.ZERO, Vector2(52.0, 30.0), 12, UiArt.COL_WOOD_DK
	)
	mode_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for key in MODES:
		var mode_btn := _make_row_button(
			mode_row, "BtnMode_%s" % key, str(MODE_SHORT[key]), "paper", 30.0
		)
		mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode_btn.add_theme_font_size_override("font_size", 12)
		mode_btn.pressed.connect(set_mode.bind(str(key)))
		_btn_modes[key] = mode_btn

	var families := HBoxContainer.new()
	families.name = "FamilyRow"
	families.position = Vector2(12.0, 118.0)
	families.size = Vector2(696.0, 30.0)
	families.add_theme_constant_override("separation", 5)
	add_child(families)
	for key in FAMILY_ORDER:
		var fam_btn := _make_row_button(
			families, "BtnFamily_%s" % key, str(FAMILY_SHORT[key]), "paper", 30.0
		)
		fam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fam_btn.add_theme_font_size_override("font_size", 12)
		fam_btn.pressed.connect(set_family.bind(key))
		_btn_families[key] = fam_btn


func _add_footer() -> void:
	_make_label(
		self,
		"LabFooter",
		"调试页 · 每格独立 UnitRig 循环演 idle/attack/skill/hit/faint · 仅用于查看分件动作",
		Vector2(12.0, 1530.0),
		Vector2(696.0, 20.0),
		11,
		UiArt.COL_GREY
	)


func _apply_route_params() -> void:
	## 路由参数可选：{"family": "water"|"all"|..., "mode": "cycle"|"skill"|..., "speed": 1|2}
	if route_args.has("family"):
		var wanted := str(route_args.get("family", "all")).strip_edges().to_lower()
		if FAMILY_SHORT.has(wanted):
			_family = wanted
	if route_args.has("mode"):
		var wanted_mode := _normalize_mode(str(route_args.get("mode", "cycle")))
		if wanted_mode != "":
			_mode = wanted_mode
	if route_args.has("speed"):
		_speed = SPEED_X2 if float(route_args.get("speed", 1.0)) > 1.5 else 1.0


func _build_cells() -> void:
	var ids := _roster_ids()
	for i in ids.size():
		var unit_id := str(ids[i])
		var cell := _make_cell(unit_id, i)
		_cells.append(cell)
		_cells_by_unit[unit_id] = cell


func _make_cell(unit_id: String, index: int) -> LabCell:
	var unit := _read_json("%s/%s.json" % [UNITS_DIR, unit_id])
	var skill_id := str(unit.get("skill_id", ""))
	var skill := _read_json("%s/%s.json" % [SKILLS_DIR, skill_id])
	var vfx_id := str(skill.get("vfx", ""))
	var raw_vfx := _read_json("%s/%s.json" % [VFX_DIR, vfx_id])
	var family := str(raw_vfx.get("family", "mixed"))
	if not FAMILY_TAG.has(family):
		family = "mixed"
	var fam_color: Color = FAMILY_COLOR.get(family, UiArt.COL_ACCENT)
	var durations := _anim_durations(unit_id)
	var col := index % COLS
	var row := int(index / COLS)
	var cell := LabCell.new()
	cell.name = "Cell_%s" % unit_id
	cell.size = CELL_SIZE
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.position = Vector2(
		MARGIN_X + float(col) * (CELL_W + CELL_GAP), GRID_TOP + float(row) * (CELL_H + CELL_GAP)
	)
	cell.mode = _mode
	cell.info = {
		"unit_id": unit_id,
		"skill_id": skill_id,
		"vfx_id": vfx_id,
		"family": family,
		"family_label": str(FAMILY_TAG.get(family, family)),
		"family_color": fam_color,
		"unit_name": str(unit.get("name", unit_id)),
		"skill_name": str(skill.get("name", skill_id)),
		"durations": durations,
		"hold_ms": FAINT_HOLD_MS,
	}
	cell.visible = _family == "all" or family == _family
	add_child(cell)

	var pad := PadArt.new()
	pad.name = "Pad"
	pad.size = Vector2(CELL_W, 146.0)
	cell.add_child(pad)

	## 104×104 立绘框：底图纹理保留，但 self_modulate.a=0 隐藏合成图，实际画面由子节点 UnitRig 自绘。
	var sprite := TextureRect.new()
	sprite.name = "Sprite"
	sprite.position = TOKEN_OFFSET - Vector2(TOKEN_PX, TOKEN_PX) * 0.5
	sprite.size = Vector2(TOKEN_PX, TOKEN_PX)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = UnitArtFlat.FILTER_FLAT
	sprite.texture = UnitArtFlat.load_composite(unit_id)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(sprite)
	sprite.size = Vector2(TOKEN_PX, TOKEN_PX)
	var rig := UnitRig.attach(sprite, unit_id)
	if rig != null:
		rig.light_background = true
		sprite.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	cell.sprite = sprite
	cell.rig = rig

	_make_label(
		cell,
		"LblUnit",
		str(cell.info["unit_name"]),
		Vector2(4.0, 145.0),
		Vector2(160.0, 20.0),
		15,
		UiArt.COL_OUTLINE
	)
	_make_label(
		cell,
		"LblSkill",
		str(cell.info["skill_name"]),
		Vector2(4.0, 164.0),
		Vector2(160.0, 17.0),
		11,
		UiArt.COL_WOOD_DK
	)
	_make_label(
		cell,
		"LblFamily",
		str(cell.info["family_label"]),
		Vector2(4.0, 180.0),
		Vector2(160.0, 16.0),
		11,
		fam_color.darkened(0.42)
	)
	var state_label := _make_label(
		cell, "LblState", "", Vector2(4.0, 196.0), Vector2(160.0, 21.0), 11, UiArt.COL_WOOD_DK
	)
	state_label.clip_text = true
	cell.state_label = state_label
	cell._update_text()
	return cell


func _anim_durations(unit_id: String) -> Dictionary:
	var raw := UnitRig.anim_data(unit_id)
	var states: Dictionary = (
		raw.get("states", {}) if typeof(raw.get("states", {})) == TYPE_DICTIONARY else {}
	)
	var out := {
		"idle": IDLE_SHOW_MS,
		"attack": 500.0,
		"skill": 1000.0,
		"hit": 400.0,
		"faint": 700.0,
	}
	for key in ["attack", "skill", "hit", "faint"]:
		if not states.has(key) or typeof(states[key]) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = states[key]
		var dur: Variant = st.get("duration_ms", st.get("period_ms", null))
		if typeof(dur) == TYPE_FLOAT or typeof(dur) == TYPE_INT:
			out[key] = maxf(float(dur), 1.0)
	return out


func _roster_ids() -> Array:
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(ROSTER_PATH) if FileAccess.file_exists(ROSTER_PATH) else ""
	)
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var units: Variant = (parsed as Dictionary).get("units", [])
	return units if typeof(units) == TYPE_ARRAY else []


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _sync_controls() -> void:
	for key in MODES:
		var mode_btn: Button = _btn_modes.get(key, null)
		if mode_btn != null:
			UiArt.style_button(mode_btn, "primary" if str(key) == _mode else "paper")
			mode_btn.add_theme_font_size_override("font_size", 12)
	for key in FAMILY_ORDER:
		var fam_btn: Button = _btn_families.get(key, null)
		if fam_btn != null:
			UiArt.style_button(fam_btn, "primary" if str(key) == _family else "paper")
			fam_btn.add_theme_font_size_override("font_size", 12)
	if _btn_pause != null:
		_btn_pause.text = "继续" if _paused else "暂停"
	if _btn_speed != null:
		_btn_speed.text = "速度 %d×" % int(_speed)
	if _status_label != null:
		_status_label.text = (
			"%s · %s · %d× · %s"
			% [
				STAR_NOTE,
				str(FAMILY_SHORT.get(_family, _family)),
				int(_speed),
				str(MODE_SHORT.get(_mode, _mode)),
			]
		)


func _apply_family_visibility() -> void:
	for cell in _cells:
		var lab_cell := cell as LabCell
		var matched: bool = _family == "all" or str(lab_cell.info.get("family", "")) == _family
		if matched == lab_cell.visible:
			continue
		lab_cell.visible = matched
		lab_cell.mode = _mode
		lab_cell.enter(_start_state())


func _on_pause_pressed() -> void:
	set_paused(not _paused)


func _on_speed_pressed() -> void:
	set_speed(SPEED_X2 if _speed < 1.5 else 1.0)


func _on_back_pressed() -> void:
	back()
