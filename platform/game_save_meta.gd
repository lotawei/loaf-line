class_name GameSaveMeta
extends RefCounted

## GameSave 的元进度块（新手引导 / 战绩统计 / 局外金币 / 每日最佳 / 解锁登记 / 已遇见棋子）：
## 全 static，`host` 为 GameSave 实例：动态读 `host.store` 并调 `host.clear_run`（不写具体类型以避免
## class_name 循环引用）。字段规范化走 GameSaveNormalize（不反向引用 GameSave）；宿主留 const 别名与薄委托。

const SLOT_META := "meta"
const DEFAULT_META := {
	"tutorial_done": false,
	"runs_started": 0,
	"runs_cleared": 0,
	"runs_lost": 0,
	"best_round": 0,
	"unlocked_stages": [],
	"daily_best": {},
	"unlocks": [],
	"coins": 0,
	"stall_owned": [],
	"stall_equipped": "",
	"seen_units": [],
}


static func load_meta(host: Variant) -> Dictionary:
	var raw: Variant = host.store.load(SLOT_META)
	if typeof(raw) != TYPE_DICTIONARY:
		return DEFAULT_META.duplicate()
	return _normalize_meta(raw as Dictionary)


static func save_meta(host: Variant, meta: Dictionary) -> Error:
	return host.store.save(SLOT_META, _normalize_meta(meta))


static func tutorial_done(host: Variant) -> bool:
	return bool(host.load_meta().get("tutorial_done", false))


static func mark_tutorial_done(host: Variant) -> void:
	var meta: Dictionary = host.load_meta()
	meta["tutorial_done"] = true
	host.save_meta(meta)


static func record_run_started(host: Variant) -> void:
	var meta: Dictionary = host.load_meta()
	meta["runs_started"] = int(meta.get("runs_started", 0)) + 1
	host.save_meta(meta)


static func finish_run(
	host: Variant, cleared: bool, round_index: int, stage_id: String = "", wins: int = 0
) -> Array:
	## 整趟结束（通关/失败）：记入 meta 并清掉进行中的一趟；通关时按关卡索引解锁下一关
	## （stage_id 为空 = 旧调用方，不解锁），按真实胜场入账局外金币（StallCoins.run_reward；
	## 旧调用方不传 wins 按 0 胜，通关仍拿 clear_bonus），登记新解锁内容并返回新解锁 id 列表。
	var meta: Dictionary = host.load_meta()
	if cleared:
		meta["runs_cleared"] = int(meta.get("runs_cleared", 0)) + 1
		if stage_id != "":
			for unlock_id in StageService.stages_unlocked_by(stage_id):
				meta = StageService.unlock_stage(meta, unlock_id)
	else:
		meta["runs_lost"] = int(meta.get("runs_lost", 0)) + 1
	meta["best_round"] = maxi(int(meta.get("best_round", 0)), round_index)
	meta["coins"] = int(meta.get("coins", 0)) + StallCoins.run_reward(cleared, wins)
	var new_ids: Array = UnlockTable.sync(meta)
	host.save_meta(meta)
	host.clear_run()
	return new_ids


static func add_coins(host: Variant, amount: int) -> int:
	## 局外金币入账（摊位用）：负数忽略，返回入账后余额。
	var gain := maxi(amount, 0)
	var meta: Dictionary = host.load_meta()
	var current := int(meta.get("coins", 0))
	if gain <= 0:
		return current
	meta["coins"] = current + gain
	host.save_meta(meta)
	return current + gain


static func spend_coins(host: Variant, amount: int) -> bool:
	## 局外金币扣款：余额不足 / 负数 → 不扣返 false；0 → true；成功扣款落盘。
	if amount < 0:
		return false
	if amount == 0:
		return true
	var meta: Dictionary = host.load_meta()
	var current := int(meta.get("coins", 0))
	if current < amount:
		return false
	meta["coins"] = current - amount
	host.save_meta(meta)
	return true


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


static func _normalize_meta(src: Dictionary) -> Dictionary:
	## load_meta / save_meta 共用的字段规范化（键顺序与 DEFAULT_META 一致）。
	var owned := StallOffers.normalize_owned(src.get(StallOffers.META_OWNED, []))
	var out: Dictionary = {
		"tutorial_done": GameSaveNormalize.as_bool(src.get("tutorial_done", false), false),
		"runs_started": maxi(GameSaveNormalize.as_int(src.get("runs_started", 0), 0), 0),
		"runs_cleared": maxi(GameSaveNormalize.as_int(src.get("runs_cleared", 0), 0), 0),
		"runs_lost": maxi(GameSaveNormalize.as_int(src.get("runs_lost", 0), 0), 0),
		"best_round": maxi(GameSaveNormalize.as_int(src.get("best_round", 0), 0), 0),
		"unlocked_stages": GameSaveNormalize.as_id_list(src.get("unlocked_stages", [])),
		"daily_best": DailyChallenge.normalize_best_map(src.get("daily_best", {})),
		"unlocks": GameSaveNormalize.as_id_list(src.get("unlocks", [])),
		"coins": maxi(GameSaveNormalize.as_int(src.get("coins", 0), 0), 0),
		StallOffers.META_OWNED: owned,
		StallOffers.META_EQUIPPED:
		StallOffers.normalize_equipped(owned, src.get(StallOffers.META_EQUIPPED, "")),
		"seen_units": GameSaveNormalize.as_sorted_id_list(src.get("seen_units", [])),
	}
	return out
