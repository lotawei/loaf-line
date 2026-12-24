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
## 集火表（目标选择实现见 sim/battle_targets.gd，battle 保留同名薄委托方法）。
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
## 记账实现见 sim/battle_stats.gd（`BattleStats`：纯函数式以 stats 字典操作，battle 只留 `_emit` 调它 + `combatant_stats` 委托）。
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
	BattleStats.reset_stats(_stats, _lines)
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


## 回合解析块（装死/跳过/德不配位/回合末状态跳拍）见 sim/battle_turn.gd，battle 只留薄委托。


func _resolve_actor_turn(actor: Combatant) -> void:
	BattleTurn.resolve_actor_turn(self, actor)


func _resolve_actor_turn_inner(actor: Combatant) -> void:
	BattleTurn.resolve_actor_turn_inner(self, actor)


func _resolve_play_dead_turn(actor: Combatant) -> void:
	BattleTurn.resolve_play_dead_turn(self, actor)


func _resolve_skip_turn(actor: Combatant) -> bool:
	return BattleTurn.resolve_skip_turn(self, actor)


func _skip(actor: Combatant, reason: String) -> void:
	BattleTurn.skip(self, actor, reason)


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
	BattleActions.perform_action(self, actor)


func _perform_basic_attack(actor: Combatant) -> void:
	BattleActions.perform_basic_attack(self, actor)


func _perform_as_action_skill(actor: Combatant) -> void:
	BattleActions.perform_as_action_skill(self, actor)


func _trigger_lively_join(actor: Combatant, target: Combatant) -> void:
	BattleActions.trigger_lively_join(self, actor, target)


func _trigger_after_basic_attack(actor: Combatant, target: Combatant) -> void:
	BattleActions.trigger_after_basic_attack(self, actor, target)


func _trigger_battle_start_heals() -> void:
	BattleActions.trigger_battle_start_heals(self)


func _do_heal_lowest_ally(healer: Combatant) -> void:
	BattleActions.do_heal_lowest_ally(self, healer)


func _apply_damage(
	attacker: Combatant, target: Combatant, amount: int, link_split: bool = false
) -> bool:
	return BattleDamage.apply_damage(self, attacker, target, amount, link_split)


func _prepare_incoming(
	attacker: Combatant, target: Combatant, amount: int, is_dot: bool, no_ledger: bool
) -> int:
	return BattleDamage.prepare_incoming(self, attacker, target, amount, is_dot, no_ledger)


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
	BattleDamage.deal_direct(
		self, attacker, target, amount, no_habit_triggers, row_hit, no_ledger, is_dot, from_pipeline
	)


func _on_ally_hurt(side: int, hurt: Combatant) -> void:
	BattleActions.on_ally_hurt(self, side, hurt)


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
	return BattleTargets.is_front(slot)


func _select_attack_target(attacker_side: int, attacker: Combatant = null) -> Combatant:
	return BattleTargets.select_attack_target(self, attacker_side, attacker)


func _select_enemy_front(attacker_side: int, include_play_dead: bool = false) -> Combatant:
	return BattleTargets.select_enemy_front(self, attacker_side, include_play_dead)


func _select_enemy_front_same_column(
	actor: Combatant, include_play_dead: bool = false
) -> Combatant:
	return BattleTargets.select_enemy_front_same_column(self, actor, include_play_dead)


func _other_side(side: int) -> int:
	return BattleTargets.other_side(side)


func _check_finished() -> void:
	if _finished:
		return
	var player_alive := BattleTargets.alive_count(self, Side.PLAYER)
	var enemy_alive := BattleTargets.alive_count(self, Side.ENEMY)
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
	BattleStats.record_stat_event(_stats, event)
	_events.append(event)


func combatant_stats(side: int, slot: int) -> Dictionary:
	## 单个参战者本场统计（shielded 取自 Combatant 的 _add_shield 记账，含未消耗护盾）。
	return BattleStats.combatant_stats(_stats, get_combatant(side, slot), side, slot)


func _deal_skill_damage(actor: Combatant, target: Combatant, amount: int) -> bool:
	return BattleActions.deal_skill_damage(self, actor, target, amount)


func _join_one(mate: Combatant, target: Combatant, source_slot: int) -> void:
	BattleActions.join_one(self, mate, target, source_slot)


func _select_enemy_back(attacker_side: int) -> Combatant:
	return BattleTargets.select_enemy_back(self, attacker_side)


func _select_ally_front(side: int) -> Combatant:
	return BattleTargets.select_ally_front(self, side)


func _set_focus(side: int, target_side: int, target_slot: int, _beats: int) -> void:
	BattleTargets.set_focus(self, side, target_side, target_slot, _beats)


func _spill_bath(bather: Combatant) -> void:
	BattleActions.spill_bath(self, bather)


func _notify_wets() -> void:
	BattleActions.notify_wets(self)


func _heal_unit(
	target: Combatant, amount: int, meta: Dictionary = {}, no_relink: bool = false
) -> int:
	## 治疗统一入口（实现见 PhilosophyRuntime.heal_unit；端水大师链接平摊 + no_relink 防递归）。
	return _skills.heal_unit(target, amount, meta, no_relink)
