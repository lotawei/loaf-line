class_name RunItems
extends RefCounted

## 饰品发放 / 自动穿戴 / 散件佩戴（毛线球、暖垫、鱼干等纯饰品 → 棋子）。
## 原样从 sim/run_memory.gd 迁出（行为零变化）。全 static，`host` 为 run_memory 实例：
## 动态读 `host.r._bench` / `_field` / `_item_catalog` / `_next_piece_uid` 并调 `host.r.piece_power`
## （host 不标宿主类型，避免 class_name 循环引用，同 sim/item_activations.gd）。
## run_memory.gd 保留同名薄委托，run_loop.gd / run_shop_actions.gd / 既有测试调用路径不变。


static func make_item_offer(host, item_id: String) -> Dictionary:
	var item: Dictionary = host.r._item_catalog.get_item(item_id)
	return {
		"unit_id": "",
		"item_id": item_id,
		"name": str(item.get("name", item_id)),
		"star": 0,
		"price": int(item.get("price", 2)),
		"sold": false,
		"frozen": false,
	}


static func receive_item(host, item_id: String) -> Dictionary:
	## 买到饰品：先作为散件进备战席（软溢出，不丢饰品），再尝试自动穿戴。
	## 返回 auto_equip_item 的结果，供表现层出提示条；装不上就留着等玩家手动点。
	if item_id == "":
		return _equip_result("no_item")
	var bench: Array = host.r._bench
	bench.append(_make_loose_item(host, item_id))
	if not host._run_items_seen.has(item_id):
		host._run_items_seen.append(item_id)
	host.r._next_piece_uid += 1
	return auto_equip_item(host, bench.size() - 1)


static func _make_loose_item(host, item_id: String) -> Dictionary:
	## 纯饰品散件：没有棋子，只有一个 item_id；备战席满也追加（界面画溢出格）。
	return {
		"unit_id": "",
		"star": 0,
		"uid": host.r._next_piece_uid,
		"item_id": item_id,
		"bandage": false,
		"mood_fed": false,
		"mood_yawned": false
	}


static func _equip_result(reason: String) -> Dictionary:
	## 自动穿戴的统一返回形状：装没装上、装到哪儿、哪只棋、为什么（UI 文案用）。
	return {
		"equipped": false,
		"target_side": "",
		"target_index": -1,
		"unit_id": "",
		"item_id": "",
		"reason": reason,
	}


static func item_slots_used(piece: Dictionary) -> int:
	## 已占用的饰品槽数。棋子数据目前只有单个 item_id 槽（上限见 RunLoop.MAX_ITEMS_PER_UNIT），
	## 用「数量」表达而不是散落的 != "" 判断：将来扩成多槽只改这里。
	return 1 if str(piece.get("item_id", "")) != "" else 0


static func has_free_item_slot(piece: Dictionary) -> bool:
	## 能接新饰品的棋子：必须是真的棋子，且没到 RunLoop.MAX_ITEMS_PER_UNIT。
	if str(piece.get("unit_id", "")) == "":
		return false
	return item_slots_used(piece) < RunLoop.MAX_ITEMS_PER_UNIT


static func auto_equip_item(host, item_index: int) -> Dictionary:
	## 买入饰品后的自动穿戴：① 场上棋子按战力降序 ② 备战席棋子按战力降序 ③ 都无空槽就留备战席。
	## 只挑目标，不改买价 / 饰品效果 / 战力公式；手动「先点散件再点棋子」路径独立保留。
	var out := _equip_result("")
	var bench: Array = host.r._bench
	if item_index < 0 or item_index >= bench.size():
		out["reason"] = "no_item"
		return out
	var item: Dictionary = bench[item_index]
	if not _is_loose_item(item):
		out["reason"] = "not_loose"
		return out
	var item_id := str(item.get("item_id", ""))
	out["item_id"] = item_id
	var field_slot := _best_field_item_target(host)
	if field_slot >= 0:
		var field: Array = host.r._field
		var field_piece: Dictionary = field[field_slot]
		field_piece["item_id"] = item_id
		field[field_slot] = field_piece
		bench.remove_at(item_index)
		out["equipped"] = true
		out["target_side"] = "field"
		out["target_index"] = field_slot
		out["unit_id"] = str(field_piece.get("unit_id", ""))
		return out
	var bench_index := _best_bench_item_target(host, item_index)
	if bench_index >= 0:
		var bench_piece: Dictionary = bench[bench_index]
		bench_piece["item_id"] = item_id
		bench[bench_index] = bench_piece
		bench.remove_at(item_index)
		out["equipped"] = true
		out["target_side"] = "bench"
		## 散件被移除后，目标格下标可能前移一格：报给界面的是「眼下」的位置。
		out["target_index"] = bench_index if bench_index < item_index else bench_index - 1
		out["unit_id"] = str(bench_piece.get("unit_id", ""))
		return out
	out["reason"] = "all_full" if _has_any_item_candidate(host) else "no_unit"
	return out


static func _best_field_item_target(host) -> int:
	## 场上战力最高的空槽棋子；同战力取更靠前的格子（遍历用严格大于，顺序稳定）。
	var best := -1
	var best_power := -1.0
	var field: Array = host.r._field
	for slot in Board.SLOT_COUNT:
		var piece: Variant = field[slot]
		if piece == null:
			continue
		if not has_free_item_slot(piece as Dictionary):
			continue
		var power: float = host.r.piece_power(piece as Dictionary)
		if power > best_power:
			best = slot
			best_power = power
	return best


static func _best_bench_item_target(host, skip_index: int) -> int:
	## 备战席战力最高的空槽棋子（跳过刚买进来的那格散件）。
	var best := -1
	var best_power := -1.0
	var bench: Array = host.r._bench
	for i in bench.size():
		if i == skip_index:
			continue
		var piece: Dictionary = bench[i]
		if not has_free_item_slot(piece):
			continue
		var power: float = host.r.piece_power(piece)
		if power > best_power:
			best = i
			best_power = power
	return best


static func _has_any_item_candidate(host) -> bool:
	## 区分「一只棋子都没有」和「有棋子但槽全满」，两种情况 UI 文案可以一样，原因要能测。
	var field: Array = host.r._field
	for slot in Board.SLOT_COUNT:
		var piece: Variant = field[slot]
		if piece != null and str((piece as Dictionary).get("unit_id", "")) != "":
			return true
	var bench: Array = host.r._bench
	for i in bench.size():
		if str((bench[i] as Dictionary).get("unit_id", "")) != "":
			return true
	return false


static func _is_loose_item(piece: Dictionary) -> bool:
	return str(piece.get("unit_id", "")) == "" and str(piece.get("item_id", "")) != ""


static func equip_loose_item_on_field(host, item_index: int, slot: int) -> bool:
	## 纯饰品装到场上该格的棋：目标须是棋子且没带饰品；空格或已带饰品则拒绝，饰品留在备战席。
	var bench: Array = host.r._bench
	if item_index < 0 or item_index >= bench.size():
		return false
	var field: Array = host.r._field
	if slot < 0 or slot >= Board.SLOT_COUNT or field[slot] == null:
		return false
	var item: Dictionary = bench[item_index]
	var target: Dictionary = field[slot]
	if not _is_loose_item(item):
		return false
	if str(target.get("unit_id", "")) == "" or str(target.get("item_id", "")) != "":
		return false
	target["item_id"] = str(item.get("item_id", ""))
	field[slot] = target
	bench.remove_at(item_index)
	return true


static func equip_loose_item_on_bench(host, item_index: int, target_index: int) -> bool:
	## 纯饰品装到备战席另一格的棋：目标须是棋子且没带饰品。
	var bench: Array = host.r._bench
	if item_index < 0 or item_index >= bench.size():
		return false
	if target_index < 0 or target_index >= bench.size() or target_index == item_index:
		return false
	var item: Dictionary = bench[item_index]
	var target: Dictionary = bench[target_index]
	if not _is_loose_item(item) or _is_loose_item(target):
		return false
	if str(target.get("unit_id", "")) == "" or str(target.get("item_id", "")) != "":
		return false
	target["item_id"] = str(item.get("item_id", ""))
	bench[target_index] = target
	bench.remove_at(item_index)
	return true


static func place_forced_item_offer(host, item_id: String) -> void:
	## 实现统一在 ShopRoller（货架抽取核心）；这里保留旧入口供事件流程调用。
	ShopRoller.place_forced_item_offer(host.r._shop, item_id, Callable(host, "make_item_offer"))
