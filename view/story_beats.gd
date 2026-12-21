class_name StoryBeats
extends RefCounted

## 局中叙事节拍触发逻辑（纯状态机，不依赖节点、不改 RunLoop 规则）：
##   回合开始 round_open（第 1/3… 回合按表，末段 >= cap 用 final）
##   赛点 match_point（差一胜通关，进商店时）
##   连败 losing_streak（进结算落败时按档累计；赢一场清零）
##   3★ 达成 star3:<unit_id>（场上/备战席出现新的 3★）
## 每个 key 每局只出一次；state() 写进断点快照（RunSaveBridge 合并进 run 快照），
## restore() + suppress_for_resume() 保证断点恢复不重播（兼容无 story_beats 的老快照）。
## 文案只读 data/story/beats.json（StoryCopy.beats()），缺数据整块不出、不阻塞流程。

const KIND_ROUND_OPEN := "round_open"
const KIND_MATCH_POINT := "match_point"
const KIND_LOSING_STREAK := "losing_streak"
const KIND_STAR3 := "star3"

var _seen: Dictionary = {}
var _loss_streak: int = 0
var _last_phase: int = -1
var _star3_known: Dictionary = {}


func reset() -> void:
	_seen.clear()
	_loss_streak = 0
	_last_phase = -1
	_star3_known.clear()


func state() -> Dictionary:
	## 断点持久化用的最小状态：已播出 key 列表 + 当前连败计数。
	var keys: Array = _seen.keys()
	keys.sort()
	return {"seen": keys, "loss_streak": _loss_streak}


func restore(raw: Variant) -> void:
	## 从快照字段恢复；缺失/类型不对按新局处理。
	reset()
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var d: Dictionary = raw
	var seen: Variant = d.get("seen", [])
	if typeof(seen) == TYPE_ARRAY:
		for entry in seen:
			var key := str(entry)
			if key != "":
				_seen[key] = true
	_loss_streak = maxi(_int(d.get("loss_streak", 0)), 0)


func suppress_for_resume(run: RunLoop) -> void:
	## 断点续玩：按当前进度把「已发生」的节拍键记为已播，避免恢复后重播。
	## 也兜住没有 story_beats 字段的老快照（当前回合/已到赛点/场上已有 3★ 都不再弹）。
	if run == null:
		return
	var snap: Dictionary = run.snapshot()
	var round_index := maxi(_int(snap.get("round_index", 1)), 1)
	var cap := maxi(_int(snap.get("wins_to_clear", 1)), 1)
	for r in range(1, round_index + 1):
		if r >= cap:
			_seen["round_open:final"] = true
		else:
			_seen["round_open:%d" % r] = true
	var wins := _int(snap.get("wins", 0))
	if wins > 0 and wins >= cap - 1:
		_seen[KIND_MATCH_POINT] = true
	for uid in _star3_ids(run).keys():
		var sid := str(uid)
		_seen["star3:%s" % sid] = true
		_star3_known[sid] = true


func on_phase(run: RunLoop, phase: int, catalog: UnitCatalog, won: bool = false) -> Array:
	## 相位刷新后调用：返回本轮要播的节拍（0..N 条，按顺序排队），并把 key 记为已播。
	## won 只在 SETTLE 分支用（本场是否获胜）；其余相位忽略。
	var out: Array = []
	if run == null:
		return out
	var table := StoryCopy.beats()
	if table.is_empty():
		_last_phase = phase
		return out
	if phase == RunLoop.Phase.SHOP:
		_collect_shop(out, table, run)
	elif phase == RunLoop.Phase.SETTLE and _last_phase != RunLoop.Phase.SETTLE:
		_collect_settle(out, table, won)
	_collect_star3(out, table, run, catalog)
	_last_phase = phase
	return out


func _collect_shop(out: Array, table: Dictionary, run: RunLoop) -> void:
	var snap: Dictionary = run.snapshot()
	var round_index := maxi(_int(snap.get("round_index", 1)), 1)
	var cap := maxi(_int(snap.get("wins_to_clear", 1)), 1)
	var round_open: Variant = table.get("round_open", {})
	if typeof(round_open) == TYPE_DICTIONARY:
		var rounds: Dictionary = round_open
		var entry: Variant = rounds.get(str(round_index), null)
		var key := "round_open:%d" % round_index
		if typeof(entry) != TYPE_DICTIONARY and round_index >= cap:
			entry = rounds.get("final", null)
			key = "round_open:final"
		_push(out, entry, key, KIND_ROUND_OPEN)
	var wins := _int(snap.get("wins", 0))
	if wins > 0 and wins >= cap - 1 and wins < cap:
		_push(out, table.get(KIND_MATCH_POINT, null), KIND_MATCH_POINT, KIND_MATCH_POINT)


func _collect_settle(out: Array, table: Dictionary, won: bool) -> void:
	if won:
		_loss_streak = 0
		return
	_loss_streak += 1
	var list: Variant = table.get(KIND_LOSING_STREAK, [])
	if typeof(list) != TYPE_ARRAY:
		return
	for raw in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw
		var losses := _int(entry.get("losses", 0))
		if losses <= 0 or _loss_streak < losses:
			continue
		_push(out, entry, "losing_streak:%d" % losses, KIND_LOSING_STREAK)


func _collect_star3(out: Array, table: Dictionary, run: RunLoop, catalog: UnitCatalog) -> void:
	var ids := _star3_ids(run)
	for uid in ids.keys():
		var sid := str(uid)
		if _star3_known.has(sid):
			continue
		_star3_known[sid] = true
		var entry: Variant = table.get(KIND_STAR3, null)
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var beat: Dictionary = (entry as Dictionary).duplicate(true)
		var display := sid
		if catalog != null:
			display = RunNames.unit(catalog, sid)
		beat["line"] = str(beat.get("line", "")).replace("{name}", display)
		_push(out, beat, "star3:%s" % sid, KIND_STAR3)


func _push(out: Array, raw: Variant, key: String, kind: String) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		return
	if _seen.has(key):
		return
	var entry: Dictionary = raw
	var line := str(entry.get("line", ""))
	if line == "":
		return
	_seen[key] = true
	(
		out
		. append(
			{
				"key": key,
				"kind": kind,
				"speaker": str(entry.get("speaker", "")),
				"line": line,
			}
		)
	)


static func _star3_ids(run: RunLoop) -> Dictionary:
	var out: Dictionary = {}
	for slot in Board.SLOT_COUNT:
		_note_star3(out, run.field_piece(slot))
	for index in run.bench_count():
		_note_star3(out, run.bench_piece(index))
	return out


static func _note_star3(out: Dictionary, piece: Dictionary) -> void:
	if piece.is_empty():
		return
	var unit_id := str(piece.get("unit_id", ""))
	if unit_id != "" and _int(piece.get("star", 1)) >= RunLoop.MAX_STAR:
		out[unit_id] = true


static func _int(value: Variant) -> int:
	match typeof(value):
		TYPE_INT:
			return value
		TYPE_FLOAT:
			return int(value)
		TYPE_STRING:
			return int(str(value)) if str(value).is_valid_int() else 0
		_:
			return 0
