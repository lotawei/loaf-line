class_name CodexCollection
extends RefCounted

## 图鉴收集目标（队列 `codex-collection-goal`）：只读派生，不改规则、不写存档。
## 已遇见棋子 = `meta.seen_units` ∩ `pool_24`（见 `RosterCatalog.pool_ids("pool_24")`）；
## 老存档缺 `seen_units` → 0/24；未遇见不隐藏立绘、不锁可达性（24 只全员可看）。

const POOL_ID := "pool_24"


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
