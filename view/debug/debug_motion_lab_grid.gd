class_name DebugMotionLabGrid
extends RefCounted

## 分件动作调试台格栅块（DebugMotionLabGrid，全 static）：24 格构建（LabCell / PadArt
## 内嵌类 + UnitRig 挂载）与单元动画时长 / roster 读取。从 view/debug/debug_motion_lab.gd
## 原样迁出，节点名 / 坐标 / 配色 / tween 行为逐字不变。
## host 为 DebugMotionLab 实例，动态读写 host._cells / host._cells_by_unit / host._mode /
## host._family 并调 host.add_child；单向复用 DebugMotionLabUi 的常量与 _make_label。

const ROSTER_PATH := "res://data/roster/pool_24.json"
const UNITS_DIR := "res://data/units"
const SKILLS_DIR := "res://data/skills"
const VFX_DIR := "res://data/vfx"
const FAMILY_TAG := DebugMotionLabUi.FAMILY_TAG
const FAMILY_COLOR := DebugMotionLabUi.FAMILY_COLOR
const COLS := DebugMotionLabUi.COLS
const CELL_W := DebugMotionLabUi.CELL_W
const CELL_H := DebugMotionLabUi.CELL_H
const CELL_GAP := DebugMotionLabUi.CELL_GAP
const CELL_SIZE := DebugMotionLabUi.CELL_SIZE
const MARGIN_X := DebugMotionLabUi.MARGIN_X
const GRID_TOP := DebugMotionLabUi.GRID_TOP
const TOKEN_OFFSET := DebugMotionLabUi.TOKEN_OFFSET
const TOKEN_PX := DebugMotionLabUi.TOKEN_PX
const IDLE_SHOW_MS := DebugMotionLabUi.IDLE_SHOW_MS
const FAINT_HOLD_MS := DebugMotionLabUi.FAINT_HOLD_MS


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


static func _build_cells(host) -> void:
	var ids := _roster_ids()
	for i in ids.size():
		var unit_id := str(ids[i])
		var cell := _make_cell(host, unit_id, i)
		host._cells.append(cell)
		host._cells_by_unit[unit_id] = cell


static func _make_cell(host, unit_id: String, index: int) -> LabCell:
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
	cell.mode = host._mode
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
	cell.visible = host._family == "all" or family == host._family
	host.add_child(cell)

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

	DebugMotionLabUi._make_label(
		cell,
		"LblUnit",
		str(cell.info["unit_name"]),
		Vector2(4.0, 145.0),
		Vector2(160.0, 20.0),
		15,
		UiArt.COL_OUTLINE
	)
	DebugMotionLabUi._make_label(
		cell,
		"LblSkill",
		str(cell.info["skill_name"]),
		Vector2(4.0, 164.0),
		Vector2(160.0, 17.0),
		11,
		UiArt.COL_WOOD_DK
	)
	DebugMotionLabUi._make_label(
		cell,
		"LblFamily",
		str(cell.info["family_label"]),
		Vector2(4.0, 180.0),
		Vector2(160.0, 16.0),
		11,
		fam_color.darkened(0.42)
	)
	var state_label := DebugMotionLabUi._make_label(
		cell, "LblState", "", Vector2(4.0, 196.0), Vector2(160.0, 21.0), 11, UiArt.COL_WOOD_DK
	)
	state_label.clip_text = true
	cell.state_label = state_label
	cell._update_text()
	return cell


static func _anim_durations(unit_id: String) -> Dictionary:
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


static func _roster_ids() -> Array:
	var doc := _read_json(ROSTER_PATH)
	var units: Variant = doc.get("units", [])
	return units if typeof(units) == TYPE_ARRAY else []


static func _read_json(path: String) -> Dictionary:
	if not GameAssets.exists(path):
		return {}
	return GameAssets.json(path)
