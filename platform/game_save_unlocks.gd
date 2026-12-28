class_name GameSaveUnlocks
extends RefCounted

## GameSave 的每日最佳 / 解锁登记块：全 static，`host` 为 GameSave 实例动态读
## `host.store` 并调 `host.load_meta()` / `host.save_meta()`；不反向引用 GameSave /
## GameSaveMeta 避免 class_name 循环。宿主 GameSaveMeta 留 5 个同名 static 薄委托。


static func sync_unlocks(host: Variant) -> Array:
	## 按当前 meta 计数登记新解锁的局外内容（每日挑战等不经过 finish_run 的路径用）；
	## 返回本次新登记 id（无新增 → []，不落盘）。
	var meta: Dictionary = host.load_meta()
	var new_ids: Array = UnlockTable.sync(meta)
	if not new_ids.is_empty():
		host.save_meta(meta)
	return new_ids


static func unlocked_content(host: Variant) -> Array:
	## 已登记解锁的局外内容 id（meta.unlocks；老存档缺字段 → []）。
	return host.load_meta().get("unlocks", [])


static func is_stage_unlocked(host: Variant, stage_id: String) -> bool:
	return StageService.is_unlocked(stage_id, host.load_meta())


static func daily_best(host: Variant, date_key: String) -> Dictionary:
	## 某天的最佳记录；没有 / 坏数据 → {}。
	if date_key == "":
		return {}
	var best_map: Dictionary = host.load_meta().get("daily_best", {})
	if not best_map.has(date_key):
		return {}
	var raw: Variant = best_map.get(date_key, {})
	return DailyChallenge.normalize_record(raw)


static func record_daily_result(host: Variant, date_key: String, record: Dictionary) -> Dictionary:
	## 合并当日最佳（只升不降）并落盘；返回保存后的当日记录（未替换时即旧记录）。
	if date_key == "":
		return {}
	var meta: Dictionary = host.load_meta()
	meta = DailyChallenge.merge_best(meta, date_key, record)
	host.save_meta(meta)
	var best_map: Dictionary = meta.get("daily_best", {})
	return DailyChallenge.normalize_record(best_map.get(date_key, {}))
