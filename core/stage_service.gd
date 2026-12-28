class_name StageService
extends RefCounted

## 关卡 / 选关管理服务（core 层）：关卡列表、默认关、当前选关、解锁判定、下一关、加载缓存。
## 数据来自 data/stages/runs/index.json 与 data/stages/runs/<id>.json；
## 实际读取与 schema 校验委托 sim/stage_catalog.gd：为避免 core 反向依赖 sim，
## StageCatalog 在 _static_init 里通过 configure_loader() 注册后端（依赖倒置）。
## 解锁判定是纯函数：不直接读存档，由调用方传 GameSave meta（含 unlocked_stages）。
## 入口路由预留：route_args(id) 返回给 GameRouter 的参数；后续选关 UI / 第二关直接消费。

const DEFAULT_STAGE_ID := "stage_1"
const RUNS_DIR := "res://data/stages/runs"
const INDEX_PATH := "res://data/stages/runs/index.json"
const UNLOCKED_KEY := "unlocked_stages"
const CLEARED_KEY := "cleared_stages"

static var _loader: Callable = Callable()
static var _stage_cache: Dictionary = {}
static var _current_stage_id: String = ""


## 注册 / 替换关卡读取后端（签名 func(stage_id: String) -> Dictionary）。
## 由 sim/stage_catalog.gd 的 _static_init() 自动调用；测试也可注入桩。
static func configure_loader(loader: Callable) -> void:
	_loader = loader


## 索引里的关卡 id 顺序列表（读 data/stages/runs/index.json；坏文件/缺文件 → []）。
static func stage_ids() -> Array[String]:
	var parsed := GameAssets.json(INDEX_PATH)
	var raw: Variant = parsed.get("stages", [])
	var out: Array[String] = []
	if typeof(raw) == TYPE_ARRAY:
		for entry in raw as Array:
			var stage_id := str(entry)
			if stage_id != "":
				out.append(stage_id)
	return out


static func has_stage(stage_id: String) -> bool:
	return stage_id != "" and stage_ids().has(stage_id)


## 关卡元信息列表（按索引顺序）：[{id, name, order, unlocked}]。
## meta 为存档元信息（可空）；不传时只有 order <= 1 的默认关解锁。
static func all_stage_meta(meta: Dictionary = {}) -> Array:
	var out: Array = []
	var ids := stage_ids()
	for i in ids.size():
		var stage_id := ids[i]
		var stage := load_stage(stage_id)
		var entry := {
			"id": stage_id,
			"name": str(stage.get("name", stage_id)),
			"order": int(stage.get("order", i + 1)),
			"unlocked": is_unlocked(stage_id, meta),
			"cleared": is_cleared(stage_id, meta),
			"hard": bool(stage.get("hard", false)),
			"unlock_after": str(stage.get("unlock_after", "")),
		}
		out.append(entry)
	return out


## 读关卡数据（带缓存；返回深拷贝；经 StageCatalog 校验，委托其 load_run_stage）。
static func load_stage(stage_id: String) -> Dictionary:
	if stage_id == "" or not has_stage(stage_id):
		return {}
	if _stage_cache.has(stage_id):
		var cached: Variant = _stage_cache[stage_id]
		if typeof(cached) == TYPE_DICTIONARY:
			return (cached as Dictionary).duplicate(true)
		return {}
	if not _loader.is_valid():
		return {}
	var loaded: Variant = _loader.call(stage_id)
	if typeof(loaded) != TYPE_DICTIONARY:
		return {}
	var stage: Dictionary = loaded
	if stage.is_empty():
		return {}
	_stage_cache[stage_id] = stage
	return stage.duplicate(true)


## 默认关（stage_1）。
static func default_stage_id() -> String:
	return DEFAULT_STAGE_ID


## 当前选中的关卡 id；未显式 select 过时返回默认关。
static func current_stage_id() -> String:
	if _current_stage_id == "":
		return default_stage_id()
	return _current_stage_id


## 选择当前关（供 RunLoop / 选关 UI 使用）：不存在返回 false 且不改状态。
static func select(stage_id: String) -> bool:
	if not has_stage(stage_id):
		return false
	_current_stage_id = stage_id
	return true


## 下一关 id：按索引顺序跳过带显式 `unlock_after` 的分支关（困难关等不在线性主线链里）；
## 显式传入 ids 时同样适用（不在索引里的临时关视为无 unlock_after）；没有下一关 / 未知 id 返回 ""。
static func next_stage_id(after_id: String, ids: Array = []) -> String:
	if after_id == "":
		return ""
	var order: Array = ids if not ids.is_empty() else stage_ids()
	for i in order.size():
		if str(order[i]) == after_id:
			for j in range(i + 1, order.size()):
				var candidate := str(order[j])
				if unlock_after_of(candidate) == "":
					return candidate
			return ""
	return ""


## 关卡数据里的显式解锁条件（`unlock_after`: 通关哪一关后解锁本关）；没有 / 未知关卡返回 ""。
static func unlock_after_of(stage_id: String) -> String:
	if stage_id == "" or not has_stage(stage_id):
		return ""
	var stage := load_stage(stage_id)
	if stage.is_empty():
		return ""
	return str(stage.get("unlock_after", ""))


## 通关 stage_id 应解锁的关卡列表（index 顺序）：线性下一关 + 所有 unlock_after 指向它的分支关。
## 例：stage_1 → [stage_2, stage_1_hard]；stage_2 → []（困难关的解锁条件是数据的 unlock_after）。
static func stages_unlocked_by(stage_id: String) -> Array[String]:
	var out: Array[String] = []
	if stage_id == "" or not has_stage(stage_id):
		return out
	var next_id := next_stage_id(stage_id)
	for sid in stage_ids():
		if sid == stage_id or out.has(sid):
			continue
		if sid == next_id or unlock_after_of(sid) == stage_id:
			out.append(sid)
	return out


## 解锁判定（纯函数，不读存档）：关卡 order <= 1，或 meta.unlocked_stages 里含该 id。
static func is_unlocked(stage_id: String, meta: Dictionary) -> bool:
	if stage_id == "":
		return false
	var order := _stage_order(stage_id)
	if order > 0 and order <= 1:
		return true
	var raw: Variant = meta.get(UNLOCKED_KEY, [])
	if typeof(raw) != TYPE_ARRAY:
		return false
	for entry in raw as Array:
		if str(entry) == stage_id:
			return true
	return false


## 解锁关卡（纯函数）：返回新 meta，旧 meta 不被修改；已存在不重复追加。
static func unlock_stage(meta: Dictionary, stage_id: String) -> Dictionary:
	var out := meta.duplicate(true)
	if stage_id == "":
		return out
	var list: Array = []
	var raw: Variant = out.get(UNLOCKED_KEY, [])
	if typeof(raw) == TYPE_ARRAY:
		for entry in raw as Array:
			var value := str(entry)
			if value != "" and not list.has(value):
				list.append(value)
	if not list.has(stage_id):
		list.append(stage_id)
	out[UNLOCKED_KEY] = list
	return out


## 已通关判定（纯函数）：meta.cleared_stages 含该关卡 id。
static func is_cleared(stage_id: String, meta: Dictionary) -> bool:
	if stage_id == "":
		return false
	var raw: Variant = meta.get(CLEARED_KEY, [])
	if typeof(raw) != TYPE_ARRAY:
		return false
	for entry in raw as Array:
		if str(entry) == stage_id:
			return true
	return false


## 登记已通关（纯函数）：返回新 meta，旧 meta 不被修改；已存在不重复追加。
static func mark_cleared(meta: Dictionary, stage_id: String) -> Dictionary:
	var out := meta.duplicate(true)
	if stage_id == "":
		return out
	var list: Array = []
	var raw: Variant = out.get(CLEARED_KEY, [])
	if typeof(raw) == TYPE_ARRAY:
		for entry in raw as Array:
			var value := str(entry)
			if value != "" and not list.has(value):
				list.append(value)
	if not list.has(stage_id):
		list.append(stage_id)
	out[CLEARED_KEY] = list
	return out


## 入口路由预留：选关结果 → GameRouter 参数（关卡不存在时返回 {}）。
static func route_args(stage_id: String) -> Dictionary:
	if not has_stage(stage_id):
		return {}
	return {"stage_id": stage_id}


## 清空关卡缓存（不改当前选关）。改盘后的测试用。
static func clear_cache() -> void:
	_stage_cache.clear()


## 单测隔离：当前选关回默认、清缓存（不动 loader 注册）。
static func reset_for_tests() -> void:
	_current_stage_id = ""
	_stage_cache.clear()


static func _stage_order(stage_id: String) -> int:
	if not has_stage(stage_id):
		return 0
	var stage := load_stage(stage_id)
	if stage.is_empty():
		return 0
	return int(stage.get("order", 0))
