class_name StoryCopy
extends RefCounted

## 叙事数据只读查表：data/story/*.json + data/events 的 flavor 字段。
## 纯函数、无随机、无节点依赖；缺文件/缺条目一律返回空串/空字典，让表现层整块隐藏。
## 选择规则（确定性）：见 data/story/README.md —— 本场代表按输出最高，感悟卡按最高档习性，
## 羁绊彩蛋按数据顺序取第一条达标。

const STORY_DIR := StoryCopyData.STORY_DIR
const EVENTS_DIR := StoryCopyData.EVENTS_DIR

static var _loaded: bool = false
static var _roster: Dictionary = {}
static var _endings: Dictionary = {}
static var _cards: Dictionary = {}
static var _intro: Dictionary = {}
static var _events: Dictionary = {}
static var _beats: Dictionary = {}


static func reset() -> void:
	## 测试隔离 / 热重载数据时清缓存；下次查询重新读盘。
	_loaded = false
	for table in [_roster, _endings, _cards, _intro, _events, _beats]:
		table.clear()


static func beats() -> Dictionary:
	## 局中叙事节拍表（data/story/beats.json 的 beats 字段）；缺文件返回 {}。
	## 显示口走内容文本覆写（story.<beat_id>.speaker|line，见 docs/design/i18n.md §4.8）。
	_load_all()
	var out: Dictionary = _beats.duplicate(true)
	_localize_beats(out)
	return out


static func roster_line(unit_id: String) -> String:
	## 某只棋子的赛后一句；没有返回空串。显示口走内容文本覆写（story.<unit_id>.roster_line）。
	_load_all()
	var raw := str(_roster.get(unit_id, ""))
	return I18n.content_text("story", unit_id, "roster_line", raw)


static func ending(leader_id: String, won: bool) -> Dictionary:
	## 胜败 × 带队人 → {main, sub}；缺带队人或表项返回 {}。
	_load_all()
	return StoryCopyData.ending_of(_endings, leader_id, won)


static func lesson(won: bool) -> String:
	## 「这一站学会了什么」总结句；没有返回空串。
	_load_all()
	return StoryCopyData.lesson_of(_endings, won)


static func habit_card(habit_id: String) -> Dictionary:
	## 单张感悟卡：{title, line, color}；没有返回 {}。
	_load_all()
	var raw: Variant = _cards.get(habit_id, {})
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var out: Dictionary = (raw as Dictionary).duplicate(true)
	var story_id := "habit_card_" + habit_id
	for field in ["title", "line"]:
		if out.has(field):
			out[field] = I18n.content_text("story", story_id, field, str(out.get(field, "")))
	return out


static func habit_snapshot(catalog: UnitCatalog, run: RunLoop, report: Dictionary) -> Dictionary:
	## 本局最终习性快照：habit_id → {count, tier}。
	## 名单优先取本场参战者（含已阵亡回备战席的）；无战报时退回当前场上棋子。
	var unit_ids: Array = []
	var combatants: Variant = report.get("combatants", [])
	if typeof(combatants) == TYPE_ARRAY:
		for entry in combatants:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var uid := str((entry as Dictionary).get("unit_id", ""))
			if uid != "" and not unit_ids.has(uid):
				unit_ids.append(uid)
	if unit_ids.is_empty() and run != null:
		for slot in Board.SLOT_COUNT:
			var uid := run.field_unit_id(slot)
			if uid != "" and not unit_ids.has(uid):
				unit_ids.append(uid)
	var counts: Dictionary = {}
	if catalog != null:
		for uid in unit_ids:
			var def: Dictionary = catalog.get_unit(str(uid))
			for hid in def.get("habits", []):
				var key := str(hid)
				counts[key] = int(counts.get(key, 0)) + 1
	var out: Dictionary = {}
	if catalog == null:
		return out
	for habit_id in catalog.habit_ids():
		var count := int(counts.get(habit_id, 0))
		out[str(habit_id)] = {"count": count, "tier": _active_tier(catalog, str(habit_id), count)}
	return out


static func pick_habit_card(catalog: UnitCatalog, run: RunLoop, report: Dictionary) -> Dictionary:
	## 本局 1 张感悟卡：已触发习性里档位最高 → 计数最多 → habit_id 字典序最小（确定性）。
	## 返回 {habit_id, name, title, line, color, tier, count}；没有已触发习性返回 {}。
	_load_all()
	var snapshot := habit_snapshot(catalog, run, report)
	var best_id := ""
	var best_tier := 0
	var best_count := 0
	for habit_id in snapshot.keys():
		var entry: Dictionary = snapshot[habit_id]
		var tier := int(entry.get("tier", 0))
		if tier <= 0:
			continue
		var count := int(entry.get("count", 0))
		var better := tier > best_tier
		if tier == best_tier and count > best_count:
			better = true
		elif (
			tier == best_tier and count == best_count and (best_id == "" or str(habit_id) < best_id)
		):
			better = true
		if better:
			best_id = str(habit_id)
			best_tier = tier
			best_count = count
	if best_id == "":
		return {}
	var card: Dictionary = habit_card(best_id)
	if card.is_empty():
		return {}
	return {
		"habit_id": best_id,
		"name": _habit_name(catalog, best_id),
		"title": str(card.get("title", "")),
		"line": str(card.get("line", "")),
		"color": str(card.get("color", "")),
		"tier": best_tier,
		"count": best_count,
	}


static func pick_bond_bonus(catalog: UnitCatalog, run: RunLoop, report: Dictionary) -> Dictionary:
	## 羁绊彩蛋：按 endings.json 的 bond_bonus 顺序取第一条 tier >= min_tier 的；没有返回 {}。
	_load_all()
	var list: Variant = _endings.get("bond_bonus", [])
	if typeof(list) != TYPE_ARRAY:
		return {}
	var snapshot := habit_snapshot(catalog, run, report)
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry
		var hid := str(item.get("habit_id", ""))
		var need := int(item.get("min_tier", 2))
		var snap: Dictionary = snapshot.get(hid, {})
		if int(snap.get("tier", 0)) < need:
			continue
		var text := str(item.get("text", ""))
		if text == "":
			continue
		var story_id := "bond_bonus_" + hid
		text = I18n.content_text("story", story_id, "text", text)
		return {"habit_id": hid, "name": _habit_name(catalog, hid), "text": text}
	return {}


static func representative_unit(report: Dictionary, run: RunLoop) -> String:
	## 本场代表棋子：参战者里输出最高（平手取 uid 小、再取 slot 小）；
	## 全员 0 伤害或无战报时退回场上第一个棋子（slot 0→4）；都没有返回空串。
	var best_id := ""
	var best_damage := 0
	var best_uid := 0
	var best_slot := 0
	var combatants: Variant = report.get("combatants", [])
	if typeof(combatants) == TYPE_ARRAY:
		for entry in combatants:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var fighter: Dictionary = entry
			var damage := int(fighter.get("damage_dealt", 0))
			if damage <= 0:
				continue
			var uid := int(fighter.get("uid", 0))
			var slot := int(fighter.get("slot", 0))
			var better := best_id == ""
			if not better and damage > best_damage:
				better = true
			elif not better and damage == best_damage:
				if uid < best_uid or (uid == best_uid and slot < best_slot):
					better = true
			if better:
				best_id = str(fighter.get("unit_id", ""))
				best_damage = damage
				best_uid = uid
				best_slot = slot
	if best_id != "":
		return best_id
	if run == null:
		return ""
	for slot in Board.SLOT_COUNT:
		var field_id := run.field_unit_id(slot)
		if field_id != "":
			return field_id
	return ""


static func settle_line(catalog: UnitCatalog, run: RunLoop, report: Dictionary) -> Dictionary:
	## 结算屏「赛后一句」：{unit_id, name, text}；选不中或缺文案返回 {}。
	_load_all()
	var unit_id := representative_unit(report, run)
	if unit_id == "":
		return {}
	var text := roster_line(unit_id)
	if text == "":
		return {}
	var display_name := unit_id
	if catalog != null:
		display_name = RunNames.unit(catalog, unit_id)
	return {"unit_id": unit_id, "name": display_name, "text": text}


static func event_flavor(event_id: String, accepted: bool) -> String:
	## 事件接受/跳过后的旁白；没有该事件或没有 flavor 返回空串（不改机制）。
	## 显示口走内容文本覆写（events.<event_id>.flavor_accept|flavor_skip）。
	_load_all()
	var ev: Dictionary = _events.get(event_id, {})
	if ev.is_empty():
		return ""
	var field := "flavor_accept" if accepted else "flavor_skip"
	return I18n.content_text("events", event_id, field, str(ev.get(field, "")))


static func intro_lines(leader_id: String) -> Array:
	## 带队人开场 2 句（app_shell 新开一局后用 StoryOverlay 展示）；缺数据返回空数组。
	_load_all()
	var leaders: Variant = _intro.get("leaders", {})
	if typeof(leaders) != TYPE_DICTIONARY:
		return []
	var raw: Variant = (leaders as Dictionary).get(leader_id, {})
	if typeof(raw) != TYPE_DICTIONARY:
		return []
	var lines: Variant = (raw as Dictionary).get("lines", [])
	if typeof(lines) != TYPE_ARRAY:
		return []
	var out: Array = []
	var story_id := "intro_" + leader_id
	for i in (lines as Array).size():
		var line := str((lines as Array)[i])
		out.append(I18n.content_text("story", story_id, "line_%d" % i, line))
	return out


static func _load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var tables: Dictionary = StoryCopyData.load_tables()
	_roster = tables["roster"]
	_endings = tables["endings"]
	_cards = tables["cards"]
	_intro = tables["intro"]
	_events = tables["events"]
	_beats = tables["beats"]


static func _active_tier(catalog: UnitCatalog, habit_id: String, count: int) -> int:
	return StoryCopyData.active_tier(catalog, habit_id, count)


static func _habit_name(catalog: UnitCatalog, habit_id: String) -> String:
	return StoryCopyData.habit_name(catalog, habit_id)


static func _load_roster() -> Dictionary:
	return StoryCopyData.load_roster()


static func _load_cards() -> Dictionary:
	return StoryCopyData.load_cards()


static func _load_events() -> Dictionary:
	return StoryCopyData.load_events()


static func _read_dict(path: String) -> Dictionary:
	return StoryCopyData.read_dict(path)


static func _localize_beats(table: Dictionary) -> void:
	StoryCopyData.localize_beats(table)


static func _localize_beat_entry(raw: Variant, story_id: String) -> void:
	StoryCopyData.localize_beat_entry(raw, story_id)
