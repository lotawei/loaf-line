class_name FloatNumberStyle
extends RefCounted

## 伤害 / 治疗跳字的体量：只按「伤害占目标最大生命的比例」插值，并硬夹在上下限内。
##
## 为什么不按绝对值放大：玩家侧棋子血量少、挨的绝对伤害常常更大（敌方打我方 6 点、
## 我方打敌方 2 点），字号跟着绝对值走，我方数字就会比敌方大出两三倍，观感像两套规则。
## 参数全在 data/vfx/float_number.json，代码只负责插值 + 夹紧。

const DATA_PATH := "res://data/vfx/float_number.json"
const DEFAULT_MIN := 16
const DEFAULT_MAX := 26
const DEFAULT_RATIO_MIN := 0.05
const DEFAULT_RATIO_MAX := 0.5
const DEFAULT_HEAL := 20
const MIN_SPAN := 0.01

static var _config: Dictionary = {}


## 测试用：丢掉缓存，让下一次 config() 重新经 GameAssets 读表。
static func reset() -> void:
	_config = {}


## 读一次就缓存；文件缺失/写坏时退回默认值，绝不因为数据问题把跳字画成 0 号字。
static func config() -> Dictionary:
	if not _config.is_empty():
		return _config
	var raw: Dictionary = {
		"font_size_min": DEFAULT_MIN,
		"font_size_max": DEFAULT_MAX,
		"ratio_min": DEFAULT_RATIO_MIN,
		"ratio_max": DEFAULT_RATIO_MAX,
		"heal_font_size": DEFAULT_HEAL,
	}
	if GameAssets.exists(DATA_PATH):
		var data := GameAssets.json(DATA_PATH)
		for key in raw.keys():
			if data.has(key):
				raw[key] = data[key]
	_config = _normalize(raw)
	return _config


static func _normalize(raw: Dictionary) -> Dictionary:
	var lo := maxi(int(raw.get("font_size_min", DEFAULT_MIN)), 1)
	var hi := maxi(int(raw.get("font_size_max", DEFAULT_MAX)), lo)
	var ratio_lo := clampf(float(raw.get("ratio_min", DEFAULT_RATIO_MIN)), 0.0, 1.0)
	var ratio_hi := clampf(float(raw.get("ratio_max", DEFAULT_RATIO_MAX)), ratio_lo, 1.0)
	if ratio_hi - ratio_lo < MIN_SPAN:
		ratio_hi = minf(ratio_lo + MIN_SPAN, 1.0)
	return {
		"font_size_min": lo,
		"font_size_max": hi,
		"ratio_min": ratio_lo,
		"ratio_max": ratio_hi,
		"heal_font_size": clampi(int(raw.get("heal_font_size", lo)), lo, hi),
	}


## 伤害占目标最大生命的比例（0~1）：血量不同的单位靠这条线对齐体量。
static func ratio_of(amount: int, max_hp: int) -> float:
	return clampf(absf(float(amount)) / float(maxi(max_hp, 1)), 0.0, 1.0)


static func font_size_for(amount: int, max_hp: int, is_heal: bool = false) -> int:
	var cfg := config()
	var lo := int(cfg["font_size_min"])
	var hi := int(cfg["font_size_max"])
	if is_heal:
		return clampi(int(cfg["heal_font_size"]), lo, hi)
	var span := maxf(float(cfg["ratio_max"]) - float(cfg["ratio_min"]), MIN_SPAN)
	var t := clampf((ratio_of(amount, max_hp) - float(cfg["ratio_min"])) / span, 0.0, 1.0)
	return clampi(int(round(lerpf(float(lo), float(hi), t))), lo, hi)


## 卡片上的跳字是「-7」「+3」这种文本：解析回 amount 走同一套映射。
static func font_size_for_text(text: String, max_hp: int) -> int:
	var trimmed := text.strip_edges()
	var is_heal := trimmed.begins_with("+")
	var amount := 0
	if trimmed != "":
		amount = int(trimmed.lstrip("+-"))
	return font_size_for(amount, max_hp, is_heal)
