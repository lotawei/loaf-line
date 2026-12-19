class_name UnitRateUpModifier
extends RollModifier

## 指定棋子概率提升：同稀有度桶内按权重抽取（entry multiplier 可叠加乘区）。
## 无命中单位时走原均匀 rng 路径；命中时用独立命名 rng 流加权，
## 同时照常消费一次主 rng 抽签位，保证主 rng 序列不位移。

var entries: Dictionary = {}


func _init(unit_id: String = "", multiplier: float = 1.0, units: Dictionary = {}) -> void:
	if unit_id != "":
		entries[unit_id] = multiplier
	for key in units.keys():
		entries[str(key)] = float(units[key])


func id() -> String:
	return _config_id if _config_id != "" else "unit_rate_up"


func validate(pool_ids: Array, _catalog: UnitCatalog) -> String:
	if entries.is_empty():
		return "缺少 unit_id/multiplier"
	if pool_ids.is_empty():
		return "单位池为空或不存在"
	for key in entries.keys():
		var uid := str(key)
		if uid not in pool_ids:
			return "未知 unit_id: %s" % uid
		if float(entries[key]) <= 0.0:
			return "multiplier 必须 > 0: %s=%s" % [uid, str(entries[key])]
	return ""


func multiplier_for(unit_id: String) -> float:
	return float(entries.get(unit_id, 1.0))


func before_roll(ctx: Dictionary) -> void:
	var table_raw: Variant = ctx.get("rate_up", {})
	var table: Dictionary = table_raw if typeof(table_raw) == TYPE_DICTIONARY else {}
	var pool_ids: Array = ctx.get("pool_ids", [])
	for key in entries.keys():
		var uid := str(key)
		var multiplier := float(entries[key])
		if multiplier <= 0.0:
			_report(ctx, "%s multiplier 非法（%s），已忽略" % [uid, str(multiplier)])
			continue
		if uid not in pool_ids:
			_report(ctx, "未知 unit_id %s，已忽略" % uid)
			continue
		table[uid] = float(table.get(uid, 1.0)) * multiplier
	ctx["rate_up"] = table


func _report(ctx: Dictionary, message: String) -> void:
	var reports: Variant = ctx.get("reports", null)
	if typeof(reports) == TYPE_ARRAY:
		(reports as Array).append("%s: %s" % [id(), message])
