class_name DailyChallenge
extends RefCounted

## 每日挑战纯函数（core 层，不依赖 sim / view）：
## - 日期 → 确定性 seed（复用 RngStreams.derive_seed 命名流派生算法，不碰主线 rng 序列）
## - 本地日期键（跨日边界 / 时区偏移可测）
## - 当日最佳记录生成 / 归一化 / 只升不降合并
## 配置来自 data/daily/daily.json（固定关卡、标题、计分权重）；缺数据回落默认值。
## 记录结构：meta.daily_best[date] = {cleared, rounds, stars, leader, score}。

const RULES_PATH := "res://data/daily/daily.json"
## 每日 seed 的固定流派生主种子（改它 = 改全部每日挑战结果，属于破坏性契约变更）。
const MASTER_SEED := 20261221
const STREAM_PREFIX := "daily/"
const MAX_KEPT_DATES := 30
const DEFAULT_RULES := {
	"id": "daily_challenge",
	"stage_id": "stage_1",
	"title": "今日挑战",
	"score":
	{
		"clear_bonus": 1000,
		"win": 100,
		"round": 10,
		"star": 15,
		"heart": 5,
	},
}

static var _today_override: String = ""


## 规则配置：缺文件 / 缺字段回落默认值（不全信外部 JSON）。
static func rules() -> Dictionary:
	var parsed := GameAssets.json(RULES_PATH)
	var out := DEFAULT_RULES.duplicate(true)
	if parsed.is_empty():
		return out
	if str(parsed.get("id", "")) != "":
		out["id"] = str(parsed["id"])
	if str(parsed.get("stage_id", "")) != "":
		out["stage_id"] = str(parsed["stage_id"])
	if str(parsed.get("title", "")) != "":
		out["title"] = str(parsed["title"])
	var raw_score: Variant = parsed.get("score", null)
	if typeof(raw_score) == TYPE_DICTIONARY:
		var score_out: Dictionary = out["score"]
		for key in ["clear_bonus", "win", "round", "star", "heart"]:
			if (raw_score as Dictionary).has(key):
				score_out[key] = maxi(_as_int((raw_score as Dictionary)[key], 0), 0)
	return out


static func stage_id() -> String:
	return str(rules().get("stage_id", "stage_1"))


static func daily_id() -> String:
	return str(rules().get("id", "daily_challenge"))


## 每日挑战标题的唯一显示入口：当前语言的内容覆写（data/i18n/<locale>/content.json 的
## `daily.<id>.title`）优先，缺译 / 默认 zh_CN 用 data/daily/daily.json 的 `title`（缺数据回落「今日挑战」）。
## 界面文案表里不再重复 `title.daily`——要改标题只改数据表（或对应语言的 content.json）。
static func title() -> String:
	var raw := str(rules().get("title", "今日挑战"))
	return I18n.content_text("daily", daily_id(), "title", raw)


## 日期键 → 确定性 seed：同日期永远同值；不同日期独立。
static func seed_for_date(date_key: String) -> int:
	var derived := RngStreams.derive_seed(MASTER_SEED, STREAM_PREFIX + date_key)
	return maxi(derived, 1)


## 某 UTC 时刻 + 本地时区偏移（分钟，东八区 = 480）→ 本地日期键 YYYY-MM-DD。
static func date_key_for_unix(unix_time: int, utc_offset_minutes: int) -> String:
	var shifted := unix_time + utc_offset_minutes * 60
	var dt := Time.get_datetime_dict_from_unix_time(shifted)
	return (
		"%04d-%02d-%02d" % [int(dt.get("year", 0)), int(dt.get("month", 1)), int(dt.get("day", 1))]
	)


## 测试 / 抽帧用：把「今天」固定成某日期键（"YYYY-MM-DD"）；空串或非法值恢复系统时区当天。
## 只为可重复的 visual golden（标题「今日挑战 · MM-DD」跨天会变）与跨日测试，正常流程不调用。
static func override_today(date_key: String) -> void:
	_today_override = date_key if _is_date_key(date_key) else ""


## 系统本地日期键（按系统时区，不按 UTC）；override_today 设了固定日期时优先用它。
static func today_date_key() -> String:
	if _today_override != "":
		return _today_override
	var tz := Time.get_time_zone_from_system()
	var bias := _as_int(tz.get("bias", 0), 0)
	return date_key_for_unix(int(Time.get_unix_time_from_system()), bias)


## 日期键前一天（纯 UTC 日历运算，跨月/跨年由 unix 时间回退 86400s 保证）；非法键返回空串。
static func previous_date_key(date_key: String) -> String:
	if not _is_date_key(date_key):
		return ""
	var dt := Time.get_datetime_dict_from_datetime_string(date_key + "T00:00:00", false)
	var unix := Time.get_unix_time_from_datetime_dict(dt)
	return date_key_for_unix(int(unix) - 86400, 0)


## 每日挑战连签天数：从今天（今天还没打则从昨天）往前数连续有成绩记录的天数；没记录 = 0。
static func streak_days(daily_best_raw: Variant, today_key: String) -> int:
	var best: Dictionary = normalize_best_map(daily_best_raw)
	if not _is_date_key(today_key) or best.is_empty():
		return 0
	var cursor := today_key
	if not best.has(cursor):
		cursor = previous_date_key(today_key)
	var count := 0
	while cursor != "" and best.has(cursor) and count <= MAX_KEPT_DATES:
		count += 1
		cursor = previous_date_key(cursor)
	return count


## 由一局结果生成记录：{cleared, rounds, stars, leader, score}。
## input: {cleared, wins, rounds, stars, hearts, leader}。
static func make_record(input: Dictionary) -> Dictionary:
	var cleared := _as_bool(input.get("cleared", false))
	return {
		"cleared": cleared,
		"rounds": maxi(_as_int(input.get("rounds", 0), 0), 0),
		"stars": maxi(_as_int(input.get("stars", 0), 0), 0),
		"leader": str(input.get("leader", "")),
		"score": score_for(input),
	}


## 计分：通关加分 + 胜场 + 到达回合约 + 棋子星级和 + 剩余心；权重来自 daily.json。
static func score_for(input: Dictionary) -> int:
	var cfg: Dictionary = rules().get("score", {})
	var total := 0
	if _as_bool(input.get("cleared", false)):
		total += _as_int(cfg.get("clear_bonus", 0), 0)
	total += _as_int(cfg.get("win", 0), 0) * maxi(_as_int(input.get("wins", 0), 0), 0)
	total += _as_int(cfg.get("round", 0), 0) * maxi(_as_int(input.get("rounds", 0), 0), 0)
	total += _as_int(cfg.get("star", 0), 0) * maxi(_as_int(input.get("stars", 0), 0), 0)
	total += _as_int(cfg.get("heart", 0), 0) * maxi(_as_int(input.get("hearts", 0), 0), 0)
	return total


## 单条记录归一化：非字典 / 垃圾字段 → 空记录或安全默认值。
static func normalize_record(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	return {
		"cleared": _as_bool(d.get("cleared", false)),
		"rounds": maxi(_as_int(d.get("rounds", 0), 0), 0),
		"stars": maxi(_as_int(d.get("stars", 0), 0), 0),
		"leader": str(d.get("leader", "")),
		"score": maxi(_as_int(d.get("score", 0), 0), 0),
	}


## 是否应该用新记录替换旧记录（只升不降）：比 score，同分依次比 cleared / rounds / stars。
static func is_better(new_record: Dictionary, old_record: Dictionary) -> bool:
	if old_record.is_empty():
		return true
	var new_rec := normalize_record(new_record)
	var old_rec := normalize_record(old_record)
	var new_score := int(new_rec["score"])
	var old_score := int(old_rec["score"])
	if new_score != old_score:
		return new_score > old_score
	if bool(new_rec["cleared"]) != bool(old_rec["cleared"]):
		return bool(new_rec["cleared"])
	for key in ["rounds", "stars"]:
		if int(new_rec[key]) != int(old_rec[key]):
			return int(new_rec[key]) > int(old_rec[key])
	return false


## meta.daily_best 归一化：只留 YYYY-MM-DD 键 + 合法记录；坏数据 → 空字典。
static func normalize_best_map(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for key in (raw as Dictionary).keys():
		var date_key := str(key)
		if not _is_date_key(date_key):
			continue
		var rec := normalize_record((raw as Dictionary)[key])
		if rec.is_empty():
			continue
		out[date_key] = rec
	return out


## 纯函数合并：返回新 meta（旧 meta 不改），当日记录只升不降，日期表裁剪到最近 MAX_KEPT_DATES 天。
static func merge_best(meta: Dictionary, date_key: String, record: Dictionary) -> Dictionary:
	var out := meta.duplicate(true)
	var best_map := normalize_best_map(out.get("daily_best", {}))
	if _is_date_key(date_key):
		var rec := normalize_record(record)
		if not rec.is_empty():
			var existing: Dictionary = best_map.get(date_key, {})
			if existing.is_empty() or is_better(rec, existing):
				best_map[date_key] = rec
	var keys: Array = best_map.keys()
	keys.sort()
	while keys.size() > MAX_KEPT_DATES:
		best_map.erase(keys[0])
		keys.pop_front()
	out["daily_best"] = best_map
	return out


static func is_date_key(value: String) -> bool:
	## 合法日期键 YYYY-MM-DD（公开别名，供 core 其它层校验传入日期）。
	return _is_date_key(value)


static func _is_date_key(value: String) -> bool:
	if value.length() != 10:
		return false
	if value[4] != "-" or value[7] != "-":
		return false
	var digits := value.substr(0, 4) + value.substr(5, 2) + value.substr(8, 2)
	return digits.is_valid_int()


static func _as_bool(value: Variant) -> bool:
	return bool(value) if typeof(value) == TYPE_BOOL else false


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
