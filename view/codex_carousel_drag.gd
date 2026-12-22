class_name CodexCarouselDrag
extends Control

## 图鉴 2.5D 轮播拖动手势 + 松手 snap（队列 `ui-motion-pass`）。
## 参数读 `data/ui/motion.json → carousel_25d`（每 120px 一格、snap 0.32s cubic-bezier(0.22,1,0.36,1)）。
## 只改 `layer.position.x`（transform）；snap 结束后整值归零，静态画面对齐原布局。
## 局部坐标：按下位置在 begin_drag，移动在 drag_to，松手在 end_drag；也接 `_gui_input` 与上屏触摸（鼠标模拟）。
## 节点放在 CarouselLayer 之前（sibling 下层）：空白区域拖动落到这里，箭头/侧卡按钮仍在上层收点击。

signal drag_offset(offset_px: float)
signal step_requested(step: int)

var _layer: Control
var _base_x: float = 0.0
var _offset_px: float = 0.0
var _drag_start_x: float = 0.0
var _dragging: bool = false
var _snapping: bool = false
var _snap_from: float = 0.0
var _snap_t: float = 0.0


func setup(layer: Control) -> void:
	_layer = layer
	if layer != null:
		_base_x = layer.position.x
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)


func current_offset_px() -> float:
	return _offset_px


func is_dragging() -> bool:
	return _dragging


func is_snapping() -> bool:
	return _snapping


func begin_drag(x: float) -> void:
	if not UiMotion.enabled:
		return
	_dragging = true
	_snapping = false
	_offset_px = 0.0
	_drag_start_x = x
	set_process(false)


func drag_to(x: float) -> void:
	if not _dragging:
		return
	_offset_px = x - _drag_start_x
	_apply_offset(_offset_px)


func end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	var cfg := UiMotion.section("carousel_25d")
	var step := UiMotion.drag_step(_offset_px, cfg)
	var remainder := UiMotion.snap_remainder(_offset_px, cfg)
	if step != 0:
		step_requested.emit(step)
	_snap_from = remainder
	_snap_t = 0.0
	_snapping = true
	_offset_px = remainder
	_apply_offset(_offset_px)
	set_process(true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				begin_drag(mb.position.x)
				accept_event()
			else:
				end_drag()
				accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			drag_to(mm.position.x)


func _process(delta: float) -> void:
	if not _snapping:
		set_process(false)
		return
	var cfg := UiMotion.section("carousel_25d")
	var dur := UiMotion.duration_s(cfg, "snap_ms", 320.0)
	_snap_t = minf(_snap_t + delta / dur, 1.0)
	var k := UiMotion.snap_curve(_snap_t, cfg)
	_offset_px = lerpf(_snap_from, 0.0, k)
	_apply_offset(_offset_px)
	if _snap_t >= 1.0:
		_snapping = false
		_offset_px = 0.0
		_apply_offset(0.0)
		set_process(false)


func _apply_offset(px: float) -> void:
	if _layer != null and is_instance_valid(_layer):
		_layer.position.x = _base_x + px
	drag_offset.emit(px)


## 推进一帧 snap（测试可手动步进，不依赖引擎帧）。
func step_snap(delta: float) -> void:
	_process(delta)
