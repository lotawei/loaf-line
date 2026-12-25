class_name UnitRigEval
extends RefCounted

## 分件签名动作关键帧求值纯函数块（从 view/unit_rig_anim.gd 迁出）：
## ease 曲线 / 状态内时间 / 轨道采样 / 部件局部与全局矩阵 / rest 判定。
## 全 static、入参只有数值/字符串/编译表/数组，不碰节点树、不反向引用宿主类避免 class_name 循环。
## 求值数学与拆分前逐字节一致（24 只×5 态×8 时刻 evaluate sha256 基线守护）。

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
const EPS := 0.000001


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


static func time_in_state(st: Dictionary, t_ms: float) -> float:
	var dur := maxf(float(st.get("duration", 0.0)), EPS)
	if bool(st.get("loop", false)):
		return fposmod(t_ms, dur)
	return clampf(t_ms, 0.0, dur)


static func eval_compiled(comp: Dictionary, st: Dictionary, t: float) -> Dictionary:
	var tracks: Dictionary = st["tracks"]
	var parts: Dictionary = comp["parts"]
	var locals := {}
	locals["root"] = sample_track(tracks.get("root", {}), t, comp["root_pivot"], 1.0)
	for name in parts.keys():
		var p: Dictionary = parts[name]
		locals[str(name)] = sample_track(
			tracks.get(str(name), {}), t, p["pivot"], float(p["default_alpha"])
		)
	var out_parts := {}
	var root_local: Dictionary = locals["root"]
	var root_xf := local_xform(comp["root_pivot"], root_local)
	var is_rest := is_rest_local(root_local, 1.0)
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
		resolve_part(str(name), comp, locals, resolved)
	for name in parts.keys():
		var res: Array = resolved[str(name)]
		var loc: Dictionary = locals[str(name)]
		if not is_rest_local(loc, float(parts[name]["default_alpha"])):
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


static func is_rest_local(loc: Dictionary, default_alpha: float) -> bool:
	var sc: Vector2 = loc["scale"]
	return (
		absf(float(loc["rot"])) <= 0.0001
		and absf(float(loc["dx"])) <= 0.0001
		and absf(float(loc["dy"])) <= 0.0001
		and absf(sc.x - 1.0) <= 0.0001
		and absf(sc.y - 1.0) <= 0.0001
		and absf(float(loc["alpha"]) - default_alpha) <= 0.0001
	)


static func resolve_part(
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
		parent_res = resolve_part(parent, comp, locals, resolved)
	var loc: Dictionary = locals[name]
	var local_xf := local_xform(p["pivot"], loc)
	var xf: Transform2D = parent_res[0] * local_xf
	var al := float(parent_res[1]) * float(loc["alpha"])
	resolved[name] = [xf, al]
	return resolved[name]


static func local_xform(pivot: Vector2, loc: Dictionary) -> Transform2D:
	var rot := deg_to_rad(float(loc["rot"]))
	var sc: Vector2 = loc["scale"]
	var rs := Transform2D(rot, sc, 0.0, pivot + Vector2(float(loc["dx"]), float(loc["dy"])))
	return rs * Transform2D(0.0, Vector2.ONE, 0.0, -pivot)


static func sample_track(
	track: Dictionary, t: float, pivot: Vector2, rest_alpha: float
) -> Dictionary:
	return {
		"pivot": pivot,
		"rot": eval_float(track.get("rot", []), t, 0.0),
		"dx": eval_float(track.get("dx", []), t, 0.0),
		"dy": eval_float(track.get("dy", []), t, 0.0),
		"scale": eval_vec2(track.get("scale", []), t, Vector2.ONE),
		"alpha": eval_float(track.get("alpha", []), t, rest_alpha),
	}


static func eval_float(keys: Array, t: float, rest: float) -> float:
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


static func eval_vec2(keys: Array, t: float, rest: Vector2) -> Vector2:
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
