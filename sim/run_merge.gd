class_name RunMerge
extends RefCounted

## 升星合成块（原样从 sim/run_loop.gd 迁出，行为零变化）。
## 全 static，`host` 为 RunLoop 实例：动态读 `_bench` / `_field` / `_next_piece_uid` 并调
## `_make_piece` / `_receive_piece`（不写 `host: RunLoop` 以避免 class_name 循环引用，
## 同 sim/run_shop_actions.gd / sim/battle_targets.gd / sim/habit_field_objects.gd）。
## run_loop.gd 保留 `_merge_once` 同名薄委托，RunShopActions.try_merge / 测试调用路径不变；
## 不新增 public 入口、不搬 RNG 调用顺序、不改规则语义。

## RunLoop.MAX_STAR 的值（独立声明，避免反向引用 RunLoop 造成 class_name 循环）。
const MAX_STAR := 3


static func merge_once(host) -> bool:
	## 升星合并：同名同星凑够 RunEconomy.merge_copies() 张（2 合 1）→ 合出一张高一星。
	## 跨备战/场上一起数；3★ 封顶；合成体继承 1 件饰品，多余饰品回备战席。
	var copies := RunEconomy.merge_copies()
	var groups: Dictionary = {}
	for i in host._bench.size():
		var piece: Dictionary = host._bench[i]
		if RunShopActions.is_loose_item(piece):
			continue
		var key := "%s#%d" % [str(piece.get("unit_id", "")), int(piece.get("star", 1))]
		if not groups.has(key):
			groups[key] = {"bench": [], "field": []}
		groups[key]["bench"].append(i)
	for slot in Board.SLOT_COUNT:
		var piece: Variant = host._field[slot]
		if piece == null:
			continue
		var d: Dictionary = piece
		var key2 := "%s#%d" % [str(d.get("unit_id", "")), int(d.get("star", 1))]
		if not groups.has(key2):
			groups[key2] = {"bench": [], "field": []}
		groups[key2]["field"].append(slot)
	for key in groups.keys():
		var g: Dictionary = groups[key]
		var bench_idxs: Array = g["bench"]
		var field_slots: Array = g["field"]
		if bench_idxs.size() + field_slots.size() < copies:
			continue
		var parts := str(key).split("#")
		var unit_id := parts[0]
		var star := int(parts[1])
		if star >= MAX_STAR:
			continue
		var take_bench: Array = []
		var take_field: Array = []
		for idx in bench_idxs:
			if take_bench.size() + take_field.size() >= copies:
				break
			take_bench.append(idx)
		for slot in field_slots:
			if take_bench.size() + take_field.size() >= copies:
				break
			take_field.append(slot)
		if take_bench.size() + take_field.size() < copies:
			continue
		take_bench.sort()
		var inherited_items: Array = []
		for idx_b in take_bench:
			var bp: Dictionary = host._bench[int(idx_b)]
			var iid := str(bp.get("item_id", ""))
			if iid != "":
				inherited_items.append(iid)
		for slot_f in take_field:
			var fp: Dictionary = host._field[int(slot_f)]
			var iid2 := str(fp.get("item_id", ""))
			if iid2 != "":
				inherited_items.append(iid2)
		for i in range(take_bench.size() - 1, -1, -1):
			host._bench.remove_at(int(take_bench[i]))
		for slot in take_field:
			host._field[int(slot)] = null
		var merged: Dictionary = host._make_piece(unit_id, star + 1)
		if not inherited_items.is_empty():
			merged["item_id"] = str(inherited_items[0])
			## 多余饰品回备战席（允许软溢出），不装到场上其他棋。
			for extra_i in range(1, inherited_items.size()):
				(
					host
					. _bench
					. append(
						{
							"unit_id": "",
							"star": 0,
							"uid": host._next_piece_uid,
							"item_id": str(inherited_items[extra_i]),
							"bandage": false,
							"mood_fed": false,
							"mood_yawned": false,
						}
					)
				)
				host._next_piece_uid += 1
		if not take_field.is_empty():
			host._field[int(take_field[0])] = merged
		elif host._bench.size() < RunEconomy.bench_slot_count():
			host._bench.append(merged)
		else:
			host._receive_piece(merged)
		return true
	return false
