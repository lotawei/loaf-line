class_name I18nCoverageStory
extends RefCounted
const DATA_DIR := "res://data/"


static func _add(out: Array, kind: String, id: String, field: String) -> void:
	if id == "" or field == "":
		return
	out.append({"kind": kind, "id": id, "field": field})


static func _json(path: String) -> Dictionary:
	if not GameAssets.exists(path):
		return {}
	return GameAssets.json(path)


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
