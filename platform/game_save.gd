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

const SLOT_SETTINGS := "settings"
const SLOT_META := "meta"
const SLOT_RUN := "run"
const RUN_SCHEMA := 1

## bgm_volume 默认 60：比音效（0 dB / 100%）轻，旧存档缺字段时也落这个值。
const DEFAULT_BGM_VOLUME := 60
## locale 只存用户偏好；是否可用（有表）由 LocalePrefs 在应用时判定，坏值回退默认。
const DEFAULT_LOCALE := "zh_CN"
const DEFAULT_SETTINGS := {
	"sfx_muted": false,
	"haptics": true,
	"bgm_enabled": true,
	"bgm_volume": DEFAULT_BGM_VOLUME,
	"locale": DEFAULT_LOCALE,
}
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


# —— 设置 ——


func load_settings() -> Dictionary:
	var out: Dictionary = DEFAULT_SETTINGS.duplicate()
	var raw: Variant = store.load(SLOT_SETTINGS)
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = raw
	out["sfx_muted"] = _as_bool(d.get("sfx_muted", false), false)
	out["haptics"] = _as_bool(d.get("haptics", true), true)
	out["bgm_enabled"] = _as_bool(d.get("bgm_enabled", true), true)
	out["bgm_volume"] = _as_volume(d.get("bgm_volume", DEFAULT_BGM_VOLUME), DEFAULT_BGM_VOLUME)
	out["locale"] = _as_locale(d.get("locale", DEFAULT_LOCALE), DEFAULT_LOCALE)
	return out


func save_settings(settings: Dictionary) -> Error:
	var clean := {
		"sfx_muted": _as_bool(settings.get("sfx_muted", false), false),
		"haptics": _as_bool(settings.get("haptics", true), true),
		"bgm_enabled": _as_bool(settings.get("bgm_enabled", true), true),
		"bgm_volume":
		_as_volume(settings.get("bgm_volume", DEFAULT_BGM_VOLUME), DEFAULT_BGM_VOLUME),
		"locale": _as_locale(settings.get("locale", DEFAULT_LOCALE), DEFAULT_LOCALE),
	}
	return store.save(SLOT_SETTINGS, clean)


func sfx_muted() -> bool:
	return bool(load_settings().get("sfx_muted", false))


func set_sfx_muted(muted: bool) -> void:
	var settings := load_settings()
	settings["sfx_muted"] = muted
	save_settings(settings)


func haptics_enabled() -> bool:
	return bool(load_settings().get("haptics", true))


func set_haptics(enabled: bool) -> void:
	var settings := load_settings()
	settings["haptics"] = enabled
	save_settings(settings)


func bgm_enabled() -> bool:
	return bool(load_settings().get("bgm_enabled", true))


func set_bgm_enabled(enabled: bool) -> void:
	var settings := load_settings()
	settings["bgm_enabled"] = enabled
	save_settings(settings)


func bgm_volume() -> int:
	return int(load_settings().get("bgm_volume", DEFAULT_BGM_VOLUME))


func set_bgm_volume(percent: int) -> void:
	var settings := load_settings()
	settings["bgm_volume"] = clampi(percent, 0, 100)
	save_settings(settings)


func locale() -> String:
	return str(load_settings().get("locale", DEFAULT_LOCALE))


func set_locale(locale_id: String) -> void:
	## 只写偏好（规范化空串/垃圾值为默认）；真正切换语言并通知走 LocalePrefs.set_locale。
	var settings := load_settings()
	settings["locale"] = locale_id
	save_settings(settings)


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
	## 解锁列表归一化（关卡 / 局外内容通用）：只留非空字符串、去重、保持顺序；缺字段/垃圾值 → []。
	var out: Array = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for entry in value as Array:
		var stage_id := str(entry).strip_edges()
		if stage_id != "" and not out.has(stage_id):
			out.append(stage_id)
	return out


static func _as_bool(value: Variant, fallback: bool) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return fallback


static func _as_locale(value: Variant, fallback: String) -> String:
	## 语言偏好只做形状归一化（非空字符串、去首尾空白）；是否有表由 LocalePrefs 判定。
	if typeof(value) != TYPE_STRING:
		return fallback
	var locale_id := str(value).strip_edges()
	return locale_id if locale_id != "" else fallback


static func _as_volume(value: Variant, fallback: int) -> int:
	## 音量百分比统一夹到 0~100；缺失/垃圾值回落到 fallback。
	return clampi(_as_int(value, fallback), 0, 100)


static func _as_int(value: Variant, fallback: int) -> int:
	match typeof(value):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return int(value)
		TYPE_STRING:
			var s := str(value)
			if s.is_valid_int():
				return int(s)
		_:
			pass
	return fallback
