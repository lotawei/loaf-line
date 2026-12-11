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
var habits: Array = []

var _statuses: Dictionary = {}
var _play_dead_used: bool = false
var _play_dead: bool = false
var _play_dead_beats: int = 0
var _revive_hp: int = 1
var _fainted: bool = false
var _habit_play_dead: bool = false
var _shield: int = 0
var _stretch_ready: bool = false
var _acted: bool = false
var _just_yawned: bool = false
var _hidden: bool = false
var _hidden_beats: int = 0
var _squeezed: bool = false
var _bathing: bool = false
var _bath_skipped: bool = false
var _bath_damage_reduce: int = 0
var _bath_spill: bool = false
var _slipper: bool = false
var _slipper_used: bool = false
var _hanging: bool = false
var _charged: bool = false
var _last_attacker_side: int = -1
var _last_attacker_slot: int = -1
var _bandage_first_skill: bool = false
var _piece_uid: int = 0
var _item_id: String = ""
var _temp_damage_reduce: int = 0


func setup(def: Dictionary, p_side: int, p_slot: int, skill_def: Dictionary) -> void:
	unit_id = str(def.get("id", ""))
	side = p_side
	slot = p_slot
	atk = int(def.get("atk", 0))
	max_hp = int(def.get("hp", 0))
	hp = max_hp
	skill_id = str(def.get("skill_id", ""))
	skill = skill_def.duplicate(true)
	habits = []
	for h in def.get("habits", []):
		habits.append(str(h))
	_statuses.clear()
	_play_dead_used = false
	_play_dead = false
	_play_dead_beats = 0
	_revive_hp = 1
	_fainted = false
	_habit_play_dead = false
	_shield = 0
	_stretch_ready = false
	_acted = false
	_just_yawned = false
	_hidden = false
	_hidden_beats = 0
	_squeezed = false
	_bathing = false
	_bath_skipped = false
	_bath_damage_reduce = 0
	_bath_spill = false
	_slipper = false
	_slipper_used = false
	_hanging = false
	_charged = false
	_last_attacker_side = -1
	_last_attacker_slot = -1
	_bandage_first_skill = false
	_piece_uid = 0
	_item_id = ""
	_temp_damage_reduce = 0


func has_habit(habit_id: String) -> bool:
	return habits.has(habit_id)


func is_alive() -> bool:
	return not _fainted and (hp > 0 or _play_dead)


func is_fainted() -> bool:
	return _fainted


func is_play_dead() -> bool:
	return _play_dead


func _is_hidden() -> bool:
	return _hidden


func _is_bathing() -> bool:
	return _bathing


func _is_slipper() -> bool:
	return _slipper


func _is_hanging() -> bool:
	return _hanging


func is_untargetable() -> bool:
	return _play_dead or _fainted or _hidden or _slipper


func can_act() -> bool:
	return (
		is_alive()
		and not _play_dead
		and not has_status("drowsy")
		and not has_status("hesitate")
		and not _hidden
		and not _slipper
	)


func has_status(status: String) -> bool:
	return _statuses.has(status) and int(_statuses[status]) > 0


func _status_beats(status: String) -> int:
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
	if _hidden:
		return "hide"
	if _slipper:
		return "slipper"
	if _bathing and not _bath_skipped:
		return "bath"
	for status_name in ["hesitate", "drowsy"]:
		if has_status(status_name):
			_statuses[status_name] = int(_statuses[status_name]) - 1
			if int(_statuses[status_name]) <= 0:
				_statuses.erase(status_name)
			return status_name
	return ""


func tick_play_dead() -> bool:
	## 装死拍结束：剩余拍数耗尽则爬起。返回是否刚复活。
	if not _play_dead:
		return false
	_play_dead_beats -= 1
	if _play_dead_beats > 0:
		return false
	_play_dead = false
	hp = _revive_hp
	return true


func _extend_play_dead(extra_beats: int) -> void:
	if _play_dead and extra_beats > 0:
		_play_dead_beats += extra_beats


func can_trigger_play_dead() -> bool:
	if _play_dead_used:
		return false
	if _habit_play_dead:
		return true
	if skill.is_empty():
		return false
	return str(skill.get("trigger", "")) == "on_lethal"


func _enable_habit_play_dead() -> void:
	_habit_play_dead = true


func enter_play_dead(beats: int = 1, p_revive_hp: int = 1) -> void:
	_play_dead_used = true
	_play_dead = true
	hp = 0
	_play_dead_beats = maxi(1, beats)
	_revive_hp = maxi(1, p_revive_hp)


func _force_wake(p_hp: int = -1) -> void:
	_play_dead = false
	_play_dead_beats = 0
	if p_hp > 0:
		hp = p_hp
	elif hp <= 0:
		hp = _revive_hp


func heal(amount: int) -> int:
	if not is_alive() or _play_dead or amount <= 0:
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	return hp - before


func _add_shield(amount: int) -> void:
	if amount > 0:
		_shield += amount


func _shield_value() -> int:
	return _shield


func _absorb_with_shield(amount: int) -> int:
	## 用护盾吸收伤害，返回剩余未吸收伤害。
	if amount <= 0 or _shield <= 0:
		return amount
	var used: int = mini(_shield, amount)
	_shield -= used
	return amount - used


func _mark_stretch_ready() -> void:
	_stretch_ready = true


func consume_stretch_bonus() -> int:
	if not _stretch_ready or _acted:
		return 0
	_stretch_ready = false
	return 1


func _mark_acted() -> void:
	_acted = true
	_just_yawned = false
	if has_status("towel_cover"):
		clear_status("towel_cover")
		_temp_damage_reduce = 0


func _mark_just_yawned() -> void:
	_just_yawned = true


func _has_just_yawned() -> bool:
	return _just_yawned


func _set_last_attacker(p_side: int, p_slot: int) -> void:
	_last_attacker_side = p_side
	_last_attacker_slot = p_slot


func _enter_hide(beats: int) -> void:
	_hidden = true
	_hidden_beats = maxi(1, beats)
	_squeezed = false


func _mark_squeezed(burst_beats: int) -> void:
	_squeezed = true
	_hidden_beats = maxi(1, burst_beats)


func _is_squeezed() -> bool:
	return _squeezed


func _tick_hide() -> bool:
	## 隐藏拍结束；耗尽则现身并应立即扑出。
	if not _hidden:
		return false
	_hidden_beats -= 1
	if _hidden_beats > 0:
		return false
	_hidden = false
	return true


func _enter_bath(p_reduce: int, spill: bool) -> void:
	_bathing = true
	_bath_skipped = false
	_bath_damage_reduce = maxi(0, p_reduce)
	_bath_spill = spill


func _mark_bath_skipped() -> void:
	_bath_skipped = true


func _end_bath() -> void:
	_bathing = false
	_bath_damage_reduce = 0
	_bath_spill = false


func _does_bath_spill() -> bool:
	return _bath_spill


func _damage_reduce() -> int:
	var n := 0
	if _bathing:
		n += _bath_damage_reduce
	if has_status("towel_cover"):
		n += _temp_damage_reduce
	return n


func _enter_slipper(beats: int) -> void:
	_slipper_used = true
	_slipper = true
	apply_status("slipper", maxi(1, beats))


func _can_enter_slipper() -> bool:
	return not _slipper_used and not _play_dead and not _fainted


func _tick_slipper() -> void:
	_slipper = false
	clear_status("slipper")


func _set_hanging(on: bool) -> void:
	_hanging = on


func _is_charged() -> bool:
	return _charged


func _set_charged(on: bool) -> void:
	_charged = on


func set_temp_damage_reduce(amount: int) -> void:
	_temp_damage_reduce = maxi(0, amount)


func set_meta_uid(uid: int) -> void:
	_piece_uid = uid


func meta_uid() -> int:
	return _piece_uid


func set_item_id(item_id: String) -> void:
	_item_id = item_id


func item_id() -> String:
	return _item_id


func enable_bandage_first_skill() -> void:
	_bandage_first_skill = true


func has_bandage_first_skill() -> bool:
	return _bandage_first_skill


func consume_bandage_first_skill() -> bool:
	## 消费一次「首动优先技能 / 判定必成」。返回是否刚消费。
	if not _bandage_first_skill:
		return false
	_bandage_first_skill = false
	_piece_uid = 0
	_item_id = ""
	_temp_damage_reduce = 0
	return true


func mark_fainted() -> void:
	_fainted = true
	_play_dead = false
	_hidden = false
	_slipper = false
	_bathing = false
	hp = 0
	_statuses.clear()
	_shield = 0
