class_name StarAuraTable
extends RefCounted

## 星级光环的纯静态表/规格块：读 `data/vfx/star_aura.json`、结构校验、规格归一化（径向贴图块已拆到
## StarAuraTextures，这里留同名薄委托与色标别名）。从 view/star_aura.gd 原样迁出（节点渲染 / 生命周期
## 留在 StarAura）；全部 static，不反向引用 StarAura（避免 class_name 循环）；StarAura 保留同名 static 薄委托。

const TABLE_PATH := "res://data/vfx/star_aura.json"
## 单卡亮度 / 粒子 / 半径的安全上限：数据写错也不许糊白、不许噪点、不许越界
const MAX_ALPHA := 0.4
const MIN_PULSE_SEC := 1.0
const MAX_PULSE_SEC := 4.0
const MAX_PARTICLES := 6
const MAX_RADIUS := 76.0
## 叠层上限：再多是白烧，也更容易叠出可见的同心轮廓
const MAX_SOFT_LAYERS := 8
## 旋转光环 / 偶发星花的安全上限：再多就成噪点，也不许可越出卡片
const MAX_HALO_LOBES := 6
const MAX_SPARKLES := 4
const MAX_SPARKLE_PX := 12.0
const HALO_ROTATE_MIN := 1.0
const HALO_ROTATE_MAX := 30.0
## 径向剖面色标真值在 StarAuraTextures（贴图块），这里只留别名供本文件的 soft_level / pool_level 读。
const SOFT_STOPS := StarAuraTextures.SOFT_STOPS
const SOFT_LEVELS := StarAuraTextures.SOFT_LEVELS
const PEAK_STEP := 0.5
## 脚下光池的叠层上限 / 最外层 alpha 上限：最外层只要 >0.04，外缘就是一圈看得见的硬边。
const MAX_GROUND_LAYERS := 8
const MAX_GROUND_OUTER_ALPHA := 0.04
const POOL_STOPS := StarAuraTextures.POOL_STOPS
const POOL_LEVELS := StarAuraTextures.POOL_LEVELS

static var _cache: Dictionary = {}
static var _cache_loaded := false


## 薄委托：贴图块真值在 StarAuraTextures（缓存/色标都在那边）。
static func soft_texture() -> GradientTexture2D:
	return StarAuraTextures.soft_texture()


static func soft_level(ratio: float) -> float:
	return StarAuraTextures.soft_level(ratio)


## 叠层后在某个半径处的整体 alpha：沿半径采样就能看出「有没有第二个亮峰」。
static func soft_alpha_at(glow: Dictionary, distance: float) -> float:
	var layers := soft_layers_of(glow)
	if layers.is_empty():
		return clampf(float(glow.get("alpha", 0.0)), 0.0, MAX_ALPHA)
	var total := 0.0
	for layer in layers:
		var radius := float(layer["radius"])
		if radius <= 0.0:
			continue
		total += float(layer["alpha"]) * soft_level(distance / radius)
	return total


## 叠层后的整体 alpha 峰值：测试用它守住「不许变暗、也不许糊白」。
static func soft_peak_alpha(glow: Dictionary) -> float:
	var layers := soft_layers_of(glow)
	if layers.is_empty():
		return clampf(float(glow.get("alpha", 0.0)), 0.0, MAX_ALPHA)
	var reach := 0.0
	for layer in layers:
		reach = maxf(reach, float(layer["radius"]))
	var peak := 0.0
	var distance := 0.0
	while distance <= reach:
		peak = maxf(peak, soft_alpha_at(glow, distance))
		distance += PEAK_STEP
	return peak


static func pool_texture() -> GradientTexture2D:
	return StarAuraTextures.pool_texture()


static func pool_level(ratio: float) -> float:
	return StarAuraTextures.pool_level(ratio)


static func ring_texture() -> GradientTexture2D:
	return StarAuraTextures.ring_texture()


static func dot_texture() -> GradientTexture2D:
	return StarAuraTextures.dot_texture()


static func _radial(stops: Gradient, pixels: int) -> GradientTexture2D:
	return StarAuraTextures._radial(stops, pixels)


## 读 data/vfx/star_aura.json；缺失 / 坏 JSON / 结构不合法 → 空表（= 全部素身，不崩）。
static func table() -> Dictionary:
	if _cache_loaded:
		return _cache
	_cache_loaded = true
	_cache = {}
	if not GameAssets.exists(TABLE_PATH):
		return _cache
	var parsed := GameAssets.json(TABLE_PATH)
	if parsed.is_empty():
		return _cache
	if not is_valid_table(parsed):
		push_warning("star_aura 表结构不合法，1★~3★ 一律素身")
		return _cache
	_cache = parsed
	return _cache


static func clear_cache() -> void:
	_cache = {}
	_cache_loaded = false
	GameAssets.clear_cache()


## 结构校验：三档都在；每档的 alpha / 周期 / 粒子数 / 半径都在安全区间。
static func is_valid_table(raw: Dictionary) -> bool:
	var tiers: Variant = raw.get("tiers", {})
	if typeof(tiers) != TYPE_DICTIONARY:
		return false
	var dict: Dictionary = tiers
	for key in ["1", "2", "3"]:
		if not dict.has(key):
			return false
		var entry: Variant = dict[key]
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		if not is_valid_tier(entry):
			return false
	return true


static func is_valid_tier(entry: Dictionary) -> bool:
	var glow: Dictionary = _dict_of(entry.get("glow", {}))
	if not glow.is_empty():
		if float(glow.get("alpha", 1.0)) > MAX_ALPHA:
			return false
		if float(glow.get("rim_alpha", 0.0)) > MAX_ALPHA:
			return false
		if float(glow.get("radius", 0.0)) > MAX_RADIUS:
			return false
		if not _pulse_ok(glow):
			return false
		if not _layers_ok(glow.get("soft_layers", [])):
			return false
	var motes: Dictionary = _dict_of(entry.get("motes", {}))
	if not motes.is_empty():
		if int(motes.get("count", 0)) > MAX_PARTICLES:
			return false
		if not _pulse_ok({"pulse_sec": motes.get("period_sec", 1.0)}):
			return false
	var ground: Dictionary = _dict_of(entry.get("ground_ring", {}))
	if not ground.is_empty():
		if float(ground.get("alpha", 0.0)) > MAX_ALPHA:
			return false
	var base_glow: Dictionary = _dict_of(entry.get("base_glow", {}))
	if not base_glow.is_empty():
		if float(base_glow.get("alpha", 0.0)) > MAX_ALPHA:
			return false
		if float(base_glow.get("radius_x", 0.0)) > MAX_RADIUS:
			return false
		if float(base_glow.get("radius_y", 0.0)) > MAX_RADIUS * 0.5:
			return false
		if not _pulse_ok({"pulse_sec": base_glow.get("pulse_sec", 1.0)}):
			return false
	var halo: Dictionary = _dict_of(entry.get("halo", {}))
	if not halo.is_empty():
		if float(halo.get("radius_x", 0.0)) > MAX_RADIUS:
			return false
		if float(halo.get("radius_y", 0.0)) > MAX_RADIUS:
			return false
		if int(halo.get("lobes", 0)) > MAX_HALO_LOBES:
			return false
		var rotate_sec := float(halo.get("rotate_sec", 1.0))
		if rotate_sec < HALO_ROTATE_MIN or rotate_sec > HALO_ROTATE_MAX:
			return false
		if float(halo.get("alpha", 0.0)) > 1.0 or float(halo.get("ring_alpha", 0.0)) > 1.0:
			return false
		if not _pulse_ok({"pulse_sec": halo.get("pulse_sec", 1.0)}):
			return false
	var sparkles: Dictionary = _dict_of(entry.get("sparkles", {}))
	if not sparkles.is_empty():
		if int(sparkles.get("count", 0)) > MAX_SPARKLES:
			return false
		if float(sparkles.get("size_px", 0.0)) > MAX_SPARKLE_PX:
			return false
		if not _pulse_ok({"pulse_sec": sparkles.get("period_sec", 1.0)}):
			return false
	return true


## 星级 → 这一档要画的参数；1★ / 未知星级 → 空字典（素身）。
static func spec_for(star_value: int) -> Dictionary:
	return spec_in(table(), star_value)


static func spec_in(tbl: Dictionary, star_value: int) -> Dictionary:
	var key := str(clampi(star_value, 1, 3))
	var tiers: Variant = tbl.get("tiers", {})
	if typeof(tiers) != TYPE_DICTIONARY:
		return {}
	var entry: Variant = (tiers as Dictionary).get(key, null)
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	var glow: Dictionary = _dict_of((entry as Dictionary).get("glow", {}))
	var motes: Dictionary = _dict_of((entry as Dictionary).get("motes", {}))
	var ground: Dictionary = _dict_of((entry as Dictionary).get("ground_ring", {}))
	var base_glow: Dictionary = _dict_of((entry as Dictionary).get("base_glow", {}))
	var halo: Dictionary = _dict_of((entry as Dictionary).get("halo", {}))
	var sparkles: Dictionary = _dict_of((entry as Dictionary).get("sparkles", {}))
	if (
		float(glow.get("alpha", 0.0)) <= 0.0
		and int(motes.get("count", 0)) <= 0
		and float(ground.get("alpha", 0.0)) <= 0.0
		and float(base_glow.get("alpha", 0.0)) <= 0.0
		and float(halo.get("alpha", 0.0)) <= 0.0
		and int(sparkles.get("count", 0)) <= 0
	):
		return {}
	return {
		"star": star_value,
		"glow": _normalize_glow(glow),
		"motes": _normalize_motes(motes),
		"ground": _normalize_ground(ground),
		"base_glow": _normalize_base_glow(base_glow),
		"halo": _normalize_halo(halo),
		"sparkles": _normalize_sparkles(sparkles),
	}


static func _dict_of(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return value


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


## 叠层后在「归一化椭圆半径」u 处的整体 alpha：u=0 是椭圆中心，u=1 是最外缘。
## 每层剖面都单调递减，所以这个和必然单调不回升——沿长轴逐像素采样就只有一次衰减。
static func ground_alpha_at(ground: Dictionary, u: float) -> float:
	var layers := ground_layers_of(ground)
	if layers.is_empty():
		return 0.0
	var total := 0.0
	for layer in layers:
		total += float(layer["alpha"]) * pool_level(u / float(layer["scale"]))
	return total


## 光池中心的整体 alpha：替换掉旧的椭圆描边后，这里不许比原来那圈线更暗。
static func ground_peak_alpha(ground: Dictionary) -> float:
	return ground_alpha_at(ground, 0.0)


static func _layers_ok(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return true
	var raw: Array = value
	if raw.size() > MAX_SOFT_LAYERS:
		return false
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			return false
		var layer: Dictionary = item
		if float(layer.get("radius", 0.0)) > MAX_RADIUS:
			return false
		if float(layer.get("alpha", 0.0)) > MAX_ALPHA:
			return false
	return true


static func _pulse_ok(entry: Dictionary) -> bool:
	var period := float(entry.get("pulse_sec", 1.0))
	return period >= MIN_PULSE_SEC and period <= MAX_PULSE_SEC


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
