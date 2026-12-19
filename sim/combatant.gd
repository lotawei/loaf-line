class_name Combatant
extends RefCounted

## 场上棋子运行时状态。模拟层纯数据。

var unit_id: String = ""
var side: int = 0
var slot: int = 0
## 棋子星级 1..3（0/未知按 1）：只用于表现层分档与数据查表，不参与数值计算。
var star: int = 1
var atk: int = 0
var max_hp: int = 0
var hp: int = 0
var skill_id: String = ""
var skill: Dictionary = {}
var habits: Array = []
## 处世哲学第二批（docs/design/philosophy-skills.md §3）：每场计数与状态标记。
var karma_debt: int = 0  ## 天道好轮回：前 3 拍累计的承伤债
var karma_fired: bool = false  ## 天道好轮回：本场是否已结算（每场仅一次）
var fortune_parity: int = 0  ## 福祸相依：重击交替计数（偶数次=福，奇数次=祸）
var dodge_counter: int = 0  ## 难得糊涂：单体受击周期计数
var whiff_counter: int = 0  ## 难得糊涂：普攻周期计数
var enlighten_used: bool = false  ## 上善若水：本场是否已悟道（每场一次）
var hoard_actions: int = 0  ## 厚积薄发：已完成的行动次数（每 actions 次攒 1 层）
var still_skips: int = 0  ## 以静制动：已跳过的拍数（攻击后清零）
var _attack_bonus: int = 0  ## 下一次攻击的额外伤害（塞翁失马 / 掩耳盗铃 等，攻击后清零）

var _statuses: Dictionary = {}
var _play_dead_used: bool = false
var _play_dead: bool = false
var _play_dead_beats: int = 0
var _revive_hp: int = 1
var _fainted: bool = false
var _habit_play_dead: bool = false
var _shield: int = 0
var _shield_gained: int = 0
var _stretch_ready: bool = false
var _acted: bool = false
var _just_yawned: bool = false
var _hidden: bool = false
var _hidden_beats: int = 0
var _squeezed: bool = false
var _hide_pounce: bool = true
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
## 处世哲学技能 / 羁绊的每场计数与临时字段（随 Combatant 一场生成、一场销毁）。
var _emit_cb: Callable = Callable()  ## 状态被免疫时回调 Battle._emit 发 status_immune
var _immune_statuses: Array = []  ## 大智若愚：apply_status 直接挡掉的状态名
var _thick_skin_used: int = 0  ## 老油条 2 档：已减伤次数
var _pass_buck_last_beat: int = -999  ## 老油条 4 档：上一次甩锅的全局 beat
var _cheat_death_used: bool = false  ## 天命人 2 档：本场是否已免死
var _lay_flat_shield_used: int = 0  ## 躺平学 2 档：已领盾次数
var _lay_flat_front_used: int = 0  ## 躺平学 3 档：已打前排真伤次数
var _blend_orig_atk: int = 0  ## 和光同尘：平均前的原 atk
var _blend_skip_tick: bool = false  ## 施放拍本身不 tick blend 拍数
var _envy_beats: int = 0  ## 德不配位：剩余目标行动次数
var _envy_beats_total: int = 0  ## 德不配位：挂上时的总目标行动次数（算第几次 tick）
var _envy_pct: float = 0.0  ## 德不配位：每目标行动掉血百分比
var _envy_hesitate_on_tick: int = 2  ## 德不配位：第几次目标行动施加犹豫
var _envy_hesitate_ticks: Array = []  ## 德不配位：要施加犹豫的 tick 序号表（多个）
var _envy_hesitate_beats: int = 1  ## 德不配位：犹豫拍数
var _fool_cursor: int = 0  ## 大智若愚：散列选目标游标
var _fool_last_target_slot: int = -1  ## 大智若愚：上一次打的目标槽位
var _lay_damage_reduce: int = 0  ## 无为而治：躺平期间减伤点数


func setup(def: Dictionary, p_side: int, p_slot: int, skill_def: Dictionary) -> void:
	unit_id = str(def.get("id", ""))
	side = p_side
	slot = p_slot
	star = clampi(int(skill_def.get("star", def.get("star", 1))), 1, 3)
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
	_shield_gained = 0
	_stretch_ready = false
	_acted = false
	_just_yawned = false
	_hidden = false
	_hidden_beats = 0
	_hide_pounce = true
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
	_thick_skin_used = 0
	_pass_buck_last_beat = -999
	_cheat_death_used = false
	_lay_flat_shield_used = 0
	_lay_flat_front_used = 0
	_blend_orig_atk = 0
	_blend_skip_tick = false
	_envy_beats = 0
	_envy_beats_total = 0
	_envy_pct = 0.0
	_envy_hesitate_on_tick = 2
	_envy_hesitate_ticks = []
	_envy_hesitate_beats = 1
	_fool_cursor = 0
	_fool_last_target_slot = -1
	_lay_damage_reduce = 0
	karma_debt = 0
	karma_fired = false
	fortune_parity = 0
	dodge_counter = 0
	whiff_counter = 0
	enlighten_used = false
	hoard_actions = 0
	still_skips = 0
	_attack_bonus = 0
	_immune_statuses = []
	for effect in skill.get("effects", []):
		if str(effect.get("type", "")) == "fool_immunity":
			var immune: Variant = effect.get(
				"immune", ["drowsy", "hesitate", "lured", "miss_prone"]
			)
			if typeof(immune) == TYPE_ARRAY:
				for status_name in immune:
					_immune_statuses.append(str(status_name))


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
	return (
		_play_dead
		or _fainted
		or _hidden
		or _slipper
		or has_status("blend")
		or has_status("enlighten")
		or has_status("bury_head")
	)


func has_fool_immunity() -> bool:
	## 大智若愚：带 fool_immunity 效果（immune 名单非空）的单位免疫控制类状态、免集火诱导。
	return not _immune_statuses.is_empty()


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
	if _immune_statuses.has(status):
		## 大智若愚：不写入状态表、不发 status_applied，改发 status_immune。
		if _emit_cb.is_valid():
			(
				_emit_cb
				. call(
					{
						"type": "status_immune",
						"status": status,
						"side": side,
						"slot": slot,
						"unit_id": unit_id,
					}
				)
			)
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
	## 装死优先于躺平：进装死清掉无为而治的躺平状态（避免复活后再白躺）。
	clear_status("wuwei_lay")
	_lay_damage_reduce = 0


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
		_shield_gained += amount


func _shield_value() -> int:
	return _shield


func shield_gained() -> int:
	## 本场累计获得的护盾总量（含已消耗与仍在身上的；供战斗结算统计读取）。
	return _shield_gained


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


func _add_attack_bonus(amount: int) -> void:
	## 第三次哲学批次的「下次攻击 +N」通用池：塞翁失马 / 掩耳盗铃 等共用，攻击后清零。
	if amount > 0:
		_attack_bonus += amount


func _attack_bonus_value() -> int:
	return _attack_bonus


func consume_attack_bonus() -> int:
	var n := _attack_bonus
	_attack_bonus = 0
	return n


func _mark_acted() -> void:
	_acted = true
	_just_yawned = false


func _tick_towel_cover() -> void:
	## 湿毛巾盖巾减伤按「自己的下一拍开始」消耗：施放当拍不 tick，
	## 中间敌方出手都吃到减伤，下一次轮到自己时清零。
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


## 表现层读「上一次打到我的人」做后仰方向；(-1,-1) 表示未知。
func last_attacker_cell() -> Vector2i:
	return Vector2i(_last_attacker_side, _last_attacker_slot)


func _enter_hide(beats: int, pounce: bool = true) -> void:
	_hidden = true
	_hidden_beats = maxi(1, beats)
	_hide_pounce = pounce
	_squeezed = false


func hide_pounces() -> bool:
	## 钻出纸箱后是否立即扑击：技能躲藏默认扑出；场景道具旧纸箱只躲不扑（对齐道具文案）。
	return _hide_pounce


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
	if has_status("wuwei_lay"):
		n += _lay_damage_reduce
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
	_envy_beats = 0
	_envy_beats_total = 0
	_envy_pct = 0.0
	_envy_hesitate_on_tick = 2
	_envy_hesitate_ticks = []
	_envy_hesitate_beats = 1
	_lay_damage_reduce = 0
	_blend_skip_tick = false
