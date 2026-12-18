class_name SkillCastTiming
extends RefCounted

## 技能施法时序：前摇（windup）→ 命中（strike）→ 余韵（residue）的数据入口。
## 前摇时长优先级：配方 `cast_windup_ms` > `data/anim/<unit>.json` 的 skill.phases 里
## `strike.from_ms` > 默认 320ms；同技能可随时改配方重调。纯静态函数，不构造节点、不摸
## SceneTree，headless 单测直接调用。

## 默认前摇：技能没有 phases / 没有 strike 段、配方也没写 cast_windup_ms 时用
const DEFAULT_WINDUP_MS := 320
## 前摇上限：再久就吞掉一拍 0.9s，手感变拖
const MAX_WINDUP_MS := 450
## 技能拍节拍门控上限（秒）：等前摇 + 主特效关键段，最多多等这么多
const MAX_BEAT_HOLD_SEC := 1.4
const STRIKE_PHASE := "strike"
## 蓄力环 telling 配方：data/vfx/cast_windup_<family>.json
const CHARGE_PREFIX := "cast_windup_"
const FAMILIES := ["fire", "ice", "water", "smoke", "mist", "poison", "stun", "mixed"]
const FALLBACK_FAMILY := "mixed"
const UNITS_DIR := "res://data/units"
const VFX_DIR := "res://data/vfx"

## skill_id → unit_id（扫 data/units 一次）
static var _skill_unit: Dictionary = {}
static var _unit_indexed := false
## unit_id → anim 的 skill.phases 数组（原始 JSON；缺失缓存空数组）
static var _phases_cache: Dictionary = {}
## skill_id → 配方 family
static var _family_cache: Dictionary = {}


## 测试 / 数据热更用：丢掉静态缓存，下一次重新读盘。
static func clear_cache() -> void:
	_skill_unit.clear()
	_unit_indexed = false
	_phases_cache.clear()
	_family_cache.clear()


## 前摇毫秒：0 < windup <= MAX_WINDUP_MS。
static func windup_ms(skill_id: String, recipe: Dictionary = {}) -> int:
	var override_ms := recipe_override_ms(recipe)
	if override_ms > 0:
		return mini(override_ms, MAX_WINDUP_MS)
	var anim_ms := anim_strike_ms(skill_id)
	if anim_ms > 0:
		return clampi(anim_ms, 1, MAX_WINDUP_MS)
	return DEFAULT_WINDUP_MS


## 配方级覆盖（可选字段 cast_windup_ms）；没写 / 非数字 / <= 0 返回 0 交给下一级。
static func recipe_override_ms(recipe: Dictionary) -> int:
	if not recipe.has("cast_windup_ms"):
		return 0
	var raw: Variant = recipe["cast_windup_ms"]
	if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
		return 0
	var ms := int(raw)
	return ms if ms > 0 else 0


## data/anim 里该技能 skill.phases 的 strike.from_ms；没有 strike 段或没有 anim → 0。
static func anim_strike_ms(skill_id: String) -> int:
	var unit_id := unit_for_skill(skill_id)
	if unit_id == "":
		return 0
	var phases := _skill_phases(unit_id)
	for raw in phases:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var ph: Dictionary = raw
		if str(ph.get("name", "")) != STRIKE_PHASE:
			continue
		var from_ms := int(ph.get("from_ms", 0))
		return from_ms if from_ms > 0 else 0
	return 0


## 技能 → 棋子：扫 data/units 建一次反向表（24 个小文件）；找不到返回空串。
static func unit_for_skill(skill_id: String) -> String:
	var wanted := skill_id.strip_edges()
	if wanted == "":
		return ""
	_index_units()
	return str(_skill_unit.get(wanted, ""))


## 技能所属元素家族（data/vfx/skill_<skill_id>.json 的 family）；未知一律 mixed。
static func family_for_skill(skill_id: String) -> String:
	var safe := _safe_id(skill_id)
	if safe == "":
		return FALLBACK_FAMILY
	if _family_cache.has(safe):
		return str(_family_cache[safe])
	var family := FALLBACK_FAMILY
	var path := "%s/skill_%s.json" % [VFX_DIR, safe]
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) == TYPE_DICTIONARY:
			var raw := str((parsed as Dictionary).get("family", ""))
			if FAMILIES.has(raw):
				family = raw
	_family_cache[safe] = family
	return family


## 施法蓄力说明：脚下家族色聚气环（无新美术，走现有 kind 的轻量配方）。
static func charge_vfx_id(family: String) -> String:
	var key := family if FAMILIES.has(family) else FALLBACK_FAMILY
	return "%s%s" % [CHARGE_PREFIX, key]


## 技能拍节拍门控：前摇 + 主特效总时长，封顶 MAX_BEAT_HOLD_SEC；下限交给基础拍长。
static func beat_hold_sec(windup: int, recipe_ms: int) -> float:
	return clampf(float(maxi(windup, 0) + maxi(recipe_ms, 0)) / 1000.0, 0.0, MAX_BEAT_HOLD_SEC)


static func _index_units() -> void:
	if _unit_indexed:
		return
	_unit_indexed = true
	_skill_unit.clear()
	var dir := DirAccess.open(UNITS_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var path := "%s/%s" % [UNITS_DIR, file_name]
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if typeof(parsed) == TYPE_DICTIONARY:
				var unit: Dictionary = parsed
				var sid := str(unit.get("skill_id", "")).strip_edges()
				var uid := str(unit.get("id", ""))
				if sid != "" and uid != "" and not _skill_unit.has(sid):
					_skill_unit[sid] = uid
		file_name = dir.get_next()
	dir.list_dir_end()


static func _skill_phases(unit_id: String) -> Array:
	if _phases_cache.has(unit_id):
		return _phases_cache[unit_id]
	var out: Array = []
	var anim := UnitRig.anim_data(unit_id)
	var states: Variant = anim.get("states", {})
	if typeof(states) == TYPE_DICTIONARY:
		var skill: Variant = (states as Dictionary).get("skill", {})
		if typeof(skill) == TYPE_DICTIONARY:
			var phases: Variant = (skill as Dictionary).get("phases", [])
			if typeof(phases) == TYPE_ARRAY:
				out = phases
	_phases_cache[unit_id] = out
	return out


static func _safe_id(value: String) -> String:
	var safe := value.strip_edges()
	if safe == "" or safe.length() > 48:
		return ""
	for ch in ["/", "\\", ":", "."]:
		if safe.contains(ch):
			return ""
	return safe
