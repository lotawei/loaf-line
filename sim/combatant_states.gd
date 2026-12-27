class_name CombatantStates
extends RefCounted

## 状态 / 装死 / 躲藏 / 洗澡 / 拖鞋块（原样从 sim/combatant.gd 迁出，行为零变化）。
## `host` 为 Combatant 实例：动态读写 host 既有字段（`_statuses` / `_play_dead*` / `_hidden*` /
## `_bathing*` / `_slipper*` / `_immune_statuses` / `_emit_cb` / `side` / `slot` / `unit_id` / `hp` …）
## 并调 host 既有 helper（`clear_status` / `apply_status`）；不写 `host: Combatant` 也不反向引用
## Combatant 以避免 class_name 循环（同 sim/battle_actions.gd / sim/battle_turn.gd）。
## combatant.gd 保留 `has_status` / `_status_beats` / `apply_status` / `clear_status` /
## `consume_status_for_action` / `tick_play_dead` / `_extend_play_dead` / `can_trigger_play_dead` /
## `_enable_habit_play_dead` / `enter_play_dead` / `_force_wake` / `_enter_hide` / `hide_pounces` /
## `_tick_hide` / `_enter_bath` / `_mark_bath_skipped` / `_end_bath` / `_does_bath_spill` /
## `_enter_slipper` / `_can_enter_slipper` / `_tick_slipper` 同名薄委托，既有调用路径不变。
## 另承接 setup() 的每场状态初值 `reset_battle_state` / `reset_immunities`，状态谓词 `is_untargetable` /
## `can_act` / `has_fool_immunity` 与 `_mark_squeezed`（combatant.gd 同名薄委托）。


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


static func _enter_hide(host, beats: int, pounce: bool = true) -> void:
	host._hidden = true
	host._hidden_beats = maxi(1, beats)
	host._hide_pounce = pounce
	host._squeezed = false


static func hide_pounces(host) -> bool:
	## 钻出纸箱后是否立即扑击：技能躲藏默认扑出；场景道具旧纸箱只躲不扑（对齐道具文案）。
	return host._hide_pounce


static func _tick_hide(host) -> bool:
	## 隐藏拍结束；耗尽则现身并应立即扑出。
	if not host._hidden:
		return false
	host._hidden_beats -= 1
	if host._hidden_beats > 0:
		return false
	host._hidden = false
	return true


static func _enter_bath(host, p_reduce: int, spill: bool) -> void:
	host._bathing = true
	host._bath_skipped = false
	host._bath_damage_reduce = maxi(0, p_reduce)
	host._bath_spill = spill


static func _mark_bath_skipped(host) -> void:
	host._bath_skipped = true


static func _end_bath(host) -> void:
	host._bathing = false
	host._bath_damage_reduce = 0
	host._bath_spill = false


static func _does_bath_spill(host) -> bool:
	return host._bath_spill


static func _enter_slipper(host, beats: int) -> void:
	host._slipper_used = true
	host._slipper = true
	apply_status(host, "slipper", maxi(1, beats))


static func _can_enter_slipper(host) -> bool:
	return not host._slipper_used and not host._play_dead and not host._fainted


static func _tick_slipper(host) -> void:
	host._slipper = false
	clear_status(host, "slipper")


static func mark_fainted(host) -> void:
	host._fainted = true
	host._play_dead = false
	host._hidden = false
	host._slipper = false
	host._bathing = false
	host.hp = 0
	host._statuses.clear()
	host._shield = 0
	host._envy_beats = 0
	host._envy_beats_total = 0
	host._envy_pct = 0.0
	host._envy_hesitate_on_tick = 2
	host._envy_hesitate_ticks = []
	host._envy_hesitate_beats = 1
	host._lay_damage_reduce = 0
	host._blend_skip_tick = false


static func reset_battle_state(host) -> void:
	## setup() 的每场初值（状态 / 装死 / 躲藏 / 洗澡 / 拖鞋 / 处世哲学每场计数）：与旧 setup 逐字等价。
	host._statuses.clear()
	host._play_dead_used = false
	host._play_dead = false
	host._play_dead_beats = 0
	host._revive_hp = 1
	host._fainted = false
	host._habit_play_dead = false
	host._hidden = false
	host._hidden_beats = 0
	host._hide_pounce = true
	host._squeezed = false
	host._bathing = false
	host._bath_skipped = false
	host._bath_damage_reduce = 0
	host._bath_spill = false
	host._slipper = false
	host._slipper_used = false
	host._hanging = false
	host._charged = false
	host._thick_skin_used = 0
	host._pass_buck_last_beat = -999
	host._cheat_death_used = false
	host._lay_flat_shield_used = 0
	host._lay_flat_front_used = 0
	host._blend_orig_atk = 0
	host._blend_skip_tick = false
	host._envy_beats = 0
	host._envy_beats_total = 0
	host._envy_pct = 0.0
	host._envy_hesitate_on_tick = 2
	host._envy_hesitate_ticks = []
	host._envy_hesitate_beats = 1
	host._fool_cursor = 0
	host._fool_last_target_slot = -1
	host._lay_damage_reduce = 0
	host.karma_debt = 0
	host.karma_fired = false
	host.fortune_parity = 0
	host.dodge_counter = 0
	host.whiff_counter = 0
	host.enlighten_used = false
	host.hoard_actions = 0
	host.still_skips = 0


static func reset_immunities(host, skill: Dictionary) -> void:
	## setup() 的免疫名单初值：扫描 skill.effects 里的 fool_immunity（缺省名单沿用旧默认）。
	host._immune_statuses = []
	for effect in skill.get("effects", []):
		if str(effect.get("type", "")) == "fool_immunity":
			var immune: Variant = effect.get(
				"immune", ["drowsy", "hesitate", "lured", "miss_prone"]
			)
			if typeof(immune) == TYPE_ARRAY:
				for status_name in immune:
					host._immune_statuses.append(str(status_name))


static func is_untargetable(host) -> bool:
	return (
		host._play_dead
		or host._fainted
		or host._hidden
		or host._slipper
		or has_status(host, "blend")
		or has_status(host, "enlighten")
		or has_status(host, "bury_head")
	)


static func can_act(host) -> bool:
	return (
		host.is_alive()
		and not host._play_dead
		and not has_status(host, "drowsy")
		and not has_status(host, "hesitate")
		and not host._hidden
		and not host._slipper
	)


static func has_fool_immunity(host) -> bool:
	## 大智若愚：带 fool_immunity 效果（immune 名单非空）的单位免疫控制类状态、免集火诱导。
	return not host._immune_statuses.is_empty()


static func _mark_squeezed(host, burst_beats: int) -> void:
	host._squeezed = true
	host._hidden_beats = maxi(1, burst_beats)
