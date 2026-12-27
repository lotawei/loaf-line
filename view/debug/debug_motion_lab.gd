extends BaseScene

## 分件动作调试台（仅 debug）：池内 24 只棋子 4×6 整页列出，每格一份 UnitRig
## 循环演五态（idle → attack → skill → hit → faint → 回 idle），也可单态循环。
## 页面自己用 _process 统一步进全部 rig（rig.advance(dt_ms * speed)），
## 暂停 / 倍速 / 状态模式 / 家族筛选只在本页生效，不碰 Engine.time_scale。
## 数据链路：data/roster/pool_24.json → data/anim/<unit>.json（UnitRig）+ data/units /
## data/skills / data/vfx（家族筛选与调试特效页同源）。
## UI 构建块在 view/debug/debug_motion_lab_ui.gd（DebugMotionLabUi），格栅构建块
## （含 LabCell / PadArt 内嵌类）在 view/debug/debug_motion_lab_grid.gd（DebugMotionLabGrid）。

const ROSTER_PATH := DebugMotionLabGrid.ROSTER_PATH
const UNITS_DIR := DebugMotionLabGrid.UNITS_DIR
const SKILLS_DIR := DebugMotionLabGrid.SKILLS_DIR
const VFX_DIR := DebugMotionLabGrid.VFX_DIR
const FAMILY_ORDER := DebugMotionLabUi.FAMILY_ORDER
const FAMILY_SHORT := DebugMotionLabUi.FAMILY_SHORT
const FAMILY_TAG := DebugMotionLabUi.FAMILY_TAG
const FAMILY_COLOR := DebugMotionLabUi.FAMILY_COLOR
const MODES := DebugMotionLabUi.MODES
const MODE_SHORT := DebugMotionLabUi.MODE_SHORT
const COLS := DebugMotionLabUi.COLS
const ROWS := DebugMotionLabUi.ROWS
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
const STAR_NOTE := DebugMotionLabUi.STAR_NOTE
const SPEED_X2 := DebugMotionLabUi.SPEED_X2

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
		var lab_cell := cell as DebugMotionLabGrid.LabCell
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
		out.append(str((cell as DebugMotionLabGrid.LabCell).info.get("unit_id", "")))
	return out


func visible_cells() -> int:
	var shown := 0
	for cell in _cells:
		if (cell as DebugMotionLabGrid.LabCell).visible:
			shown += 1
	return shown


func cell_info(unit_id: String) -> Dictionary:
	if not _cells_by_unit.has(unit_id):
		return {}
	var info: Dictionary = (_cells_by_unit[unit_id] as DebugMotionLabGrid.LabCell).info
	return info.duplicate(true)


func rig_for(unit_id: String) -> UnitRig:
	if not _cells_by_unit.has(unit_id):
		return null
	return (_cells_by_unit[unit_id] as DebugMotionLabGrid.LabCell).rig


func state_of(unit_id: String) -> String:
	if not _cells_by_unit.has(unit_id):
		return ""
	return str((_cells_by_unit[unit_id] as DebugMotionLabGrid.LabCell).state)


func elapsed_of(unit_id: String) -> float:
	if not _cells_by_unit.has(unit_id):
		return 0.0
	return (_cells_by_unit[unit_id] as DebugMotionLabGrid.LabCell).elapsed_ms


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
		var lab_cell := cell as DebugMotionLabGrid.LabCell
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
		var lab_cell := cell as DebugMotionLabGrid.LabCell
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


func _apply_family_visibility() -> void:
	for cell in _cells:
		var lab_cell := cell as DebugMotionLabGrid.LabCell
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


# —— 薄委托：原实现迁到 DebugMotionLabUi / DebugMotionLabGrid ——


func _make_label(
	parent: Node,
	node_name: String,
	text: String,
	pos: Vector2,
	label_size: Vector2,
	font_size_px: int,
	color: Color
) -> Label:
	return DebugMotionLabUi._make_label(
		parent, node_name, text, pos, label_size, font_size_px, color
	)


func _make_button(node_name: String, text: String, kind: String) -> Button:
	return DebugMotionLabUi._make_button(node_name, text, kind)


func _make_row_button(
	parent: Control, node_name: String, text: String, kind: String, height: float
) -> Button:
	return DebugMotionLabUi._make_row_button(parent, node_name, text, kind, height)


func _build_ui() -> void:
	DebugMotionLabUi._build_ui(self)


func _add_footer() -> void:
	DebugMotionLabUi._add_footer(self)


func _sync_controls() -> void:
	DebugMotionLabUi._sync_controls(self)


func _build_cells() -> void:
	DebugMotionLabGrid._build_cells(self)


func _make_cell(unit_id: String, index: int) -> DebugMotionLabGrid.LabCell:
	return DebugMotionLabGrid._make_cell(self, unit_id, index)


func _anim_durations(unit_id: String) -> Dictionary:
	return DebugMotionLabGrid._anim_durations(unit_id)


func _roster_ids() -> Array:
	return DebugMotionLabGrid._roster_ids()


func _read_json(path: String) -> Dictionary:
	return DebugMotionLabGrid._read_json(path)
