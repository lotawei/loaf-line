class_name RunDebug
extends RefCounted

## 局内 debug 测试钩子分派块（原样从 sim/run_loop.gd 迁出，行为零变化）。
## 全 static，`host` 为 RunLoop 实例：动态读写 `_gold` / `_bench` / `_shop_event` / `_roll_modifiers` /
## `_last_roll_reports` / `_force_snack_next_shop` / `_snack_price_bonus` / `_accepted_effect` 等字段与
## `host._pool_ids()` / `host._make_piece()` / `host._try_merge()` / `host._debug_finish_battle()` /
## `host._memory` / `host._event_catalog`，不写 `host: RunLoop` 以避免 class_name 循环引用
## （同 sim/run_shop_actions.gd / sim/run_battle_flow.gd）。run_loop.gd 保留同名薄委托，调用路径不变。

## RunLoop.Phase 枚举值（独立声明，避免反向引用 RunLoop 造成 class_name 循环）。
const PHASE_SHOP := 0
const PHASE_LINEUP := 1
const PHASE_BATTLE := 2
const PHASE_SETTLE := 3
const PHASE_RUN_CLEAR := 4
const PHASE_RUN_OVER := 5


static func debug(host, op: String, args: Dictionary = {}) -> Variant:
	## 测试钩子：单出口，避免 max-returns。
	var result: Variant = false
	match op:
		"add_bench":
			result = _debug_add_bench(
				host,
				str(args.get("unit_id", "")),
				int(args.get("star", 1)),
				bool(args.get("skip_merge", false))
			)
		"set_gold":
			host._gold = maxi(int(args.get("amount", 0)), 0)
			result = true
		"finish_battle":
			host._debug_finish_battle(bool(args.get("won", false)))
			result = true
		"force_shop_event":
			result = _debug_force_shop_event(host, str(args.get("id", "")))
		"mark_mood_yawned":
			result = host._memory.debug_mark_mood_yawned(int(args.get("slot", -1)))
		"prime_snack_mood":
			## 测试用：模拟「贪吃被分过小鱼干」后的下一口商店效果
			host._force_snack_next_shop = true
			host._snack_price_bonus = -1
			result = true
		"set_roll_modifiers":
			## 测试入口：注入 RollModifier 列表（默认不启用；下一次 roll 生效）
			host._roll_modifiers = args.get("modifiers", [])
			result = true
		"last_roll_reports":
			result = host._last_roll_reports.duplicate(true)
		"equip_item", "set_field_item":
			result = host._memory.debug_equip_item(
				int(args.get("slot", -1)), str(args.get("item_id", ""))
			)
		"equip_bench_item":
			result = host._memory.debug_equip_bench_item(
				int(args.get("index", -1)), str(args.get("item_id", ""))
			)
		_:
			result = false
	return result


static func _debug_add_bench(host, unit_id: String, star: int, skip_merge: bool = false) -> bool:
	if host._bench.size() >= RunEconomy.bench_slot_count():
		return false
	if unit_id not in host._pool_ids():
		return false
	host._bench.append(host._make_piece(unit_id, star))
	if not skip_merge:
		host._try_merge()
	return true


static func _debug_force_shop_event(host, event_id: String) -> bool:
	var ev: Dictionary = host._event_catalog.get_event(event_id)
	if ev.is_empty():
		return false
	ev["state"] = "pending"
	ev["accept_cost"] = int(ev.get("accept_cost", ShopEventCatalog.ACCEPT_COST))
	host._shop_event = ev
	host._accepted_effect = ""
	return true
