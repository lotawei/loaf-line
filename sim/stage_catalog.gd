class_name StageCatalog
extends RefCounted

## 从 data/stages 加载组合测试关、回合敌阵表与货架权重表。纯数据，无节点依赖。

const STAGES_DIR := "res://data/stages"
const ENEMY_PLANS_FILE := "res://data/stages/enemy_plans.json"
const SHOP_WEIGHTS_FILE := "res://data/stages/shop_weights.json"

var _stages: Dictionary = {}


func load_all() -> void:
	_stages.clear()
	var dir := DirAccess.open(STAGES_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var parsed := _read_json("%s/%s" % [STAGES_DIR, file_name])
			if not parsed.is_empty() and parsed.has("id"):
				_stages[str(parsed["id"])] = parsed
		file_name = dir.get_next()
	dir.list_dir_end()


func stage_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in _stages.keys():
		ids.append(str(key))
	ids.sort()
	return ids


func has_stage(stage_id: String) -> bool:
	return _stages.has(stage_id)


func get_stage(stage_id: String) -> Dictionary:
	return _stages.get(stage_id, {}).duplicate(true)


## 回合敌阵表：round(int) → [{slot, unit_id, star}]。缺文件或格式不对返回 {}。
func load_enemy_plans() -> Dictionary:
	var out: Dictionary = {}
	var parsed := _read_json(ENEMY_PLANS_FILE)
	var rounds: Variant = parsed.get("rounds", null)
	if typeof(rounds) != TYPE_DICTIONARY:
		return out
	var table: Dictionary = rounds
	for key in table.keys():
		var round_index := int(str(key))
		if round_index < 1:
			continue
		var raw_entries: Variant = table[key]
		if typeof(raw_entries) != TYPE_ARRAY:
			continue
		var entries: Array = []
		for raw_entry in raw_entries as Array:
			if typeof(raw_entry) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = raw_entry
			(
				entries
				. append(
					{
						"slot": int(entry.get("slot", -1)),
						"unit_id": str(entry.get("unit_id", "")),
						"star": int(entry.get("star", 1)),
					}
				)
			)
		out[round_index] = entries
	return out


## 货架稀有度权重表：[[common, uncommon, rare], ...]，按档位顺序。缺文件返回 []。
func load_shop_weights() -> Array:
	var parsed := _read_json(SHOP_WEIGHTS_FILE)
	var raw_bands: Variant = parsed.get("weights", null)
	if typeof(raw_bands) != TYPE_ARRAY:
		return []
	var out: Array = []
	for raw_band in raw_bands as Array:
		if typeof(raw_band) != TYPE_ARRAY:
			return []
		var band: Array = []
		for raw_weight in raw_band as Array:
			band.append(int(raw_weight))
		out.append(band)
	return out


func apply_to_battle(battle: Battle, stage_id: String) -> void:
	var stage := get_stage(stage_id)
	assert(not stage.is_empty(), "unknown stage %s" % stage_id)
	_place_side(battle, Battle.Side.PLAYER, stage.get("player", []))
	_place_side(battle, Battle.Side.ENEMY, stage.get("enemy", []))


func slot_from_name(slot_name: String) -> int:
	match slot_name:
		"front_left":
			return Board.Slot.FRONT_LEFT
		"front_right":
			return Board.Slot.FRONT_RIGHT
		"back_left":
			return Board.Slot.BACK_LEFT
		"back_middle":
			return Board.Slot.BACK_MIDDLE
		"back_right":
			return Board.Slot.BACK_RIGHT
		_:
			return -1


func _place_side(battle: Battle, side: int, entries: Array) -> void:
	for entry in entries:
		var slot := slot_from_name(str(entry.get("slot", "")))
		var unit_id := str(entry.get("unit_id", ""))
		assert(slot >= 0, "invalid slot in stage")
		var hp_override := -1
		if entry.has("hp"):
			hp_override = int(entry["hp"])
		battle.place(side, slot, unit_id, hp_override)


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data
