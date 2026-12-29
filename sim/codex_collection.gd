class_name CodexCollection
extends RefCounted

## 图鉴收集目标（队列 `codex-collection-goal`）：只读派生，不改规则、不写存档。
## 已遇见棋子 = `meta.seen_units` ∩ `pool_24`（见 `RosterCatalog.pool_ids("pool_24")`）；
## 老存档缺 `seen_units` → 0/24；未遇见不隐藏立绘、不锁可达性（24 只全员可看）。

const POOL_ID := "pool_24"
const ITEM_DIR := "res://data/items"


static func pool_ids() -> Array:
	return RosterCatalog.pool_ids(POOL_ID)


static func total() -> int:
	return pool_ids().size()


static func filter_pool(ids: Array) -> Array:
	## 只留 pool_24 内的 id：去重 + 字典序排序（「仅 pool_24 计入」的唯一过滤点）。
	var pool: Array = pool_ids()
	var out: Array = []
	for raw in ids:
		var uid := str(raw)
		if uid == "" or out.has(uid) or not pool.has(uid):
			continue
		out.append(uid)
	out.sort()
	return out


static func seen_ids(meta: Dictionary) -> Array:
	## 已遇见且仍在池内的棋子 id（排序）；坏字段 / 老存档 → []。
	var raw: Variant = meta.get("seen_units", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return filter_pool(raw as Array)


static func collected_count(meta: Dictionary) -> int:
	return seen_ids(meta).size()


static func is_seen(meta: Dictionary, unit_id: String) -> bool:
	return seen_ids(meta).has(unit_id)


static func is_full(meta: Dictionary) -> bool:
	var count := total()
	return count > 0 and collected_count(meta) >= count


static func item_pool_ids() -> Array:
	## 图鉴饰品池（data/items/*.json 全部 12 件 id，排序、去重）；目录缺失 → [] 不报错。
	var out: Array = []
	var dir := DirAccess.open(ITEM_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var path := ITEM_DIR.path_join(file_name)
			if GameAssets.exists(path):
				var def: Dictionary = GameAssets.json(path)
				var item_id := str(def.get("id", ""))
				if item_id != "" and not out.has(item_id):
					out.append(item_id)
		file_name = dir.get_next()
	out.sort()
	return out


static func item_total() -> int:
	return item_pool_ids().size()


static func item_filter_pool(ids: Array) -> Array:
	## 只留 data/items 池内的 id：去重 + 字典序排序（「仅 12 件池计入」的唯一过滤点）。
	var pool: Array = item_pool_ids()
	var out: Array = []
	for raw in ids:
		var item_id := str(raw)
		if item_id == "" or out.has(item_id) or not pool.has(item_id):
			continue
		out.append(item_id)
	out.sort()
	return out


static func item_seen_ids(meta: Dictionary) -> Array:
	## 已遇见且仍在饰品池内的 id（排序）；坏字段 / 老存档 → []。
	var raw: Variant = meta.get("seen_items", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return item_filter_pool(raw as Array)


static func item_collected_count(meta: Dictionary) -> int:
	return item_seen_ids(meta).size()


static func item_is_seen(meta: Dictionary, item_id: String) -> bool:
	return item_seen_ids(meta).has(item_id)


static func item_is_full(meta: Dictionary) -> bool:
	var count := item_total()
	return count > 0 and item_collected_count(meta) >= count


static func star3_ids(meta: Dictionary) -> Array:
	## 曾升到 3★ 且仍在池内的棋子 id（排序）；坏字段 / 老存档 → []。
	var raw: Variant = meta.get("star3_units", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return filter_pool(raw as Array)


static func star3_count(meta: Dictionary) -> int:
	return star3_ids(meta).size()


static func is_star3(meta: Dictionary, unit_id: String) -> bool:
	return star3_ids(meta).has(unit_id)
