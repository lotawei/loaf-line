class_name VfxRecipe
extends RefCounted

## 特效配方的数据层：`data/vfx/<id>.json` 决定层数、每层错拍/时长/混合模式/颜色/宽度，
## 以及命中冲击（顿帧、卡片回弹、屏震）。代码里不写死这些数——改观感只改 JSON。
## 全是静态函数：headless 单测直接调用，不构造节点、不依赖场景树。
## 校验与查询块原样迁到 `VfxRecipeQuery`、归一化块迁到 `VfxRecipeNorm`，这里只留编排与薄委托。

const DIR := "res://data/vfx"
const LAYER_LIFE_MIN_MS := VfxRecipeNorm.LAYER_LIFE_MIN_MS
const LAYER_LIFE_MAX_MS := VfxRecipeNorm.LAYER_LIFE_MAX_MS
const MAX_TOTAL_MS := 1200
const MAX_HITSTOP_MS := VfxRecipeNorm.MAX_HITSTOP_MS
const MAX_SHAKE_PX := VfxRecipeNorm.MAX_SHAKE_PX
## 受击反馈的边界：白闪超过 200ms 会盖住下一拍，抖动超过 9px 会冲出卡片热区，
## 歪斜超过 3.6° 会脱出格子像排版坏了，抖动超过 200ms 像卡住，
## 伤害数字晚于 60ms 就与 impact 脱钩成两个事件。
## （Phase 1.5 打击感：抖动 6→9px、歪斜 2.5→3.6°——旧值在 104px 立绘上几乎看不出来。）
const MAX_HITFLASH_MS := VfxRecipeNorm.MAX_HITFLASH_MS
const MAX_JITTER_PX := VfxRecipeNorm.MAX_JITTER_PX
const MAX_JITTER_DEG := VfxRecipeNorm.MAX_JITTER_DEG
const MAX_JITTER_MS := VfxRecipeNorm.MAX_JITTER_MS
const MAX_FLOAT_DELAY_MS := VfxRecipeNorm.MAX_FLOAT_DELAY_MS
## 命中圆心的上下偏移上限：够把光圈挪到脸下方，又不至于跑到卡片外
const MAX_IMPACT_OFFSET_Y := VfxRecipeNorm.MAX_IMPACT_OFFSET_Y
const BLEND_ADD := VfxRecipeNorm.BLEND_ADD
const BLEND_MIX := VfxRecipeQuery.BLEND_MIX
const BLENDS := VfxRecipeQuery.BLENDS
const EASES := VfxRecipeQuery.EASES
const KINDS := VfxRecipeQuery.KINDS
const RESIDUE_KINDS := VfxRecipeQuery.RESIDUE_KINDS
const DEFAULT_COLOR := VfxRecipeNorm.DEFAULT_COLOR
const DEFAULT_CORE_COLOR := VfxRecipeNorm.DEFAULT_CORE_COLOR
const SQUASH_MIN := VfxRecipeNorm.SQUASH_MIN
## 单层峰值 alpha 上限：加色层叠在浅色纸底上超过这个值就会把像素角色糊成白块。
## Phase 1.5 打击感：0.62→0.78——impact_burst 厚楔 .75 与 slash_arc 刀身 .78 正好落在上限内；
## 再高会把整只棋子糊白，再低在 104px 立绘上读不出「打到」。
const MAX_PEAK_ALPHA := 0.78
## 星芒射线数量 / 上浮颗粒数量的上限：再多就不是「一眼看清」而是噪点
const RAYS_MIN := VfxRecipeNorm.RAYS_MIN
const RAYS_MAX := VfxRecipeNorm.RAYS_MAX
const MOTES_MIN := VfxRecipeNorm.MOTES_MIN
const MOTES_MAX := VfxRecipeNorm.MOTES_MAX
## 半环的张开角度：小于 20° 看不出是护盾，360° 就是整圈
const SPAN_MIN_DEG := VfxRecipeNorm.SPAN_MIN_DEG
const SPAN_MAX_DEG := VfxRecipeNorm.SPAN_MAX_DEG
## 元素系新增字段的边界：瓣/舌数量、椭圆压扁比、眩晕圈数、横向漂移
const LOBES_MIN := VfxRecipeNorm.LOBES_MIN
const LOBES_MAX := VfxRecipeNorm.LOBES_MAX
const FLATTEN_MIN := VfxRecipeNorm.FLATTEN_MIN
const FLATTEN_MAX := VfxRecipeNorm.FLATTEN_MAX
const TURNS_MIN := VfxRecipeNorm.TURNS_MIN
const TURNS_MAX := VfxRecipeNorm.TURNS_MAX
const DRIFT_X_MAX := VfxRecipeNorm.DRIFT_X_MAX
## 加载缓存：空结果也记哨兵，缺配方不反复摸盘；改盘后测试可调 clear_cache()。
const MISSING_RECIPE := "__missing__"
static var _recipe_cache: Dictionary = {}


## 路径只管自己这一层：id 里出现目录分隔符就当作没有配方，别让数据去别处读文件。
static func path_for(vfx_id: String) -> String:
	var safe := _safe_id(vfx_id)
	if safe == "":
		return ""
	return "%s/%s.json" % [DIR, safe]


static func has_recipe(vfx_id: String) -> bool:
	var path := path_for(vfx_id)
	return path != "" and GameAssets.exists(path)


## 缺文件 / 坏 JSON / 结构不合法 → 空字典，调用方据此回退到老的硬编码画法。
static func load_recipe(vfx_id: String) -> Dictionary:
	if _recipe_cache.has(vfx_id):
		var cached: Variant = _recipe_cache[vfx_id]
		return {} if typeof(cached) == TYPE_STRING else cached
	var path := path_for(vfx_id)
	if path == "" or not GameAssets.exists(path):
		_recipe_cache[vfx_id] = MISSING_RECIPE
		return {}
	var raw := GameAssets.json(path)
	if raw.is_empty() or not is_valid_recipe(raw):
		_recipe_cache[vfx_id] = MISSING_RECIPE
		return {}
	var recipe := normalize(raw)
	_recipe_cache[vfx_id] = recipe
	return recipe


static func clear_cache() -> void:
	_recipe_cache.clear()
	GameAssets.clear_cache()


## 补齐缺省值并把越界数字夹回安全区间；下游拿到的每层字段都是齐的。
static func normalize(raw: Dictionary) -> Dictionary:
	var out := {
		"id": str(raw.get("id", "")),
		"family": str(raw.get("family", "")),
		"cast_windup_ms": _optional_ms(raw.get("cast_windup_ms", 0)),
		"layers": [],
		"impact": {},
		"tier_scale": {},
	}
	var last_end := 0
	for entry in raw.get("layers", []):
		var layer := _normalize_layer(entry)
		last_end = maxi(last_end, int(layer["start_ms"]) + int(layer["life_ms"]))
		out["layers"].append(layer)
	var total := clampi(maxi(int(raw.get("total_ms", 0)), last_end), 1, MAX_TOTAL_MS)
	out["total_ms"] = total
	var impact: Variant = raw.get("impact", {})
	if typeof(impact) == TYPE_DICTIONARY:
		out["impact"] = _normalize_impact(impact)
	out["tier_scale"] = _normalize_tier_scale(raw.get("tier_scale", {}))
	return out


## 受击反馈的单一负责人判定：配方声明了白闪或抖动，这条通道就整条归它，
## 旧路径（BattleFx 的命中染色 / 命中闪白）必须让位。全是数据判定，不看时间窗、不靠运气。
static func owns_hit_feedback(vfx_id: String) -> bool:
	var recipe := load_recipe(vfx_id)
	if recipe.is_empty():
		return false
	var impact: Dictionary = recipe.get("impact", {})
	return (
		float(impact.get("hitflash_ms", 0)) > 0.0
		or float(impact.get("jitter_px", 0.0)) > 0.0
		or float(impact.get("jitter_deg", 0.0)) > 0.0
	)


## 校验与查询块原样迁到 VfxRecipeQuery，这里留同名薄委托。
static func is_valid_recipe(raw: Dictionary) -> bool:
	return VfxRecipeQuery.is_valid_recipe(raw)


static func total_ms(recipe: Dictionary) -> int:
	return VfxRecipeQuery.total_ms(recipe)


static func impact_offset_y(recipe: Dictionary) -> float:
	return VfxRecipeQuery.impact_offset_y(recipe)


static func end_ms(layer: Dictionary) -> int:
	return VfxRecipeQuery.end_ms(layer)


static func is_residue_layer(layer: Dictionary) -> bool:
	return VfxRecipeQuery.is_residue_layer(layer)


static func residue_layers(recipe: Dictionary) -> Array:
	return VfxRecipeQuery.residue_layers(recipe)


static func residue_end_ms(recipe: Dictionary) -> int:
	return VfxRecipeQuery.residue_end_ms(recipe)


static func main_end_ms(recipe: Dictionary) -> int:
	return VfxRecipeQuery.main_end_ms(recipe)


static func residue_tail_ms(recipe: Dictionary) -> int:
	return VfxRecipeQuery.residue_tail_ms(recipe)


## 归一化块原样迁到 VfxRecipeNorm，这里留同名薄委托。
static func _normalize_tier_scale(value: Variant) -> Dictionary:
	return VfxRecipeNorm._normalize_tier_scale(value)


static func _tier_scale_key(raw: String) -> String:
	return VfxRecipeNorm._tier_scale_key(raw)


static func _optional_ms(value: Variant) -> int:
	return VfxRecipeNorm._optional_ms(value)


static func _normalize_layer(entry: Dictionary) -> Dictionary:
	return VfxRecipeNorm._normalize_layer(entry)


static func _normalize_impact(entry: Dictionary) -> Dictionary:
	return VfxRecipeNorm._normalize_impact(entry)


static func _color_of(value: Variant, fallback: Color) -> Color:
	return VfxRecipeNorm._color_of(value, fallback)


static func _offset_of(value: Variant) -> Vector2:
	return VfxRecipeNorm._offset_of(value)


static func _is_color(value: Variant) -> bool:
	return VfxRecipeNorm._is_color(value)


static func _safe_id(vfx_id: String) -> String:
	return VfxRecipeNorm._safe_id(vfx_id)
