class_name ForceUnitModifier
extends RollModifier

## 指定棋子券：保证 unit_id 必出一张（受冻结/占用/同名上限/张数上限约束）。
## slot = -1 时优先末槽；显式 slot 被冻结/占用时退回首个可追加空槽；
## 货架满或已达同名/张数上限则跳过并在 after_roll 写入报告。

var unit_id: String = ""
var slot: int = -1
var count: int = 1
var _fallback_used: bool = false
var _blocked_by_cap: bool = false


func _init(unit: String = "", target_slot: int = -1, max_count: int = 1) -> void:
	unit_id = unit
	slot = target_slot
	count = max_count


func id() -> String:
	return _config_id if _config_id != "" else "force_unit"


func validate(pool_ids: Array, _catalog: UnitCatalog) -> String:
	if unit_id == "":
		return "缺少 unit_id"
	if pool_ids.is_empty():
		return "单位池为空或不存在"
	if unit_id not in pool_ids:
		return "未知 unit_id: %s" % unit_id
	if count <= 0:
		return "count 必须 >= 1"
	if slot < -1:
		return "slot 非法: %d" % slot
	return ""


func before_roll(ctx: Dictionary) -> void:
	_fallback_used = false
	_blocked_by_cap = false
	var slot_count := int(ctx.get("slot_count", RunEconomy.shop_slot_count()))
	if slot >= slot_count:
		_report(ctx, "slot=%d 超出货架范围（%d 格），按默认末槽处理" % [slot, slot_count])


func override_slot(ctx: Dictionary, slot_index: int) -> Dictionary:
	var placed := _placed_count(ctx)
	if placed >= count or _blocked_by_cap:
		return {}
	var taken: Dictionary = ctx.get("taken", {})
	if int(taken.get(unit_id, 0)) >= ShopRoller.SHOP_MAX_COPIES:
		_blocked_by_cap = true
		return {}
	var shop: Array = ctx.get("shop", [])
	var slot_count := int(ctx.get("slot_count", RunEconomy.shop_slot_count()))
	var target := -1
	if slot >= 0 and slot < slot_count and placed == 0:
		if slot >= shop.size():
			target = slot
		else:
			## 指定格已被冻结/占用：按约定退到当前首个可追加空槽。
			target = shop.size()
			_fallback_used = true
	else:
		if shop.size() >= slot_count:
			return {}
		## 默认优先末槽：多张时从末尾往前占 count 个槽，单张即末槽。
		target = slot_count - (count - placed)
		if target < shop.size():
			target = shop.size()
	if target >= slot_count or slot_index != target:
		return {}
	return {"unit_id": unit_id, "star": 1}


func after_roll(ctx: Dictionary, _offers: Array) -> void:
	var placed := _placed_count(ctx)
	if placed < count:
		var why := "已达同货架同名上限" if _blocked_by_cap else "货架没有可追加空槽（冻结/已满/被强制饰品占满）"
		_report(ctx, "%s 未能放入（%d/%d）：%s" % [unit_id, placed, count, why])
	elif _fallback_used:
		_report(ctx, "%s 指定槽位被冻结/占用，已退到首个空槽" % unit_id)


func _placed_count(ctx: Dictionary) -> int:
	var placed: Variant = ctx.get("placed_overrides", [])
	if typeof(placed) != TYPE_ARRAY:
		return 0
	var n := 0
	var me := get_instance_id()
	for entry in placed as Array:
		if int(entry) == me:
			n += 1
	return n


func _report(ctx: Dictionary, message: String) -> void:
	var reports: Variant = ctx.get("reports", null)
	if typeof(reports) == TYPE_ARRAY:
		(reports as Array).append("%s: %s" % [id(), message])
