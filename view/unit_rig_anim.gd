class_name UnitRigAnim
extends RefCounted

## 分件签名动作解释器（schema unit_anim/1）：动画表校验 / 编译缓存。
## 求值数学（ease 曲线 / 状态内时间 / 采样 / 矩阵 / rest）在 view/unit_rig_eval.gd（UnitRigEval）；
## 本文件保留同名 static 薄委托；全 static、入参为 unit_id / state / 时间，不反向引用 UnitRig 避免 class_name 循环。

const ANIM_DIR := "res://data/anim"
const SCHEMA := "unit_anim/1"
const STATE_IDLE := &"idle"
const STATE_ATTACK := &"attack"
const STATE_SKILL := &"skill"
const STATE_HIT := &"hit"
const STATE_FAINT := &"faint"
const STATES := [STATE_IDLE, STATE_ATTACK, STATE_SKILL, STATE_HIT, STATE_FAINT]
const CHANNELS := ["rot", "dx", "dy", "scale", "alpha"]
const EASE_NAMES := UnitRigEval.EASE_NAMES
const EPS := UnitRigEval.EPS

## 已编译动画缓存：unit_id -> Dictionary 或 null（缺失 / 坏数据也缓存，避免反复读盘打日志）
static var _cache: Dictionary = {}


static func has_anim(unit_id_in: String) -> bool:
	return compiled_for(unit_id_in) != null


static func anim_data(unit_id_in: String) -> Dictionary:
	## 原始 JSON（只读副本）；用于测试与工具，不参与运行时求值。
	var path := "%s/%s.json" % [ANIM_DIR, unit_id_in]
	if not GameAssets.exists(path):
		return {}
	var parsed := GameAssets.json(path)
	if parsed.is_empty():
		return {}
	return parsed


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
	if typeof(root) != TYPE_DICTIONARY or not vec2_valid((root as Dictionary).get("pivot", null)):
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
		if not vec2_valid(pd.get("pivot", null)):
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
		if not state_valid(part_map, st as Dictionary):
			return false
	return true


static func state_valid(part_map: Dictionary, st: Dictionary) -> bool:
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
				if not vec2_valid(d["scale"]):
					return false
	return true


static func vec2_valid(v: Variant) -> bool:
	if typeof(v) != TYPE_ARRAY:
		return false
	var arr: Array = v
	if arr.size() < 2:
		return false
	for i in 2:
		if typeof(arr[i]) != TYPE_FLOAT and typeof(arr[i]) != TYPE_INT:
			return false
	return true


static func compiled_for(unit_id_in: String) -> Variant:
	if _cache.has(unit_id_in):
		return _cache[unit_id_in]
	var compiled: Variant = compile_data(unit_id_in)
	_cache[unit_id_in] = compiled
	return compiled


static func compile_data(unit_id_in: String) -> Variant:
	if unit_id_in == "":
		return null
	var path := "%s/%s.json" % [ANIM_DIR, unit_id_in]
	if not GameAssets.exists(path):
		return null
	var parsed: Variant = GameAssets.json(path)
	if parsed.is_empty() or not is_valid_anim(unit_id_in, parsed):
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
			var compiled_track := compile_track(tracks_src[tname])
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


static func compile_track(kfs_raw: Variant) -> Dictionary:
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


static func evaluate(unit_id_in: String, state_name: String, t_ms: float) -> Dictionary:
	## 纯函数求值（不依赖节点）：返回该时刻全部部件的局部通道值 / 全局矩阵 / 相乘后的 alpha。
	var comp_v: Variant = compiled_for(unit_id_in)
	if comp_v == null:
		return {}
	var comp: Dictionary = comp_v
	var st: Dictionary = comp["states"].get(state_name, {})
	if st.is_empty():
		return {}
	return eval_compiled(comp, st, time_in_state(st, t_ms))


static func ease_value(ease_name: String, p: float) -> float:
	return UnitRigEval.ease_value(ease_name, p)


static func time_in_state(st: Dictionary, t_ms: float) -> float:
	return UnitRigEval.time_in_state(st, t_ms)


static func eval_compiled(comp: Dictionary, st: Dictionary, t: float) -> Dictionary:
	return UnitRigEval.eval_compiled(comp, st, t)


static func is_rest_local(loc: Dictionary, default_alpha: float) -> bool:
	return UnitRigEval.is_rest_local(loc, default_alpha)


static func resolve_part(
	name: String, comp: Dictionary, locals: Dictionary, resolved: Dictionary
) -> Array:
	return UnitRigEval.resolve_part(name, comp, locals, resolved)


static func local_xform(pivot: Vector2, loc: Dictionary) -> Transform2D:
	return UnitRigEval.local_xform(pivot, loc)


static func sample_track(
	track: Dictionary, t: float, pivot: Vector2, rest_alpha: float
) -> Dictionary:
	return UnitRigEval.sample_track(track, t, pivot, rest_alpha)


static func eval_float(keys: Array, t: float, rest: float) -> float:
	return UnitRigEval.eval_float(keys, t, rest)


static func eval_vec2(keys: Array, t: float, rest: Vector2) -> Vector2:
	return UnitRigEval.eval_vec2(keys, t, rest)
