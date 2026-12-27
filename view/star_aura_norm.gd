class_name StarAuraNorm
extends RefCounted

## 星级光环表的归一化纯静态块：安全上限常量真值、柔光/光池叠层与规格归一化（自 view/star_aura_spec.gd 原样迁出，全 static 纯函数、入参只有字典/数值/数组、不碰节点树、不反向引用宿主）。

const MAX_ALPHA := 0.4
const MIN_PULSE_SEC := 1.0
const MAX_PULSE_SEC := 4.0
const MAX_PARTICLES := 6
const MAX_RADIUS := 76.0
const MAX_SOFT_LAYERS := 8
const MAX_HALO_LOBES := 6
const MAX_SPARKLES := 4
const MAX_SPARKLE_PX := 12.0
const HALO_ROTATE_MIN := 1.0
const HALO_ROTATE_MAX := 30.0
const MAX_GROUND_LAYERS := 8
const MAX_GROUND_OUTER_ALPHA := 0.04


## 3★ 的柔光叠层：[{radius, alpha}, ...]，由内到外。坏字段逐条丢掉，不整体报废。
static func soft_layers_of(glow: Dictionary) -> Array:
	var out: Array = []
	var raw: Variant = glow.get("soft_layers", [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var layer: Dictionary = item
		var radius := clampf(float(layer.get("radius", 0.0)), 0.0, MAX_RADIUS)
		var layer_alpha := clampf(float(layer.get("alpha", 0.0)), 0.0, MAX_ALPHA)
		if radius <= 0.5 or layer_alpha <= 0.0:
			continue
		if out.size() >= MAX_SOFT_LAYERS:
			break
		out.append({"radius": radius, "alpha": layer_alpha})
	return out


## 脚下光池的叠层：[{scale, alpha}, ...]，由内到外。
## 坏字段逐条丢掉、不整体报废；最外层 alpha 强行压到 ≤0.04，数据写错也画不出一圈硬边。
static func ground_layers_of(ground: Dictionary) -> Array:
	var out: Array = []
	var raw: Variant = ground.get("layers", [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var layer: Dictionary = item
		var scale := clampf(float(layer.get("scale", 0.0)), 0.0, 1.0)
		var layer_alpha := clampf(float(layer.get("alpha", 0.0)), 0.0, MAX_ALPHA)
		if scale <= 0.01 or layer_alpha <= 0.0:
			continue
		if out.size() >= MAX_GROUND_LAYERS:
			break
		out.append({"scale": scale, "alpha": layer_alpha})
	if not out.is_empty():
		var last: Dictionary = out[out.size() - 1]
		last["alpha"] = minf(float(last["alpha"]), MAX_GROUND_OUTER_ALPHA)
	return out


static func _normalize_glow(glow: Dictionary) -> Dictionary:
	return {
		"color": _color_of(glow.get("color", "#FFE1A8")),
		"alpha": clampf(float(glow.get("alpha", 0.0)), 0.0, MAX_ALPHA),
		"radius": clampf(float(glow.get("radius", 0.0)), 0.0, MAX_RADIUS),
		"pulse_sec": clampf(float(glow.get("pulse_sec", 2.4)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"pulse_depth": clampf(float(glow.get("pulse_depth", 0.3)), 0.0, 0.9),
		"rim_alpha": clampf(float(glow.get("rim_alpha", 0.0)), 0.0, MAX_ALPHA),
		"rim_width": clampf(float(glow.get("rim_width", 2.0)), 0.0, 6.0),
		"soft_layers": soft_layers_of(glow),
	}


static func _normalize_motes(motes: Dictionary) -> Dictionary:
	return {
		"count": clampi(int(motes.get("count", 0)), 0, MAX_PARTICLES),
		"color": _color_of(motes.get("color", "#FFF4DA")),
		"core_color": _color_of(motes.get("core_color", "#FFFFFF")),
		"radius": clampf(float(motes.get("radius", 2.4)), 0.5, 6.0),
		"rise_px": clampf(float(motes.get("rise_px", 30.0)), 0.0, 90.0),
		"side_px": clampf(float(motes.get("side_px", 50.0)), 0.0, MAX_RADIUS),
		"spread_px": clampf(float(motes.get("spread_px", 6.0)), 0.0, 20.0),
		"period_sec": clampf(float(motes.get("period_sec", 2.4)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"stagger": clampf(float(motes.get("stagger", 0.5)), 0.0, 0.95),
		"alpha": clampf(float(motes.get("alpha", 0.0)), 0.0, 1.0),
	}


static func _normalize_ground(ground: Dictionary) -> Dictionary:
	return {
		"color": _color_of(ground.get("color", "#FFD489")),
		"alpha": clampf(float(ground.get("alpha", 0.0)), 0.0, MAX_ALPHA),
		"radius_x": clampf(float(ground.get("radius_x", 0.0)), 0.0, MAX_RADIUS),
		"radius_y": clampf(float(ground.get("radius_y", 0.0)), 0.0, MAX_RADIUS * 0.5),
		"offset_y": clampf(float(ground.get("offset_y", 0.0)), -MAX_RADIUS, MAX_RADIUS),
		"layers": ground_layers_of(ground),
	}


static func _normalize_base_glow(glow: Dictionary) -> Dictionary:
	return {
		"color": _color_of(glow.get("color", "#FFE3A6")),
		"alpha": clampf(float(glow.get("alpha", 0.0)), 0.0, MAX_ALPHA),
		"radius_x": clampf(float(glow.get("radius_x", 0.0)), 0.0, MAX_RADIUS),
		"radius_y": clampf(float(glow.get("radius_y", 0.0)), 0.0, MAX_RADIUS * 0.5),
		"offset_y": clampf(float(glow.get("offset_y", 0.0)), -MAX_RADIUS, MAX_RADIUS),
		"pulse_sec": clampf(float(glow.get("pulse_sec", 2.4)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"pulse_depth": clampf(float(glow.get("pulse_depth", 0.4)), 0.0, 0.9),
	}


static func _normalize_halo(halo: Dictionary) -> Dictionary:
	return {
		"color": _color_of(halo.get("color", "#FFDD7A")),
		"core_color": _color_of(halo.get("core_color", "#FFF8D8")),
		"alpha": clampf(float(halo.get("alpha", 0.0)), 0.0, 1.0),
		"ring_alpha": clampf(float(halo.get("ring_alpha", 0.0)), 0.0, 1.0),
		"radius_x": clampf(float(halo.get("radius_x", 0.0)), 0.0, MAX_RADIUS),
		"radius_y": clampf(float(halo.get("radius_y", 0.0)), 0.0, MAX_RADIUS),
		"offset_y": clampf(float(halo.get("offset_y", 0.0)), -MAX_RADIUS, MAX_RADIUS),
		"rotate_sec": clampf(float(halo.get("rotate_sec", 9.0)), HALO_ROTATE_MIN, HALO_ROTATE_MAX),
		"direction": -1.0 if float(halo.get("direction", 1.0)) < 0.0 else 1.0,
		"lobes": clampi(int(halo.get("lobes", 0)), 0, MAX_HALO_LOBES),
		"lobe_size": clampf(float(halo.get("lobe_size", 16.0)), 4.0, 40.0),
		"lobe_alpha": clampf(float(halo.get("lobe_alpha", 0.0)), 0.0, 1.0),
		"pulse_sec": clampf(float(halo.get("pulse_sec", 2.0)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"pulse_depth": clampf(float(halo.get("pulse_depth", 0.2)), 0.0, 0.9),
	}


static func _normalize_sparkles(sparkles: Dictionary) -> Dictionary:
	return {
		"count": clampi(int(sparkles.get("count", 0)), 0, MAX_SPARKLES),
		"color": _color_of(sparkles.get("color", "#FFE9A8")),
		"core_color": _color_of(sparkles.get("core_color", "#FFFFFF")),
		"size_px": clampf(float(sparkles.get("size_px", 6.0)), 1.0, MAX_SPARKLE_PX),
		"alpha": clampf(float(sparkles.get("alpha", 0.0)), 0.0, 1.0),
		"period_sec": clampf(float(sparkles.get("period_sec", 3.2)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"duty": clampf(float(sparkles.get("duty", 0.3)), 0.05, 1.0),
		"stagger": clampf(float(sparkles.get("stagger", 0.5)), 0.0, 0.95),
		"side_px": clampf(float(sparkles.get("side_px", 36.0)), 0.0, MAX_RADIUS),
		"rise_px": clampf(float(sparkles.get("rise_px", 22.0)), 0.0, 60.0),
		"offset_y": clampf(float(sparkles.get("offset_y", 0.0)), -MAX_RADIUS, MAX_RADIUS),
		"drift_px": clampf(float(sparkles.get("drift_px", 4.0)), 0.0, 12.0),
	}


static func _color_of(value: Variant) -> Color:
	if value is Color:
		return value
	var text := str(value).strip_edges()
	if text == "" or not Color.html_is_valid(text):
		return Color.WHITE
	return Color.from_string(text, Color.WHITE)
