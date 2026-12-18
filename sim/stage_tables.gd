class_name StageTables
extends RefCounted

## 关卡数值表（纯数据、无 RNG）：按回合的敌阵、按回合的货架权重、关长度与经济覆盖。
## 正式数据来自 data/stages/runs/<id>.json；测试 / 工具可通过 set_tables() 注入临时表。

const DEFAULT_STAGE_ID := "stage_1"
const DEFAULT_POOL_ID := "pool_24"

var _stage: Dictionary = {}
var _enemy_plans: Dictionary = {}
var _weights_by_round: Dictionary = {}
var _round_cap: int = 0
## 本地预览：第 1 回合固定货架（默认空，正式/测试不受影响）
var _preview_shop_mock: Array = []


func load_stage(stage: Dictionary) -> void:
	_stage = stage.duplicate(true)
	_enemy_plans.clear()
	_weights_by_round.clear()
	var raw_rounds: Variant = stage.get("rounds", [])
	var round_list: Array = raw_rounds if typeof(raw_rounds) == TYPE_ARRAY else []
	for i in round_list.size():
		var raw_round: Variant = round_list[i]
		if typeof(raw_round) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = raw_round
		var round_no := int(d.get("round", i + 1))
		_enemy_plans[round_no] = _parse_enemy(d.get("enemy", []))
		var band: Array = []
		var raw_band: Variant = d.get("shop_weights", [])
		if typeof(raw_band) == TYPE_ARRAY:
			for weight in raw_band as Array:
				band.append(int(weight))
		_weights_by_round[round_no] = band
	_round_cap = round_list.size()


func set_tables(enemy_plans: Dictionary, shop_weights: Array) -> void:
	## 兼容旧换表入口：enemy_plans 为 round → [{slot, unit_id, star}]；
	## shop_weights 为按回合顺序的档位表（第 1 回合用第 1 档）。
	_enemy_plans = enemy_plans.duplicate(true)
	_weights_by_round.clear()
	for i in shop_weights.size():
		var raw_band: Variant = shop_weights[i]
		if typeof(raw_band) == TYPE_ARRAY:
			_weights_by_round[i + 1] = (raw_band as Array).duplicate(true)
		else:
			_weights_by_round[i + 1] = []
	## 兼容注入：关长度取敌阵最大回合与权重档数的较大者（正式关由 rounds.length 决定）。
	var top := shop_weights.size()
	for key in _enemy_plans.keys():
		top = maxi(top, int(key))
	_round_cap = top


func set_preview_shop_mock(unit_ids: Array) -> void:
	_preview_shop_mock.clear()
	for raw in unit_ids:
		var uid := str(raw).strip_edges()
		if uid != "":
			_preview_shop_mock.append(uid)


func preview_shop_offers(catalog: UnitCatalog, round_index: int) -> Array:
	if _preview_shop_mock.is_empty() or round_index != 1 or catalog == null:
		return []
	var offers: Array = []
	for uid in _preview_shop_mock:
		var def := catalog.get_unit(str(uid))
		if def.is_empty():
			continue
		var rarity := str(def.get("rarity", "common"))
		(
			offers
			. append(
				{
					"unit_id": str(uid),
					"item_id": "",
					"name": str(def.get("name", uid)),
					"star": 1,
					"price": RunEconomy.price_for_rarity(rarity),
					"sold": false,
					"frozen": false,
				}
			)
		)
	return offers


func stage_id() -> String:
	return str(_stage.get("id", ""))


func events_config() -> Dictionary:
	## 关卡 events 段原样给 ShopEventCatalog 过滤可抽事件；没有该段返回空字典（不限制）。
	var raw: Variant = _stage.get("events", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	return (raw as Dictionary).duplicate(true)


func unit_pool() -> String:
	return str(_stage.get("unit_pool", DEFAULT_POOL_ID))


func economy_override(key: String, fallback: int) -> int:
	var economy: Variant = _stage.get("economy", {})
	if typeof(economy) != TYPE_DICTIONARY:
		return fallback
	var overrides: Variant = (economy as Dictionary).get("overrides", {})
	if typeof(overrides) != TYPE_DICTIONARY:
		return fallback
	var table: Dictionary = overrides
	if not table.has(key):
		return fallback
	return int(table[key])


func round_cap() -> int:
	return _round_cap


func band_for_round(round_index: int) -> Array:
	## 败场也会推进 round_index；超过关长度时复用最终档，避免空权重 / 空敌阵。
	var key := _clamp_round_key(round_index)
	var band: Variant = _weights_by_round.get(key, null)
	if typeof(band) != TYPE_ARRAY or (band as Array).is_empty():
		push_error("StageTables: 第 %d 回合缺少 shop_weights（检查关卡数据）" % key)
		return []
	return (band as Array).duplicate(true)


func enemy_plan_for_round(round_index: int) -> Array:
	## 败场也会推进 round_index；超过关长度时复用最终敌阵。
	## 否则空阵 → Battle.start 立刻判玩家胜（「没敌人直接胜利」）。
	var key := _clamp_round_key(round_index)
	var plan: Variant = _enemy_plans.get(key, null)
	if typeof(plan) != TYPE_ARRAY:
		push_error("StageTables: 第 %d 回合缺少敌阵数据（检查关卡数据）" % key)
		return []
	return (plan as Array).duplicate(true)


func _clamp_round_key(round_index: int) -> int:
	if _round_cap > 0 and round_index > _round_cap:
		return _round_cap
	return round_index


func _parse_enemy(raw_enemy: Variant) -> Array:
	var entries: Array = []
	if typeof(raw_enemy) != TYPE_ARRAY:
		return entries
	for raw_entry in raw_enemy as Array:
		if typeof(raw_entry) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw_entry
		(
			entries
			. append(
				{
					"slot": int(entry.get("slot", -1)),
					"unit_id": str(entry.get("unit_id", "")),
					"star": int(entry.get("star", 1)),
				}
			)
		)
	return entries
