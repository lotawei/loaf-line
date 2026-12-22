class_name RunShopActions
extends RefCounted

## 局内商店 / 买卖 / 上阵 / 挪位 / 合成动作块（原样从 sim/run_loop.gd 迁出，行为零变化）。
## 全 static，`host` 为 RunLoop 实例：动态读 `_phase` / `_gold` / `_shop` / `_bench` / `_field` /
## `_catalog` / `_memory` 并调 `shop_price_for_offer` / `_make_piece` / `_receive_piece` / `_roll_shop` /
## `piece_power` / `_sell_refund_floor` / `_merge_once`（不写 `host: RunLoop` 以避免 class_name 循环
## 引用，同 sim/battle_targets.gd / sim/philosophy_ledger.gd / sim/habit_field_objects.gd）。
## run_loop.gd 保留同名薄委托，view / 测试 / 探针调用路径不变；RNG 调用顺序与规则语义逐字不变。

## RunLoop.Phase 枚举值（独立声明，避免反向引用 RunLoop 造成 class_name 循环）。
const PHASE_SHOP := 0
const PHASE_LINEUP := 1


static func buy_shop_slot(host, index: int) -> bool:
	host._last_item_equip = {}
	if host._phase != PHASE_SHOP or index < 0 or index >= host._shop.size():
		return false
	var offer: Dictionary = host._shop[index]
	var item_id := str(offer.get("item_id", ""))
	var unit_id := str(offer.get("unit_id", ""))
	if (
		offer.is_empty()
		or bool(offer.get("sold", false))
		or (item_id == "" and unit_id == "")
		or (
			item_id == ""
			and host._bench.size() >= RunEconomy.bench_slot_count()
			and not host._has_open_field_slot()
		)
	):
		return false
	var price: int = host.shop_price_for_offer(offer)
	if host._gold < price:
		return false
	host._gold -= price
	if item_id != "":
		host._last_item_equip = host._memory.receive_item(item_id)
		## 事件送来的饰品（如旧纸箱）买下后不再强制回填；本轮未买则刷新仍保留。
		host._shop_item_offers_forced.erase(item_id)
	else:
		var piece: Dictionary = host._make_piece(unit_id, int(offer.get("star", 1)))
		host._receive_piece(piece)
		host._try_merge()
	offer["sold"] = true
	offer["frozen"] = false
	offer["unit_id"] = ""
	offer["item_id"] = ""
	offer["name"] = ""
	host._shop[index] = offer
	host._memory.ensure_shop_frozen_flags()
	host._shop_frozen[index] = false
	return true


static func reroll_shop(host) -> bool:
	if host._phase != PHASE_SHOP:
		return false
	if host._gold < host._reroll_cost():
		return false
	host._gold -= host._reroll_cost()
	host._roll_shop()
	return true


static func place_from_bench(host, bench_index: int, slot: int) -> bool:
	## 点备战再点站位：空位上阵；占用则原棋回备战。席满时与场上棋互换。
	if host._phase != PHASE_SHOP and host._phase != PHASE_LINEUP:
		return false
	if bench_index < 0 or bench_index >= host._bench.size():
		return false
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	var piece: Dictionary = host._bench[bench_index]
	if is_loose_item(piece):
		## 纯饰品不是棋子：只能装到该格上没带饰品的棋，不能占站位、不能换下棋子。
		return host._memory.equip_loose_item_on_field(bench_index, slot)
	var displaced: Variant = host._field[slot]
	host._bench.remove_at(bench_index)
	host._field[slot] = piece
	if displaced != null:
		if host._bench.size() >= RunEconomy.bench_slot_count():
			## 备战仍满：把下来的棋放回刚腾出的席位（两只互换）
			host._bench.insert(bench_index, displaced)
		else:
			host._bench.append(displaced)
	host._try_merge()
	return true


static func equip_bench_loose_item(host, item_index: int, target_index: int) -> bool:
	## 备战席纯饰品 → 备战席上没带饰品的棋。每只最多 1 件。
	if host._phase != PHASE_SHOP and host._phase != PHASE_LINEUP:
		return false
	return host._memory.equip_loose_item_on_bench(item_index, target_index)


static func is_loose_item(piece: Dictionary) -> bool:
	return str(piece.get("unit_id", "")) == "" and str(piece.get("item_id", "")) != ""


static func auto_place_best(host) -> int:
	## 一键上阵：空位从备战席按战力从高到低填。返回实际上了几只。
	if host._phase != PHASE_SHOP and host._phase != PHASE_LINEUP:
		return 0
	var empty_slots: Array = []
	for slot in Board.SLOT_COUNT:
		if host._field[slot] == null:
			empty_slots.append(slot)
	if empty_slots.is_empty() or host._bench.is_empty():
		return 0
	var picks: Array = []
	for i in host._bench.size():
		if is_loose_item(host._bench[i]):
			continue
		picks.append({"i": i, "piece": host._bench[i], "power": host.piece_power(host._bench[i])})
	picks.sort_custom(func(a, b): return float(a["power"]) > float(b["power"]))
	var take := mini(empty_slots.size(), picks.size())
	var drop: Array = []
	for k in take:
		host._field[int(empty_slots[k])] = picks[k]["piece"]
		drop.append(int(picks[k]["i"]))
	drop.sort()
	drop.reverse()
	for i in drop:
		host._bench.remove_at(i)
	host._try_merge()
	return take


static func sell_field(host, slot: int) -> bool:
	if host._phase != PHASE_SHOP and host._phase != PHASE_LINEUP:
		return false
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	if host._field[slot] == null:
		return false
	var piece: Dictionary = host._field[slot]
	host._field[slot] = null
	host._gold += refund_for(host, piece)
	return true


static func sell_bench(host, index: int) -> bool:
	## 备战席出售：退款按本体重数算（1★ 1×、2★ 1×、3★ 2×，低于重攒成本）。
	if host._phase != PHASE_SHOP and host._phase != PHASE_LINEUP:
		return false
	if index < 0 or index >= host._bench.size():
		return false
	var piece: Dictionary = host._bench[index]
	host._bench.remove_at(index)
	host._gold += refund_for(host, piece)
	return true


static func sell_price_for(host, kind: String, index: int) -> int:
	## kind: "bench" | "field"
	if kind == "bench":
		if index < 0 or index >= host._bench.size():
			return 0
		return refund_for(host, host._bench[index])
	if kind == "field":
		if index < 0 or index >= Board.SLOT_COUNT or host._field[index] == null:
			return 0
		return refund_for(host, host._field[index] as Dictionary)
	return 0


static func refund_for(host, piece: Dictionary) -> int:
	var unit_id := str(piece.get("unit_id", ""))
	var def: Dictionary = host._catalog.get_unit(unit_id)
	var base := RunEconomy.price_for_rarity(str(def.get("rarity", "common")))
	return RunEconomy.sell_refund(base, int(piece.get("star", 1)), host._sell_refund_floor())


static func recall_field_to_bench(host, slot: int) -> bool:
	## 点场上再点空备战格：撤回备战席，不卖出。席满则失败且棋留原位。
	if host._phase != PHASE_SHOP and host._phase != PHASE_LINEUP:
		return false
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	if host._field[slot] == null:
		return false
	if host._bench.size() >= RunEconomy.bench_slot_count():
		return false
	var piece: Dictionary = host._field[slot]
	host._field[slot] = null
	host._bench.append(piece)
	host._try_merge()
	return true


static func move_field(host, from_slot: int, to_slot: int) -> bool:
	if not editable_distinct_slots(host, from_slot, to_slot):
		return false
	if host._field[from_slot] == null:
		return false
	if host._field[to_slot] != null:
		return swap_field(host, from_slot, to_slot)
	host._field[to_slot] = host._field[from_slot]
	host._field[from_slot] = null
	return true


static func swap_field(host, slot_a: int, slot_b: int) -> bool:
	if not editable_distinct_slots(host, slot_a, slot_b):
		return false
	if host._field[slot_a] == null or host._field[slot_b] == null:
		return false
	var tmp: Variant = host._field[slot_a]
	host._field[slot_a] = host._field[slot_b]
	host._field[slot_b] = tmp
	return true


static func editable_distinct_slots(host, slot_a: int, slot_b: int) -> bool:
	if host._phase != PHASE_SHOP and host._phase != PHASE_LINEUP:
		return false
	if slot_a < 0 or slot_a >= Board.SLOT_COUNT:
		return false
	if slot_b < 0 or slot_b >= Board.SLOT_COUNT:
		return false
	return slot_a != slot_b


static func try_merge(host) -> void:
	var safety := 0
	while safety < 32:
		safety += 1
		if not host._merge_once():
			return
