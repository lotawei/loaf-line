extends BaseScene

## 技能特效调试台（仅 debug）：把池内 24 只棋子整页列出，每格循环播该只技能的元素特效。
## 数据链路与正式战斗一致：data/units/<id>.json → skill_id → data/skills/<id>.json 的 vfx
## → data/vfx/<vfx>.json（VfxRecipe / VfxTier），不新造特效、不改主流程。
## 页面自己用 _process 手动推进每个 VfxEffect 的时间轴（effect.set_process(false) + step_ms），
## 所以暂停 / 倍速 / 星级 / 家族筛选都只在本页生效，不碰 Engine.time_scale，也不影响单测。

const ROSTER_PATH := "res://data/roster/pool_24.json"
const UNITS_DIR := "res://data/units"
const SKILLS_DIR := "res://data/skills"
const VFX_DIR := "res://data/vfx"
const DIRECTED := ["wet_towel", "yawn", "chorus_distract"]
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
## 定向技能（湿毛巾 / 打哈欠 / 合唱干扰）出手点在棋子左侧 96px（同 capture_skill_vfx_grid）
const CAST_OFFSET_X := 96.0
## 每格特效播完到下一次重播之间的停顿
const REPLAY_DELAY_MS := 450.0
const STARS := [1, 2, 3]
const DEFAULT_STAR := 2
const SPEED_X2 := 2.0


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


var _cells: Array = []
var _cells_by_unit: Dictionary = {}
var _overlay: Node2D = null
var _btn_back: Button = null
var _btn_replay: Button = null
var _btn_pause: Button = null
var _btn_speed: Button = null
var _btn_stars: Dictionary = {}
var _btn_families: Dictionary = {}
var _status_label: Label = null
var _star: int = DEFAULT_STAR
var _family: String = "all"
var _speed: float = 1.0
var _paused: bool = false


func _ready() -> void:
	super._ready()
	_apply_route_params()
	_build_ui()
	_build_cells()
	_add_overlay()
	_add_footer()
	_sync_controls()
	replay_all()
	print("DebugVfxLab ready cells=%d family=%s star=%d" % [_cells.size(), _family, _star])


func _process(delta: float) -> void:
	if _paused or _cells.is_empty():
		return
	_advance(delta * 1000.0 * _speed)


func _on_route_exit() -> void:
	_drop_all_effects()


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


func effect_count() -> int:
	var alive := 0
	for cell in _cells:
		if (cell as LabCell).effect != null and is_instance_valid((cell as LabCell).effect):
			alive += 1
	return alive


func cell_info(unit_id: String) -> Dictionary:
	if not _cells_by_unit.has(unit_id):
		return {}
	return ((_cells_by_unit[unit_id] as LabCell).info as Dictionary).duplicate(true)


func effect_for(unit_id: String) -> VfxEffect:
	if not _cells_by_unit.has(unit_id):
		return null
	var cell := _cells_by_unit[unit_id] as LabCell
	if cell.effect != null and is_instance_valid(cell.effect):
		return cell.effect
	return null


func star() -> int:
	return _star


func family() -> String:
	return _family


func speed() -> float:
	return _speed


func is_paused() -> bool:
	return _paused


## 切星级：下一次（以及当前正在播的）特效都按新星级重设 VfxEffect 的 tier 乘区。
func set_star(value: int) -> void:
	_star = clampi(value, STARS[0], STARS[STARS.size() - 1])
	_sync_controls()
	replay_all()


## 切家族筛选：“all” 或 FAMILY_SHORT 里的家族名；隐藏非匹配格并停掉它的特效。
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
	## 全部可见格从头重播；不可见格不建特效（隐藏格停在无特效状态）。
	for cell in _cells:
		var lab_cell := cell as LabCell
		_drop_effect(lab_cell)
		lab_cell.age_ms = 0.0
		lab_cell.wait_ms = 0.0
		if lab_cell.visible:
			_spawn_effect(lab_cell)


func set_paused(paused: bool) -> void:
	_paused = paused
	if _overlay != null:
		_overlay.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	if _btn_pause != null:
		_btn_pause.text = "继续" if paused else "暂停"


func set_speed(value: float) -> void:
	_speed = SPEED_X2 if value > 1.5 else 1.0
	_sync_controls()


## 手动推进页面时间轴 ms 毫秒（暂停时不推进）；单测靠它精确走到峰值 / 超时回收。
func step_ms(ms: float) -> void:
	if _paused or ms <= 0.0:
		return
	_advance(ms)


# —— 搭建 UI ——


func _make_label(
	parent: Node,
	node_name: String,
	text: String,
	pos: Vector2,
	label_size: Vector2,
	font_size: int,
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
	label.add_theme_font_size_override("font_size", font_size)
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


func _make_row_button(parent: Control, node_name: String, text: String, kind: String) -> Button:
	var btn := _make_button(node_name, text, kind)
	btn.custom_minimum_size = Vector2(0.0, 40.0)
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
	_btn_back.position = Vector2(12.0, 14.0)
	_btn_back.size = Vector2(84.0, 40.0)
	_btn_back.custom_minimum_size = Vector2(84.0, 40.0)
	add_child(_btn_back)
	_btn_back.pressed.connect(_on_back_pressed)

	var title := _make_label(
		self,
		"LabTitle",
		"技能特效调试台 · 24 只",
		Vector2(104.0, 10.0),
		Vector2(364.0, 44.0),
		24,
		UiArt.COL_OUTLINE
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_status_label = _make_label(
		self, "LabStatus", "", Vector2(470.0, 14.0), Vector2(238.0, 36.0), 13, UiArt.COL_WOOD_DK
	)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var controls := HBoxContainer.new()
	controls.name = "ControlRow"
	controls.position = Vector2(12.0, 62.0)
	controls.size = Vector2(696.0, 42.0)
	controls.add_theme_constant_override("separation", 8)
	add_child(controls)
	_btn_replay = _make_row_button(controls, "BtnReplayAll", "重播全部", "primary")
	_btn_pause = _make_row_button(controls, "BtnPause", "暂停", "paper")
	_btn_speed = _make_row_button(controls, "BtnSpeed", "速度 1×", "paper")
	_btn_replay.pressed.connect(replay_all)
	_btn_pause.pressed.connect(_on_pause_pressed)
	_btn_speed.pressed.connect(_on_speed_pressed)

	var spacer := Control.new()
	spacer.name = "Spacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(spacer)

	var star_label := Label.new()
	star_label.name = "StarLabel"
	star_label.text = "星级"
	star_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	star_label.add_theme_font_size_override("font_size", 13)
	star_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	controls.add_child(star_label)
	for value in STARS:
		var star_btn := _make_row_button(
			controls, "BtnStar%d" % int(value), "%d★" % int(value), "paper"
		)
		star_btn.pressed.connect(set_star.bind(int(value)))
		_btn_stars[int(value)] = star_btn

	var families := HBoxContainer.new()
	families.name = "FamilyRow"
	families.position = Vector2(12.0, 110.0)
	families.size = Vector2(696.0, 44.0)
	families.add_theme_constant_override("separation", 6)
	add_child(families)
	for key in FAMILY_ORDER:
		var fam_btn := _make_row_button(
			families, "BtnFamily_%s" % key, str(FAMILY_SHORT[key]), "paper"
		)
		fam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fam_btn.pressed.connect(set_family.bind(key))
		_btn_families[key] = fam_btn


func _add_overlay() -> void:
	## 页面级 overlay：在格子之上画特效，坐标就用页面坐标（格子中心 / 定向技能出手点）。
	_overlay = Node2D.new()
	_overlay.name = "VfxOverlay"
	_overlay.position = Vector2.ZERO
	add_child(_overlay)


func _add_footer() -> void:
	_make_label(
		self,
		"LabFooter",
		"调试页 · 每格循环播放该棋子的技能元素特效 · 仅用于查看效果",
		Vector2(12.0, 1528.0),
		Vector2(696.0, 20.0),
		11,
		UiArt.COL_GREY
	)


func _apply_route_params() -> void:
	## 路由参数可选：{"star": 1..3, "family": "water"|"all"|..., "speed": 1|2}
	if route_args.has("star"):
		_star = clampi(int(route_args.get("star", DEFAULT_STAR)), STARS[0], STARS[STARS.size() - 1])
	if route_args.has("family"):
		var wanted := str(route_args.get("family", "all")).strip_edges().to_lower()
		if FAMILY_SHORT.has(wanted):
			_family = wanted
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
	cell.visible = _family == "all" or family == _family
	add_child(cell)

	var pad := PadArt.new()
	pad.name = "Pad"
	pad.size = Vector2(CELL_W, 146.0)
	pad.token = UnitArtFlat.load_composite(unit_id)
	cell.add_child(pad)

	_make_label(
		cell,
		"LblUnit",
		str(cell.info["unit_name"]),
		Vector2(4.0, 152.0),
		Vector2(160.0, 22.0),
		16,
		UiArt.COL_OUTLINE
	)
	_make_label(
		cell,
		"LblSkill",
		str(cell.info["skill_name"]),
		Vector2(4.0, 172.0),
		Vector2(160.0, 19.0),
		12,
		UiArt.COL_WOOD_DK
	)
	_make_label(
		cell,
		"LblFamily",
		str(cell.info["family_label"]),
		Vector2(4.0, 190.0),
		Vector2(160.0, 18.0),
		11,
		fam_color.darkened(0.32)
	)
	return cell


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
	for value in STARS:
		var star_btn: Button = _btn_stars.get(int(value), null)
		if star_btn != null:
			UiArt.style_button(star_btn, "primary" if int(value) == _star else "paper")
	for key in FAMILY_ORDER:
		var fam_btn: Button = _btn_families.get(key, null)
		if fam_btn != null:
			UiArt.style_button(fam_btn, "primary" if str(key) == _family else "paper")
			fam_btn.add_theme_font_size_override("font_size", 14)
	if _btn_pause != null:
		_btn_pause.text = "继续" if _paused else "暂停"
	if _btn_speed != null:
		_btn_speed.text = "速度 %d×" % int(_speed)
	if _status_label != null:
		_status_label.text = (
			"%d★ · %s · %d×" % [_star, str(FAMILY_SHORT.get(_family, _family)), int(_speed)]
		)


func _apply_family_visibility() -> void:
	for cell in _cells:
		var lab_cell := cell as LabCell
		var matched: bool = _family == "all" or str(lab_cell.info.get("family", "")) == _family
		if matched == lab_cell.visible:
			continue
		if not matched:
			_drop_effect(lab_cell)
			lab_cell.age_ms = 0.0
			lab_cell.wait_ms = 0.0
		lab_cell.visible = matched
		if matched:
			_spawn_effect(lab_cell)


# —— 特效循环（手动推进）——


func _advance(ms: float) -> void:
	for cell in _cells:
		var lab_cell := cell as LabCell
		if not lab_cell.visible:
			continue
		_advance_cell(lab_cell, ms)


func _advance_cell(cell: LabCell, ms: float) -> void:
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
				_spawn_effect(cell)
	_pose(cell)


func _spawn_effect(cell: LabCell) -> void:
	_drop_effect(cell)
	if _overlay == null:
		return
	var center := cell.center
	var directed := bool(cell.info.get("directed", false))
	var from_pt := center + Vector2(-CAST_OFFSET_X, 0.0) if directed else center
	var effect := VfxEffect.new()
	effect.name = "Vfx_%s" % str(cell.info.get("unit_id", ""))
	effect.setup(str(cell.info.get("vfx_id", "")), from_pt, center, center, _star)
	## 时间轴由页面自己 step_ms / _process 手动推进，别让节点自己再跑一遍
	effect.set_process(false)
	_overlay.add_child(effect)
	cell.effect = effect
	cell.age_ms = 0.0
	cell.wait_ms = 0.0
	cell.total_ms = maxi(VfxRecipe.total_ms(effect.recipe), 1)
	_pose(cell)


func _pose(cell: LabCell) -> void:
	if cell.effect == null or not is_instance_valid(cell.effect):
		return
	cell.effect._age = cell.age_ms / 1000.0
	cell.effect._tick_recipe(0.0)


func _drop_effect(cell: LabCell) -> void:
	var effect := cell.effect
	cell.effect = null
	if effect == null or not is_instance_valid(effect):
		return
	## 立刻回收（不 queue_free 留到帧末，也不先 remove_child）：没有孤儿节点残留，
	## 下一帧同格重播时 overlay 里始终只有一只，不会一帧双影。
	effect.free()


func _drop_all_effects() -> void:
	for cell in _cells:
		var lab_cell := cell as LabCell
		_drop_effect(lab_cell)
		lab_cell.age_ms = 0.0
		lab_cell.wait_ms = 0.0


func _on_pause_pressed() -> void:
	set_paused(not _paused)


func _on_speed_pressed() -> void:
	set_speed(SPEED_X2 if _speed < 1.5 else 1.0)


func _on_back_pressed() -> void:
	back()
