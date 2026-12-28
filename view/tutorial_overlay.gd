class_name TutorialOverlay
extends Control

## 新手引导：遮罩挖洞 + 脉冲光圈 + 提示气泡；流程在 TutorialLifecycle，UI 在 TutorialOverlayView，数据在 TutorialCopyData，目标在 TutorialTargets。

const DATA_PATH := TutorialCopyData.DATA_PATH
const CANVAS_W := TutorialOverlayView.CANVAS_W
const CANVAS_H := TutorialOverlayView.CANVAS_H
const HOLE_PAD := TutorialOverlayView.HOLE_PAD
const BUBBLE_GAP := TutorialOverlayView.BUBBLE_GAP
const RING_RADIUS := TutorialOverlayView.RING_RADIUS
const SKIP_RECT := TutorialOverlayView.SKIP_RECT

var _demo: Node
var _steps: Array = []
var _step_by_id: Dictionary = {}
var _step_index: int = -1
var _step_id: String = ""
var _active: bool = false
var _done_checked: bool = false
var _done_cached: bool = false
var _dim_alpha: float = 0.5
var _bubble_min_width: float = 420.0
var _time: float = 0.0
var _target_rect: Rect2 = Rect2()
var _has_target: bool = false
var _explicit_rect: Rect2 = Rect2()
var _bubble_rect: Rect2 = Rect2()
var _kicker: String = ""
var _text: String = ""
var _hint: String = ""
var _placement: String = "above"
var _bubble_y: float = -1.0
var _stage_key: String = ""
var _catcher: Control
var _bubble: PanelContainer
var _kicker_label: Label
var _text_label: Label
var _hint_label: Label
var _skip_btn: Button
var _ring_box: StyleBoxFlat
var _glow_box: StyleBoxFlat


func setup(demo: Node) -> void:
	_demo = demo
	_load_data()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func is_active() -> bool:
	return _active


func current_step_id() -> String:
	return _step_id


func show_step(step_id: String, target_rect: Rect2 = Rect2()) -> void:
	TutorialLifecycle.show_step(self, step_id, target_rect)


func advance() -> void:
	TutorialLifecycle.advance(self)


func skip() -> void:
	TutorialLifecycle.skip(self)


func sync_now() -> void:
	TutorialLifecycle.sync_now(self)


func _process(delta: float) -> void:
	TutorialLifecycle.process(self, delta)


func _build_ui() -> void:
	TutorialOverlayView.build_ui(self)


func _make_ring_box(radius: int) -> StyleBoxFlat:
	return TutorialOverlayView.make_ring_box(radius)


func _set_visible_state(on: bool) -> void:
	TutorialOverlayView.set_visible_state(self, on)


func _load_data() -> void:
	TutorialCopyData.load_data(self)


func _default_data() -> Dictionary:
	return TutorialCopyData.default_data()


func _localized_copy(step: Dictionary, copy: Dictionary, stage_key: String) -> Dictionary:
	return TutorialCopyData.localized_copy(step, copy, stage_key)


func _format_copy(text: String) -> String:
	return TutorialCopyData.format_copy(self, text)


func _index_of(step_id: String) -> int:
	return TutorialCopyData.index_of(self, step_id)


func _last_step_id() -> String:
	return TutorialCopyData.last_step_id(self)


func _merged_step(step: Dictionary, override: Dictionary) -> Dictionary:
	return TutorialCopyData.merged_step(step, override)


func _should_start() -> bool:
	return TutorialFlow.should_start(self)


func _start_from_state() -> void:
	TutorialFlow.start_from_state(self)


func _resolve_start_step() -> String:
	return TutorialFlow.resolve_start_step(self)


func _tick_progress() -> void:
	TutorialFlow.tick_progress(self)


func _finish() -> void:
	TutorialFlow.finish(self)


func _on_catcher_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		accept_event()
		advance()


func _apply_step(step: Dictionary) -> void:
	TutorialFlow.apply_step(self, step)


func _sync() -> void:
	TutorialLifecycle.sync(self)


func _refresh_bubble() -> void:
	TutorialOverlayView.refresh_bubble(self)


func _place_bubble_rect(w: float, h: float) -> Rect2:
	return TutorialOverlayView.place_bubble_rect(self, w, h)


func _battle_stage() -> String:
	return TutorialLifecycle.battle_stage(self)


func _battle_stage_ctrl() -> Control:
	return TutorialLifecycle.battle_stage_ctrl(self)


func _resolve_target_rect(step: Dictionary) -> Rect2:
	return TutorialTargets.resolve_target_rect(self, step)


func _resolve_target_ctrl(step: Dictionary) -> Control:
	return TutorialTargets.resolve_target_ctrl(self, step)


func _resolve_named_target(target_name: String) -> Control:
	return TutorialTargets.resolve_named_target(self, target_name)


func _first_offer_button() -> Control:
	return TutorialTargets.first_offer_button(self)


func _deploy_button() -> Control:
	return TutorialTargets.deploy_button(self)


func _canvas_rect(ctrl: Control) -> Rect2:
	return TutorialTargets.canvas_rect(self, ctrl)


func _has_field_unit() -> bool:
	return TutorialTargets.has_field_unit(self)


func _any_sold_offer() -> bool:
	return TutorialTargets.any_sold_offer(self)


func _draw() -> void:
	TutorialOverlayView.paint(self)


func _hole_rect() -> Rect2:
	return TutorialOverlayView.hole_rect(self)


func _draw_pulse(hole: Rect2) -> void:
	TutorialOverlayView.draw_pulse(self, hole)


func _draw_tail() -> void:
	TutorialOverlayView.draw_tail(self)
