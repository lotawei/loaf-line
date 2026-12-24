class_name VfxRecipeNorm
extends RefCounted

## 特效配方的归一化块：层 / 命中冲击 / tier_scale 的缺省补齐与边界夹取，
## 以及配套的 `_optional_ms`/`_color_of`/`_offset_of`/`_is_color`/`_safe_id` 辅助。
## 由 `VfxRecipe` 原样迁出（函数体与拆分前逐字节一致），全 static、
## 入参只有数值/字符串/字典/数组，不碰节点、不反向引用 `VfxRecipe`。
## 边界常量真值在这里，`VfxRecipe` 留 const 别名保持外部读法不变。

const LAYER_LIFE_MIN_MS := 20
const LAYER_LIFE_MAX_MS := 800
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
const DEFAULT_COLOR := "#FFF3DC"
const DEFAULT_CORE_COLOR := "#FFFFFF"
const SQUASH_MIN := 0.7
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
