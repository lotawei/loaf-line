class_name GameSaveMeta
extends RefCounted

## GameSave 的元进度块（新手引导 / 战绩统计 / 局外金币）：全 static，`host` 为 GameSave 实例
## 动态读 `host.store` 并调 `host.clear_run`；每日最佳 / 解锁登记在 platform/game_save_unlocks.gd。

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
	## 整趟结束：记 meta、通关解锁下一关（stage_id 空不解锁）、入账局外金币、清 run、返回新解锁 id。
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
	var gain := maxi(amount, 0)
	var meta: Dictionary = host.load_meta()
	var current := int(meta.get("coins", 0))
	if gain <= 0:
		return current
	meta["coins"] = current + gain
	host.save_meta(meta)
	return current + gain


static func spend_coins(host: Variant, amount: int) -> bool:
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
	return GameSaveUnlocks.sync_unlocks(host)


static func unlocked_content(host: Variant) -> Array:
	return GameSaveUnlocks.unlocked_content(host)


static func is_stage_unlocked(host: Variant, stage_id: String) -> bool:
	return GameSaveUnlocks.is_stage_unlocked(host, stage_id)


static func daily_best(host: Variant, date_key: String) -> Dictionary:
	return GameSaveUnlocks.daily_best(host, date_key)


static func record_daily_result(host: Variant, date_key: String, record: Dictionary) -> Dictionary:
	return GameSaveUnlocks.record_daily_result(host, date_key, record)


static func _normalize_meta(src: Dictionary) -> Dictionary:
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
