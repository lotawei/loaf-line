class_name StarAuraTable
extends RefCounted

## 星级光环的表/规格入口：读 `data/vfx/star_aura.json` 并缓存，结构校验/规格归一化/叠层在 StarAuraSpec，
## 径向贴图与剖面系数在 StarAuraTextures（这里留同名薄委托与 const 别名）。全部 static，
## 不反向引用 StarAura（避免 class_name 循环）；StarAura 保留同名 static 薄委托。

const TABLE_PATH := "res://data/vfx/star_aura.json"
## 以下常量真值都在 view/star_aura_spec.gd；这里只留同名别名（测试与绘制层读法不变）
const MAX_ALPHA := StarAuraSpec.MAX_ALPHA
const MIN_PULSE_SEC := StarAuraSpec.MIN_PULSE_SEC
const MAX_PULSE_SEC := StarAuraSpec.MAX_PULSE_SEC
const MAX_PARTICLES := StarAuraSpec.MAX_PARTICLES
const MAX_RADIUS := StarAuraSpec.MAX_RADIUS
const MAX_SOFT_LAYERS := StarAuraSpec.MAX_SOFT_LAYERS
const MAX_HALO_LOBES := StarAuraSpec.MAX_HALO_LOBES
const MAX_SPARKLES := StarAuraSpec.MAX_SPARKLES
const MAX_SPARKLE_PX := StarAuraSpec.MAX_SPARKLE_PX
const HALO_ROTATE_MIN := StarAuraSpec.HALO_ROTATE_MIN
const HALO_ROTATE_MAX := StarAuraSpec.HALO_ROTATE_MAX
const SOFT_STOPS := StarAuraTextures.SOFT_STOPS
const SOFT_LEVELS := StarAuraTextures.SOFT_LEVELS
const PEAK_STEP := StarAuraSpec.PEAK_STEP
const MAX_GROUND_LAYERS := StarAuraSpec.MAX_GROUND_LAYERS
const MAX_GROUND_OUTER_ALPHA := StarAuraSpec.MAX_GROUND_OUTER_ALPHA
const POOL_STOPS := StarAuraTextures.POOL_STOPS
const POOL_LEVELS := StarAuraTextures.POOL_LEVELS

static var _cache: Dictionary = {}
static var _cache_loaded := false


## 薄委托：贴图块真值在 StarAuraTextures（缓存/色标都在那边）。
static func soft_texture() -> GradientTexture2D:
	return StarAuraTextures.soft_texture()


static func soft_level(ratio: float) -> float:
	return StarAuraTextures.soft_level(ratio)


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


## 星级 → 这一档要画的参数；1★ / 未知星级 → 空字典（素身）。
static func spec_for(star_value: int) -> Dictionary:
	return spec_in(table(), star_value)


## 以下为 StarAuraSpec 同名薄委托（规格校验 / 归一化 / 叠层与剖面）。
static func is_valid_table(raw: Dictionary) -> bool:
	return StarAuraSpec.is_valid_table(raw)


static func is_valid_tier(entry: Dictionary) -> bool:
	return StarAuraSpec.is_valid_tier(entry)


static func spec_in(tbl: Dictionary, star_value: int) -> Dictionary:
	return StarAuraSpec.spec_in(tbl, star_value)


static func _dict_of(value: Variant) -> Dictionary:
	return StarAuraSpec._dict_of(value)


static func soft_layers_of(glow: Dictionary) -> Array:
	return StarAuraSpec.soft_layers_of(glow)


static func ground_layers_of(ground: Dictionary) -> Array:
	return StarAuraSpec.ground_layers_of(ground)


static func ground_alpha_at(ground: Dictionary, u: float) -> float:
	return StarAuraSpec.ground_alpha_at(ground, u)


static func ground_peak_alpha(ground: Dictionary) -> float:
	return StarAuraSpec.ground_peak_alpha(ground)


static func soft_alpha_at(glow: Dictionary, distance: float) -> float:
	return StarAuraSpec.soft_alpha_at(glow, distance)


static func soft_peak_alpha(glow: Dictionary) -> float:
	return StarAuraSpec.soft_peak_alpha(glow)


static func _layers_ok(value: Variant) -> bool:
	return StarAuraSpec._layers_ok(value)


static func _pulse_ok(entry: Dictionary) -> bool:
	return StarAuraSpec._pulse_ok(entry)


static func _normalize_glow(glow: Dictionary) -> Dictionary:
	return StarAuraSpec._normalize_glow(glow)


static func _normalize_motes(motes: Dictionary) -> Dictionary:
	return StarAuraSpec._normalize_motes(motes)


static func _normalize_ground(ground: Dictionary) -> Dictionary:
	return StarAuraSpec._normalize_ground(ground)


static func _normalize_base_glow(glow: Dictionary) -> Dictionary:
	return StarAuraSpec._normalize_base_glow(glow)


static func _normalize_halo(halo: Dictionary) -> Dictionary:
	return StarAuraSpec._normalize_halo(halo)


static func _normalize_sparkles(sparkles: Dictionary) -> Dictionary:
	return StarAuraSpec._normalize_sparkles(sparkles)


static func _color_of(value: Variant) -> Color:
	return StarAuraSpec._color_of(value)
