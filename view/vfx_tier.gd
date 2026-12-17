class_name VfxTier
extends RefCounted

## 技能强度档：`data/vfx/tiers.json` 决定每个星级把同一套配方乘多强。
## 配方本体一个数都不改（`data/vfx/<id>.json` 仍是「2★ 长什么样」的唯一事实），
## 播放在 VfxEffect.setup 里按当前星级套一次乘区：射线/颗粒数、尺寸、时长、额外冲击层。
## 表缺失、字段坏掉或星级未知一律回退 tier2（所有乘区 1.0 = 配方原样），绝不崩。
## 全是静态函数：headless 单测直接调用，不构造节点、不依赖场景树。

const TABLE_PATH := "res://data/vfx/tiers.json"
const DEFAULT_TIER := "tier2"
const TIER_KEYS: PackedStringArray = ["tier1", "tier2", "tier3"]
const MAX_STAR := 3
## 乘区上下限：再小就看不出特效，再大就会盖住邻格、拖过下一拍
const COUNT_MIN := 0.25
const COUNT_MAX := 3.0
const SIZE_MIN := 0.4
const SIZE_MAX := 2.0
const DURATION_MIN := 0.5
const DURATION_MAX := 1.6
const ALPHA_MIN := 0.5
const ALPHA_MAX := 1.2
const EXTRA_LAYERS_MAX := 2
const EXTRA_DELAY_MAX_MS := 200
const EXTRA_LIFE_MIN := 1.0
const EXTRA_LIFE_MAX := 1.5

## 读表失败时不再每次重读：空表也算结果，缺表就是不生效
static var _cache: Dictionary = {}
static var _cache_loaded := false


## 星级 → 档位名。0 或负数表示「不知道星级」（老调用点 / 测试），按 2★ 现状演。
static func tier_key(star: int) -> String:
	if star <= 0:
		return DEFAULT_TIER
	return TIER_KEYS[clampi(star, 1, MAX_STAR) - 1]


## 读 data/vfx/tiers.json；文件缺失 / 坏 JSON / 结构不合法 → 空字典。
static func table() -> Dictionary:
	if _cache_loaded:
		return _cache
	_cache_loaded = true
	_cache = {}
	if not FileAccess.file_exists(TABLE_PATH):
		return _cache
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	if text.strip_edges() == "":
		return _cache
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _cache
	var raw: Dictionary = parsed
	if not is_valid_table(raw):
		push_warning("vfx tiers 表结构不合法，回退 %s" % DEFAULT_TIER)
		return _cache
	_cache = raw
	return _cache


## 测试用：丢掉缓存，让下一次 table() 重新读盘。
static func clear_cache() -> void:
	_cache = {}
	_cache_loaded = false


## 结构校验：三档都在、乘区齐全且落在安全区间。
static func is_valid_table(raw: Dictionary) -> bool:
	var tiers: Variant = raw.get("tiers", {})
	if typeof(tiers) != TYPE_DICTIONARY:
		return false
	var dict: Dictionary = tiers
	for key in TIER_KEYS:
		var entry: Variant = dict.get(key, null)
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		if not is_valid_spec(entry):
			return false
	return true


static func is_valid_spec(entry: Dictionary) -> bool:
	var count := float(entry.get("count_mult", -1.0))
	var size := float(entry.get("size_mult", -1.0))
	var duration := float(entry.get("duration_mult", -1.0))
	if count < COUNT_MIN or count > COUNT_MAX:
		return false
	if size < SIZE_MIN or size > SIZE_MAX:
		return false
	if duration < DURATION_MIN or duration > DURATION_MAX:
		return false
	return true


## 星级 → 整档乘区（缺表也返回一份：全 1.0，等于 2★ 现状）。
static func spec_for(star: int) -> Dictionary:
	return spec_in(table(), star)


## 显式给表用（单测 / 缺表回退都走这里，不摸磁盘）。
## recipe_tier_scale 非空时按档位覆盖/补充表里的乘区字段（配方级轻量增强）。
static func spec_in(tbl: Dictionary, star: int, recipe_tier_scale: Dictionary = {}) -> Dictionary:
	var key := tier_key(star)
	var merged := {}
	var tiers: Variant = tbl.get("tiers", {})
	if typeof(tiers) == TYPE_DICTIONARY:
		var entry: Variant = (tiers as Dictionary).get(key, null)
		if typeof(entry) == TYPE_DICTIONARY and is_valid_spec(entry):
			merged = (entry as Dictionary).duplicate(true)
	if typeof(recipe_tier_scale) == TYPE_DICTIONARY:
		var override: Variant = (recipe_tier_scale as Dictionary).get(key, null)
		if typeof(override) == TYPE_DICTIONARY:
			for field in (override as Dictionary).keys():
				merged[field] = (override as Dictionary)[field]
	return _normalize_spec(key, merged)


## 把配方按星级乘一遍：层数不变（tier3 追加额外冲击层），返回新字典，原配方不动。
static func scaled_recipe(recipe: Dictionary, star: int) -> Dictionary:
	return scaled_recipe_in(recipe, star, table())


static func scaled_recipe_in(recipe: Dictionary, star: int, tbl: Dictionary) -> Dictionary:
	if recipe.is_empty():
		return recipe
	var recipe_scale: Variant = recipe.get("tier_scale", {})
	var spec := spec_in(tbl, star, recipe_scale if typeof(recipe_scale) == TYPE_DICTIONARY else {})
	var count := float(spec["count_mult"])
	var size := float(spec["size_mult"])
	var duration := float(spec["duration_mult"])
	var alpha := float(spec["alpha_mult"])
	var out := recipe.duplicate(true)
	var layers: Array = []
	for entry in recipe.get("layers", []):
		layers.append(_scale_layer(entry, count, size, duration, alpha))
	layers.append_array(_extra_layers(recipe.get("layers", []), spec, duration, alpha))
	out["layers"] = layers
	var last_end := 0
	for layer in layers:
		last_end = maxi(last_end, VfxRecipe.end_ms(layer))
	var total := int(round(float(recipe.get("total_ms", 0)) * duration))
	out["total_ms"] = clampi(maxi(total, last_end), 1, VfxRecipe.MAX_TOTAL_MS)
	out["impact"] = _scale_impact(recipe.get("impact", {}), size)
	out["tier"] = str(spec["tier"])
	return out


## 层内每个字段乘谁写在一处：尺寸只乘「看得见的体量」，0~1 的比例量（弧长、内径比）不乘。
static func _scale_layer(
	entry: Dictionary, count: float, size: float, duration: float, alpha: float
) -> Dictionary:
	var layer := entry.duplicate(true)
	layer["start_ms"] = clampi(
		int(round(float(entry.get("start_ms", 0)) * duration)), 0, VfxRecipe.MAX_TOTAL_MS
	)
	layer["life_ms"] = clampi(
		int(round(float(entry.get("life_ms", 120)) * duration)),
		VfxRecipe.LAYER_LIFE_MIN_MS,
		VfxRecipe.LAYER_LIFE_MAX_MS
	)
	for key in ["radius_from", "radius_to", "width_from", "width_to", "rise_px", "spread_px"]:
		layer[key] = maxf(float(entry.get(key, 0.0)) * size, 0.0)
	if entry.has("drift_x"):
		layer["drift_x"] = clampf(
			float(entry.get("drift_x", 0.0)) * size, -VfxRecipe.DRIFT_X_MAX, VfxRecipe.DRIFT_X_MAX
		)
	for key in ["alpha_from", "alpha_to"]:
		layer[key] = clampf(float(entry.get(key, 0.0)) * alpha, 0.0, VfxRecipe.MAX_PEAK_ALPHA)
	for key in ["glow_alpha", "core_alpha", "ring_alpha"]:
		layer[key] = clampf(float(entry.get(key, 0.0)) * alpha, 0.0, 1.0)
	layer["rays"] = clampi(
		int(round(float(entry.get("rays", 12)) * count)), VfxRecipe.RAYS_MIN, VfxRecipe.RAYS_MAX
	)
	layer["motes"] = clampi(
		int(round(float(entry.get("motes", 6)) * count)), VfxRecipe.MOTES_MIN, VfxRecipe.MOTES_MAX
	)
	if entry.has("lobes"):
		layer["lobes"] = clampi(
			int(round(float(entry.get("lobes", 3)) * count)),
			VfxRecipe.LOBES_MIN,
			VfxRecipe.LOBES_MAX
		)
	var offset: Variant = entry.get("offset", Vector2.ZERO)
	if offset is Vector2:
		layer["offset"] = (offset as Vector2) * size
	return layer


## 3★ 的「额外一层冲击」：复制原配方峰值最高的一层，晚 extra_delay_ms 起、再拉长一点。
static func _extra_layers(layers: Array, spec: Dictionary, duration: float, alpha: float) -> Array:
	var out: Array = []
	var extra := clampi(int(spec.get("extra_layers", 0)), 0, EXTRA_LAYERS_MAX)
	if extra <= 0 or layers.is_empty():
		return out
	var source := _brightest(layers)
	if source.is_empty():
		return out
	var delay := int(round(float(spec.get("extra_delay_ms", 0)) * duration))
	var life_mult := float(spec.get("extra_life_mult", 1.0))
	for i in extra:
		var copy := source.duplicate(true)
		copy["start_ms"] = int(source.get("start_ms", 0)) + delay * (i + 1)
		copy["life_ms"] = clampi(
			int(round(float(source.get("life_ms", 120)) * life_mult)),
			VfxRecipe.LAYER_LIFE_MIN_MS,
			VfxRecipe.LAYER_LIFE_MAX_MS
		)
		## 追加层只当余韵：峰值压到原层的六成，重叠处才不糊白
		copy["alpha_from"] = clampf(
			float(source.get("alpha_from", 0.0)) * alpha * 0.6, 0.0, VfxRecipe.MAX_PEAK_ALPHA
		)
		out.append(copy)
	return out


static func _brightest(layers: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_alpha := -1.0
	for entry in layers:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var candidate: Dictionary = entry
		var peak := maxf(
			float(candidate.get("alpha_from", 0.0)),
			float(candidate.get("alpha_from", 0.0)) * float(candidate.get("ring_alpha", 0.0))
		)
		if peak > best_alpha:
			best_alpha = peak
			best = candidate
	return best


static func _scale_impact(impact: Dictionary, size: float) -> Dictionary:
	if impact.is_empty():
		return impact
	var out := impact.duplicate(true)
	out["offset_y"] = clampf(
		float(impact.get("offset_y", 0.0)) * size,
		-VfxRecipe.MAX_IMPACT_OFFSET_Y,
		VfxRecipe.MAX_IMPACT_OFFSET_Y
	)
	out["shake_px"] = clampf(float(impact.get("shake_px", 0.0)) * size, 0.0, VfxRecipe.MAX_SHAKE_PX)
	return out


## 表里缺字段时的兜底：全 1.0，等于「按 2★ 现状演」，不是 0 倍。
static func _normalize_spec(key: String, entry: Dictionary) -> Dictionary:
	return {
		"tier": key,
		"count_mult": clampf(float(entry.get("count_mult", 1.0)), COUNT_MIN, COUNT_MAX),
		"size_mult": clampf(float(entry.get("size_mult", 1.0)), SIZE_MIN, SIZE_MAX),
		"duration_mult": clampf(float(entry.get("duration_mult", 1.0)), DURATION_MIN, DURATION_MAX),
		"alpha_mult": clampf(float(entry.get("alpha_mult", 1.0)), ALPHA_MIN, ALPHA_MAX),
		"extra_layers": clampi(int(entry.get("extra_layers", 0)), 0, EXTRA_LAYERS_MAX),
		"extra_delay_ms": clampi(int(entry.get("extra_delay_ms", 0)), 0, EXTRA_DELAY_MAX_MS),
		"extra_life_mult":
		clampf(float(entry.get("extra_life_mult", 1.0)), EXTRA_LIFE_MIN, EXTRA_LIFE_MAX),
	}
