class_name Battle
extends RefCounted

## 拍子制自动战斗。确定性；事件单向交给表现层（tick / hit / cancel 及技能/系伤事件）。

enum Side { PLAYER, ENEMY }

var _catalog: UnitCatalog
var _board: Board
var _habits: HabitRuntime
var _skills: SkillRuntime
var _combos: ComboRuntime
var _lines: Array = []
var _focus: Array = [{}, {}]
var _events: Array = []
var _action_queue: Array = []
var _queue_index: int = 0
var _beat: int = 0
var _finished: bool = false
var _winner: StringName = &""
var _started: bool = false
## 处世哲学技能 / 羁绊的拍内上下文。
var _current_actor: Combatant = null  ## 当前正在结算行动的单位（结算被动钩子时用）
var _turn_attack: bool = false  ## 本拍是否发起了一次攻击行动（普攻 / 伤害技能）
var _faint_serial: int = 0  ## 本场 faint 次数，用于判断一次行动是否造成阵亡
## 本场统计（双方都记，按 side:slot 分开，不按 unit_id 聚合）：
## - damage_dealt：打出的有效伤害 = 实际扣血 + 打掉的护盾；溢出不计。
## - damage_taken：实际扣血 + 护盾吸收。
## - shield_absorbed：护盾实际吸收的伤害；shielded：护盾获得总量（_add_shield 记账，含未消耗）。
## - healed：提供/接受的实际治疗量（heal 事件 amount 已是净回血；有 source_side/slot 且非自身记给出力者，
##   自愈或无来源记给被治疗者）。
## - skips：跳过行动次数（与 skip 事件一致：drowsy/装死/隐藏/拖鞋/洗澡/犹豫等）。
## - misses：打偏次数；actions：非跳过地执行一次行动（含打偏/无目标）；skills_cast：skill 事件次数。
## - kills：造成阵亡次数；died_beat：首次阵亡拍（没死 = -1；装死不算阵亡）。
var _stats: Dictionary = {}
## 处世哲学第二批：过犹不及全场账本（_ledger[side][slot] = {dealt, taken}）、
## 端水大师链接表（_links["side:slot"] -> 伙伴 slot；双向）、上阵数。
var _ledger: Array = [[{}, {}, {}, {}, {}], [{}, {}, {}, {}, {}]]
var _links: Dictionary = {}
var _link_side: int = -1
var _link_a: int = -1
var _link_b: int = -1
var _link_round_up: bool = false  ## 端水大师 3★：平摊的两半都向上取整（默认主 ceil / 伙伴 floor）
var _deployed_counts: Array = [0, 0]


func _init(catalog: UnitCatalog) -> void:
	_catalog = catalog
	_board = Board.new()
	_lines = [[null, null, null, null, null], [null, null, null, null, null]]
	_habits = HabitRuntime.new()
	_skills = SkillRuntime.new()
	_combos = ComboRuntime.new()
	_habits.setup(
		_catalog,
		_lines,
		Callable(self, "_emit"),
		Callable(self, "_deal_direct"),
		Callable(self, "_heal_unit")
	)
	_skills.setup(self)
	_combos.setup(self)
	_rebuild_queue()


func place(side: int, slot: int, unit_id: String, hp_override: int = -1) -> void:
	var def := _catalog.get_unit(unit_id)
	var skill_def := _catalog.get_skill(str(def.get("skill_id", "")))
	place_with_skill(side, slot, unit_id, hp_override, skill_def)


func place_with_skill(
	side: int, slot: int, unit_id: String, hp_override: int, skill_def: Dictionary
) -> void:
	assert(side == Side.PLAYER or side == Side.ENEMY)
	assert(slot >= 0 and slot < Board.SLOT_COUNT)
	var def := _catalog.get_unit(unit_id)
	assert(not def.is_empty(), "unknown unit %s" % unit_id)
	var unit := Combatant.new()
	var skill := (
		skill_def if not skill_def.is_empty() else _catalog.get_skill(str(def.get("skill_id", "")))
	)
	unit.setup(def, side, slot, skill)
	unit._emit_cb = Callable(self, "_emit")
	if hp_override > 0:
		unit.hp = mini(hp_override, unit.max_hp)
	_lines[side][slot] = unit
	_habits.recompute()


func habit_count(side: int, habit_id: String) -> int:
	_habits.recompute()
	return _habits.habit_count(side, habit_id)


func active_habit_tier(side: int, habit_id: String) -> int:
	_habits.recompute()
	return _habits.active_tier(side, habit_id)


func start() -> void:
	_events.clear()
	_beat = 0
	_finished = false
	_winner = &""
	_queue_index = 0
	_started = true
	_current_actor = null
	_turn_attack = false
	_faint_serial = 0
	_reset_stats()
	_rebuild_queue()
	_focus = [{}, {}]
	_habits.setup(
		_catalog,
		_lines,
		Callable(self, "_emit"),
		Callable(self, "_deal_direct"),
		Callable(self, "_heal_unit")
	)
	_skills.setup(self)
	_combos.setup(self)
	_habits.recompute()
	_emit({"type": "battle_start"})
	_habits.on_battle_start()
	_skills.on_battle_start()
	_trigger_battle_start_heals()
	_combos.on_battle_start()
	_notify_wets()
	_check_finished()


func step() -> bool:
	if not _started:
		start()
	if _finished:
		return false
	while true:
		if _action_queue.is_empty() or _queue_index >= _action_queue.size():
			_queue_index = 0
			_rebuild_queue()
		var item: Dictionary = _action_queue[_queue_index]
		_queue_index += 1
		var side: int = int(item["side"])
		var slot: int = int(item["slot"])
		var actor: Combatant = get_combatant(side, slot)
		if actor == null or not actor.is_alive():
			if _finished:
				return false
			continue
		_beat += 1
		_habits.set_beat(_beat)
		_skills.on_beat_tick(_beat)
		if not actor.is_alive():
			_check_finished()
			return not _finished
		_emit(
			{
				"type": "tick",
				"side": side,
				"slot": slot,
				"beat": _beat,
				"unit_id": actor.unit_id,
			}
		)
		_resolve_actor_turn(actor)
		_check_finished()
		return not _finished
	return false


func _resolve_actor_turn(actor: Combatant) -> void:
	_current_actor = actor
	_turn_attack = false
	var faints_before := _faint_serial
	_resolve_actor_turn_inner(actor)
	_current_actor = null
	# 攻击行动结算完（无论是否击杀）：喂给习得性无助等「攻击未击杀」光环。
	if _turn_attack:
		_skills.note_attack_resolved(actor, _beat, _faint_serial > faints_before)
	_tick_turn_end_statuses(actor)


func _resolve_actor_turn_inner(actor: Combatant) -> void:
	## 湿毛巾 3★ 盖巾：持续 1 拍，到自己下一次行动开始才收掉。
	actor._tick_towel_cover()
	if actor.is_play_dead():
		_resolve_play_dead_turn(actor)
		return
	# 德不配位：目标每次行动开始先吃 DoT；第 2 次行动被犹豫跳过，第 3 次掉血后清除。
	# 装死期间不 tick（上面已 return），即「装死期间暂停计数」。
	if actor._envy_beats > 0:
		_tick_envy_curse(actor)
		if not actor.is_alive():
			return
	if _resolve_skip_turn(actor):
		return
	_perform_action(actor)
	_habits.after_action(actor)
	_notify_wets()


func _resolve_play_dead_turn(actor: Combatant) -> void:
	_skip(actor, "play_dead")
	if actor.tick_play_dead():
		_emit(
			{
				"type": "revive",
				"side": actor.side,
				"slot": actor.slot,
				"hp": actor.hp,
				"unit_id": actor.unit_id,
			}
		)
		_skills.on_revive(actor)


func _resolve_skip_turn(actor: Combatant) -> bool:
	## 本拍是否「跳过行动」：隐藏 / 拖鞋 / 泡澡 / 无为而治躺平 / drowsy·hesitate。
	## 返回 true 表示这一拍不行动（原因已通过 _skip 广播，躺平学等羁绊在 _skip 里结算）。
	if actor._is_hidden():
		_skip(actor, "hide")
		if actor._tick_hide() and actor.hide_pounces():
			_skills.try_pounce(actor)
		return true
	if actor._is_slipper():
		_skip(actor, "slipper")
		actor._tick_slipper()
		return true
	if actor._is_bathing() and not actor._bath_skipped:
		_skip(actor, "bath")
		actor._mark_bath_skipped()
		return true
	if actor._is_bathing() and actor._bath_skipped:
		actor._end_bath()
	# 无为而治：躺 2 拍，每次轮到自己跳过行动并给相邻友军 +1 护盾；优先于 drowsy/hesitate 消耗。
	if actor.has_status("wuwei_lay"):
		_skip(actor, "lay_flat")
		_skills.on_wuwei_lay_turn(actor)
		return true
	var skip_reason := actor.consume_status_for_action()
	if skip_reason != "":
		_skip(actor, skip_reason)
		return true
	return false


func _skip(actor: Combatant, reason: String) -> void:
	_emit(
		{
			"type": "skip",
			"side": actor.side,
			"slot": actor.slot,
			"reason": reason,
			"unit_id": actor.unit_id,
		}
	)
	_habits.on_unit_skipped(actor, reason)
	_skills.on_skip_tick(actor)


func _tick_envy_curse(actor: Combatant) -> void:
	## 德不配位 DoT：每个目标行动开始掉 max(1, floor(max_hp * pct)) 真伤（不吃护盾/减伤、
	## 不触发受击类羁绊）；第 hesitate 个目标行动额外 hesitate 拍；最后一次掉血后清除诅咒。
	## 犹豫 tick 序号表来自 effect.hesitate_ticks（缺省回退单个 hesitate_on_tick）。
	var dmg := maxi(1, int(floor(float(actor.max_hp) * actor._envy_pct)))
	var tick_index := actor._envy_beats_total - actor._envy_beats + 1
	actor._envy_beats -= 1
	_deal_direct(null, actor, dmg, true, true, true, true)
	if not actor.is_alive():
		actor._envy_beats = 0
		actor._envy_beats_total = 0
		actor.clear_status("envy_curse")
		return
	var hesitate_now := _envy_hesitate_on(actor, tick_index)
	if actor._envy_beats == 0:
		actor._envy_beats_total = 0
		actor.clear_status("envy_curse")
		_emit(
			{
				"type": "status_cleared",
				"status": "envy_curse",
				"side": actor.side,
				"slot": actor.slot,
			}
		)
		if hesitate_now:
			_apply_envy_hesitate(actor)
		return
	if hesitate_now:
		_apply_envy_hesitate(actor)


func _envy_hesitate_on(actor: Combatant, tick_index: int) -> bool:
	if actor._envy_hesitate_ticks.is_empty():
		return tick_index == actor._envy_hesitate_on_tick
	for tick in actor._envy_hesitate_ticks:
		if int(tick) == tick_index:
			return true
	return false


func _apply_envy_hesitate(actor: Combatant) -> void:
	var hesitate := actor._envy_hesitate_beats
	actor.apply_status("hesitate", hesitate)
	_emit(
		{
			"type": "status_applied",
			"status": "hesitate",
			"side": actor.side,
			"slot": actor.slot,
			"beats": hesitate,
			"source": "envy_curse",
		}
	)


func _tick_turn_end_statuses(actor: Combatant) -> void:
	## 和光同尘：blend 按自己的行动拍 tick，2 拍结束后恢复原 atk（施放拍本身不 tick）。
	## 上善若水：enlighten 同样按自己的行动拍 tick，2 拍结束时结算普度众生 + 自回 1 血。
	if actor == null:
		return
	if actor.has_status("blend"):
		if actor._blend_skip_tick:
			actor._blend_skip_tick = false
		else:
			var left := actor._status_beats("blend") - 1
			if left <= 0:
				actor.clear_status("blend")
				if actor.is_alive():
					actor.atk = maxi(1, actor._blend_orig_atk)
				_emit(
					{
						"type": "blend_end",
						"side": actor.side,
						"slot": actor.slot,
						"unit_id": actor.unit_id,
						"atk": actor.atk,
					}
				)
			else:
				actor._statuses["blend"] = left
	if actor.has_status("enlighten"):
		var left_en := actor._status_beats("enlighten") - 1
		if left_en <= 0:
			actor.clear_status("enlighten")
			_emit(
				{
					"type": "status_cleared",
					"status": "enlighten",
					"side": actor.side,
					"slot": actor.slot,
					"source": "enlighten",
				}
			)
			_skills.on_enlighten_end(actor)
		else:
			actor._statuses["enlighten"] = left_en


func run_until_end(max_beats: int = 100) -> StringName:
	if not _started:
		start()
	var guard := 0
	while not _finished and guard < max_beats:
		if not step():
			break
		guard += 1
	if not _finished:
		_finish(&"draw")
	return _winner


func beat_count() -> int:
	return _beat


func hp_total(side: int) -> int:
	var total := 0
	for slot in Board.SLOT_COUNT:
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive() and not unit.is_play_dead():
			total += unit.hp
	return total


func force_finish() -> StringName:
	## 打满拍数上限时按剩余血量判胜负；血量相同算平（平局对玩家算负）。
	if _finished:
		return _winner
	var player_hp := hp_total(Side.PLAYER)
	var enemy_hp := hp_total(Side.ENEMY)
	_emit({"type": "timeout", "player_hp": player_hp, "enemy_hp": enemy_hp})
	if player_hp > enemy_hp:
		_finish(&"player")
	elif enemy_hp > player_hp:
		_finish(&"enemy")
	else:
		_finish(&"draw")
	return _winner


func events() -> Array:
	return _events.duplicate(true)


## 增量取事件：只返回 from 之后的切片（浅引用，给表现层热路径用，避免每次全量 duplicate(true)）。
func events_since(from: int) -> Array:
	if from <= 0:
		return _events.duplicate(false)
	if from >= _events.size():
		return []
	return _events.slice(from)


func is_finished() -> bool:
	return _finished


func winner() -> StringName:
	return _winner


func get_combatant(side: int, slot: int) -> Combatant:
	return _lines[side][slot]


func _rebuild_queue() -> void:
	_action_queue.clear()
	for slot in _board.turn_order():
		_action_queue.append({"side": Side.PLAYER, "slot": slot})
		_action_queue.append({"side": Side.ENEMY, "slot": slot})


func _perform_action(actor: Combatant) -> void:
	_bump(actor.side, actor.slot, "actions")
	_skills.on_own_action(actor)
	if actor.has_status("miss_prone"):
		actor.clear_status("miss_prone")
		## 打空也算一次「攻击未击杀」的行动（习得性无助按攻击行动计数）。
		_turn_attack = true
		_emit(
			{
				"type": "miss",
				"side": actor.side,
				"slot": actor.slot,
				"unit_id": actor.unit_id,
			}
		)
		## 装死吓一跳：对面打空时由技能效果钩子处理
		_skills.on_attacker_missed(actor)
		return
	var trigger := str(actor.skill.get("trigger", ""))
	## 创可贴：无失败判定时首动优先放技能（跳过本次普攻，直接结算技能效果）。
	## 只对主动型技能 trigger 成立：被动触发类技能（on_lethal / on_front_ally_hit 等）
	## 当行动结算不出任何效果，硬走会消费掉创可贴还白丢这一拍，所以照常普攻。
	if actor.has_bandage_first_skill() and _skills.can_cast_priority_skill(actor):
		actor.consume_bandage_first_skill()
		_skills.perform_priority_skill(actor)
		return
	if trigger == "as_action":
		if actor.has_bandage_first_skill():
			actor.consume_bandage_first_skill()
		_perform_as_action_skill(actor)
		return
	_perform_basic_attack(actor)


func _perform_basic_attack(actor: Combatant) -> void:
	var target := _select_attack_target(actor.side, actor)
	if target == null:
		_emit(
			{
				"type": "cancel",
				"side": actor.side,
				"slot": actor.slot,
				"reason": &"no_target",
				"unit_id": actor.unit_id,
			}
		)
		return
	_turn_attack = true
	## 难得糊涂：每 5 次普攻中的第 2、第 4 次必打偏（本拍无伤害，消耗行动）。
	if _skills.blur_whiff(actor):
		_emit(
			{
				"type": "miss",
				"side": actor.side,
				"slot": actor.slot,
				"unit_id": actor.unit_id,
				"reason": "blur",
			}
		)
		_skills.on_attacker_missed(actor)
		return
	var damage := actor.atk + actor.consume_stretch_bonus() + _skills.attack_bonus(actor)
	_emit(
		{
			"type": "basic_attack",
			"side": actor.side,
			"slot": actor.slot,
			"target_side": target.side,
			"target_slot": target.slot,
			"damage": damage,
			"unit_id": actor.unit_id,
		}
	)
	if not _apply_damage(actor, target, damage):
		return
	_habits.note_target_hit(actor, target, _beat)
	_trigger_lively_join(actor, target)
	_trigger_after_basic_attack(actor, target)
	_combos.after_attack_statuses(target)


func _perform_as_action_skill(actor: Combatant) -> void:
	_skills.perform_as_action(actor)


func _trigger_lively_join(actor: Combatant, target: Combatant) -> void:
	if target == null or not target.is_alive():
		return
	var joiners: Array = _habits.try_join_attack(actor, target)
	for joiner in joiners:
		var mate: Combatant = joiner
		if mate == null or not mate.is_alive():
			continue
		_emit(
			{
				"type": "habit_join",
				"side": mate.side,
				"slot": mate.slot,
				"target_side": target.side,
				"target_slot": target.slot,
				"unit_id": mate.unit_id,
				"source_slot": actor.slot,
			}
		)
		_emit(
			{
				"type": "habit",
				"effect": "join_single_target_action",
				"side": mate.side,
				"slot": mate.slot,
			}
		)
		if _apply_damage(mate, target, mate.atk):
			_habits.note_target_hit(mate, target, _beat)


func _trigger_after_basic_attack(actor: Combatant, target: Combatant) -> void:
	_skills.after_basic_attack(actor, target)


func _trigger_battle_start_heals() -> void:
	for side in [Side.PLAYER, Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _lines[side][slot]
			if unit == null or not unit.is_alive():
				continue
			if str(unit.skill.get("trigger", "")) != "on_battle_start_or_ally_hurt":
				continue
			_do_heal_lowest_ally(unit)


func _do_heal_lowest_ally(healer: Combatant) -> void:
	## 优先走通用效果列表（含 3 星 heal_allies_count），否则回退单奶最低。
	for effect in healer.skill.get("effects", []):
		var et := str(effect.get("type", ""))
		if et == "heal_allies_count":
			_skills._effect_heal_count(healer, effect)
			return
	var amount := 1
	for effect2 in healer.skill.get("effects", []):
		if str(effect2.get("type", "")) == "heal_lowest_ally":
			amount = int(effect2.get("amount", 1))
			break
	var lowest: Combatant = null
	for slot in range(Board.SLOT_COUNT):
		var ally: Combatant = _lines[healer.side][slot]
		if ally == null or not ally.is_alive() or ally.is_play_dead():
			continue
		if lowest == null or ally.hp < lowest.hp:
			lowest = ally
	if lowest == null:
		return
	_heal_unit(
		lowest,
		amount,
		{
			"source_side": healer.side,
			"source_slot": healer.slot,
			"skill_id": healer.skill_id,
		}
	)


func _apply_damage(
	attacker: Combatant, target: Combatant, amount: int, link_split: bool = false
) -> bool:
	if target == null or not target.is_alive() or target.is_untargetable():
		return true
	## 难得糊涂：单体受击周期 5 取 2 闪避（在护盾/减伤之前；闪了不掉盾、不触发受击）。
	if not link_split and _skills.roll_dodge(attacker, target):
		_emit(
			{
				"type": "avoided",
				"side": target.side,
				"slot": target.slot,
				"unit_id": target.unit_id,
				"attacker_side": -1 if attacker == null else attacker.side,
				"attacker_slot": -1 if attacker == null else attacker.slot,
			}
		)
		return false
	## 端水大师：伤害 50/50 平摊（主目标 ceil、伙伴 floor），两半各自过完整管线；link_split 防递归。
	if not link_split:
		var partner := _skills.link_partner(target)
		if partner != null:
			var main_amount := (amount + 1) / 2
			var other_amount := (amount + 1) / 2 if _link_round_up else amount / 2
			var settled := _apply_damage(attacker, target, main_amount, true)
			if other_amount > 0:
				_apply_damage(attacker, partner, other_amount, true)
			return settled
	amount = _prepare_incoming(attacker, target, amount, false, false)
	var remaining := amount
	remaining = _skills.reduce_incoming(target, attacker, remaining)
	var shield_before := target._shield_value()
	remaining = _habits.before_damage(target, remaining, attacker)
	var shield_absorbed := shield_before - target._shield_value()
	if shield_absorbed > 0:
		_record_shield_absorb(attacker, target, shield_absorbed)
	if remaining <= 0:
		_habits.on_hit_resolved(attacker, target, 0, false)
		_combos.on_fur_block(target, attacker)
		_notify_wets()
		return true
	if _is_front(target.slot):
		var guard := _find_tail_guard(target.side)
		if guard != null and guard != target:
			var absorb_ratio := 0.5
			var reflect_ratio := 0.0
			for effect in guard.skill.get("effects", []):
				if str(effect.get("type", "")) == "redirect_hit":
					absorb_ratio = float(effect.get("absorb_ratio", 0.5))
					reflect_ratio = float(effect.get("reflect_ratio", 0.0))
					break
			## 蝴蝶结：同一击再吸一轮（沿用 absorb_ratio，不新造数值）。
			var absorb_times := _tail_guard_absorb_times(guard)
			var absorbed := 0
			var front_part := remaining
			for _i in absorb_times:
				if front_part <= 0:
					break
				var chunk: int = int(round(float(front_part) * absorb_ratio))
				if chunk <= 0:
					chunk = (front_part + 1) / 2
				chunk = mini(chunk, front_part)
				absorbed += chunk
				front_part -= chunk
			_emit(
				{
					"type": "skill",
					"side": guard.side,
					"slot": guard.slot,
					"skill_id": guard.skill_id,
					"unit_id": guard.unit_id,
				}
			)
			if front_part > 0:
				_deal_direct(attacker, target, front_part, false, false, false, false, true)
			if absorbed > 0:
				var guard_dmg := absorbed
				if guard_dmg > 0:
					_deal_direct(attacker, guard, guard_dmg, false, false, false, false, true)
					if absorb_times > 1 and guard.item_id() == "bow":
						## 蝴蝶结代价真实发生：多吸一口 → 柯基多扛一份伤害。
						_emit(
							{
								"type": "item_proc",
								"item_id": "bow",
								"side": guard.side,
								"slot": guard.slot,
								"unit_id": guard.unit_id,
							}
						)
				else:
					_habits.on_hit_resolved(attacker, guard, 0)
				if reflect_ratio > 0.0 and attacker != null and attacker.is_alive():
					var reflected := maxi(1, int(round(float(absorbed) * reflect_ratio)))
					_deal_direct(guard, attacker, reflected)
			_combos.on_tail_guard(guard, target)
			return true
	_deal_direct(attacker, target, remaining, false, false, false, false, true)
	return true


func _prepare_incoming(
	attacker: Combatant, target: Combatant, amount: int, is_dot: bool, no_ledger: bool
) -> int:
	## 一次伤害结算的前置：福祸相依/过犹不及改数（用出手前状态），并按原始 incoming 入账。
	var raw := amount
	var modified := _skills.modify_incoming(attacker, target, raw, is_dot)
	_skills.account_damage(attacker, target, raw, no_ledger)
	return modified


func _deal_direct(
	attacker: Combatant,
	target: Combatant,
	amount: int,
	no_habit_triggers: bool = false,
	row_hit: bool = false,
	no_ledger: bool = false,
	is_dot: bool = false,
	from_pipeline: bool = false
) -> void:
	## no_habit_triggers=true：真伤/DoT，不触发受击类羁绊（老油条 4 档甩锅等）。
	## row_hit=true：横排/全体效果可命中 blend / enlighten（不可被选 ≠ 无敌），仍跳过装死/隐藏/阵亡。
	## no_ledger=true：DoT / 自残 / 轮回真伤不记入过犹不及账本。
	## is_dot=true：DoT 不触发福祸相依重击判定。
	## from_pipeline=true：伤害已由 _apply_damage 入口完成修正与入账，这里只结算扣血。
	if target == null or amount <= 0:
		return
	if target.is_fainted():
		return
	if target.is_untargetable():
		if not (
			row_hit
			and (
				target.has_status("blend")
				or target.has_status("enlighten")
				or target.has_status("bury_head")
			)
		):
			return
	if not from_pipeline:
		amount = _prepare_incoming(attacker, target, amount, is_dot, no_ledger)
	if attacker != null:
		target._set_last_attacker(attacker.side, attacker.slot)
	if target._is_bathing() and target._does_bath_spill():
		_spill_bath(target)
	var before := target.hp
	var new_hp := before - amount
	# 天命人 2 档「命硬」：首次致命伤害保留 1 血、不进装死、不跳过行动（优先于装死消耗）。
	if new_hp <= 0 and _habits.try_cheat_death(target):
		new_hp = maxi(1, target.hp)
	if new_hp > 0 and target._is_hanging():
		# 先结算本次伤害，再由命中后逻辑装死挂着
		pass
	if new_hp <= 0 and target.can_trigger_play_dead():
		target.enter_play_dead()
		_emit(
			{
				"type": "hit",
				"side": target.side,
				"slot": target.slot,
				"amount": before,
				"hp_after": 0,
				"unit_id": target.unit_id,
			}
		)
		_emit(
			{
				"type": "play_dead",
				"side": target.side,
				"slot": target.slot,
				"unit_id": target.unit_id,
			}
		)
		_emit({"type": "cancel", "side": target.side, "slot": target.slot, "reason": &"play_dead"})
		_record_hp_damage(attacker, target, before)
		if not no_habit_triggers:
			_habits.on_hit_resolved(attacker, target, before)
		_combos.on_play_dead(target)
		_skills.validate_link()
		_on_ally_hurt(target.side, target)
		_notify_wets()
		return
	if new_hp <= 0:
		_faint_serial += 1
		target.mark_fainted()
		_record_hp_damage(attacker, target, before)
		_record_kill(attacker, target)
		_emit(
			{
				"type": "hit",
				"side": target.side,
				"slot": target.slot,
				"amount": amount,
				"hp_after": 0,
				"unit_id": target.unit_id,
			}
		)
		_emit(
			{
				"type": "faint",
				"side": target.side,
				"slot": target.slot,
				"unit_id": target.unit_id,
			}
		)
		if not no_habit_triggers:
			_habits.on_hit_resolved(attacker, target, amount)
		_habits.on_faint(target)
		_skills.on_unit_dead(target)
		_skills.validate_link()
		_on_ally_hurt(target.side, target)
		_skills.on_ally_faint_after(target)
		return
	target.hp = new_hp
	_record_hp_damage(attacker, target, amount)
	_emit(
		{
			"type": "hit",
			"side": target.side,
			"slot": target.slot,
			"amount": amount,
			"hp_after": target.hp,
			"unit_id": target.unit_id,
		}
	)
	if not no_habit_triggers:
		_habits.on_hit_resolved(attacker, target, amount)
	if target._is_hanging():
		_skills.maybe_hang_play_dead(target)
		_skills.validate_link()
	_on_ally_hurt(target.side, target)
	_notify_wets()


func _on_ally_hurt(side: int, hurt: Combatant) -> void:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit == null or not unit.is_alive() or unit == hurt:
			continue
		if str(unit.skill.get("trigger", "")) != "on_battle_start_or_ally_hurt":
			continue
		_do_heal_lowest_ally(unit)


func _tail_guard_absorb_times(guard: Combatant) -> int:
	## 蝴蝶结选「摇尾巴多吸一次」：默认 1 次，戴蝴蝶结 2 次；比例仍用 redirect_hit.absorb_ratio。
	if guard != null and guard.item_id() == "bow":
		return 2
	return 1


func _find_tail_guard(side: int) -> Combatant:
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit == null or not unit.is_alive() or unit.is_play_dead():
			continue
		if str(unit.skill.get("trigger", "")) == "on_front_ally_hit":
			return unit
	return null


func _is_front(slot: int) -> bool:
	return slot == Board.Slot.FRONT_LEFT or slot == Board.Slot.FRONT_RIGHT


func _select_attack_target(attacker_side: int, attacker: Combatant = null) -> Combatant:
	var enemy_side := _other_side(attacker_side)
	if attacker != null and attacker.has_fool_immunity():
		## 大智若愚：免集火/诱导，目标池 = 敌方全部可选中存活单位；确定散列 + 不连续同目标。
		return _select_fool_target(attacker)
	var focused := _focus_target(attacker_side)
	if focused != null:
		return focused
	if attacker != null and attacker.has_status("lured"):
		attacker.clear_status("lured")
		for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
			var lured_at: Combatant = _lines[enemy_side][slot]
			if lured_at != null and lured_at.is_alive() and not lured_at.is_untargetable():
				return lured_at
	for slot in _board.turn_order():
		var unit: Combatant = _lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			return unit
	return null


func _select_fool_target(attacker: Combatant) -> Combatant:
	var enemy_side := _other_side(attacker.side)
	var pool: Array = []
	for slot in _board.turn_order():
		var unit: Combatant = _lines[enemy_side][slot]
		if unit != null and unit.is_alive() and not unit.is_untargetable():
			pool.append(unit)
	if pool.is_empty():
		return null
	var idx := (_beat * 7 + attacker.slot * 3 + attacker._fool_cursor) % pool.size()
	attacker._fool_cursor += 1
	if pool.size() > 1 and pool[idx].slot == attacker._fool_last_target_slot:
		idx = (idx + 1) % pool.size()
	attacker._fool_last_target_slot = pool[idx].slot
	return pool[idx]


func _select_enemy_front(attacker_side: int, include_play_dead: bool = false) -> Combatant:
	var enemy_side := _other_side(attacker_side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _lines[enemy_side][slot]
		if _is_selectable(unit, false):
			return unit
	if include_play_dead:
		for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
			var pd: Combatant = _lines[enemy_side][slot]
			if _is_selectable(pd, true):
				return pd
	return _select_attack_target(attacker_side)


func _select_enemy_front_same_column(
	actor: Combatant, include_play_dead: bool = false
) -> Combatant:
	var enemy_side := _other_side(actor.side)
	var preferred: Array[int] = []
	match actor.slot:
		Board.Slot.FRONT_LEFT, Board.Slot.BACK_LEFT:
			preferred = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
		Board.Slot.FRONT_RIGHT, Board.Slot.BACK_RIGHT:
			preferred = [Board.Slot.FRONT_RIGHT, Board.Slot.FRONT_LEFT]
		_:
			preferred = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]
	for slot in preferred:
		var unit: Combatant = _lines[enemy_side][slot]
		if _is_selectable(unit, false):
			return unit
	if include_play_dead:
		for slot in preferred:
			var pd: Combatant = _lines[enemy_side][slot]
			if _is_selectable(pd, true):
				return pd
	return _select_enemy_front(actor.side, include_play_dead)


func _other_side(side: int) -> int:
	return Side.ENEMY if side == Side.PLAYER else Side.PLAYER


func _alive_count(side: int) -> int:
	var count := 0
	for slot in range(Board.SLOT_COUNT):
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive():
			count += 1
	return count


func _check_finished() -> void:
	if _finished:
		return
	var player_alive := _alive_count(Side.PLAYER)
	var enemy_alive := _alive_count(Side.ENEMY)
	if player_alive == 0 and enemy_alive == 0:
		_finish(&"draw")
	elif enemy_alive == 0:
		_finish(&"player")
	elif player_alive == 0:
		_finish(&"enemy")


func _finish(who: StringName) -> void:
	_finished = true
	_winner = who
	_emit({"type": "battle_end", "winner": str(who)})


func _emit(event: Dictionary) -> void:
	_record_stat_event(event)
	_events.append(event)


func _blank_stats() -> Dictionary:
	return {
		"damage_dealt": 0,
		"damage_taken": 0,
		"shield_absorbed": 0,
		"healed": 0,
		"shielded": 0,
		"skips": 0,
		"misses": 0,
		"actions": 0,
		"skills_cast": 0,
		"kills": 0,
		"died_beat": -1,
	}


func _stat_key(side: int, slot: int) -> String:
	return "%d:%d" % [side, slot]


func _reset_stats() -> void:
	_stats.clear()
	for side in [Side.PLAYER, Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			if _lines[side][slot] != null:
				_stats[_stat_key(side, slot)] = _blank_stats()


func _ensure_stat(side: int, slot: int) -> Dictionary:
	if side != Side.PLAYER and side != Side.ENEMY:
		return {}
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return {}
	var key := _stat_key(side, slot)
	if not _stats.has(key):
		_stats[key] = _blank_stats()
	return _stats[key]


func _bump(side: int, slot: int, field: String, amount: int = 1) -> void:
	if amount == 0:
		return
	var st := _ensure_stat(side, slot)
	if not st.is_empty():
		st[field] = int(st.get(field, 0)) + amount


func combatant_stats(side: int, slot: int) -> Dictionary:
	## 单个参战者本场统计（shielded 取自 Combatant 的 _add_shield 记账，含未消耗护盾）。
	var out: Dictionary = _blank_stats()
	if _stats.has(_stat_key(side, slot)):
		var st: Dictionary = _stats[_stat_key(side, slot)]
		for key in out.keys():
			if st.has(key):
				out[key] = st[key]
	var unit: Combatant = get_combatant(side, slot)
	if unit != null:
		out["shielded"] = unit.shield_gained()
	return out


func _record_stat_event(event: Dictionary) -> void:
	var kind := str(event.get("type", ""))
	if kind == "skip":
		_bump(int(event.get("side", -1)), int(event.get("slot", -1)), "skips")
	elif kind == "miss":
		_bump(int(event.get("side", -1)), int(event.get("slot", -1)), "misses")
	elif kind == "skill":
		_bump(int(event.get("side", -1)), int(event.get("slot", -1)), "skills_cast")
	elif kind == "heal":
		_record_heal_event(event)


func _record_heal_event(event: Dictionary) -> void:
	var amount := maxi(int(event.get("amount", 0)), 0)
	if amount <= 0:
		return
	var target_side := int(event.get("side", -1))
	var target_slot := int(event.get("slot", -1))
	var src_side := int(event.get("source_side", -2))
	var src_slot := int(event.get("source_slot", -1))
	if src_side >= 0 and src_slot >= 0 and (src_side != target_side or src_slot != target_slot):
		_bump(src_side, src_slot, "healed", amount)
	else:
		_bump(target_side, target_slot, "healed", amount)


func _record_shield_absorb(attacker: Combatant, target: Combatant, absorbed: int) -> void:
	## 护盾吸收：受击方记 damage_taken + shield_absorbed，攻击方也记打出的伤害。
	if target == null or absorbed <= 0:
		return
	_bump(target.side, target.slot, "shield_absorbed", absorbed)
	_bump(target.side, target.slot, "damage_taken", absorbed)
	if attacker != null and attacker != target:
		_bump(attacker.side, attacker.slot, "damage_dealt", absorbed)


func _record_hp_damage(attacker: Combatant, target: Combatant, lost: int) -> void:
	## 实际扣血（overkill 与护盾吸收都不算在这里，护盾单独在 _record_shield_absorb 记）。
	if target == null or lost <= 0:
		return
	_bump(target.side, target.slot, "damage_taken", lost)
	if attacker != null and attacker != target:
		_bump(attacker.side, attacker.slot, "damage_dealt", lost)


func _record_kill(attacker: Combatant, target: Combatant) -> void:
	if attacker != null and attacker != target:
		_bump(attacker.side, attacker.slot, "kills")
	var st := _ensure_stat(target.side, target.slot)
	if not st.is_empty() and int(st.get("died_beat", -1)) < 0:
		st["died_beat"] = _beat


func _deal_skill_damage(actor: Combatant, target: Combatant, amount: int) -> bool:
	if actor != null and actor == _current_actor:
		# 伤害型 as_action 技能也算一次攻击行动（习得性无助按攻击计数）。
		_turn_attack = true
	var settled := _apply_damage(actor, target, amount)
	if target != null and settled:
		_habits.note_target_hit(actor, target, _beat)
	return settled


func _join_one(mate: Combatant, target: Combatant, source_slot: int) -> void:
	if mate == null or target == null or not target.is_alive():
		return
	_emit(
		{
			"type": "habit_join",
			"side": mate.side,
			"slot": mate.slot,
			"target_side": target.side,
			"target_slot": target.slot,
			"unit_id": mate.unit_id,
			"source_slot": source_slot,
		}
	)
	if _apply_damage(mate, target, mate.atk):
		_habits.note_target_hit(mate, target, _beat)


func _select_enemy_back(attacker_side: int) -> Combatant:
	var enemy_side := _other_side(attacker_side)
	for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
		var unit: Combatant = _lines[enemy_side][slot]
		if _is_selectable(unit, false):
			return unit
	return _select_attack_target(attacker_side)


func _select_ally_front(side: int) -> Combatant:
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		var unit: Combatant = _lines[side][slot]
		if unit != null and unit.is_alive() and not unit.is_play_dead() and not unit._is_hidden():
			return unit
	for slot in range(Board.SLOT_COUNT):
		var any_ally: Combatant = _lines[side][slot]
		if any_ally != null and any_ally.is_alive() and not any_ally.is_play_dead():
			return any_ally
	return null


func _set_focus(side: int, target_side: int, target_slot: int, _beats: int) -> void:
	_focus[side] = {"side": target_side, "slot": target_slot}


func _focus_target(side: int) -> Combatant:
	var info: Dictionary = _focus[side]
	if info.is_empty():
		return null
	var unit: Combatant = get_combatant(int(info.get("side", -1)), int(info.get("slot", -1)))
	if unit != null and unit.is_alive() and not unit.is_untargetable():
		return unit
	return null


func _is_selectable(unit: Combatant, include_play_dead: bool) -> bool:
	if unit == null or unit.is_fainted() or not unit.is_alive():
		return false
	if unit._is_hidden() or unit._is_slipper():
		return false
	if unit.is_play_dead():
		return include_play_dead
	if unit.is_untargetable():
		return false
	return true


func _spill_bath(bather: Combatant) -> void:
	var enemy_side := _other_side(bather.side)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		_habits.register_puddle(enemy_side, slot, bather.side, bather.slot)
	bather._end_bath()


func _notify_wets() -> void:
	for side in [Side.PLAYER, Side.ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _lines[side][slot]
			if unit != null and unit.has_status("wet"):
				_combos.on_unit_wet(unit)


func _heal_unit(
	target: Combatant, amount: int, meta: Dictionary = {}, no_relink: bool = false
) -> int:
	## 治疗统一入口（实现见 PhilosophyRuntime.heal_unit；端水大师链接平摊 + no_relink 防递归）。
	return _skills.heal_unit(target, amount, meta, no_relink)
