extends BaseScene

## 技能特效调试台（仅 debug）：把池内 24 只棋子整页列出，每格循环播该只技能的元素特效。
## 数据链路与正式战斗一致：data/units/<id>.json → skill_id → data/skills/<id>.json 的 vfx
## → data/vfx/<vfx>.json（VfxRecipe / VfxTier），不新造特效、不改主流程。
## 页面自己用 _process 手动推进每个 VfxEffect 的时间轴（effect.set_process(false) + step_ms），
## 所以暂停 / 倍速 / 星级 / 家族筛选都只在本页生效，不碰 Engine.time_scale，也不影响单测。
## UI 构建块在 view/debug/debug_vfx_lab_ui.gd（DebugVfxLabUi），格栅与特效循环块
## （含 LabCell / PadArt 内嵌类）在 view/debug/debug_vfx_lab_grid.gd（DebugVfxLabGrid）。

const ROSTER_PATH := DebugVfxLabGrid.ROSTER_PATH
const UNITS_DIR := DebugVfxLabGrid.UNITS_DIR
const SKILLS_DIR := DebugVfxLabGrid.SKILLS_DIR
const VFX_DIR := DebugVfxLabGrid.VFX_DIR
const DIRECTED := DebugVfxLabGrid.DIRECTED
const FAMILY_ORDER := DebugVfxLabUi.FAMILY_ORDER
const FAMILY_SHORT := DebugVfxLabUi.FAMILY_SHORT
const FAMILY_TAG := DebugVfxLabUi.FAMILY_TAG
const FAMILY_COLOR := DebugVfxLabUi.FAMILY_COLOR
const COLS := DebugVfxLabUi.COLS
const ROWS := DebugVfxLabUi.ROWS
const CELL_W := DebugVfxLabUi.CELL_W
const CELL_H := DebugVfxLabUi.CELL_H
const CELL_GAP := DebugVfxLabUi.CELL_GAP
const CELL_SIZE := DebugVfxLabUi.CELL_SIZE
const MARGIN_X := DebugVfxLabUi.MARGIN_X
const GRID_TOP := DebugVfxLabUi.GRID_TOP
const TOKEN_OFFSET := DebugVfxLabUi.TOKEN_OFFSET
const CAST_OFFSET_X := DebugVfxLabUi.CAST_OFFSET_X
const REPLAY_DELAY_MS := DebugVfxLabUi.REPLAY_DELAY_MS
const STARS := DebugVfxLabUi.STARS
const DEFAULT_STAR := DebugVfxLabUi.DEFAULT_STAR
const SPEED_X2 := DebugVfxLabUi.SPEED_X2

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
var _star: int = DebugVfxLabUi.DEFAULT_STAR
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
		out.append(str((cell as DebugVfxLabGrid.LabCell).info.get("unit_id", "")))
	return out


func visible_cells() -> int:
	var shown := 0
	for cell in _cells:
		if (cell as DebugVfxLabGrid.LabCell).visible:
			shown += 1
	return shown


func effect_count() -> int:
	var alive := 0
	for cell in _cells:
		var lab_cell := cell as DebugVfxLabGrid.LabCell
		if lab_cell.effect != null and is_instance_valid(lab_cell.effect):
			alive += 1
	return alive


func cell_info(unit_id: String) -> Dictionary:
	if not _cells_by_unit.has(unit_id):
		return {}
	return ((_cells_by_unit[unit_id] as DebugVfxLabGrid.LabCell).info as Dictionary).duplicate(true)


func effect_for(unit_id: String) -> VfxEffect:
	if not _cells_by_unit.has(unit_id):
		return null
	var cell := _cells_by_unit[unit_id] as DebugVfxLabGrid.LabCell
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
		var lab_cell := cell as DebugVfxLabGrid.LabCell
		_drop_effect(lab_cell)
		lab_cell.age_ms = 0.0
		lab_cell.wait_ms = 0.0
		if lab_cell.visible:
			_spawn_effect(lab_cell)


func set_paused(paused: bool) -> void:
	_paused = paused
	if _overlay != null:
		_overlay.process_mode = (
			Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
		)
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


func _on_pause_pressed() -> void:
	set_paused(not _paused)


func _on_speed_pressed() -> void:
	set_speed(SPEED_X2 if _speed < 1.5 else 1.0)


func _on_back_pressed() -> void:
	back()


# —— 薄委托：原实现迁到 DebugVfxLabUi / DebugVfxLabGrid ——


func _make_label(
	parent: Node,
	node_name: String,
	text: String,
	pos: Vector2,
	label_size: Vector2,
	font_size_px: int,
	color: Color
) -> Label:
	return DebugVfxLabUi._make_label(parent, node_name, text, pos, label_size, font_size_px, color)


func _make_button(node_name: String, text: String, kind: String) -> Button:
	return DebugVfxLabUi._make_button(node_name, text, kind)


func _make_row_button(parent: Control, node_name: String, text: String, kind: String) -> Button:
	return DebugVfxLabUi._make_row_button(parent, node_name, text, kind)


func _build_ui() -> void:
	DebugVfxLabUi._build_ui(self)


func _add_overlay() -> void:
	DebugVfxLabUi._add_overlay(self)


func _add_footer() -> void:
	DebugVfxLabUi._add_footer(self)


func _sync_controls() -> void:
	DebugVfxLabUi._sync_controls(self)


func _build_cells() -> void:
	DebugVfxLabGrid._build_cells(self)


func _make_cell(unit_id: String, index: int) -> DebugVfxLabGrid.LabCell:
	return DebugVfxLabGrid._make_cell(self, unit_id, index)


func _roster_ids() -> Array:
	return DebugVfxLabGrid._roster_ids()


func _read_json(path: String) -> Dictionary:
	return DebugVfxLabGrid._read_json(path)


func _apply_family_visibility() -> void:
	DebugVfxLabGrid._apply_family_visibility(self)


func _advance(ms: float) -> void:
	DebugVfxLabGrid._advance(self, ms)


func _advance_cell(cell: DebugVfxLabGrid.LabCell, ms: float) -> void:
	DebugVfxLabGrid._advance_cell(self, cell, ms)


func _spawn_effect(cell: DebugVfxLabGrid.LabCell) -> void:
	DebugVfxLabGrid._spawn_effect(self, cell)


func _pose(cell: DebugVfxLabGrid.LabCell) -> void:
	DebugVfxLabGrid._pose(cell)


func _drop_effect(cell: DebugVfxLabGrid.LabCell) -> void:
	DebugVfxLabGrid._drop_effect(cell)


func _drop_all_effects() -> void:
	DebugVfxLabGrid._drop_all_effects(self)
