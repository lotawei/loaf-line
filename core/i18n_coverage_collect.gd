class_name I18nCoverageCollect
extends RefCounted
const DATA_DIR := "res://data/"
const SKILL_FIELDS := ["name", "trigger", "body", "star2", "star3"]


static func _add(out: Array, kind: String, id: String, field: String) -> void:
	I18nCoverageStory._add(out, kind, id, field)


static func _collect_expected() -> Array:
	var out: Array = []
	_collect_roster(out)
	_collect_items(out)
	_collect_habits(out)
	_collect_events(out)
	_collect_story(out)
	_collect_leaders(out)
	_collect_tutorial(out)
	_collect_meta_and_daily(out)
	_collect_combos(out)
	_collect_stages(out)
	_collect_stall(out)
	return out


static func _collect_roster(out: Array) -> void:
	var pool := _json(DATA_DIR + "roster/pool_24.json")
	var skill_ids: Dictionary = {}
	var raw_units: Variant = pool.get("units", [])
	if typeof(raw_units) != TYPE_ARRAY:
		return
	for raw in raw_units:
		var unit_id := str(raw)
		if unit_id == "":
			continue
		_add(out, "units", unit_id, "name")
		var def := _json(DATA_DIR + "units/" + unit_id + ".json")
		var skill_id := str(def.get("skill_id", ""))
		if skill_id != "":
			skill_ids[skill_id] = true
	var sorted_skills: Array = skill_ids.keys()
	sorted_skills.sort()
	for skill_id in sorted_skills:
		for field in SKILL_FIELDS:
			_add(out, "skills", str(skill_id), field)


static func _collect_items(out: Array) -> void:
	for item_id in _json_ids(DATA_DIR + "items"):
		for field in ["name", "summary", "benefit", "cost"]:
			_add(out, "items", item_id, field)


static func _collect_habits(out: Array) -> void:
	for habit_id in _json_ids(DATA_DIR + "habits"):
		var doc := _json(DATA_DIR + "habits/" + habit_id + ".json")
		_add(out, "habits", habit_id, "name")
		_add(out, "habits", habit_id, "blurb")
		var tiers: Variant = doc.get("tiers", [])
		if typeof(tiers) != TYPE_ARRAY:
			continue
		for raw in tiers:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var count := int((raw as Dictionary).get("count", 0))
			if count <= 0:
				continue
			_add(out, "habits", habit_id, "tier%d_name" % count)
			_add(out, "habits", habit_id, "tier%d_desc" % count)


static func _collect_events(out: Array) -> void:
	for event_id in _json_ids(DATA_DIR + "events"):
		var doc := _json(DATA_DIR + "events/" + event_id + ".json")
		for field in ["name", "summary", "flavor_accept", "flavor_skip", "battle_notice"]:
			if doc.has(field):
				_add(out, "events", event_id, field)


static func _collect_story(out: Array) -> void:
	I18nCoverageStory._collect_story(out)


static func _collect_beats(out: Array) -> void:
	I18nCoverageStory._collect_beats(out)


static func _collect_leaders(out: Array) -> void:
	I18nCoverageExtras._collect_leaders(out)


static func _collect_tutorial(out: Array) -> void:
	I18nCoverageExtras._collect_tutorial(out)


static func _collect_meta_and_daily(out: Array) -> void:
	I18nCoverageExtras._collect_meta_and_daily(out)


static func _collect_combos(out: Array) -> void:
	for combo_id in _json_ids(DATA_DIR + "combos"):
		var doc := _json(DATA_DIR + "combos/" + combo_id + ".json")
		if doc.has("name"):
			_add(out, "combos", combo_id, "name")


static func _collect_stages(out: Array) -> void:
	var index := _json(DATA_DIR + "stages/runs/index.json")
	var ids: Variant = index.get("stages", [])
	if typeof(ids) != TYPE_ARRAY:
		return
	for raw in ids:
		var stage_id := str(raw)
		if stage_id == "":
			continue
		var doc := _json(DATA_DIR + "stages/runs/" + stage_id + ".json")
		if doc.has("name"):
			_add(out, "stages", stage_id, "name")


static func _collect_stall(out: Array) -> void:
	## 摊位商品（data/stall/offers.json，经 StallOffers 归一化后的合法条目）：name / desc。
	for raw in StallOffers.offers():
		var offer: Dictionary = raw
		var offer_id := str(offer.get("id", ""))
		for field in ["name", "desc"]:
			_add(out, "stall", offer_id, field)


static func _json(path: String) -> Dictionary:
	return I18nCoverageStory._json(path)


static func _json_ids(dir_path: String) -> Array:
	return I18nCoverageExtras._json_ids(dir_path)
