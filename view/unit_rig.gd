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

const ANIM_DIR := "res://data/anim"
const NODE_NAME := "Rig"
const SCHEMA := "unit_anim/1"
const SPACE := 256.0
const STATE_IDLE := &"idle"
const STATE_ATTACK := &"attack"
const STATE_SKILL := &"skill"
const STATE_HIT := &"hit"
const STATE_FAINT := &"faint"
const STATES := [STATE_IDLE, STATE_ATTACK, STATE_SKILL, STATE_HIT, STATE_FAINT]
const CHANNELS := ["rot", "dx", "dy", "scale", "alpha"]
const EASE_NAMES := [
	"linear",
	"in_quad",
	"out_quad",
	"in_out_quad",
	"in_cubic",
	"out_cubic",
	"in_out_cubic",
	"in_out_sine",
	"back_out",
	"hold",
]
const FX_LIGHT_TINT := Color("8A6642")
const EPS := 0.000001

## 已编译动画缓存：unit_id -> Dictionary 或 null（缺失 / 坏数据也缓存，避免反复读盘打日志）
static var _cache: Dictionary = {}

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
	return _compiled_for(unit_id_in) != null


static func anim_data(unit_id_in: String) -> Dictionary:
	## 原始 JSON（只读副本）；用于测试与工具，不参与运行时求值。
	var path := "%s/%s.json" % [ANIM_DIR, unit_id_in]
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


static func is_valid_anim(unit_id_in: String, parsed: Variant) -> bool:
	## 轻量运行期校验：坏数据一律拒收回退（不报错、不半套上屏）。
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var a: Dictionary = parsed
	if str(a.get("schema", "")) != SCHEMA:
		return false
	if str(a.get("id", "")) != unit_id_in:
		return false
	var meta: Dictionary = UnitArtFlat.unit_meta(unit_id_in)
	if meta.is_empty():
		return false
	var rig: Variant = a.get("rig", null)
	if typeof(rig) != TYPE_DICTIONARY:
		return false
	var root: Variant = (rig as Dictionary).get("root", null)
	if typeof(root) != TYPE_DICTIONARY or not _vec2_valid((root as Dictionary).get("pivot", null)):
		return false
	var parts: Variant = (rig as Dictionary).get("parts", null)
	if typeof(parts) != TYPE_DICTIONARY:
		return false
	var part_map: Dictionary = parts
	var z_order: Array = meta.get("z", [])
	if part_map.size() != z_order.size():
		return false
	for name in z_order:
		if not part_map.has(str(name)):
			return false
	for name in part_map.keys():
		if not z_order.has(str(name)):
			return false
		var p: Variant = part_map[name]
		if typeof(p) != TYPE_DICTIONARY:
			return false
		var pd: Dictionary = p
		var parent := str(pd.get("parent", ""))
		if parent != "root" and not part_map.has(parent):
			return false
		if not _vec2_valid(pd.get("pivot", null)):
			return false
		if not UnitArtFlat.has_part(unit_id_in, str(name)):
			return false
	# 层级无环
	for name in part_map.keys():
		var seen := {}
		var cur := str(name)
		while cur != "root":
			if seen.has(cur):
				return false
			seen[cur] = true
			cur = str((part_map[cur] as Dictionary).get("parent", "root"))
	var states: Variant = a.get("states", null)
	if typeof(states) != TYPE_DICTIONARY:
		return false
	for st_name in STATES:
		var st: Variant = (states as Dictionary).get(st_name, null)
		if typeof(st) != TYPE_DICTIONARY:
			return false
		if not _state_valid(part_map, st as Dictionary):
			return false
	return true


static func _state_valid(part_map: Dictionary, st: Dictionary) -> bool:
	var loop := bool(st.get("loop", false))
	var hold := bool(st.get("hold", false))
	if loop and hold:
		return false
	var dur_key := "period_ms" if loop else "duration_ms"
	var dur_v: Variant = st.get(dur_key, null)
	if typeof(dur_v) != TYPE_FLOAT and typeof(dur_v) != TYPE_INT:
		return false
	var dur := float(dur_v)
	if dur <= 0.0:
		return false
	var tracks: Variant = st.get("tracks", null)
	if typeof(tracks) != TYPE_DICTIONARY:
		return false
	for tname in (tracks as Dictionary).keys():
		if str(tname) != "root" and not part_map.has(str(tname)):
			return false
		var kfs: Variant = (tracks as Dictionary)[tname]
		if typeof(kfs) != TYPE_ARRAY or (kfs as Array).is_empty():
			return false
		var last_t := -1.0
		for i in (kfs as Array).size():
			var kf: Variant = (kfs as Array)[i]
			if typeof(kf) != TYPE_DICTIONARY:
				return false
			var d: Dictionary = kf
			var tv: Variant = d.get("t", null)
			if typeof(tv) != TYPE_FLOAT and typeof(tv) != TYPE_INT:
				return false
			var t := float(tv)
			if t < 0.0 or t > dur + EPS or t <= last_t:
				return false
			last_t = t
			var ez := str(d.get("ease", "linear"))
			if not EASE_NAMES.has(ez):
				return false
			for ch in ["rot", "dx", "dy", "alpha"]:
				if d.has(ch) and typeof(d[ch]) != TYPE_FLOAT and typeof(d[ch]) != TYPE_INT:
					return false
			if d.has("scale"):
				if not _vec2_valid(d["scale"]):
					return false
	return true


static func _vec2_valid(v: Variant) -> bool:
	if typeof(v) != TYPE_ARRAY:
		return false
	var arr: Array = v
	if arr.size() < 2:
		return false
	for i in 2:
		if typeof(arr[i]) != TYPE_FLOAT and typeof(arr[i]) != TYPE_INT:
			return false
	return true


static func _compiled_for(unit_id_in: String) -> Variant:
	if _cache.has(unit_id_in):
		return _cache[unit_id_in]
	var compiled: Variant = _compile(unit_id_in)
	_cache[unit_id_in] = compiled
	return compiled


static func _compile(unit_id_in: String) -> Variant:
	if unit_id_in == "":
		return null
	var path := "%s/%s.json" % [ANIM_DIR, unit_id_in]
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not is_valid_anim(unit_id_in, parsed):
		return null
	var a: Dictionary = parsed
	var meta: Dictionary = UnitArtFlat.unit_meta(unit_id_in)
	var meta_parts: Dictionary = {}
	for pv in meta.get("parts", []):
		if typeof(pv) == TYPE_DICTIONARY:
			meta_parts[str((pv as Dictionary).get("name", ""))] = pv
	var root_pivot_arr: Array = (a["rig"]["root"] as Dictionary)["pivot"]
	var comp := {
		"root_pivot": Vector2(float(root_pivot_arr[0]), float(root_pivot_arr[1])),
		"composite": UnitArtFlat.load_composite(unit_id_in),
		"parts": {},
		"order": [],
		"states": {},
	}
	var parts: Dictionary = a["rig"]["parts"]
	var order: Array = []
	for name in parts.keys():
		var p: Dictionary = parts[name]
		var mp: Dictionary = meta_parts.get(str(name), {})
		var tex := UnitArtFlat.load_part(unit_id_in, str(name))
		if tex == null:
			return null
		var piv_arr: Array = p["pivot"]
		var entry := {
			"parent": str(p.get("parent", "root")),
			"pivot": Vector2(float(piv_arr[0]), float(piv_arr[1])),
			"z": int(p.get("z", 0)),
			"x": float(mp.get("x", 0.0)),
			"y": float(mp.get("y", 0.0)),
			"w": float(mp.get("w", 0.0)),
			"h": float(mp.get("h", 0.0)),
			"tex": tex,
			"default_alpha": float(p.get("default_alpha", 1.0)),
			"fx": bool(p.get("fx", mp.get("fx", false))),
		}
		comp["parts"][str(name)] = entry
		order.append(str(name))
	order.sort_custom(
		func(x: String, y: String) -> bool:
			return int(comp["parts"][x]["z"]) < int(comp["parts"][y]["z"])
	)
	comp["order"] = order
	for st_name in STATES:
		var st: Dictionary = a["states"][st_name]
		var tracks_src: Dictionary = st.get("tracks", {})
		var tracks := {}
		for tname in tracks_src.keys():
			var compiled_track := _compile_track(tracks_src[tname])
			if not compiled_track.is_empty():
				tracks[str(tname)] = compiled_track
		var loop := bool(st.get("loop", false))
		var hold := bool(st.get("hold", false))
		var dur := float(st.get("period_ms" if loop else "duration_ms", 0.0))
		var phases: Array = []
		for ph in st.get("phases", []):
			if typeof(ph) == TYPE_DICTIONARY:
				phases.append((ph as Dictionary).duplicate(true))
		var cues: Array = []
		for c in st.get("cues", []):
			if typeof(c) == TYPE_DICTIONARY:
				cues.append((c as Dictionary).duplicate(true))
		comp["states"][str(st_name)] = {
			"loop": loop,
			"hold": hold,
			"duration": dur,
			"tracks": tracks,
			"phases": phases,
			"cues": cues,
		}
	return comp


static func _compile_track(kfs_raw: Variant) -> Dictionary:
	if typeof(kfs_raw) != TYPE_ARRAY:
		return {}
	var kfs: Array = kfs_raw
	var out := {}
	for ch in CHANNELS:
		var keys: Array = []
		for i in kfs.size():
			var kf: Dictionary = kfs[i]
			if ch == "scale":
				if not kf.has("scale"):
					continue
				var arr: Array = kf["scale"]
				var ez := str(kf.get("ease", "linear")) if i > 0 else "linear"
				keys.append([float(kf["t"]), Vector2(float(arr[0]), float(arr[1])), ez])
			elif kf.has(ch):
				var ez2 := str(kf.get("ease", "linear")) if i > 0 else "linear"
				keys.append([float(kf["t"]), float(kf[ch]), ez2])
		if not keys.is_empty():
			out[ch] = keys
	return out


static func ease_value(ease_name: String, p: float) -> float:
	var q := clampf(p, 0.0, 1.0)
	match ease_name:
		"in_quad":
			return q * q
		"out_quad":
			var r := 1.0 - q
			return 1.0 - r * r
		"in_out_quad":
			if q < 0.5:
				return 2.0 * q * q
			var r := -2.0 * q + 2.0
			return 1.0 - r * r * 0.5
		"in_cubic":
			return q * q * q
		"out_cubic":
			var r := 1.0 - q
			return 1.0 - r * r * r
		"in_out_cubic":
			if q < 0.5:
				return 4.0 * q * q * q
			var r := -2.0 * q + 2.0
			return 1.0 - r * r * r * 0.5
		"in_out_sine":
			return -(cos(PI * q) - 1.0) * 0.5
		"back_out":
			var c1 := 1.70158
			var c3 := c1 + 1.0
			var u := q - 1.0
			var u2 := u * u
			return 1.0 + c3 * u2 * u + c1 * u2
		"hold":
			return 0.0
		_:
			return q


static func evaluate(unit_id_in: String, state_name: String, t_ms: float) -> Dictionary:
	## 纯函数求值（不依赖节点）：返回该时刻全部部件的局部通道值 / 全局矩阵 / 相乘后的 alpha。
	var comp_v: Variant = _compiled_for(unit_id_in)
	if comp_v == null:
		return {}
	var comp: Dictionary = comp_v
	var st: Dictionary = comp["states"].get(state_name, {})
	if st.is_empty():
		return {}
	return _eval_compiled(comp, st, _time_in_state(st, t_ms))


static func _time_in_state(st: Dictionary, t_ms: float) -> float:
	var dur := maxf(float(st.get("duration", 0.0)), EPS)
	if bool(st.get("loop", false)):
		return fposmod(t_ms, dur)
	return clampf(t_ms, 0.0, dur)


static func _eval_compiled(comp: Dictionary, st: Dictionary, t: float) -> Dictionary:
	var tracks: Dictionary = st["tracks"]
	var parts: Dictionary = comp["parts"]
	var locals := {}
	locals["root"] = _sample_track(tracks.get("root", {}), t, comp["root_pivot"], 1.0)
	for name in parts.keys():
		var p: Dictionary = parts[name]
		locals[str(name)] = _sample_track(
			tracks.get(str(name), {}), t, p["pivot"], float(p["default_alpha"])
		)
	var out_parts := {}
	var root_local: Dictionary = locals["root"]
	var root_xf := _local_xform(comp["root_pivot"], root_local)
	var is_rest := _is_rest_local(root_local, 1.0)
	out_parts["root"] = {
		"rot": float(root_local["rot"]),
		"dx": float(root_local["dx"]),
		"dy": float(root_local["dy"]),
		"scale": root_local["scale"],
		"alpha": float(root_local["alpha"]),
		"global_alpha": float(root_local["alpha"]),
		"transform": root_xf,
	}
	var resolved := {"root": [root_xf, float(root_local["alpha"])]}
	for name in parts.keys():
		_resolve_part(str(name), comp, locals, resolved)
	for name in parts.keys():
		var res: Array = resolved[str(name)]
		var loc: Dictionary = locals[str(name)]
		if not _is_rest_local(loc, float(parts[name]["default_alpha"])):
			is_rest = false
		out_parts[str(name)] = {
			"rot": float(loc["rot"]),
			"dx": float(loc["dx"]),
			"dy": float(loc["dy"]),
			"scale": loc["scale"],
			"alpha": float(loc["alpha"]),
			"global_alpha": float(res[1]),
			"transform": res[0],
		}
	return {
		"state": str(st.get("name", "")),
		"t": t,
		"loop": bool(st.get("loop", false)),
		"duration": float(st.get("duration", 0.0)),
		"is_rest": is_rest,
		"parts": out_parts,
		"order": comp["order"],
	}


static func _is_rest_local(loc: Dictionary, default_alpha: float) -> bool:
	var sc: Vector2 = loc["scale"]
	return (
		absf(float(loc["rot"])) <= 0.0001
		and absf(float(loc["dx"])) <= 0.0001
		and absf(float(loc["dy"])) <= 0.0001
		and absf(sc.x - 1.0) <= 0.0001
		and absf(sc.y - 1.0) <= 0.0001
		and absf(float(loc["alpha"]) - default_alpha) <= 0.0001
	)


static func _resolve_part(
	name: String, comp: Dictionary, locals: Dictionary, resolved: Dictionary
) -> Array:
	if resolved.has(name):
		return resolved[name]
	var p: Dictionary = comp["parts"][name]
	var parent := str(p["parent"])
	var parent_res: Array
	if parent == "root":
		parent_res = resolved["root"]
	else:
		parent_res = _resolve_part(parent, comp, locals, resolved)
	var loc: Dictionary = locals[name]
	var local_xf := _local_xform(p["pivot"], loc)
	var xf: Transform2D = parent_res[0] * local_xf
	var al := float(parent_res[1]) * float(loc["alpha"])
	resolved[name] = [xf, al]
	return resolved[name]


static func _local_xform(pivot: Vector2, loc: Dictionary) -> Transform2D:
	var rot := deg_to_rad(float(loc["rot"]))
	var sc: Vector2 = loc["scale"]
	var rs := Transform2D(rot, sc, 0.0, pivot + Vector2(float(loc["dx"]), float(loc["dy"])))
	return rs * Transform2D(0.0, Vector2.ONE, 0.0, -pivot)


static func _sample_track(
	track: Dictionary, t: float, pivot: Vector2, rest_alpha: float
) -> Dictionary:
	return {
		"pivot": pivot,
		"rot": _eval_float(track.get("rot", []), t, 0.0),
		"dx": _eval_float(track.get("dx", []), t, 0.0),
		"dy": _eval_float(track.get("dy", []), t, 0.0),
		"scale": _eval_vec2(track.get("scale", []), t, Vector2.ONE),
		"alpha": _eval_float(track.get("alpha", []), t, rest_alpha),
	}


static func _eval_float(keys: Array, t: float, rest: float) -> float:
	if keys.is_empty():
		return rest
	if t < float(keys[0][0]):
		return rest
	if t <= float(keys[0][0]):
		return float(keys[0][1])
	var prev: Array = keys[0]
	for i in range(1, keys.size()):
		var k: Array = keys[i]
		if t <= float(k[0]):
			var t0 := float(prev[0])
			var t1 := float(k[0])
			var p := 0.0 if t1 <= t0 else (t - t0) / (t1 - t0)
			var e := ease_value(str(k[2]), p)
			return lerpf(float(prev[1]), float(k[1]), e)
		prev = k
	return float(keys[keys.size() - 1][1])


static func _eval_vec2(keys: Array, t: float, rest: Vector2) -> Vector2:
	if keys.is_empty():
		return rest
	if t < float(keys[0][0]):
		return rest
	if t <= float(keys[0][0]):
		return keys[0][1]
	var prev: Array = keys[0]
	for i in range(1, keys.size()):
		var k: Array = keys[i]
		if t <= float(k[0]):
			var t0 := float(prev[0])
			var t1 := float(k[0])
			var p := 0.0 if t1 <= t0 else (t - t0) / (t1 - t0)
			var e := ease_value(str(k[2]), p)
			var v0: Vector2 = prev[1]
			var v1: Vector2 = k[1]
			return Vector2(lerpf(v0.x, v1.x, e), lerpf(v0.y, v1.y, e))
		prev = k
	return keys[keys.size() - 1][1]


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
