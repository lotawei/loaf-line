class_name StoryCopyData
extends RefCounted

## 叙事数据只读加载块（StoryCopy 的拆出层）：
## 读 data/story/*.json 与 data/events/*.json 的 flavor 字段，并给叙事节拍表套内容文本覆写。
## 全 static、入参只有路径/字符串/字典，不碰节点树、不反向引用 StoryCopy；
## 缺文件 / 坏表一律回空字典（由 StoryCopy 决定回退口径）。

const STORY_DIR := "res://data/story"
const EVENTS_DIR := "res://data/events"


static func read_dict(path: String) -> Dictionary:
	if not GameAssets.exists(path):
		return {}
	return GameAssets.json(path)


static func load_roster() -> Dictionary:
	var out: Dictionary = {}
	var doc := read_dict(STORY_DIR.path_join("roster_lines.json"))
	var lines: Variant = doc.get("lines", [])
	if typeof(lines) != TYPE_ARRAY:
		return out
	for entry in lines:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		var unit_id := str(item.get("unit_id", ""))
		if unit_id != "":
			out[unit_id] = str(item.get("text", ""))
	return out


static func load_cards() -> Dictionary:
	var doc := read_dict(STORY_DIR.path_join("habit_cards.json"))
	var cards: Variant = doc.get("cards", {})
	if typeof(cards) != TYPE_DICTIONARY:
		return {}
	return (cards as Dictionary).duplicate(true)


static func load_events() -> Dictionary:
	var out: Dictionary = {}
	var dir := DirAccess.open(EVENTS_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var doc := read_dict(EVENTS_DIR.path_join(file_name))
			var event_id := str(doc.get("id", ""))
			if event_id != "":
				out[event_id] = doc
		file_name = dir.get_next()
	dir.list_dir_end()
	return out


static func load_tables() -> Dictionary:
	## 一次读齐全部叙事表（StoryCopy._load_all 的拆出）：缺文件/坏表回空表。
	var beats_doc := read_dict(STORY_DIR.path_join("beats.json"))
	var beats_raw: Variant = beats_doc.get("beats", {})
	var beats: Dictionary = (
		(beats_raw as Dictionary).duplicate(true) if typeof(beats_raw) == TYPE_DICTIONARY else {}
	)
	return {
		"roster": load_roster(),
		"endings": read_dict(STORY_DIR.path_join("endings.json")),
		"cards": load_cards(),
		"intro": read_dict(STORY_DIR.path_join("intro.json")),
		"events": load_events(),
		"beats": beats,
	}


static func active_tier(catalog: UnitCatalog, habit_id: String, count: int) -> int:
	## 与 HabitRuntime 同口径：count 达到的最高档 count（不重复 unit_id 由调用方保证）。
	var best := 0
	var def: Dictionary = catalog.get_habit(habit_id)
	for tier in def.get("tiers", []):
		if typeof(tier) != TYPE_DICTIONARY:
			continue
		var need := int((tier as Dictionary).get("count", 0))
		if need > 0 and count >= need and need > best:
			best = need
	return best


static func habit_name(catalog: UnitCatalog, habit_id: String) -> String:
	var raw := habit_id
	if catalog != null:
		var def: Dictionary = catalog.get_habit(habit_id)
		if not def.is_empty():
			raw = str(def.get("name", habit_id))
	return I18n.content_text("habits", habit_id, "name", raw)


static func ending_of(endings: Dictionary, leader_id: String, won: bool) -> Dictionary:
	## 胜败 × 带队人 → {main, sub}；缺带队人或表项返回 {}。
	var table: Variant = endings.get("endings", {})
	if typeof(table) != TYPE_DICTIONARY:
		return {}
	var by_outcome: Variant = (table as Dictionary).get("run_clear" if won else "run_over", {})
	if typeof(by_outcome) != TYPE_DICTIONARY:
		return {}
	var raw: Variant = (by_outcome as Dictionary).get(leader_id, {})
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var doc: Dictionary = raw
	var main_text := str(doc.get("main", ""))
	if main_text == "":
		return {}
	var outcome := "run_clear" if won else "run_over"
	var story_id := "ending_%s_%s" % [outcome, leader_id]
	var sub_text := str(doc.get("sub", ""))
	return {
		"main": I18n.content_text("story", story_id, "main", main_text),
		"sub": I18n.content_text("story", story_id, "sub", sub_text),
	}


static func lesson_of(endings: Dictionary, won: bool) -> String:
	## 「这一站学会了什么」总结句；没有返回空串。
	var lessons: Variant = endings.get("lesson", {})
	if typeof(lessons) != TYPE_DICTIONARY:
		return ""
	var outcome := "run_clear" if won else "run_over"
	var raw := str((lessons as Dictionary).get(outcome, ""))
	return I18n.content_text("story", "lesson_" + outcome, "text", raw)


static func localize_beats(table: Dictionary) -> void:
	## 节拍表逐条套内容文本覆写（schema 见 §4.8）：
	##   beat_round_open_<key> / beat_match_point / beat_losing_streak_<losses> / beat_star3。
	var round_open: Variant = table.get("round_open", null)
	if typeof(round_open) == TYPE_DICTIONARY:
		for round_key in (round_open as Dictionary).keys():
			var entry: Variant = (round_open as Dictionary)[round_key]
			if typeof(entry) == TYPE_DICTIONARY:
				localize_beat_entry(entry as Dictionary, "beat_round_open_%s" % str(round_key))
	localize_beat_entry(table.get("match_point", null), "beat_match_point")
	var streak: Variant = table.get("losing_streak", null)
	if typeof(streak) == TYPE_ARRAY:
		for raw in streak:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var entry2: Dictionary = raw
			localize_beat_entry(entry2, "beat_losing_streak_%d" % int(entry2.get("losses", 0)))
	localize_beat_entry(table.get("star3", null), "beat_star3")


static func localize_beat_entry(raw: Variant, story_id: String) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var entry: Dictionary = raw
	for field in ["speaker", "line"]:
		if not entry.has(field):
			continue
		var text := str(entry.get(field, ""))
		if text == "":
			continue
		entry[field] = I18n.content_text("story", story_id, field, text)
