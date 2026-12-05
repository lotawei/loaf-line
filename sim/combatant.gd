class_name Combatant
extends RefCounted

## 场上棋子运行时状态。模拟层纯数据。

var unit_id: String = ""
var side: int = 0
var slot: int = 0
var atk: int = 0
var max_hp: int = 0
var hp: int = 0
var skill_id: String = ""
var skill: Dictionary = {}

var _statuses: Dictionary = {}
var _play_dead_used: bool = false
var _play_dead: bool = false
var _fainted: bool = false


func setup(def: Dictionary, p_side: int, p_slot: int, skill_def: Dictionary) -> void:
	unit_id = str(def.get("id", ""))
	side = p_side
	slot = p_slot
	atk = int(def.get("atk", 0))
	max_hp = int(def.get("hp", 0))
	hp = max_hp
	skill_id = str(def.get("skill_id", ""))
	skill = skill_def.duplicate(true)
	_statuses.clear()
	_play_dead_used = false
	_play_dead = false
	_fainted = false


func is_alive() -> bool:
	return not _fainted and (hp > 0 or _play_dead)


func is_fainted() -> bool:
	return _fainted


func is_play_dead() -> bool:
	return _play_dead


func is_untargetable() -> bool:
	return _play_dead or _fainted


func can_act() -> bool:
	return is_alive() and not _play_dead and not has_status("drowsy")


func has_status(status: String) -> bool:
	return _statuses.has(status) and int(_statuses[status]) > 0


func status_beats(status: String) -> int:
	return int(_statuses.get(status, 0))


func apply_status(status: String, beats: int) -> void:
	if beats <= 0:
		return
	_statuses[status] = max(int(_statuses.get(status, 0)), beats)


func clear_status(status: String) -> void:
	_statuses.erase(status)


func consume_status_for_action() -> String:
	## 行动开始时消费会跳过行动的状态。返回跳过原因；空串表示可行动。
	if _play_dead:
		return "play_dead"
	if has_status("drowsy"):
		_statuses["drowsy"] = int(_statuses["drowsy"]) - 1
		if int(_statuses["drowsy"]) <= 0:
			_statuses.erase("drowsy")
		return "drowsy"
	return ""


func tick_play_dead() -> bool:
	## 装死拍结束：若仍在装死则爬起。返回是否刚复活。
	if not _play_dead:
		return false
	_play_dead = false
	hp = 1
	return true


func can_trigger_play_dead() -> bool:
	if _play_dead_used:
		return false
	if skill.is_empty():
		return false
	return str(skill.get("trigger", "")) == "on_lethal"


func enter_play_dead() -> void:
	_play_dead_used = true
	_play_dead = true
	hp = 0


func heal(amount: int) -> int:
	if not is_alive() or _play_dead or amount <= 0:
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	return hp - before


func mark_fainted() -> void:
	_fainted = true
	_play_dead = false
	hp = 0
	_statuses.clear()
