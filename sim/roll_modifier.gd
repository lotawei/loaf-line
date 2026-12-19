class_name RollModifier
extends RefCounted

## 商店抽卡修改器基类（随机策略扩展点）。默认全部无操作，由 ShopRoller 按管线调用：
## before_roll -> override_slot（逐槽询问，可选）-> after_roll。
## 约束：不消费主 rng；需要随机请用 ShopRoller.derive_rng(master_seed, tag) 独立命名流。

var _config_id: String = ""
var _note_text: String = ""


func id() -> String:
	return _config_id


func note() -> String:
	return _note_text


func set_config_id(value: String) -> void:
	_config_id = value


func set_note(value: String) -> void:
	_note_text = value


func validate(_pool_ids: Array, _catalog: UnitCatalog) -> String:
	## 数据合法性校验：返回错误文案；空字符串表示合法。
	return ""


func before_roll(_ctx: Dictionary) -> void:
	## 抽卡前：可改 ctx.band / ctx.buckets / 写入 ctx.rate_up 等；不得消费主 rng。
	pass


func override_slot(_ctx: Dictionary, _slot_index: int) -> Dictionary:
	## 返回一个 offer 字典则请求占用该槽；返回 {} 不介入。最终由 ShopRoller 统一裁决。
	return {}


func after_roll(_ctx: Dictionary, _offers: Array) -> void:
	## 抽卡后处理（报告失败/降级等）；不改 rng。
	pass


func star_bonus() -> int:
	## 预留：返回额外星级（0 = 不介入）。
	return 0


func price_override(_unit_id: String) -> int:
	## 预留：返回覆盖价格；<0 表示不覆盖。
	return -1
