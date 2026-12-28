class_name CombatantStatus
extends RefCounted

## 状态 / 装死块（原样从 sim/combatant_states.gd 迁出，行为零变化）。
## `host` 为 Combatant 实例：动态读写 host 既有字段（`_statuses` / `_play_dead*` /
## `_immune_statuses` / `_emit_cb` / `side` / `slot` / `unit_id` / `hp` / `skill` …）；
## 不写 `host: Combatant` 也不反向引用 Combatant / CombatantStates 以避免 class_name 循环
## （同 sim/combatant_init.gd）。CombatantStates 保留同名 static 薄委托，既有调用路径不变。


static func has_status(host, status: String) -> bool:
	return host._statuses.has(status) and int(host._statuses[status]) > 0


static func _status_beats(host, status: String) -> int:
	return int(host._statuses.get(status, 0))


static func apply_status(host, status: String, beats: int) -> void:
	if beats <= 0:
		return
	if host._immune_statuses.has(status):
		## 大智若愚：不写入状态表、不发 status_applied，改发 status_immune。
		if host._emit_cb.is_valid():
			(
				host
				. _emit_cb
				. call(
					{
						"type": "status_immune",
						"status": status,
						"side": host.side,
						"slot": host.slot,
						"unit_id": host.unit_id,
					}
				)
			)
		return
	host._statuses[status] = max(int(host._statuses.get(status, 0)), beats)


static func clear_status(host, status: String) -> void:
	host._statuses.erase(status)


static func consume_status_for_action(host) -> String:
	## 行动开始时消费会跳过行动的状态。返回跳过原因；空串表示可行动。
	if host._play_dead:
		return "play_dead"
	if host._hidden:
		return "hide"
	if host._slipper:
		return "slipper"
	if host._bathing and not host._bath_skipped:
		return "bath"
	for status_name in ["hesitate", "drowsy"]:
		if has_status(host, status_name):
			host._statuses[status_name] = int(host._statuses[status_name]) - 1
			if int(host._statuses[status_name]) <= 0:
				host._statuses.erase(status_name)
			return status_name
	return ""


static func tick_play_dead(host) -> bool:
	## 装死拍结束：剩余拍数耗尽则爬起。返回是否刚复活。
	if not host._play_dead:
		return false
	host._play_dead_beats -= 1
	if host._play_dead_beats > 0:
		return false
	host._play_dead = false
	host.hp = host._revive_hp
	return true


static func _extend_play_dead(host, extra_beats: int) -> void:
	if host._play_dead and extra_beats > 0:
		host._play_dead_beats += extra_beats


static func can_trigger_play_dead(host) -> bool:
	if host._play_dead_used:
		return false
	if host._habit_play_dead:
		return true
	if host.skill.is_empty():
		return false
	return str(host.skill.get("trigger", "")) == "on_lethal"


static func _enable_habit_play_dead(host) -> void:
	host._habit_play_dead = true


static func enter_play_dead(host, beats: int = 1, p_revive_hp: int = 1) -> void:
	host._play_dead_used = true
	host._play_dead = true
	host.hp = 0
	host._play_dead_beats = maxi(1, beats)
	host._revive_hp = maxi(1, p_revive_hp)
	## 装死优先于躺平：进装死清掉无为而治的躺平状态（避免复活后再白躺）。
	clear_status(host, "wuwei_lay")
	host._lay_damage_reduce = 0


static func _force_wake(host, p_hp: int = -1) -> void:
	host._play_dead = false
	host._play_dead_beats = 0
	if p_hp > 0:
		host.hp = p_hp
	elif host.hp <= 0:
		host.hp = host._revive_hp
