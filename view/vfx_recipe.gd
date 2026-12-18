class_name VfxRecipe
extends RefCounted

## 特效配方的数据层：`data/vfx/<id>.json` 决定层数、每层错拍/时长/混合模式/颜色/宽度，
## 以及命中冲击（顿帧、卡片回弹、屏震）。代码里不写死这些数——改观感只改 JSON。
## 全是静态函数：headless 单测直接调用，不构造节点、不依赖场景树。

const DIR := "res://data/vfx"
const LAYER_LIFE_MIN_MS := 20
const LAYER_LIFE_MAX_MS := 800
const MAX_TOTAL_MS := 1200
const MAX_HITSTOP_MS := 80
const MAX_SHAKE_PX := 24.0
## 受击反馈的边界：白闪超过 200ms 会盖住下一拍，抖动超过 9px 会冲出卡片热区，
## 歪斜超过 3.6° 会脱出格子像排版坏了，抖动超过 200ms 像卡住，
## 伤害数字晚于 60ms 就与 impact 脱钩成两个事件。
## （Phase 1.5 打击感：抖动 6→9px、歪斜 2.5→3.6°——旧值在 104px 立绘上几乎看不出来。）
const MAX_HITFLASH_MS := 200
const MAX_JITTER_PX := 9.0
const MAX_JITTER_DEG := 3.6
const MAX_JITTER_MS := 200
const MAX_FLOAT_DELAY_MS := 60
## 命中圆心的上下偏移上限：够把光圈挪到脸下方，又不至于跑到卡片外
const MAX_IMPACT_OFFSET_Y := 48.0
const BLEND_ADD := "add"
const BLEND_MIX := "mix"
const BLENDS := [BLEND_ADD, BLEND_MIX]
const EASES := ["linear", "out_quad", "out_cubic", "in_out_quad"]
## 层的画法：刀身 / 命中闪光 / 残留 / 星芒射线 / 上浮颗粒 / 弧段（护盾半环）
## + 软光池 / 连线 / 诅咒标记
## + 语义图元：音符 / 云团 / 水滴 / 十字 / 折线 / 穹顶 / 厚楔（战斗大类可辨）
## + 元素系：火舌 / 火星 / 冰晶 / 霜环 / 水波 / 水花 / 烟团 / 毒雾 / 气泡 / 眩晕 / 薄雾
const KINDS := [
	"blade",
	"flash",
	"residue",
	"burst",
	"mote",
	"ring",
	"pool",
	"link",
	"mark",
	"note",
	"cloud",
	"droplet",
	"plus",
	"bolt",
	"dome",
	"wedge",
	"flame",
	"ember",
	"shard",
	"frost_ring",
	"ripple",
	"splash",
	"smoke",
	"miasma",
	"bubble",
	"dizzy",
	"mist",
]
## 余韵层：主击层落定后仍留在命中点 / 地面上的形态（水波 / 水洼 / 残烟 / 毒池 / 星圈 /
## 霜环 / 余烬 / 标记 / 残影）。每个技能至少一层，且结束时间要晚于主击层（见 skill-cast Phase 2）。
const RESIDUE_KINDS := [
	"pool",
	"ripple",
	"smoke",
	"mist",
	"bubble",
	"dizzy",
	"ring",
	"frost_ring",
	"mark",
	"ember",
	"residue",
]
const DEFAULT_COLOR := "#FFF3DC"
const DEFAULT_CORE_COLOR := "#FFFFFF"
const SQUASH_MIN := 0.7
## 单层峰值 alpha 上限：加色层叠在浅色纸底上超过这个值就会把像素角色糊成白块。
## Phase 1.5 打击感：0.62→0.78——impact_burst 厚楔 .75 与 slash_arc 刀身 .78 正好落在上限内；
## 再高会把整只棋子糊白，再低在 104px 立绘上读不出「打到」。
const MAX_PEAK_ALPHA := 0.78
## 星芒射线数量 / 上浮颗粒数量的上限：再多就不是「一眼看清」而是噪点
const RAYS_MIN := 3
const RAYS_MAX := 24
const MOTES_MIN := 1
const MOTES_MAX := 16
## 半环的张开角度：小于 20° 看不出是护盾，360° 就是整圈
const SPAN_MIN_DEG := 20.0
const SPAN_MAX_DEG := 360.0
## 元素系新增字段的边界：瓣/舌数量、椭圆压扁比、眩晕圈数、横向漂移
const LOBES_MIN := 1
const LOBES_MAX := 8
const FLATTEN_MIN := 0.15
const FLATTEN_MAX := 1.0
const TURNS_MIN := 0.25
const TURNS_MAX := 4.0
const DRIFT_X_MAX := 160.0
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
	return path != "" and FileAccess.file_exists(path)


## 缺文件 / 坏 JSON / 结构不合法 → 空字典，调用方据此回退到老的硬编码画法。
static func load_recipe(vfx_id: String) -> Dictionary:
	if _recipe_cache.has(vfx_id):
		var cached: Variant = _recipe_cache[vfx_id]
		return {} if typeof(cached) == TYPE_STRING else cached
	var path := path_for(vfx_id)
	if path == "" or not FileAccess.file_exists(path):
		_recipe_cache[vfx_id] = MISSING_RECIPE
		return {}
	var text := FileAccess.get_file_as_string(path)
	if text.strip_edges() == "":
		_recipe_cache[vfx_id] = MISSING_RECIPE
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_recipe_cache[vfx_id] = MISSING_RECIPE
		return {}
	var raw: Dictionary = parsed
	if not is_valid_recipe(raw):
		_recipe_cache[vfx_id] = MISSING_RECIPE
		return {}
	var recipe := normalize(raw)
	_recipe_cache[vfx_id] = recipe
	return recipe


static func clear_cache() -> void:
	_recipe_cache.clear()


## 结构校验：层数、层的种类、时长区间、错拍非负、混合模式与颜色认得出。
static func is_valid_recipe(raw: Dictionary) -> bool:
	var layers: Variant = raw.get("layers", [])
	if typeof(layers) != TYPE_ARRAY:
		return false
	var list: Array = layers
	if list.is_empty():
		return false
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		var layer: Dictionary = entry
		if not KINDS.has(str(layer.get("kind", ""))):
			return false
		if not BLENDS.has(str(layer.get("blend", BLEND_ADD))):
			return false
		if not EASES.has(str(layer.get("ease", "out_quad"))):
			return false
		var life := int(layer.get("life_ms", 0))
		if life < LAYER_LIFE_MIN_MS or life > LAYER_LIFE_MAX_MS:
			return false
		if int(layer.get("start_ms", 0)) < 0:
			return false
		if layer.has("color") and not _is_color(layer["color"]):
			return false
	return true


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


## 配方级星阶缩放（可选）：{"2": {"size_mult": 1.06, ...}, "3": {...}}。
## 键可以是 "1"/"2"/"3" 或 "tier1"/"tier2"/"tier3"；数值字段与 data/vfx/tiers.json
## 的档位规格同名，缺的字段回落到全局 tiers.json；缺省/写坏一律空表（= 用全局档）。
static func _normalize_tier_scale(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	var out := {}
	for raw_key in (value as Dictionary).keys():
		var key := _tier_scale_key(str(raw_key))
		if key == "":
			continue
		var entry: Variant = (value as Dictionary)[raw_key]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var spec := {}
		for field in [
			"count_mult",
			"size_mult",
			"duration_mult",
			"alpha_mult",
			"extra_layers",
			"extra_delay_ms",
			"extra_life_mult",
		]:
			if not (entry as Dictionary).has(field):
				continue
			var raw_value: Variant = (entry as Dictionary)[field]
			if typeof(raw_value) == TYPE_INT or typeof(raw_value) == TYPE_FLOAT:
				spec[str(field)] = raw_value
		if not spec.is_empty():
			out[key] = spec
	return out


static func _tier_scale_key(raw: String) -> String:
	var key := raw.strip_edges().to_lower()
	if key == "1" or key == "tier1":
		return "tier1"
	if key == "2" or key == "tier2":
		return "tier2"
	if key == "3" or key == "tier3":
		return "tier3"
	return ""


## 总时长至少覆盖最后一层的结束时间，配方写短了也不截断画面。
static func total_ms(recipe: Dictionary) -> int:
	var total := int(recipe.get("total_ms", 0))
	for layer in recipe.get("layers", []):
		total = maxi(total, int(layer.get("start_ms", 0)) + int(layer.get("life_ms", 0)))
	return total


## 命中圆心的下移量：光圈要避开角色脸部，但必须和光束终点同一点。
## 表现层只认这一个数——圆心与光束终点各挪一次，绝不允许只挪一边。
static func impact_offset_y(recipe: Dictionary) -> float:
	var impact: Variant = recipe.get("impact", {})
	if typeof(impact) != TYPE_DICTIONARY:
		return 0.0
	return clampf(float(impact.get("offset_y", 0.0)), -MAX_IMPACT_OFFSET_Y, MAX_IMPACT_OFFSET_Y)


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


static func end_ms(layer: Dictionary) -> int:
	return int(layer.get("start_ms", 0)) + int(layer.get("life_ms", 0))


## 该层是不是余韵层：只认 kind 闭集，数据驱动。
static func is_residue_layer(layer: Dictionary) -> bool:
	return RESIDUE_KINDS.has(str(layer.get("kind", "")))


static func residue_layers(recipe: Dictionary) -> Array:
	var out: Array = []
	for entry in recipe.get("layers", []):
		if typeof(entry) == TYPE_DICTIONARY and is_residue_layer(entry):
			out.append(entry)
	return out


## 余韵层最晚结束时间（ms）；没有余韵层返回 0。
static func residue_end_ms(recipe: Dictionary) -> int:
	var best := 0
	for entry in recipe.get("layers", []):
		if typeof(entry) == TYPE_DICTIONARY and is_residue_layer(entry):
			best = maxi(best, end_ms(entry))
	return best


## 主击层（非余韵 kind）最晚结束时间（ms）；全是余韵 kind 时返回 0。
static func main_end_ms(recipe: Dictionary) -> int:
	var best := 0
	for entry in recipe.get("layers", []):
		if typeof(entry) == TYPE_DICTIONARY and not is_residue_layer(entry):
			best = maxi(best, end_ms(entry))
	return best


## 主击层结束后余韵还留多久（ms）；<= 0 表示余韵被主击层压住。
static func residue_tail_ms(recipe: Dictionary) -> int:
	return residue_end_ms(recipe) - main_end_ms(recipe)


## 可选毫秒字段：非数字 / 负数一律当 0（没写）。
static func _optional_ms(value: Variant) -> int:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return 0
	return maxi(int(value), 0)


static func _normalize_layer(entry: Dictionary) -> Dictionary:
	return {
		"kind": str(entry.get("kind", "blade")),
		"anchor": str(entry.get("anchor", "start")),
		"blend": str(entry.get("blend", BLEND_ADD)),
		"ease": str(entry.get("ease", "out_quad")),
		"color": _color_of(entry.get("color", DEFAULT_COLOR), Color(DEFAULT_COLOR)),
		"core_color":
		_color_of(entry.get("core_color", DEFAULT_CORE_COLOR), Color(DEFAULT_CORE_COLOR)),
		"start_ms": maxi(int(entry.get("start_ms", 0)), 0),
		"life_ms": clampi(int(entry.get("life_ms", 120)), LAYER_LIFE_MIN_MS, LAYER_LIFE_MAX_MS),
		"alpha_from": clampf(float(entry.get("alpha_from", 1.0)), 0.0, 1.0),
		"alpha_to": clampf(float(entry.get("alpha_to", 0.0)), 0.0, 1.0),
		"width_from": maxf(float(entry.get("width_from", 6.0)), 0.0),
		"width_to": maxf(float(entry.get("width_to", 1.0)), 0.0),
		"len_from": clampf(float(entry.get("len_from", 0.0)), 0.0, 1.0),
		"len_to": clampf(float(entry.get("len_to", 1.0)), 0.0, 1.0),
		"trail": clampf(float(entry.get("trail", 0.55)), 0.0, 1.0),
		"glow_alpha": clampf(float(entry.get("glow_alpha", 0.28)), 0.0, 1.0),
		"core_alpha": clampf(float(entry.get("core_alpha", 0.9)), 0.0, 1.0),
		"core_scale": clampf(float(entry.get("core_scale", 0.3)), 0.0, 1.0),
		"offset": _offset_of(entry.get("offset", [])),
		"radius_from": maxf(float(entry.get("radius_from", 4.0)), 0.0),
		"radius_to": maxf(float(entry.get("radius_to", 20.0)), 0.0),
		"ring_alpha": clampf(float(entry.get("ring_alpha", 0.0)), 0.0, 1.0),
		"ring_width": clampf(float(entry.get("ring_width", 3.0)), 0.5, 8.0),
		"rays": clampi(int(entry.get("rays", 12)), RAYS_MIN, RAYS_MAX),
		"inner_ratio": clampf(float(entry.get("inner_ratio", 0.3)), 0.0, 0.9),
		"motes": clampi(int(entry.get("motes", 6)), MOTES_MIN, MOTES_MAX),
		"rise_px": clampf(float(entry.get("rise_px", 36.0)), 0.0, 160.0),
		"spread_px": clampf(float(entry.get("spread_px", 16.0)), 0.0, 80.0),
		"stagger": clampf(float(entry.get("stagger", 0.6)), 0.0, 1.0),
		"span_deg": clampf(float(entry.get("span_deg", 180.0)), SPAN_MIN_DEG, SPAN_MAX_DEG),
		"lobes": clampi(int(entry.get("lobes", 3)), LOBES_MIN, LOBES_MAX),
		"flatten": clampf(float(entry.get("flatten", 0.45)), FLATTEN_MIN, FLATTEN_MAX),
		"turns": clampf(float(entry.get("turns", 1.5)), TURNS_MIN, TURNS_MAX),
		"drift_x": clampf(float(entry.get("drift_x", 0.0)), -DRIFT_X_MAX, DRIFT_X_MAX),
	}


static func _normalize_impact(entry: Dictionary) -> Dictionary:
	return {
		"at_ms": maxi(int(entry.get("at_ms", 0)), 0),
		"offset_y":
		clampf(float(entry.get("offset_y", 0.0)), -MAX_IMPACT_OFFSET_Y, MAX_IMPACT_OFFSET_Y),
		"hitstop_ms": clampi(int(entry.get("hitstop_ms", 0)), 0, MAX_HITSTOP_MS),
		"squash": clampf(float(entry.get("squash", 1.0)), SQUASH_MIN, 1.0),
		"squash_back_ms": clampi(int(entry.get("squash_back_ms", 120)), 40, 400),
		"shake_px": clampf(float(entry.get("shake_px", 0.0)), 0.0, MAX_SHAKE_PX),
		"shake_ms": clampi(int(entry.get("shake_ms", 0)), 0, 400),
		"hitflash_ms": clampi(int(entry.get("hitflash_ms", 0)), 0, MAX_HITFLASH_MS),
		"hitflash_alpha": clampf(float(entry.get("hitflash_alpha", 0.0)), 0.0, 1.0),
		"jitter_px": clampf(float(entry.get("jitter_px", 0.0)), 0.0, MAX_JITTER_PX),
		"jitter_deg": clampf(float(entry.get("jitter_deg", 0.0)), 0.0, MAX_JITTER_DEG),
		"jitter_ms": clampi(int(entry.get("jitter_ms", 0)), 0, MAX_JITTER_MS),
		"float_delay_ms": clampi(int(entry.get("float_delay_ms", 0)), 0, MAX_FLOAT_DELAY_MS),
	}


static func _color_of(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	var text := str(value).strip_edges()
	if text == "":
		return fallback
	return Color.from_string(text, fallback)


## 层锚点的微调位移（相对卡片中心），用来把爆点挪开脸部这类构图问题。
static func _offset_of(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	if typeof(value) != TYPE_ARRAY:
		return Vector2.ZERO
	var list: Array = value
	if list.size() < 2:
		return Vector2.ZERO
	return Vector2(clampf(float(list[0]), -200.0, 200.0), clampf(float(list[1]), -200.0, 200.0))


static func _is_color(value: Variant) -> bool:
	if value is Color:
		return true
	var text := str(value).strip_edges()
	return text.begins_with("#") and Color.html_is_valid(text)


static func _safe_id(vfx_id: String) -> String:
	var safe := vfx_id.strip_edges()
	if safe == "" or safe.length() > 48:
		return ""
	for ch in ["/", "\\", ":", "."]:
		if safe.contains(ch):
			return ""
	return safe
