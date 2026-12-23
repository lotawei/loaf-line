class_name I18nCoverage
extends RefCounted

## 缺译扫描（core 层，只读 data/ 与 I18n.has_content，不改状态、不写盘）。
## 遍历已接线的数据内容文本字段（约定见 docs/design/i18n.md §4.7 / §4.8），
## 用 I18n.has_content 判断当前语言缺失的 (kind, id, field) 清单；
## 发布前检查用：CLI 见 scripts/i18n_content_scan.gd。
## 注意：zh_CN 原文就在 data/*.json，本来不需要 content.json；该工具面向其它语言。

const DATA_DIR := "res://data/"
const SKILL_FIELDS := ["name", "trigger", "body", "star2", "star3"]


static func expected_fields() -> Array:
	## 全部应覆写的字段：[{kind, id, field}]，去重并按 kind/id/field 排序。
	var seen: Dictionary = {}
	for entry in _collect_expected():
		var key := "%s|%s|%s" % [entry["kind"], entry["id"], entry["field"]]
		if not seen.has(key):
			seen[key] = entry
	var out: Array = seen.values()
	out.sort_custom(_compare_fields)
	return out


static func missing_for_current() -> Array:
	## 当前语言缺译（无 I18n.has_content）的字段清单。
	var out: Array = []
	for entry in expected_fields():
		if not I18n.has_content(str(entry["kind"]), str(entry["id"]), str(entry["field"])):
			out.append(entry)
	return out


static func summary_for_current() -> Dictionary:
	## {locale, expected, covered, missing: [{kind, id, field}]}
	var expected := expected_fields()
	var missing := missing_for_current()
	return {
		"locale": I18n.locale(),
		"expected": expected.size(),
		"covered": expected.size() - missing.size(),
		"missing": missing,
	}


static func format_entry(entry: Dictionary) -> String:
	return "%s/%s.%s" % [entry.get("kind", ""), entry.get("id", ""), entry.get("field", "")]


static func _compare_fields(a: Dictionary, b: Dictionary) -> bool:
	var ka := format_entry(a)
	var kb := format_entry(b)
	return ka < kb


static func _add(out: Array, kind: String, id: String, field: String) -> void:
	if id == "" or field == "":
		return
	out.append({"kind": kind, "id": id, "field": field})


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
	var roster := _json(DATA_DIR + "story/roster_lines.json")
	var lines: Variant = roster.get("lines", [])
	if typeof(lines) == TYPE_ARRAY:
		for raw in lines:
			if typeof(raw) == TYPE_DICTIONARY:
				var uid := str((raw as Dictionary).get("unit_id", ""))
				_add(out, "story", uid, "roster_line")
	var endings := _json(DATA_DIR + "story/endings.json")
	var by_outcome: Variant = endings.get("endings", {})
	if typeof(by_outcome) == TYPE_DICTIONARY:
		for outcome in ["run_clear", "run_over"]:
			var leaders: Variant = (by_outcome as Dictionary).get(outcome, {})
			if typeof(leaders) != TYPE_DICTIONARY:
				continue
			var leader_ids: Array = (leaders as Dictionary).keys()
			leader_ids.sort()
			for leader_id in leader_ids:
				var story_id := "ending_%s_%s" % [outcome, str(leader_id)]
				var entry: Variant = (leaders as Dictionary)[leader_id]
				if typeof(entry) != TYPE_DICTIONARY:
					continue
				for field in ["main", "sub"]:
					if (entry as Dictionary).has(field):
						_add(out, "story", story_id, field)
	var lessons: Variant = endings.get("lesson", {})
	if typeof(lessons) == TYPE_DICTIONARY:
		for outcome in ["run_clear", "run_over"]:
			if (lessons as Dictionary).has(outcome):
				_add(out, "story", "lesson_" + outcome, "text")
	var bonds: Variant = endings.get("bond_bonus", [])
	if typeof(bonds) == TYPE_ARRAY:
		for raw in bonds:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var hid := str((raw as Dictionary).get("habit_id", ""))
			_add(out, "story", "bond_bonus_" + hid, "text")
	var cards := _json(DATA_DIR + "story/habit_cards.json")
	var card_map: Variant = cards.get("cards", {})
	if typeof(card_map) == TYPE_DICTIONARY:
		var card_ids: Array = (card_map as Dictionary).keys()
		card_ids.sort()
		for habit_id in card_ids:
			var story_id := "habit_card_" + str(habit_id)
			_add(out, "story", story_id, "title")
			_add(out, "story", story_id, "line")
	var intro := _json(DATA_DIR + "story/intro.json")
	var intro_leaders: Variant = intro.get("leaders", {})
	if typeof(intro_leaders) == TYPE_DICTIONARY:
		var leader_ids: Array = (intro_leaders as Dictionary).keys()
		leader_ids.sort()
		for leader_id in leader_ids:
			var entry: Variant = (intro_leaders as Dictionary)[leader_id]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var entry_lines: Variant = (entry as Dictionary).get("lines", [])
			if typeof(entry_lines) != TYPE_ARRAY:
				continue
			for i in (entry_lines as Array).size():
				_add(out, "story", "intro_" + str(leader_id), "line_%d" % i)
	_collect_beats(out)


static func _collect_beats(out: Array) -> void:
	var doc := _json(DATA_DIR + "story/beats.json")
	var beats: Variant = doc.get("beats", {})
	if typeof(beats) != TYPE_DICTIONARY:
		return
	var table: Dictionary = beats
	for field in ["speaker", "line"]:
		var round_open: Variant = table.get("round_open", null)
		if typeof(round_open) == TYPE_DICTIONARY:
			var keys: Array = (round_open as Dictionary).keys()
			keys.sort()
			for key in keys:
				var entry: Variant = (round_open as Dictionary)[key]
				if typeof(entry) == TYPE_DICTIONARY and (entry as Dictionary).has(field):
					_add(out, "story", "beat_round_open_%s" % str(key), field)
		var match_point: Variant = table.get("match_point", null)
		if typeof(match_point) == TYPE_DICTIONARY and (match_point as Dictionary).has(field):
			_add(out, "story", "beat_match_point", field)
		var streak: Variant = table.get("losing_streak", null)
		if typeof(streak) == TYPE_ARRAY:
			for raw in streak:
				if typeof(raw) != TYPE_DICTIONARY:
					continue
				var entry: Dictionary = raw
				if not entry.has(field):
					continue
				_add(out, "story", "beat_losing_streak_%d" % int(entry.get("losses", 0)), field)
		var star3: Variant = table.get("star3", null)
		if typeof(star3) == TYPE_DICTIONARY and (star3 as Dictionary).has(field):
			_add(out, "story", "beat_star3", field)


static func _collect_leaders(out: Array) -> void:
	for leader_id in _json_ids(DATA_DIR + "leaders"):
		var doc := _json(DATA_DIR + "leaders/" + leader_id + ".json")
		for field in ["name", "passive"]:
			if doc.has(field):
				_add(out, "leaders", leader_id, field)
		var stages: Variant = doc.get("stages", [])
		if typeof(stages) != TYPE_ARRAY:
			continue
		for pos in (stages as Array).size():
			var raw: Variant = (stages as Array)[pos]
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var st: Dictionary = raw
			var index := int(st.get("index", pos + 1))
			for field in ["name", "text"]:
				if st.has(field):
					_add(out, "leaders", leader_id, "stage%d_%s" % [index, field])


static func _collect_tutorial(out: Array) -> void:
	var doc := _json(DATA_DIR + "ui/tutorial.json")
	var steps: Variant = doc.get("steps", [])
	if typeof(steps) != TYPE_ARRAY:
		return
	for raw in steps:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var step: Dictionary = raw
		var step_id := str(step.get("id", ""))
		if step_id == "":
			continue
		for field in ["kicker", "text", "hint"]:
			if step.has(field):
				_add(out, "tutorial", step_id, field)
		var stages: Variant = step.get("stages", null)
		if typeof(stages) != TYPE_DICTIONARY:
			continue
		var keys: Array = (stages as Dictionary).keys()
		keys.sort()
		for key in keys:
			var sub: Variant = (stages as Dictionary)[key]
			if typeof(sub) != TYPE_DICTIONARY:
				continue
			var sub_id := "%s.%s" % [step_id, str(key)]
			for field in ["kicker", "text", "hint"]:
				if (sub as Dictionary).has(field):
					_add(out, "tutorial", sub_id, field)


static func _collect_meta_and_daily(out: Array) -> void:
	var unlocks := _json(DATA_DIR + "meta/unlocks.json")
	var entries: Variant = unlocks.get("entries", [])
	if typeof(entries) == TYPE_ARRAY:
		for raw in entries:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var entry_id := str((raw as Dictionary).get("id", ""))
			for field in ["title", "body"]:
				if (raw as Dictionary).has(field):
					_add(out, "meta", entry_id, field)
	var daily := _json(DATA_DIR + "daily/daily.json")
	var daily_id := str(daily.get("id", ""))
	if daily.has("title"):
		_add(out, "daily", daily_id, "title")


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
	if not GameAssets.exists(path):
		return {}
	return GameAssets.json(path)


static func _json_ids(dir_path: String) -> Array:
	## 目录下所有 *.json 的 doc.id（缺 id 时用文件名），按字典序。
	var out: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var doc := _json(dir_path.path_join(file_name))
			var id := str(doc.get("id", ""))
			if id == "":
				id = file_name.get_basename()
			if id != "" and not out.has(id):
				out.append(id)
		file_name = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out
