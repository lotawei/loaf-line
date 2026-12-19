class_name RarityBiasModifier
extends RollModifier

## 稀有度偏置：按倍率调整 ctx.band 的 common/uncommon/rare 权重（默认乘区）。
## 只在开启时改变 band 数值，不额外消费 rng。

const RARITIES := ["common", "uncommon", "rare"]

var biases: Dictionary = {}


func _init(rarity: String = "", multiplier: float = 1.0, table: Dictionary = {}) -> void:
	if rarity != "":
		biases[rarity] = multiplier
	for key in table.keys():
		biases[str(key)] = float(table[key])


func id() -> String:
	return _config_id if _config_id != "" else "rarity_bias"


func validate(_pool_ids: Array, _catalog: UnitCatalog) -> String:
	if biases.is_empty():
		return "缺少 rarity/multiplier"
	for key in biases.keys():
		if str(key) not in RARITIES:
			return "未知 rarity: %s" % str(key)
		if float(biases[key]) < 0.0:
			return "multiplier 不能为负: %s=%s" % [str(key), str(biases[key])]
	return ""


func before_roll(ctx: Dictionary) -> void:
	var band_raw: Variant = ctx.get("band", [])
	if typeof(band_raw) != TYPE_ARRAY:
		_report(ctx, "band 不是数组，已忽略")
		return
	var band: Array = band_raw
	for key in biases.keys():
		var idx := RARITIES.find(str(key))
		if idx < 0 or idx >= band.size():
			_report(ctx, "band 缺少稀有度档 %s，已忽略" % str(key))
			continue
		var scaled := int(round(float(int(band[idx])) * float(biases[key])))
		band[idx] = maxi(0, scaled)
	ctx["band"] = band


func _report(ctx: Dictionary, message: String) -> void:
	var reports: Variant = ctx.get("reports", null)
	if typeof(reports) == TYPE_ARRAY:
		(reports as Array).append("%s: %s" % [id(), message])
