class_name HabitRuntime
extends RefCounted

## 习性系伤运行时：开战计数、水位/毛团场上物、钩子效果。纯数据。

## 每个毛团最多吸收这么多伤害（原版是全免，配合「受击掉毛」= 永久无敌）；真值在 sim/habit_field_objects.gd
const FUR_BLOCK_CAP := HabitFieldObjects.FUR_BLOCK_CAP
## 每侧同时最多存在几个毛团
const MAX_FUR_BALLS := HabitFieldObjects.MAX_FUR_BALLS
## 躺平学「跳过行动」计入的 skip 原因（hide / bath 明确不计，避免白嫖护盾）
const LAY_FLAT_SKIP_REASONS := HabitEffects.LAY_FLAT_SKIP_REASONS

var _catalog: UnitCatalog
var _lines: Array = []
var _counts: Array = [{}, {}]
var _active_tiers: Array = [{}, {}]
var _fur_balls: Array = []
var _deal_damage: Callable
var _puddles: Array = []
var _target_hits: Dictionary = {}
var _tokens: Array = []
var _shake_dry_done: Array = [false, false]
var _blessing_used: Array = [false, false]
var _beat: int = 0
var _emit: Callable
var _heal_cb: Callable


func setup(
	catalog: UnitCatalog,
	lines: Array,
	emit_cb: Callable,
	deal_damage_cb: Callable = Callable(),
	heal_cb: Callable = Callable()
) -> void:
	_catalog = catalog
	_lines = lines
	_emit = emit_cb
	_deal_damage = deal_damage_cb
	_heal_cb = heal_cb
	_counts = [{}, {}]
	_active_tiers = [{}, {}]
	_fur_balls.clear()
	_puddles.clear()
	_tokens.clear()
	_target_hits.clear()
	_shake_dry_done = [false, false]
	_blessing_used = [false, false]
	_beat = 0


func set_beat(beat: int) -> void:
	## 全局 beat 由 Battle.step 在每次 ++ 后同步过来，供「每 N 拍冷却」类羁绊使用。
	_beat = beat


func recompute() -> void:
	_counts = [{}, {}]
	_active_tiers = [{}, {}]
	for side in [0, 1]:
		## 按「不重复单位」计数：同一 unit_id 在场上只贡献一次羁绊点数。
		## 若按只累加，堆 5 只同名单位就能同时拉满两条羁绊，羁绊系统会退化成升星附属品。
		var seen: Array = []
		for slot in range(Board.SLOT_COUNT):
			var unit: Combatant = _lines[side][slot]
			if unit == null:
				continue
			if seen.has(unit.unit_id):
				continue
			seen.append(unit.unit_id)
			for habit_id in unit.habits:
				var key := str(habit_id)
				_counts[side][key] = int(_counts[side].get(key, 0)) + 1
		for habit_id in _catalog.habit_ids():
			var count := int(_counts[side].get(habit_id, 0))
			var best := 0
			var habit_def: Dictionary = _catalog.get_habit(habit_id)
			for tier in habit_def.get("tiers", []):
				var need := int(tier.get("count", 0))
				if count >= need and need > best:
					best = need
			_active_tiers[side][habit_id] = best


func habit_count(side: int, habit_id: String) -> int:
	return int(_counts[side].get(habit_id, 0))


func active_tier(side: int, habit_id: String) -> int:
	return int(_active_tiers[side].get(habit_id, 0))


func has_effect(side: int, effect_type: String) -> bool:
	for habit_id in _catalog.habit_ids():
		var tier_count := active_tier(side, habit_id)
		if tier_count <= 0:
			continue
		var habit_def: Dictionary = _catalog.get_habit(habit_id)
		for tier in habit_def.get("tiers", []):
			if int(tier.get("count", 0)) > tier_count:
				continue
			if int(tier.get("count", 0)) <= 0:
				continue
			for effect in tier.get("effects", []):
				if str(effect.get("type", "")) == effect_type:
					return true
	return false


func effect_param(
	side: int, effect_type: String, key: String, default_value: Variant = 0
) -> Variant:
	for habit_id in _catalog.habit_ids():
		var tier_count := active_tier(side, habit_id)
		if tier_count <= 0:
			continue
		var habit_def: Dictionary = _catalog.get_habit(habit_id)
		for tier in habit_def.get("tiers", []):
			if int(tier.get("count", 0)) > tier_count or int(tier.get("count", 0)) <= 0:
				continue
			for effect in tier.get("effects", []):
				if str(effect.get("type", "")) == effect_type and effect.has(key):
					return effect[key]
	return default_value


func on_battle_start() -> void:
	HabitStartEffects.on_battle_start(self)


func after_action(actor: Combatant) -> void:
	if actor == null or not actor.is_alive():
		return
	actor._mark_acted()
	## 猫薄荷茶：guaranteed 让午睡单位单只也必打哈欠（不用凑到 2 只「哈欠传染」档）。
	if (
		actor.has_habit("nap")
		and (active_tier(actor.side, "nap") >= 2 or bool(actor.skill.get("guaranteed", false)))
	):
		_nap_yawn(actor)
	if actor.has_habit("soggy") and active_tier(actor.side, "soggy") >= 2:
		_leave_puddle(actor.side, actor.slot, actor)
	## 迷你雨靴：湿漉漉走路必留水洼（有 wet 或 soggy 习性时）。
	if actor.item_id() == "mini_boots" and (actor.has_status("wet") or actor.has_habit("soggy")):
		_leave_puddle(actor.side, actor.slot, actor)
	_try_puddle_slip_on_actor(actor)


func on_hit_resolved(
	attacker: Combatant, target: Combatant, _amount: int, allow_fur_drop: bool = true
) -> void:
	HabitEffects.on_hit_resolved(self, attacker, target, _amount, allow_fur_drop)


func before_damage(target: Combatant, amount: int, attacker: Combatant) -> int:
	return HabitEffects.before_damage(self, target, amount, attacker)


func on_faint(fainted: Combatant) -> void:
	HabitEffects.on_faint(self, fainted)


func try_cheat_death(target: Combatant) -> bool:
	return HabitEffects.try_cheat_death(self, target)


func on_unit_skipped(actor: Combatant, reason: String) -> void:
	HabitEffects.on_unit_skipped(self, actor, reason)


func _try_pass_buck(attacker: Combatant, target: Combatant) -> void:
	HabitEffects.try_pass_buck(self, attacker, target)


func try_join_attack(actor: Combatant, target: Combatant) -> Array:
	return HabitEffects.try_join_attack(self, actor, target)


func _side_has_item(side: int, item_id: String) -> bool:
	return HabitEffects.side_has_item(self, side, item_id)


func note_target_hit(actor: Combatant, target: Combatant, beat: int) -> void:
	HabitEffects.note_target_hit(self, actor, target, beat)


func adjacent_slots(slot: int) -> Array[int]:
	var result: Array[int] = []
	match slot:
		Board.Slot.FRONT_LEFT:
			result = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.FRONT_RIGHT:
			result = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_LEFT:
			result = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_MIDDLE:
			result = [
				Board.Slot.BACK_LEFT,
				Board.Slot.BACK_RIGHT,
				Board.Slot.FRONT_LEFT,
				Board.Slot.FRONT_RIGHT,
			]
		Board.Slot.BACK_RIGHT:
			result = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]
		_:
			result = []
	return result


func _grant_play_dead(side: int) -> void:
	HabitStartEffects.grant_play_dead(self, side)


func _team_nap_blanket(side: int) -> void:
	HabitStartEffects.team_nap_blanket(self, side)


func _mark_stretch(side: int) -> void:
	HabitStartEffects.mark_stretch(self, side)


func _steal_snack(side: int) -> void:
	HabitStartEffects.steal_snack(self, side)


func _shake_dry_spray(side: int) -> void:
	HabitStartEffects.shake_dry_spray(self, side)


func _nap_yawn(actor: Combatant) -> void:
	HabitStartEffects.nap_yawn(self, actor)


func _select_enemy_adjacent(actor: Combatant) -> Combatant:
	return HabitStartEffects.select_enemy_adjacent(self, actor)


func register_puddle(side: int, slot: int, source_side: int = -1, source_slot: int = -1) -> void:
	HabitFieldObjects.register_puddle(self, side, slot, source_side, source_slot)


func _leave_puddle(side: int, slot: int, source: Combatant) -> void:
	HabitFieldObjects.leave_puddle(self, side, slot, source)


func _cell_has_puddle(side: int, slot: int) -> bool:
	return HabitFieldObjects.cell_has_puddle(self, side, slot)


func _any_soggy_synergy() -> bool:
	return HabitFieldObjects.any_soggy_synergy(self)


func _try_puddle_slip_on_actor(actor: Combatant) -> void:
	HabitFieldObjects.try_puddle_slip_on_actor(self, actor)


func _apply_slip(who: Combatant, at_cell_of: Combatant) -> void:
	HabitFieldObjects.apply_slip(self, who, at_cell_of)


func _drop_fur(unit: Combatant) -> void:
	HabitFieldObjects.drop_fur(self, unit)


func _try_fur_block(target: Combatant, amount: int) -> int:
	return HabitFieldObjects.try_fur_block(self, target, amount)


func _wool_wall_share(target: Combatant, amount: int, attacker: Combatant) -> int:
	return HabitFieldObjects.wool_wall_share(self, target, amount, attacker)


func _share_treat_on_faint(side: int) -> void:
	HabitStartEffects.share_treat_on_faint(self, side)


func _emit_habit(effect_type: String, extra: Dictionary = {}) -> void:
	var ev := {"type": "habit", "effect": effect_type}
	for k in extra.keys():
		ev[k] = extra[k]
	_emit.call(ev)


func _is_shake_dry_done(side: int) -> bool:
	return bool(_shake_dry_done[side])


func _register_token(kind: String, side: int, slot: int, size: int = 1) -> void:
	HabitFieldObjects.register_token(self, kind, side, slot, size)


func _has_token(kind: String, side: int = -1, slot: int = -1) -> bool:
	return HabitFieldObjects.has_token(self, kind, side, slot)


func _token_max_size(kind: String) -> int:
	return HabitFieldObjects.token_max_size(self, kind)


func _grow_token(kind: String, inc: int = 1) -> int:
	return HabitFieldObjects.grow_token(self, kind, inc)


func _consume_tokens(kinds: Array, side: int) -> int:
	return HabitFieldObjects.consume_tokens(self, kinds, side)


func _slip_attacker(attacker: Combatant, at_cell: Combatant) -> void:
	HabitFieldObjects.slip_attacker(self, attacker, at_cell)
