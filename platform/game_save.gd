class_name GameSave
extends RefCounted

## 应用层存档视图：设置 / 元进度（新手引导、战绩计数）/ 进行中的一趟。
## 只做数据规范化与槽位约定，不碰规则、不碰界面；底层由 SaveStore 落盘。
## 槽位：
##   settings → {sfx_muted, haptics, bgm_enabled, bgm_volume(0~100), locale}
##   meta     → {tutorial_done, runs_started, runs_cleared, runs_lost, best_round,
##               unlocked_stages, daily_best, unlocks, coins}
##   daily_best → {YYYY-MM-DD: {cleared, rounds, stars, leader, score}}（每日挑战当日最佳，独立于主线 run 槽）
##   run      → {schema, snapshot}（RunLoop.export_state 的快照，断点续玩用）

const SLOT_SETTINGS := GameSaveSettings.SLOT_SETTINGS
const SLOT_META := "meta"
const SLOT_RUN := "run"
const RUN_SCHEMA := 1

## bgm_volume 默认 60：比音效（0 dB / 100%）轻，旧存档缺字段时也落这个值。
const DEFAULT_BGM_VOLUME := GameSaveSettings.DEFAULT_BGM_VOLUME
## locale 只存用户偏好；是否可用（有表）由 LocalePrefs 在应用时判定，坏值回退默认。
const DEFAULT_LOCALE := GameSaveSettings.DEFAULT_LOCALE
const DEFAULT_SETTINGS := GameSaveSettings.DEFAULT_SETTINGS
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
}

var store: SaveStore


func _init(save_store: SaveStore = null) -> void:
	store = save_store if save_store != null else SaveStore.shared()


# —— 设置（实现在 platform/game_save_settings.gd；规范化在 platform/game_save_normalize.gd）——


func load_settings() -> Dictionary:
	return GameSaveSettings.load_settings(self)


func save_settings(settings: Dictionary) -> Error:
	return GameSaveSettings.save_settings(self, settings)


func sfx_muted() -> bool:
	return GameSaveSettings.sfx_muted(self)


func set_sfx_muted(muted: bool) -> void:
	GameSaveSettings.set_sfx_muted(self, muted)


func haptics_enabled() -> bool:
	return GameSaveSettings.haptics_enabled(self)


func set_haptics(enabled: bool) -> void:
	GameSaveSettings.set_haptics(self, enabled)


func bgm_enabled() -> bool:
	return GameSaveSettings.bgm_enabled(self)


func set_bgm_enabled(enabled: bool) -> void:
	GameSaveSettings.set_bgm_enabled(self, enabled)


func bgm_volume() -> int:
	return GameSaveSettings.bgm_volume(self)


func set_bgm_volume(percent: int) -> void:
	GameSaveSettings.set_bgm_volume(self, percent)


func locale() -> String:
	return GameSaveSettings.locale(self)


func set_locale(locale_id: String) -> void:
	GameSaveSettings.set_locale(self, locale_id)


# —— 元进度（新手引导 / 战绩统计，下一单引导直接用）——


func load_meta() -> Dictionary:
	var out: Dictionary = DEFAULT_META.duplicate()
	var raw: Variant = store.load(SLOT_META)
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = raw
	out["tutorial_done"] = _as_bool(d.get("tutorial_done", false), false)
	for key in ["runs_started", "runs_cleared", "runs_lost", "best_round"]:
		out[key] = maxi(_as_int(d.get(key, 0), 0), 0)
	out["unlocked_stages"] = _as_id_list(d.get("unlocked_stages", []))
	out["daily_best"] = DailyChallenge.normalize_best_map(d.get("daily_best", {}))
	out["unlocks"] = _as_id_list(d.get("unlocks", []))
	out["coins"] = maxi(_as_int(d.get("coins", 0), 0), 0)
	var owned := StallOffers.normalize_owned(d.get(StallOffers.META_OWNED, []))
	out[StallOffers.META_OWNED] = owned
	out[StallOffers.META_EQUIPPED] = StallOffers.normalize_equipped(
		owned, d.get(StallOffers.META_EQUIPPED, "")
	)
	return out


func save_meta(meta: Dictionary) -> Error:
	var owned := StallOffers.normalize_owned(meta.get(StallOffers.META_OWNED, []))
	var clean := {
		"tutorial_done": _as_bool(meta.get("tutorial_done", false), false),
		"runs_started": maxi(_as_int(meta.get("runs_started", 0), 0), 0),
		"runs_cleared": maxi(_as_int(meta.get("runs_cleared", 0), 0), 0),
		"runs_lost": maxi(_as_int(meta.get("runs_lost", 0), 0), 0),
		"best_round": maxi(_as_int(meta.get("best_round", 0), 0), 0),
		"unlocked_stages": _as_id_list(meta.get("unlocked_stages", [])),
		"daily_best": DailyChallenge.normalize_best_map(meta.get("daily_best", {})),
		"unlocks": _as_id_list(meta.get("unlocks", [])),
		"coins": maxi(_as_int(meta.get("coins", 0), 0), 0),
		StallOffers.META_OWNED: owned,
		StallOffers.META_EQUIPPED:
		StallOffers.normalize_equipped(owned, meta.get(StallOffers.META_EQUIPPED, "")),
	}
	return store.save(SLOT_META, clean)


func tutorial_done() -> bool:
	return bool(load_meta().get("tutorial_done", false))


func mark_tutorial_done() -> void:
	var meta := load_meta()
	meta["tutorial_done"] = true
	save_meta(meta)


func record_run_started() -> void:
	var meta := load_meta()
	meta["runs_started"] = int(meta.get("runs_started", 0)) + 1
	save_meta(meta)


func finish_run(cleared: bool, round_index: int, stage_id: String = "", wins: int = 0) -> Array:
	## 整趟结束（通关/失败）：记入 meta 并清掉进行中的一趟。
	## 通关时按关卡索引解锁下一关（stage_id 为空 = 旧调用方，不解锁）。
	## 同时按真实胜场入账局外金币（StallCoins.run_reward；旧调用方不传 wins 按 0 胜，
	## 通关仍拿 clear_bonus），并登记本次新解锁的局外内容（UnlockTable.sync），返回新解锁 id 列表。
	var meta := load_meta()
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
	save_meta(meta)
	clear_run()
	return new_ids


func add_coins(amount: int) -> int:
	## 局外金币入账（摊位用）：负数忽略，返回入账后余额。
	var gain := maxi(amount, 0)
	var meta := load_meta()
	var current := int(meta.get("coins", 0))
	if gain <= 0:
		return current
	meta["coins"] = current + gain
	save_meta(meta)
	return current + gain


func spend_coins(amount: int) -> bool:
	## 局外金币扣款：余额不足 / 负数 → 不扣返 false；0 → true；成功扣款落盘。
	if amount < 0:
		return false
	if amount == 0:
		return true
	var meta := load_meta()
	var current := int(meta.get("coins", 0))
	if current < amount:
		return false
	meta["coins"] = current - amount
	save_meta(meta)
	return true


# —— 摊位（阿橘的杂货摊）：拥有与佩戴称号（逻辑在 core/stall_offers.gd）——


func stall_owned() -> Array:
	## 已拥有商品 id（去重排序；老存档缺字段 → []）。
	return load_meta().get(StallOffers.META_OWNED, [])


func stall_equipped() -> String:
	## 当前佩戴称号 id（未佩戴 / 不在 owned → 空串）。
	return load_meta().get(StallOffers.META_EQUIPPED, "")


func stall_can_afford(offer_id: String) -> bool:
	## 余额够、未拥有、商品存在 → true。
	return StallOffers.can_afford(load_meta(), offer_id)


func stall_buy(offer_id: String) -> bool:
	## 购买：扣 coins 写 owned（不自动佩戴）；条件不满足不改 meta 返 false。
	var meta := load_meta()
	if not StallOffers.buy(meta, offer_id):
		return false
	save_meta(meta)
	return true


func stall_equip(offer_id: String) -> bool:
	## 佩戴：须已拥有；未拥有返 false 不改 meta。
	var meta := load_meta()
	if not StallOffers.equip(meta, offer_id):
		return false
	save_meta(meta)
	return true


func stall_unequip() -> bool:
	var meta := load_meta()
	StallOffers.unequip(meta)
	save_meta(meta)
	return true


func stall_equipped_title(args: Dictionary = {}) -> String:
	## 当前佩戴称号显示名（当前语言内容覆写）；未佩戴 → ""。
	return StallOffers.equipped_title(load_meta(), args)


func sync_unlocks() -> Array:
	## 按当前 meta 计数登记新解锁的局外内容（每日挑战等不经过 finish_run 的路径用）；
	## 返回本次新登记 id（无新增 → []，不落盘）。
	var meta := load_meta()
	var new_ids: Array = UnlockTable.sync(meta)
	if not new_ids.is_empty():
		save_meta(meta)
	return new_ids


func unlocked_content() -> Array:
	## 已登记解锁的局外内容 id（meta.unlocks；老存档缺字段 → []）。
	return load_meta().get("unlocks", [])


func is_stage_unlocked(stage_id: String) -> bool:
	return StageService.is_unlocked(stage_id, load_meta())


# —— 每日挑战当日最佳（只写 meta.daily_best，不碰主线 run 槽与战绩）——


func daily_best(date_key: String) -> Dictionary:
	## 某天的最佳记录；没有 / 坏数据 → {}。
	if date_key == "":
		return {}
	var best_map: Dictionary = load_meta().get("daily_best", {})
	if not best_map.has(date_key):
		return {}
	var raw: Variant = best_map.get(date_key, {})
	return DailyChallenge.normalize_record(raw)


func record_daily_result(date_key: String, record: Dictionary) -> Dictionary:
	## 合并当日最佳（只升不降）并落盘；返回保存后的当日记录（未替换时即旧记录）。
	if date_key == "":
		return {}
	var meta := load_meta()
	meta = DailyChallenge.merge_best(meta, date_key, record)
	save_meta(meta)
	var best_map: Dictionary = meta.get("daily_best", {})
	return DailyChallenge.normalize_record(best_map.get(date_key, {}))


# —— 进行中的一趟（断点续玩）——


func save_run(snapshot: Dictionary) -> Error:
	return store.save(SLOT_RUN, {"schema": RUN_SCHEMA, "snapshot": snapshot.duplicate(true)})


func load_run() -> Dictionary:
	var raw: Variant = store.load(SLOT_RUN)
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	var schema := _as_int(d.get("schema", 0), 0)
	if schema <= 0 or schema > RUN_SCHEMA:
		return {}
	var snap: Variant = d.get("snapshot", null)
	if typeof(snap) != TYPE_DICTIONARY:
		return {}
	return (snap as Dictionary).duplicate(true)


func has_run() -> bool:
	return not load_run().is_empty()


func clear_run() -> Error:
	return store.clear(SLOT_RUN)


static func _as_id_list(value: Variant) -> Array:
	return GameSaveNormalize.as_id_list(value)


static func _as_bool(value: Variant, fallback: bool) -> bool:
	return GameSaveNormalize.as_bool(value, fallback)


static func _as_locale(value: Variant, fallback: String) -> String:
	return GameSaveNormalize.as_locale(value, fallback)


static func _as_volume(value: Variant, fallback: int) -> int:
	return GameSaveNormalize.as_volume(value, fallback)


static func _as_int(value: Variant, fallback: int) -> int:
	return GameSaveNormalize.as_int(value, fallback)
