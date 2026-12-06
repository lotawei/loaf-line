class_name UnitAnimPlayer
extends RefCounted

## 按 art/units/<id>/animation.json 播五态横条表。
## idle 循环；faint 停末帧；hit 可在 cancel_frames 打断 attack/skill；
## faint 从当前动作切起手，不为单角色打补丁。

const DEFAULT_FPS := 8.0

var unit_id: String = ""
var state: StringName = &"idle"
var frame_index: int = 0

var _meta: Dictionary = {}
var _state_defs: Dictionary = {}
var _textures: Dictionary = {}  ## state -> Array[AtlasTexture]
var _elapsed: float = 0.0
var _holding_last: bool = false


static func load_for(p_unit_id: String) -> UnitAnimPlayer:
	var player := UnitAnimPlayer.new()
	if not player._load(p_unit_id):
		return null
	return player


func _load(p_unit_id: String) -> bool:
	var meta := UnitSprites.load_animation_meta(p_unit_id)
	if meta.is_empty():
		return false
	unit_id = p_unit_id
	_meta = meta
	var states: Dictionary = meta.get("states", {})
	if states.is_empty():
		return false
	_state_defs = states
	_textures.clear()
	for st in states.keys():
		var frames: Array = UnitSprites.load_state_frames(p_unit_id, str(st))
		if frames.is_empty():
			return false
		_textures[str(st)] = frames
	state = &"idle"
	frame_index = 0
	_elapsed = 0.0
	_holding_last = false
	return has_state("idle")


func has_state(st: String) -> bool:
	return _textures.has(st) and (_textures[st] as Array).size() > 0


func frame_count(st: String) -> int:
	if not _textures.has(st):
		return 0
	return (_textures[st] as Array).size()


func is_holding_last() -> bool:
	return _holding_last


func texture() -> Texture2D:
	var key := String(state)
	if not _textures.has(key):
		return null
	var frames: Array = _textures[key]
	if frames.is_empty():
		return null
	var idx := clampi(frame_index, 0, frames.size() - 1)
	return frames[idx] as Texture2D


func can_interrupt_with(next: StringName) -> bool:
	if String(state) == String(next):
		return false
	if _holding_last and state == &"faint" and next != &"faint":
		return false
	if next == &"faint":
		return true
	if state == &"idle" or state == &"hit":
		return true
	if next == &"hit" and (state == &"attack" or state == &"skill"):
		return _frame_in_cancel_windows()
	## 非打断：等当前非循环动作播完
	return false


func play(next: StringName, force: bool = false) -> bool:
	if not has_state(String(next)):
		return false
	if String(state) == String(next) and not force:
		return false
	if not force and not can_interrupt_with(next) and state != &"idle":
		## 已结束的非 hold 态允许切
		if not _action_finished():
			return false
	state = next
	frame_index = 0
	_elapsed = 0.0
	_holding_last = false
	return true


func cancel_to_idle() -> void:
	if state == &"faint":
		return
	if state == &"attack" or state == &"skill":
		if _frame_in_cancel_windows() or _action_finished():
			play(&"idle", true)
			return
	if state == &"hit" or state == &"idle":
		play(&"idle", true)


func advance(delta: float) -> void:
	if _holding_last:
		return
	var key := String(state)
	if not _state_defs.has(key):
		return
	var def: Dictionary = _state_defs[key]
	var fps := float(def.get("fps", _meta.get("fps", DEFAULT_FPS)))
	if fps <= 0.0:
		fps = DEFAULT_FPS
	var frame_dur := 1.0 / fps
	_elapsed += delta
	while _elapsed >= frame_dur:
		_elapsed -= frame_dur
		_step_frame(def)


func _step_frame(def: Dictionary) -> void:
	var key := String(state)
	var frames: Array = _textures.get(key, [])
	if frames.is_empty():
		return
	var loop := bool(def.get("loop", false))
	var hold_last := bool(def.get("hold_last", false))
	if frame_index < frames.size() - 1:
		frame_index += 1
		return
	## 已在末帧
	if loop:
		frame_index = 0
		return
	if hold_last or state == &"faint":
		_holding_last = true
		frame_index = frames.size() - 1
		return
	## attack / skill / hit → idle
	play(&"idle", true)


func _frame_in_cancel_windows() -> bool:
	var key := String(state)
	if not _state_defs.has(key):
		return false
	var def: Dictionary = _state_defs[key]
	var cancels: Array = def.get("cancel_frames", [])
	## JSON 数字常为 float，按 int 比对
	for c in cancels:
		if int(c) == frame_index:
			return true
	return false


func _action_finished() -> bool:
	if state == &"idle":
		return true
	if _holding_last:
		return true
	var key := String(state)
	var frames: Array = _textures.get(key, [])
	if frames.is_empty():
		return true
	var def: Dictionary = _state_defs.get(key, {})
	if bool(def.get("loop", false)):
		return false
	return frame_index >= frames.size() - 1 and _elapsed <= 0.0001
