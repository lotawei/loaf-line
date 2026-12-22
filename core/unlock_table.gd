class_name UnlockTable
extends RefCounted

## 局外解锁表（core 层纯函数，不依赖 sim / view）：
## 条目来自 data/meta/unlocks.json，按 meta 累计计数（通关 / 失败 / 出发 / 每日挑战通关）
## 解锁图鉴「手记」彩蛋——只给文本内容，不给任何数值 / 掉落 / 属性成长。
## 真值来源 = meta 计数派生（is_satisfied）；meta["unlocks"] 只记录已登记（已提示过）的 id，
## 让 sync() 能返回「本次新解锁」给提示层，并兼容老存档（缺 unlocks 字段也按派生判定）。
## 3 位带队人与 24 只棋子始终默认可用，本表不参与选人/选关/商店规则。

const TABLE_PATH := "res://data/meta/unlocks.json"
const META_KEY := "unlocks"
const METRIC_RUNS_CLEARED := "runs_cleared"
const METRIC_RUNS_LOST := "runs_lost"
const METRIC_RUNS_STARTED := "runs_started"
const METRIC_DAILY_CLEARED := "daily_cleared"
const DEFAULT_COUNT := 1


## 指标表 {metric: {label, unit}}；缺文件 → {}。
static func metrics() -> Dictionary:
	var raw: Variant = GameAssets.json(TABLE_PATH).get("metrics", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	return (raw as Dictionary).duplicate(true)


## 条目列表（归一化后）：[{id, title, body, unit_id, metric, count}]；坏字段跳过，缺文件 → []。
static func entries() -> Array:
	var parsed := GameAssets.json(TABLE_PATH)
	var raw: Variant = parsed.get("entries", [])
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw as Array:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var id := str(d.get("id", "")).strip_edges()
		if id == "" or _has_id(out, id):
			continue
		var req: Variant = d.get("require", {})
		if typeof(req) != TYPE_DICTIONARY:
			continue
		var metric := str((req as Dictionary).get("metric", "")).strip_edges()
		var count := int((req as Dictionary).get("count", DEFAULT_COUNT))
		if metric == "" or count < 1:
			continue
		(
			out
			. append(
				{
					"id": id,
					"title": str(d.get("title", id)),
					"body": str(d.get("body", "")),
					"unit_id": str(d.get("unit_id", "")),
					"metric": metric,
					"count": count,
				}
			)
		)
	return out


static func ids() -> Array:
	var out: Array = []
	for entry in entries():
		out.append(str(entry.get("id", "")))
	return out


static func entry(entry_id: String) -> Dictionary:
	if entry_id == "":
		return {}
	for item in entries():
		if str(item.get("id", "")) == entry_id:
			return item
	return {}


## 指标当前累计值（只读 meta；坏数据按 0）。
static func metric_value(metric: String, meta: Dictionary) -> int:
	match metric:
		METRIC_RUNS_CLEARED:
			return maxi(_as_int(meta.get("runs_cleared", 0)), 0)
		METRIC_RUNS_LOST:
			return maxi(_as_int(meta.get("runs_lost", 0)), 0)
		METRIC_RUNS_STARTED:
			return maxi(_as_int(meta.get("runs_started", 0)), 0)
		METRIC_DAILY_CLEARED:
			return _daily_cleared_days(meta)
	return 0


## 派生判定：meta 计数是否已达标（老存档 / 未登记 unlocks 同样认）。
static func is_satisfied(entry_data: Dictionary, meta: Dictionary) -> bool:
	var count := maxi(int(entry_data.get("count", DEFAULT_COUNT)), 1)
	return metric_value(str(entry_data.get("metric", "")), meta) >= count


## 已解锁（= 派生达标）。UI 只读这个；meta["unlocks"] 只是已登记列表。
static func is_unlocked(entry_data: Dictionary, meta: Dictionary) -> bool:
	return is_satisfied(entry_data, meta)


static func unlocked_count(meta: Dictionary) -> int:
	var n := 0
	for item in entries():
		if is_satisfied(item, meta):
			n += 1
	return n


## 锁定提示：「还差 2 次通关」；已解锁 → ""。
static func progress_text(entry_data: Dictionary, meta: Dictionary) -> String:
	var count := maxi(int(entry_data.get("count", DEFAULT_COUNT)), 1)
	var cur := metric_value(str(entry_data.get("metric", "")), meta)
	if cur >= count:
		return ""
	var metric := str(entry_data.get("metric", ""))
	var gap := count - cur
	var keyed := "unlock.progress." + metric
	if I18n.has(keyed):
		return I18n.t(keyed, {"count": gap})
	var m: Dictionary = metrics().get(metric, {})
	var unit := str(m.get("unit", "次"))
	var label := str(m.get("label", metric))
	return I18n.t("unlock.progress", {"count": gap, "unit": unit, "label": label})


## 把本次新达标（派生已满足但 meta["unlocks"] 还没登记）的 id 追加进 meta["unlocks"]，
## 原地改 meta 并返回新登记 id 列表（按表内顺序）。重复调用返回 []。缺字段/坏值按空。
static func sync(meta: Dictionary) -> Array:
	var stored := _id_list(meta.get(META_KEY, []))
	var new_ids: Array = []
	for item in entries():
		var id := str(item.get("id", ""))
		if stored.has(id):
			continue
		if is_satisfied(item, meta):
			stored.append(id)
			new_ids.append(id)
	meta[META_KEY] = stored
	return new_ids


static func _daily_cleared_days(meta: Dictionary) -> int:
	var raw: Variant = meta.get("daily_best", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return 0
	var days := 0
	for date_key in (raw as Dictionary).keys():
		var rec: Variant = (raw as Dictionary)[date_key]
		if typeof(rec) == TYPE_DICTIONARY and bool((rec as Dictionary).get("cleared", false)):
			days += 1
	return days


static func _id_list(value: Variant) -> Array:
	var out: Array = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for item in value as Array:
		var id := str(item).strip_edges()
		if id != "" and not out.has(id):
			out.append(id)
	return out


static func _has_id(list: Array, id: String) -> bool:
	for item in list:
		if str(item.get("id", "")) == id:
			return true
	return false


static func _as_int(value: Variant) -> int:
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
	return 0
