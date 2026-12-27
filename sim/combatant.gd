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
	CombatantStates.reset_battle_state(self)
	CombatantResources.reset_battle_state(self)
	_bandage_first_skill = false
	_piece_uid = 0
	_item_id = ""
	CombatantStates.reset_immunities(self, skill)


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
	return CombatantStates.is_untargetable(self)


func has_fool_immunity() -> bool:
	## 大智若愚：带 fool_immunity 效果（immune 名单非空）的单位免疫控制类状态、免集火诱导。
	return CombatantStates.has_fool_immunity(self)


func can_act() -> bool:
	return CombatantStates.can_act(self)


func has_status(status: String) -> bool:
	return CombatantStates.has_status(self, status)


func _status_beats(status: String) -> int:
	return CombatantStates._status_beats(self, status)


func apply_status(status: String, beats: int) -> void:
	CombatantStates.apply_status(self, status, beats)


func clear_status(status: String) -> void:
	CombatantStates.clear_status(self, status)


func consume_status_for_action() -> String:
	return CombatantStates.consume_status_for_action(self)


func tick_play_dead() -> bool:
	return CombatantStates.tick_play_dead(self)


func _extend_play_dead(extra_beats: int) -> void:
	CombatantStates._extend_play_dead(self, extra_beats)


func can_trigger_play_dead() -> bool:
	return CombatantStates.can_trigger_play_dead(self)


func _enable_habit_play_dead() -> void:
	CombatantStates._enable_habit_play_dead(self)


func enter_play_dead(beats: int = 1, p_revive_hp: int = 1) -> void:
	CombatantStates.enter_play_dead(self, beats, p_revive_hp)


func _force_wake(p_hp: int = -1) -> void:
	CombatantStates._force_wake(self, p_hp)


func heal(amount: int) -> int:
	return CombatantResources.heal(self, amount)


func _add_shield(amount: int) -> void:
	CombatantResources._add_shield(self, amount)


func _shield_value() -> int:
	return CombatantResources._shield_value(self)


func shield_gained() -> int:
	## 本场累计获得的护盾总量（含已消耗与仍在身上的；供战斗结算统计读取）。
	return CombatantResources.shield_gained(self)


func _absorb_with_shield(amount: int) -> int:
	## 用护盾吸收伤害，返回剩余未吸收伤害。
	return CombatantResources._absorb_with_shield(self, amount)


func _mark_stretch_ready() -> void:
	CombatantResources._mark_stretch_ready(self)


func consume_stretch_bonus() -> int:
	return CombatantResources.consume_stretch_bonus(self)


func _add_attack_bonus(amount: int) -> void:
	## 第三次哲学批次的「下次攻击 +N」通用池：塞翁失马 / 掩耳盗铃 等共用，攻击后清零。
	CombatantResources._add_attack_bonus(self, amount)


func _attack_bonus_value() -> int:
	return CombatantResources._attack_bonus_value(self)


func consume_attack_bonus() -> int:
	return CombatantResources.consume_attack_bonus(self)


func _mark_acted() -> void:
	CombatantResources._mark_acted(self)


func _tick_towel_cover() -> void:
	## 湿毛巾盖巾减伤按「自己的下一拍开始」消耗：施放当拍不 tick，
	## 中间敌方出手都吃到减伤，下一次轮到自己时清零。
	CombatantResources._tick_towel_cover(self)


func _mark_just_yawned() -> void:
	CombatantResources._mark_just_yawned(self)


func _has_just_yawned() -> bool:
	return CombatantResources._has_just_yawned(self)


func _set_last_attacker(p_side: int, p_slot: int) -> void:
	CombatantResources._set_last_attacker(self, p_side, p_slot)


## 表现层读「上一次打到我的人」做后仰方向；(-1,-1) 表示未知。
func last_attacker_cell() -> Vector2i:
	return CombatantResources.last_attacker_cell(self)


func _enter_hide(beats: int, pounce: bool = true) -> void:
	CombatantStates._enter_hide(self, beats, pounce)


func hide_pounces() -> bool:
	return CombatantStates.hide_pounces(self)


func _mark_squeezed(burst_beats: int) -> void:
	CombatantStates._mark_squeezed(self, burst_beats)


func _is_squeezed() -> bool:
	return _squeezed


func _tick_hide() -> bool:
	return CombatantStates._tick_hide(self)


func _enter_bath(p_reduce: int, spill: bool) -> void:
	CombatantStates._enter_bath(self, p_reduce, spill)


func _mark_bath_skipped() -> void:
	CombatantStates._mark_bath_skipped(self)


func _end_bath() -> void:
	CombatantStates._end_bath(self)


func _does_bath_spill() -> bool:
	return CombatantStates._does_bath_spill(self)


func _damage_reduce() -> int:
	return CombatantResources._damage_reduce(self)


func _enter_slipper(beats: int) -> void:
	CombatantStates._enter_slipper(self, beats)


func _can_enter_slipper() -> bool:
	return CombatantStates._can_enter_slipper(self)


func _tick_slipper() -> void:
	CombatantStates._tick_slipper(self)


func _set_hanging(on: bool) -> void:
	_hanging = on


func _is_charged() -> bool:
	return _charged


func _set_charged(on: bool) -> void:
	_charged = on


func set_temp_damage_reduce(amount: int) -> void:
	CombatantResources.set_temp_damage_reduce(self, amount)


func set_meta_uid(uid: int) -> void:
	_piece_uid = uid


func meta_uid() -> int:
	return _piece_uid


func set_item_id(item_id: String) -> void:
	_item_id = item_id


func item_id() -> String:
	return _item_id


func enable_bandage_first_skill() -> void:
	CombatantResources.enable_bandage_first_skill(self)


func has_bandage_first_skill() -> bool:
	return CombatantResources.has_bandage_first_skill(self)


func consume_bandage_first_skill() -> bool:
	## 消费一次「首动优先技能 / 判定必成」。返回是否刚消费。
	return CombatantResources.consume_bandage_first_skill(self)


func mark_fainted() -> void:
	CombatantStates.mark_fainted(self)
