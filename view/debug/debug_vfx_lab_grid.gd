class_name DebugVfxLabGrid
extends RefCounted

## 技能特效调试台格栅与特效块（DebugVfxLabGrid，全 static）：24 格构建（LabCell / PadArt
## 内嵌类）+ 特效推进 / 姿势 / 回收。从 view/debug/debug_vfx_lab.gd 原样迁出，
## 节点名 / 坐标 / 配色 / 文案 / tween 行为逐字不变。
## host 为 DebugVfxLab 实例，动态读写 host._cells / host._cells_by_unit / host._overlay /
## host._star / host._family 并调 host.add_child；单向复用 DebugVfxLabUi 的常量与 _make_label。

const ROSTER_PATH := "res://data/roster/pool_24.json"
const UNITS_DIR := "res://data/units"
const SKILLS_DIR := "res://data/skills"
const VFX_DIR := "res://data/vfx"
const DIRECTED := ["wet_towel", "yawn", "chorus_distract"]
const FAMILY_TAG := DebugVfxLabUi.FAMILY_TAG
const FAMILY_COLOR := DebugVfxLabUi.FAMILY_COLOR
const COLS := DebugVfxLabUi.COLS
const CELL_W := DebugVfxLabUi.CELL_W
const CELL_H := DebugVfxLabUi.CELL_H
const CELL_GAP := DebugVfxLabUi.CELL_GAP
const CELL_SIZE := DebugVfxLabUi.CELL_SIZE
const MARGIN_X := DebugVfxLabUi.MARGIN_X
const GRID_TOP := DebugVfxLabUi.GRID_TOP
const TOKEN_OFFSET := DebugVfxLabUi.TOKEN_OFFSET
const CAST_OFFSET_X := DebugVfxLabUi.CAST_OFFSET_X
const REPLAY_DELAY_MS := DebugVfxLabUi.REPLAY_DELAY_MS


## 一格：扁平圆角卡（_draw 画卡片 + 家族色条）+ 圆形草地垫 / 104px 合成棋子（PadArt 子节点）+ 三行字。
class LabCell:
	extends Control

	var info: Dictionary = {}
	var effect: VfxEffect = null
	var age_ms := 0.0
	var wait_ms := 0.0
	var total_ms := 0
	var center := Vector2.ZERO

	func _draw() -> void:
		draw_style_box(UiArt.card_style(), Rect2(Vector2.ZERO, size))
		## 家族色条：两行字上方的胶囊色带（两端圆头 + 中段矩形，无描边）
		var bar: Color = info.get("family_color", UiArt.COL_ACCENT)
		draw_circle(Vector2(58.5, 150.5), 2.5, bar)
		draw_circle(Vector2(109.5, 150.5), 2.5, bar)
		draw_rect(Rect2(58.5, 148.0, 51.0, 5.0), bar)


## 圆形草地垫 + 脚下软影 + 104px 合成棋子：同 capture_skill_vfx_grid.gd 的 StageBackdrop（缩小版），
## 只用代码画，不引新美术。
class PadArt:
	extends Control

	const TOKEN_PX := 104.0
	const TOKEN_CENTER := Vector2(84.0, 56.0)
	const PAD_CENTER := Vector2(84.0, 92.0)

	var token: Texture2D = null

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
		if token != null:
			var rect := Rect2(
				TOKEN_CENTER - Vector2(TOKEN_PX, TOKEN_PX) * 0.5, Vector2(TOKEN_PX, TOKEN_PX)
			)
			draw_texture_rect(token, rect, false)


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
	if not VfxRecipe.has_recipe(vfx_id):
		push_error("DebugVfxLab: 配方缺失 %s（%s），回退 %s" % [vfx_id, unit_id, VfxLibrary.DEFAULT_VFX])
		vfx_id = VfxLibrary.DEFAULT_VFX
		raw_vfx = _read_json("%s/%s.json" % [VFX_DIR, vfx_id])
		family = str(raw_vfx.get("family", "mixed"))
	var fam_color: Color = FAMILY_COLOR.get(family, UiArt.COL_ACCENT)
	var col := index % COLS
	var row := int(index / COLS)
	var cell := LabCell.new()
	cell.name = "Cell_%s" % unit_id
	cell.size = CELL_SIZE
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.position = Vector2(
		MARGIN_X + float(col) * (CELL_W + CELL_GAP), GRID_TOP + float(row) * (CELL_H + CELL_GAP)
	)
	cell.center = cell.position + TOKEN_OFFSET
	cell.info = {
		"unit_id": unit_id,
		"skill_id": skill_id,
		"vfx_id": vfx_id,
		"family": family,
		"family_label": str(FAMILY_TAG.get(family, family)),
		"family_color": fam_color,
		"unit_name": str(unit.get("name", unit_id)),
		"skill_name": str(skill.get("name", skill_id)),
		"directed": DIRECTED.has(skill_id),
		"base_total_ms": int(VfxRecipe.total_ms(VfxRecipe.load_recipe(vfx_id))),
	}
	cell.visible = host._family == "all" or family == host._family
	host.add_child(cell)

	var pad := PadArt.new()
	pad.name = "Pad"
	pad.size = Vector2(CELL_W, 146.0)
	pad.token = UnitArtFlat.load_composite(unit_id)
	cell.add_child(pad)

	DebugVfxLabUi._make_label(
		cell,
		"LblUnit",
		str(cell.info["unit_name"]),
		Vector2(4.0, 152.0),
		Vector2(160.0, 22.0),
		16,
		UiArt.COL_OUTLINE
	)
	DebugVfxLabUi._make_label(
		cell,
		"LblSkill",
		str(cell.info["skill_name"]),
		Vector2(4.0, 172.0),
		Vector2(160.0, 19.0),
		12,
		UiArt.COL_WOOD_DK
	)
	DebugVfxLabUi._make_label(
		cell,
		"LblFamily",
		str(cell.info["family_label"]),
		Vector2(4.0, 190.0),
		Vector2(160.0, 18.0),
		11,
		fam_color.darkened(0.32)
	)
	return cell


static func _roster_ids() -> Array:
	var doc := _read_json(ROSTER_PATH)
	var units: Variant = doc.get("units", [])
	return units if typeof(units) == TYPE_ARRAY else []


static func _read_json(path: String) -> Dictionary:
	if not GameAssets.exists(path):
		return {}
	return GameAssets.json(path)


static func _apply_family_visibility(host) -> void:
	for cell in host._cells:
		var lab_cell := cell as LabCell
		var matched: bool = (
			host._family == "all" or str(lab_cell.info.get("family", "")) == host._family
		)
		if matched == lab_cell.visible:
			continue
		if not matched:
			_drop_effect(lab_cell)
			lab_cell.age_ms = 0.0
			lab_cell.wait_ms = 0.0
		lab_cell.visible = matched
		if matched:
			_spawn_effect(host, lab_cell)


# —— 特效循环（手动推进）——


static func _advance(host, ms: float) -> void:
	for cell in host._cells:
		var lab_cell := cell as LabCell
		if not lab_cell.visible:
			continue
		_advance_cell(host, lab_cell, ms)


static func _advance_cell(host, cell: LabCell, ms: float) -> void:
	## 一次吃掉 ms 毫秒：播完 → 停 REPLAY_DELAY_MS → 重播，跨多个周期也按剩余时间接着走。
	var remaining := ms
	var guard := 0
	while remaining > 0.0 and guard < 128:
		guard += 1
		if cell.effect != null and is_instance_valid(cell.effect):
			var left := float(cell.total_ms) - cell.age_ms
			if remaining < left:
				cell.age_ms += remaining
				remaining = 0.0
			else:
				remaining -= maxf(left, 0.0)
				_drop_effect(cell)
				cell.age_ms = 0.0
				cell.wait_ms = 0.0
		else:
			cell.effect = null
			var need := REPLAY_DELAY_MS - cell.wait_ms
			if remaining < need:
				cell.wait_ms += remaining
				remaining = 0.0
			else:
				remaining -= maxf(need, 0.0)
				cell.wait_ms = 0.0
				_spawn_effect(host, cell)
	_pose(cell)


static func _spawn_effect(host, cell: LabCell) -> void:
	_drop_effect(cell)
	if host._overlay == null:
		return
	var center := cell.center
	var directed := bool(cell.info.get("directed", false))
	var from_pt := center + Vector2(-CAST_OFFSET_X, 0.0) if directed else center
	var effect := VfxEffect.new()
	effect.name = "Vfx_%s" % str(cell.info.get("unit_id", ""))
	effect.setup(str(cell.info.get("vfx_id", "")), from_pt, center, center, host._star)
	## 时间轴由页面自己 step_ms / _process 手动推进，别让节点自己再跑一遍
	effect.set_process(false)
	host._overlay.add_child(effect)
	cell.effect = effect
	cell.age_ms = 0.0
	cell.wait_ms = 0.0
	cell.total_ms = maxi(VfxRecipe.total_ms(effect.recipe), 1)
	_pose(cell)


static func _pose(cell: LabCell) -> void:
	if cell.effect == null or not is_instance_valid(cell.effect):
		return
	cell.effect._age = cell.age_ms / 1000.0
	cell.effect._tick_recipe(0.0)


static func _drop_effect(cell: LabCell) -> void:
	var effect := cell.effect
	cell.effect = null
	if effect == null or not is_instance_valid(effect):
		return
	## 立刻回收（不 queue_free 留到帧末，也不先 remove_child）：没有孤儿节点残留，
	## 下一帧同格重播时 overlay 里始终只有一只，不会一帧双影。
	effect.free()


static func _drop_all_effects(host) -> void:
	for cell in host._cells:
		var lab_cell := cell as LabCell
		_drop_effect(lab_cell)
		lab_cell.age_ms = 0.0
		lab_cell.wait_ms = 0.0
