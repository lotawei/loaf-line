class_name GameSaveCollection
extends RefCounted

## GameSave 的图鉴收集块（meta.seen_units 已遇见 / meta.star3_units 曾升到 3★）：全 static，`host` 为 GameSave 实例
## 动态读 `host.load_meta()` / 调 `host.save_meta(meta)`；不反向引用 GameSave、不碰节点。
## 只做集合并入（去重排序，走 GameSaveNormalize.as_sorted_id_list）；「仅 pool_24 计入」由调用方
## 经 CodexCollection.filter_pool 过滤，本块不管棋子池表。


static func seen_units(host: Variant) -> Array:
	## 已遇见棋子 id（已规范化排序；老存档缺字段 → []）。
	var raw: Variant = host.load_meta().get("seen_units", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return GameSaveNormalize.as_sorted_id_list(raw as Array)


static func record_seen_units(host: Variant, ids: Array) -> Array:
	## 并入新遇见的棋子：有真正新增才落盘，返回本次新增 id（排序）；无新增 → [] 不写盘。
	var meta: Dictionary = host.load_meta()
	var current: Array = meta.get("seen_units", [])
	var merged := GameSaveNormalize.as_sorted_id_list(current + ids)
	if merged == current:
		return []
	var added: Array = []
	for uid in merged:
		if not current.has(uid):
			added.append(uid)
	meta["seen_units"] = merged
	host.save_meta(meta)
	return added


static func star3_units(host: Variant) -> Array:
	## 曾升到 3★ 的棋子 id（已规范化排序；老存档缺字段 → []）。
	var raw: Variant = host.load_meta().get("star3_units", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return GameSaveNormalize.as_sorted_id_list(raw as Array)


static func record_star3_units(host: Variant, ids: Array) -> Array:
	## 并入曾升到 3★ 的棋子：有真正新增才落盘，返回本次新增 id（排序）；无新增 → [] 不写盘。
	var meta: Dictionary = host.load_meta()
	var current: Array = meta.get("star3_units", [])
	var merged := GameSaveNormalize.as_sorted_id_list(current + ids)
	if merged == current:
		return []
	var added: Array = []
	for uid in merged:
		if not current.has(uid):
			added.append(uid)
	meta["star3_units"] = merged
	host.save_meta(meta)
	return added
