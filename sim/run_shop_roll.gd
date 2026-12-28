class_name RunShopRoll
extends RefCounted

## 局内商店 / 事件 roll 块（原样从 sim/run_loop.gd 迁出，行为零变化）。
## 全 static，`host` 为 RunLoop 实例：动态读写 `_event_catalog` / `_rng` / `_shop_event` / `_shop` /
## `_carried_frozen_offers` / `_shop_item_offers_forced` / `_force_snack_next_shop` / `_catalog` /
## `_item_catalog` / `_memory` / `_round_index` / `_stage_tables` / `_roll_modifiers` / `_master_seed` /
## `_leader_id` / `_leader_catalog` / `_last_roll_reports` 并调 host `_pool_ids()`（不写 `host: RunLoop`
## 以避免 class_name 循环引用，同 run_shop_actions.gd / run_battle_flow.gd）。
## run_loop.gd 保留同名薄委托，view / 测试 / 探针调用路径不变；ShopRoller ctx 键顺序与 RNG 顺序逐字不变。


static func _roll_shop_event(host) -> void:
	## 每回合最多一条；精益环每回合都出，便于契约演示。状态 pending，未默认生效。
	var ev: Dictionary = host._event_catalog.pick_random(host._rng)
	if ev.is_empty():
		host._shop_event = {}
		return
	ev["state"] = "pending"
	ev["accept_cost"] = int(ev.get("accept_cost", ShopEventCatalog.ACCEPT_COST))
	host._shop_event = ev


static func _roll_shop(host) -> void:
	## 冻结格保留 / 强制饰品 / 必刷零食 / 权重抽卡全由 ShopRoller 负责；这里只传本回合状态与钩子。
	var ctx: Dictionary = {
		"shop": host._shop,
		"carried_frozen": host._carried_frozen_offers,
		"forced_items": host._shop_item_offers_forced,
		"force_snack": host._force_snack_next_shop,
		"rng": host._rng,
		"catalog": host._catalog,
		"item_catalog": host._item_catalog,
		"make_item_offer": Callable(host._memory, "make_item_offer"),
		"round_index": host._round_index,
		"pool_ids": host._pool_ids(),
		"band": _shop_weight_band(host),
		"modifiers": host._roll_modifiers,
		"master_seed": host._master_seed,
	}
	## 刷新货架不另开事件；仅在尚无事件时 roll 一次。
	if host._shop_event.is_empty():
		ctx["event_hook"] = Callable(host, "_roll_shop_event")
	if host._leader_id != "":
		var leader_def: Dictionary = host._leader_catalog.get_leader(host._leader_id)
		ctx["leader_hook"] = func(_offers: Array) -> void:
			LeaderRuntime.apply_shop_effects(host, leader_def, host._round_index)
	host._shop = ShopRoller.new().roll(ctx)
	host._force_snack_next_shop = false
	host._last_roll_reports = ctx.get("reports", [])
	host._memory.ensure_shop_frozen_flags()


static func _shop_weight_band(host) -> Array:
	## 每回合权重逐回合显式写在关卡 rounds[] 里，不再有「超出取最后一档」的 clamp。
	return host._stage_tables.band_for_round(host._round_index)


static func _roll_rarity(host, band: Array) -> String:
	return ShopRoller.roll_rarity(host._rng, band)
