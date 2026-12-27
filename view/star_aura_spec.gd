class_name StarAuraSpec
extends RefCounted

## 星级光环表的纯静态规格块：结构校验、规格归一化、柔光/光池叠层与剖面。
## 从 view/star_aura_table.gd 原样迁出（读表/缓存留在 StarAuraTable，径向贴图与剖面系数在 StarAuraTextures）；
## 全部 static 纯函数、入参只有字典/数值、不碰节点树、不反向引用 StarAuraTable（避免 class_name 循环）；
## 归一化与叠层（上限常量真值 + _normalize_* / soft_layers_of / ground_layers_of）在 StarAuraNorm，
## 这里保留 is_valid_table/is_valid_tier/spec_in/*_alpha_at 与同名 static 薄委托和 const 别名，调用路径不变。

## 以下安全上限真值在 view/star_aura_norm.gd（归一化/叠层块）；这里留同名别名（校验/峰值/绘制层读法不变）
const MAX_ALPHA := StarAuraNorm.MAX_ALPHA
const MIN_PULSE_SEC := StarAuraNorm.MIN_PULSE_SEC
const MAX_PULSE_SEC := StarAuraNorm.MAX_PULSE_SEC
const MAX_PARTICLES := StarAuraNorm.MAX_PARTICLES
const MAX_RADIUS := StarAuraNorm.MAX_RADIUS
const MAX_SOFT_LAYERS := StarAuraNorm.MAX_SOFT_LAYERS
const MAX_HALO_LOBES := StarAuraNorm.MAX_HALO_LOBES
const MAX_SPARKLES := StarAuraNorm.MAX_SPARKLES
const MAX_SPARKLE_PX := StarAuraNorm.MAX_SPARKLE_PX
const HALO_ROTATE_MIN := StarAuraNorm.HALO_ROTATE_MIN
const HALO_ROTATE_MAX := StarAuraNorm.HALO_ROTATE_MAX
## 径向剖面色标真值在 StarAuraTextures（贴图块），这里只留别名供 soft_alpha_at / ground_alpha_at 读。
const SOFT_STOPS := StarAuraTextures.SOFT_STOPS
const SOFT_LEVELS := StarAuraTextures.SOFT_LEVELS
const PEAK_STEP := 0.5
const MAX_GROUND_LAYERS := StarAuraNorm.MAX_GROUND_LAYERS
const MAX_GROUND_OUTER_ALPHA := StarAuraNorm.MAX_GROUND_OUTER_ALPHA
const POOL_STOPS := StarAuraTextures.POOL_STOPS
const POOL_LEVELS := StarAuraTextures.POOL_LEVELS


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
		total += float(layer["alpha"]) * StarAuraTextures.soft_level(distance / radius)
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


## 叠层后在「归一化椭圆半径」u 处的整体 alpha：u=0 是椭圆中心，u=1 是最外缘。
## 每层剖面都单调递减，所以这个和必然单调不回升——沿长轴逐像素采样就只有一次衰减。
static func ground_alpha_at(ground: Dictionary, u: float) -> float:
	var layers := ground_layers_of(ground)
	if layers.is_empty():
		return 0.0
	var total := 0.0
	for layer in layers:
		total += float(layer["alpha"]) * StarAuraTextures.pool_level(u / float(layer["scale"]))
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


## 以下为 StarAuraNorm 同名薄委托（叠层与归一化实现真值在 view/star_aura_norm.gd）。
static func soft_layers_of(glow: Dictionary) -> Array:
	return StarAuraNorm.soft_layers_of(glow)


static func ground_layers_of(ground: Dictionary) -> Array:
	return StarAuraNorm.ground_layers_of(ground)


static func _normalize_glow(glow: Dictionary) -> Dictionary:
	return StarAuraNorm._normalize_glow(glow)


static func _normalize_motes(motes: Dictionary) -> Dictionary:
	return StarAuraNorm._normalize_motes(motes)


static func _normalize_ground(ground: Dictionary) -> Dictionary:
	return StarAuraNorm._normalize_ground(ground)


static func _normalize_base_glow(glow: Dictionary) -> Dictionary:
	return StarAuraNorm._normalize_base_glow(glow)


static func _normalize_halo(halo: Dictionary) -> Dictionary:
	return StarAuraNorm._normalize_halo(halo)


static func _normalize_sparkles(sparkles: Dictionary) -> Dictionary:
	return StarAuraNorm._normalize_sparkles(sparkles)


static func _color_of(value: Variant) -> Color:
	return StarAuraNorm._color_of(value)
