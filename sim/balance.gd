class_name Balance
extends RefCounted

## 系数层唯一入口：经济常量（data/balance/economy.json）与全局乘区
## （data/balance/tuning.json）都在这里读，公式也只有 final_stat() 一条。
##
## 乘区顺序（改顺序 = 改玩法，必须重跑 scripts/balance_probe.gd 并重新过验收带）：
##   1) 基底 base       data/units 里的 atk / hp 等原始数值
##   2) 星级乘区        tuning.json → star_multiplier["1"|"2"|"3"]（1★/2★/3★）
##   3) 稀有度乘区      tuning.json → rarity_multiplier[common|uncommon|rare]（当前全 1.0，预留）
##   4) 全局乘区        tuning.json → global_multiplier（当前 1.0，预留一键整体缩放）
##   5) 事件/饰品乘区   final_stat() 的 extra_mult 实参（当前无人传，预留）
## 取整不在本函数里：final_stat() 只返回 float，hp/atk 的 maxi(1, int(round(...)))
## 留在调用点（sim/run_loop.gd），这样取整规则只有一份。
##
## 缺文件 / 缺字段：退回内置兜底值并 push_warning（每个 key 只警告一次），
## 不让缺数据静默改玩法，也不让整局跑不下去。

const ECONOMY_FILE := "res://data/balance/economy.json"
const TUNING_FILE := "res://data/balance/tuning.json"

## 读不到表时的内置星级倍率。数值只在这里写一份，RunLoop 的 _star_multiplier 也调这里。
const FALLBACK_STAR_MULT := {1: 1.0, 2: 1.9, 3: 4.2}
const FALLBACK_RARITY_MULT := 1.0
const FALLBACK_GLOBAL_MULT := 1.0
const MAX_STAR := 3

static var _economy: Dictionary = {}
static var _tuning: Dictionary = {}
static var _loaded: bool = false
static var _warned: Dictionary = {}


static func load_tables(force: bool = false) -> void:
	## 从 res://data/balance 读两张表。缺文件时留空字典，取值处会走兜底 + 警告。
	if _loaded and not force:
		return
	_loaded = true
	_warned.clear()
	_economy = _read_json(ECONOMY_FILE)
	_tuning = _read_json(TUNING_FILE)
	if _economy.is_empty():
		push_warning("Balance: 读不到 %s，经济常量全部回退内置默认值" % ECONOMY_FILE)
	if _tuning.is_empty():
		push_warning("Balance: 读不到 %s，星级/稀有度乘区回退内置默认值" % TUNING_FILE)


static func override_tables(economy_raw: Dictionary, tuning_raw: Dictionary) -> void:
	## 测试与调参探针用：直接塞一份表，绕过文件。传空字典即模拟「缺表」。
	_loaded = true
	_warned.clear()
	_economy = economy_raw.duplicate(true)
	_tuning = tuning_raw.duplicate(true)


## —— 经济表 ——
static func economy_value(key: String) -> Variant:
	load_tables()
	if _economy.has(key):
		return _economy[key]
	return null


static func economy_int(key: String, fallback: int) -> int:
	var value: Variant = economy_value(key)
	if typeof(value) == TYPE_NIL:
		_warn_once("economy." + key, "economy.json 缺 %s，回退 %d" % [key, fallback])
		return fallback
	return int(value)


static func economy_float(key: String, fallback: float) -> float:
	var value: Variant = economy_value(key)
	if typeof(value) == TYPE_NIL:
		_warn_once("economy." + key, "economy.json 缺 %s，回退 %s" % [key, str(fallback)])
		return fallback
	return float(value)


static func rarity_price(rarity: String, fallback: int) -> int:
	## economy.json → rarity_price{common,uncommon,rare}
	load_tables()
	var table: Variant = _economy.get("rarity_price", null)
	if typeof(table) == TYPE_DICTIONARY:
		var prices: Dictionary = table
		if prices.has(rarity):
			return int(prices[rarity])
	_warn_once(
		"economy.rarity_price." + rarity,
		"economy.json 缺 rarity_price.%s，回退 %d" % [rarity, fallback]
	)
	return fallback


static func sell_refund_multiplier(star: int, fallback: int) -> int:
	## economy.json → sell_refund_multiplier{"1","2","3"}：该星级卖出回几份本体价。
	load_tables()
	var table: Variant = _economy.get("sell_refund_multiplier", null)
	if typeof(table) == TYPE_DICTIONARY:
		var mults: Dictionary = table
		var key := str(clampi(star, 1, MAX_STAR))
		if mults.has(key):
			return int(mults[key])
	_warn_once(
		"economy.sell_refund_multiplier." + str(star),
		"economy.json 缺 sell_refund_multiplier.%d，回退 %d" % [star, fallback]
	)
	return fallback


## —— 乘区表 ——
static func _tuning_dict(key: String) -> Dictionary:
	load_tables()
	var value: Variant = _tuning.get(key, null)
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return value


static func star_multiplier(star: int) -> float:
	var clamped := clampi(star, 1, MAX_STAR)
	var fallback := float(FALLBACK_STAR_MULT.get(clamped, 1.0))
	var table := _tuning_dict("star_multiplier")
	var key := str(clamped)
	if table.has(key):
		return float(table[key])
	_warn_once(
		"tuning.star_multiplier." + key,
		"tuning.json 缺 star_multiplier.%s，回退 %s" % [key, str(fallback)]
	)
	return fallback


static func rarity_multiplier(rarity: String) -> float:
	var table := _tuning_dict("rarity_multiplier")
	if table.has(rarity):
		return float(table[rarity])
	_warn_once(
		"tuning.rarity_multiplier." + rarity, "tuning.json 缺 rarity_multiplier.%s，回退 1.0" % rarity
	)
	return FALLBACK_RARITY_MULT


static func global_multiplier() -> float:
	load_tables()
	if _tuning.has("global_multiplier"):
		return float(_tuning["global_multiplier"])
	_warn_once("tuning.global_multiplier", "tuning.json 缺 global_multiplier，回退 1.0")
	return FALLBACK_GLOBAL_MULT


## 单一公式入口：乘区顺序见文件头注释，不要绕开它另算一套倍率。
static func final_stat(
	base: float, star: int = 1, rarity: String = "common", extra_mult: float = 1.0
) -> float:
	return (
		base * star_multiplier(star) * rarity_multiplier(rarity) * global_multiplier() * extra_mult
	)


static func _warn_once(key: String, message: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning("Balance: " + message)


static func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data
