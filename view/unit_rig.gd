class_name UnitRig
extends Control

## 分件签名动作解释器（schema unit_anim/1，data/anim/<unit_id>.json）。
## 挂在 VBoxContainer/Sprite 下的子节点 Rig（clip_contents = false）：只负责姿态与体积，
## 不改 Sprite / 卡片的 position/rotation/scale，不写 self_modulate，不碰布局与裁切。
##   变换：p' = pivot + R(rot)·S(scale)·(p − pivot) + (dx, dy)（256 单位空间，y 向下，顺时针为正）
##   层级：global(P) = global(parent) · local(P)，alpha 沿父链相乘（root 的 pivot = rig.root.pivot）
##   稀疏通道：每通道独立关键帧，首帧前 = 静止值，末帧后 = 保持，ease 作用于到达该帧的段
##   状态机：idle 循环取模；one-shot 到 duration_ms 回 idle t=0；hold:true（faint）保持末帧
##   数据缺失 / 坏 JSON / schema 不符 / 部件未知 → attach 返回 null，回退旧 UnitMotion。
## 逐帧只重算关键帧与自绘 10~11 个 Quad，不新建节点、不换贴图、不跑 shader。

## 纯函数块（校验 / 编译缓存 / 关键帧求值）真值在 UnitRigAnim（单向引用避免 class_name 循环），
## 这里保留同名常量别名与 static 薄委托给外部读；节点生命周期 / 状态机 / 绘制留在本文件。
const ANIM_DIR := UnitRigAnim.ANIM_DIR
const NODE_NAME := "Rig"
const SCHEMA := UnitRigAnim.SCHEMA
const SPACE := 256.0
const STATE_IDLE := UnitRigAnim.STATE_IDLE
const STATE_ATTACK := UnitRigAnim.STATE_ATTACK
const STATE_SKILL := UnitRigAnim.STATE_SKILL
const STATE_HIT := UnitRigAnim.STATE_HIT
const STATE_FAINT := UnitRigAnim.STATE_FAINT
const STATES := [STATE_IDLE, STATE_ATTACK, STATE_SKILL, STATE_HIT, STATE_FAINT]
const CHANNELS := UnitRigAnim.CHANNELS
const EASE_NAMES := UnitRigAnim.EASE_NAMES
const FX_LIGHT_TINT := Color("8A6642")
const EPS := UnitRigAnim.EPS

var unit_id := ""
## fx 件（fx_zz）在浅底上按 #8A6642 染；棋盘战场是深绿底，默认保持导出色
var light_background := false
var _comp: Dictionary = {}
var _state: StringName = STATE_IDLE
var _elapsed_ms := 0.0
var _holding := false
var _speed := 1.0
var _last: Dictionary = {}


static func has_anim(unit_id_in: String) -> bool:
	return UnitRigAnim.has_anim(unit_id_in)


static func anim_data(unit_id_in: String) -> Dictionary:
	## 原始 JSON（只读副本）；用于测试与工具，不参与运行时求值。
	return UnitRigAnim.anim_data(unit_id_in)


static func is_valid_anim(unit_id_in: String, parsed: Variant) -> bool:
	## 轻量运行期校验：坏数据一律拒收回退（不报错、不半套上屏）。
	return UnitRigAnim.is_valid_anim(unit_id_in, parsed)


static func _state_valid(part_map: Dictionary, st: Dictionary) -> bool:
	return UnitRigAnim.state_valid(part_map, st)


static func _vec2_valid(v: Variant) -> bool:
	return UnitRigAnim.vec2_valid(v)


static func _compiled_for(unit_id_in: String) -> Variant:
	return UnitRigAnim.compiled_for(unit_id_in)


static func _compile(unit_id_in: String) -> Variant:
	return UnitRigAnim.compile_data(unit_id_in)


static func _compile_track(kfs_raw: Variant) -> Dictionary:
	return UnitRigAnim.compile_track(kfs_raw)


static func ease_value(ease_name: String, p: float) -> float:
	return UnitRigAnim.ease_value(ease_name, p)


static func evaluate(unit_id_in: String, state_name: String, t_ms: float) -> Dictionary:
	## 纯函数求值（不依赖节点）：返回该时刻全部部件的局部通道值 / 全局矩阵 / 相乘后的 alpha。
	return UnitRigAnim.evaluate(unit_id_in, state_name, t_ms)


static func _time_in_state(st: Dictionary, t_ms: float) -> float:
	return UnitRigAnim.time_in_state(st, t_ms)


static func _eval_compiled(comp: Dictionary, st: Dictionary, t: float) -> Dictionary:
	return UnitRigAnim.eval_compiled(comp, st, t)


static func _is_rest_local(loc: Dictionary, default_alpha: float) -> bool:
	return UnitRigAnim.is_rest_local(loc, default_alpha)


static func _resolve_part(
	name: String, comp: Dictionary, locals: Dictionary, resolved: Dictionary
) -> Array:
	return UnitRigAnim.resolve_part(name, comp, locals, resolved)


static func _local_xform(pivot: Vector2, loc: Dictionary) -> Transform2D:
	return UnitRigAnim.local_xform(pivot, loc)


static func _sample_track(
	track: Dictionary, t: float, pivot: Vector2, rest_alpha: float
) -> Dictionary:
	return UnitRigAnim.sample_track(track, t, pivot, rest_alpha)


static func _eval_float(keys: Array, t: float, rest: float) -> float:
	return UnitRigAnim.eval_float(keys, t, rest)


static func _eval_vec2(keys: Array, t: float, rest: Vector2) -> Vector2:
	return UnitRigAnim.eval_vec2(keys, t, rest)


static func attach(sprite: TextureRect, unit_id_in: String) -> UnitRig:
	## 给立绘挂分件 rig（幂等，同一只复用）。无 anim 数据 / 数据坏 → 返回 null（调用方回退 UnitMotion）。
	if sprite == null or not is_instance_valid(sprite) or unit_id_in == "":
		return null
	var existing := of(sprite)
	if existing != null and existing.unit_id == unit_id_in:
		return existing
	if existing != null:
		release(sprite)
	var comp_v: Variant = _compiled_for(unit_id_in)
	if comp_v == null:
		return null
	var rig := UnitRig.new()
	rig.name = NODE_NAME
	rig.unit_id = unit_id_in
	rig._comp = comp_v
	rig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rig.clip_contents = false
	rig.texture_filter = UnitArtFlat.FILTER_FLAT
	sprite.add_child(rig)
	sprite.move_child(rig, 0)
	rig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rig.resized.connect(rig._on_resized)
	rig.reset()
	return rig


static func of(node: Node) -> UnitRig:
	if node == null or not is_instance_valid(node):
		return null
	var direct := node.get_node_or_null(NODE_NAME) as UnitRig
	if direct != null:
		return direct
	return null


static func release(node: Node) -> void:
	var rig := of(node)
	if rig == null:
		return
	var parent := rig.get_parent()
	if parent != null:
		parent.remove_child(rig)
	rig.queue_free()


func _ready() -> void:
	if _last.is_empty():
		reset()


func _on_resized() -> void:
	queue_redraw()


func reset() -> void:
	## 截屏 / 暂停 / 初始化：立刻写 rest（idle t=0 = 合成图静帧）。
	_state = STATE_IDLE
	_elapsed_ms = 0.0
	_holding = false
	_apply_pose()


func state() -> StringName:
	return _state


func elapsed_ms() -> float:
	return _elapsed_ms


func is_holding() -> bool:
	return _holding


func settled() -> bool:
	return _holding


func play(next: StringName, force: bool = false) -> bool:
	if not STATES.has(next):
		return false
	if not force and _state == next and not _holding:
		return false
	_state = next
	_elapsed_ms = 0.0
	_holding = false
	_apply_pose()
	return true


func advance(dt_ms: float) -> void:
	## 推进毫秒时间轴；SceneTree.paused 时冻结在最后写入的帧（截屏确定性）。
	if _comp.is_empty() or (is_inside_tree() and get_tree().paused):
		return
	var dt := maxf(dt_ms, 0.0) * _speed
	if dt <= 0.0:
		_apply_pose()
		return
	var st: Dictionary = _comp["states"].get(str(_state), {})
	if st.is_empty():
		return
	if bool(st["loop"]):
		_elapsed_ms = fposmod(_elapsed_ms + dt, maxf(float(st["duration"]), EPS))
		_apply_pose()
		return
	_advance_oneshot(st, dt)
	_apply_pose()


func _advance_oneshot(st: Dictionary, dt: float) -> void:
	var dur := maxf(float(st["duration"]), EPS)
	if _holding:
		return
	_elapsed_ms += dt
	if _elapsed_ms < dur:
		return
	if bool(st["hold"]):
		_elapsed_ms = dur
		_holding = true
		return
	_state = STATE_IDLE
	_elapsed_ms = 0.0
	_holding = false


func set_speed(mult: float) -> void:
	_speed = maxf(mult, 0.0)


func set_pose(_pose: String) -> void:
	## 兼容 UnitMotion.set_pose 的调用面：扁平矢量分件没有额外静态姿态（belly_up 0°）。
	pass


func set_tint(tint: Color) -> void:
	## BattleFx 的倒地压暗走这里（rig 不写 Sprite.self_modulate）；只染 RGB，alpha 由各件轨道给。
	modulate = Color(tint.r, tint.g, tint.b, 1.0)


func phases() -> Array:
	var st: Dictionary = _comp["states"].get(str(_state), {})
	if st.is_empty():
		return []
	return (st["phases"] as Array).duplicate(true)


func cues() -> Array:
	var st: Dictionary = _comp["states"].get(str(_state), {})
	if st.is_empty():
		return []
	return (st["cues"] as Array).duplicate(true)


func snapshot() -> Dictionary:
	## 当前采样帧（各部件局部通道 + 全局矩阵 + 连乘 alpha），单测/校验直接用。
	return _last.duplicate(true)


func _apply_pose() -> void:
	if _comp.is_empty():
		return
	var st: Dictionary = _comp["states"].get(str(_state), {})
	if st.is_empty():
		return
	_last = _eval_compiled(_comp, st, _time_in_state(st, _elapsed_ms))
	queue_redraw()


func _draw() -> void:
	if _comp.is_empty():
		return
	if _last.is_empty():
		var st: Dictionary = _comp["states"].get(str(_state), {})
		if st.is_empty():
			return
		_last = _eval_compiled(_comp, st, _time_in_state(st, _elapsed_ms))
	var draw_size := size
	if draw_size.x <= 0.001 or draw_size.y <= 0.001:
		var par := get_parent() as Control
		if par != null:
			draw_size = par.size
	if draw_size.x <= 0.001 or draw_size.y <= 0.001:
		return
	var kx := draw_size.x / SPACE
	var ky := draw_size.y / SPACE
	var to_px := Transform2D(Vector2(kx, 0.0), Vector2(0.0, ky), Vector2.ZERO)
	if bool(_last.get("is_rest", false)):
		## rest 帧（idle t=0 / 截屏 / 暂停）= 合成图静帧：直接画 512 合成图，保证与静态合成逐像素一致。
		var composite: Texture2D = _comp.get("composite", null)
		if composite != null:
			draw_set_transform_matrix(to_px)
			draw_texture_rect(composite, Rect2(0.0, 0.0, SPACE, SPACE), false, Color(1, 1, 1, 1))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			return
	var parts: Dictionary = _comp["parts"]
	var part_state: Dictionary = _last.get("parts", {})
	for name in _comp["order"]:
		var p: Dictionary = parts[name]
		var tex: Texture2D = p["tex"]
		if tex == null:
			continue
		var info: Dictionary = part_state.get(name, {})
		var xf: Transform2D = info.get("transform", Transform2D.IDENTITY)
		draw_set_transform_matrix(to_px * xf)
		var col := Color(1, 1, 1, clampf(float(info.get("global_alpha", 1.0)), 0.0, 1.0))
		if bool(p["fx"]) and light_background:
			col = Color(FX_LIGHT_TINT.r, FX_LIGHT_TINT.g, FX_LIGHT_TINT.b, col.a)
		var rect := Rect2(float(p["x"]), float(p["y"]), float(p["w"]), float(p["h"]))
		draw_texture_rect(tex, rect, false, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)
