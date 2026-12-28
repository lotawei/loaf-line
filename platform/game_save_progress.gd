class_name GameSaveProgress
extends RefCounted

## GameSave 的局外金币/战绩记数块：全 static，host 为 GameSave（动态调 load_meta/save_meta/clear_run），不反向引用。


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
	var meta: Dictionary = host.load_meta()
	if cleared:
		meta["runs_cleared"] = int(meta.get("runs_cleared", 0)) + 1
		if stage_id != "":
			meta = StageService.mark_cleared(meta, stage_id)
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
