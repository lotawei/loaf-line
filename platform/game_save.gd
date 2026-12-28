class_name GameSave
extends RefCounted

## 应用层存档视图：设置 / 元进度（新手引导、战绩计数）/ 进行中的一趟。
## 只做数据规范化与槽位约定，不碰规则、不碰界面；底层由 SaveStore 落盘。
## 槽位：
##   settings → {sfx_muted, haptics, bgm_enabled, bgm_volume(0~100), locale, motion}
##   meta     → {tutorial_done, runs_started, runs_cleared, runs_lost, best_round,
##               unlocked_stages, daily_best, unlocks, coins}
##   daily_best → {YYYY-MM-DD: {cleared, rounds, stars, leader, score}}（每日挑战当日最佳，独立于主线 run 槽）
##   run      → {schema, snapshot}（RunLoop.export_state 的快照，断点续玩用）

const SLOT_SETTINGS := GameSaveSettings.SLOT_SETTINGS
const SLOT_META := GameSaveMeta.SLOT_META
const SLOT_RUN := "run"
const RUN_SCHEMA := 1

## bgm_volume 默认 60：比音效（0 dB / 100%）轻，旧存档缺字段时也落这个值。
const DEFAULT_BGM_VOLUME := GameSaveSettings.DEFAULT_BGM_VOLUME
## locale 只存用户偏好；是否可用（有表）由 LocalePrefs 在应用时判定，坏值回退默认。
const DEFAULT_LOCALE := GameSaveSettings.DEFAULT_LOCALE
const DEFAULT_SETTINGS := GameSaveSettings.DEFAULT_SETTINGS
const DEFAULT_META := GameSaveMeta.DEFAULT_META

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


func motion_enabled() -> bool:
	return GameSaveSettings.motion_enabled(self)


func set_motion_enabled(enabled: bool) -> void:
	GameSaveSettings.set_motion_enabled(self, enabled)


func locale() -> String:
	return GameSaveSettings.locale(self)


func set_locale(locale_id: String) -> void:
	GameSaveSettings.set_locale(self, locale_id)


# —— 元进度（引导 / 战绩 / 局外金币 / 每日最佳）：实现在 platform/game_save_meta.gd ——


func load_meta() -> Dictionary:
	return GameSaveMeta.load_meta(self)


func save_meta(meta: Dictionary) -> Error:
	return GameSaveMeta.save_meta(self, meta)


func tutorial_done() -> bool:
	return GameSaveMeta.tutorial_done(self)


func mark_tutorial_done() -> void:
	GameSaveMeta.mark_tutorial_done(self)


func record_run_started() -> void:
	GameSaveMeta.record_run_started(self)


func finish_run(cleared: bool, round_index: int, stage_id: String = "", wins: int = 0) -> Array:
	return GameSaveMeta.finish_run(self, cleared, round_index, stage_id, wins)


func add_coins(amount: int) -> int:
	return GameSaveMeta.add_coins(self, amount)


func spend_coins(amount: int) -> bool:
	return GameSaveMeta.spend_coins(self, amount)


func sync_unlocks() -> Array:
	return GameSaveMeta.sync_unlocks(self)


func unlocked_content() -> Array:
	return GameSaveMeta.unlocked_content(self)


func is_stage_unlocked(stage_id: String) -> bool:
	return GameSaveMeta.is_stage_unlocked(self, stage_id)


func daily_best(date_key: String) -> Dictionary:
	return GameSaveMeta.daily_best(self, date_key)


func record_daily_result(date_key: String, record: Dictionary) -> Dictionary:
	return GameSaveMeta.record_daily_result(self, date_key, record)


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


# —— 图鉴已遇见棋子（实现在 platform/game_save_collection.gd）——


func seen_units() -> Array:
	## 已遇见棋子 id（meta.seen_units，去重排序；老存档缺字段 → []）。
	return GameSaveCollection.seen_units(self)


func record_seen_units(ids: Array) -> Array:
	## 并入新遇见的棋子（去重排序；有新增才落盘），返回本次新增 id。
	return GameSaveCollection.record_seen_units(self, ids)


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
