class_name BattleStats
extends RefCounted

## 战斗统计记账（原样从 sim/battle.gd 迁出，行为零变化）。
## 纯函数式：显式传入 `stats` 字典（`"side:slot"` -> 统计字典），不持有 battle 状态、不涉及 RNG。
## 字段约定（见 sim/battle.gd `_stats` 注释）：
## - damage_dealt：打出的有效伤害 = 实际扣血 + 打掉的护盾；溢出不计。
## - damage_taken：实际扣血 + 护盾吸收。
## - shield_absorbed：护盾实际吸收的伤害；shielded：护盾获得总量（含未消耗，读 Combatant）。
## - healed：提供/接受的实际治疗量；skips/misses/actions/skills_cast/kills/died_beat 见 Battle 注释。

## Battle.Side 枚举值（此处独立声明，避免与 Battle 形成 class_name 循环引用）。
const SIDE_PLAYER := 0
const SIDE_ENEMY := 1


static func blank_stats() -> Dictionary:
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


static func stat_key(side: int, slot: int) -> String:
	return "%d:%d" % [side, slot]


static func reset_stats(stats: Dictionary, lines: Array) -> void:
	stats.clear()
	for side in [SIDE_PLAYER, SIDE_ENEMY]:
		for slot in range(Board.SLOT_COUNT):
			if lines[side][slot] != null:
				stats[stat_key(side, slot)] = blank_stats()


static func ensure_stat(stats: Dictionary, side: int, slot: int) -> Dictionary:
	if side != SIDE_PLAYER and side != SIDE_ENEMY:
		return {}
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return {}
	var key := stat_key(side, slot)
	if not stats.has(key):
		stats[key] = blank_stats()
	return stats[key]


static func bump(stats: Dictionary, side: int, slot: int, field: String, amount: int = 1) -> void:
	if amount == 0:
		return
	var st := ensure_stat(stats, side, slot)
	if not st.is_empty():
		st[field] = int(st.get(field, 0)) + amount


static func combatant_stats(stats: Dictionary, unit: Combatant, side: int, slot: int) -> Dictionary:
	## 单个参战者本场统计（shielded 取自 Combatant 的 _add_shield 记账，含未消耗护盾）。
	var out: Dictionary = blank_stats()
	var key := stat_key(side, slot)
	if stats.has(key):
		var st: Dictionary = stats[key]
		for k in out.keys():
			if st.has(k):
				out[k] = st[k]
	if unit != null:
		out["shielded"] = unit.shield_gained()
	return out


static func record_stat_event(stats: Dictionary, event: Dictionary) -> void:
	var kind := str(event.get("type", ""))
	if kind == "skip":
		bump(stats, int(event.get("side", -1)), int(event.get("slot", -1)), "skips")
	elif kind == "miss":
		bump(stats, int(event.get("side", -1)), int(event.get("slot", -1)), "misses")
	elif kind == "skill":
		bump(stats, int(event.get("side", -1)), int(event.get("slot", -1)), "skills_cast")
	elif kind == "heal":
		record_heal_event(stats, event)


static func record_heal_event(stats: Dictionary, event: Dictionary) -> void:
	var amount := maxi(int(event.get("amount", 0)), 0)
	if amount <= 0:
		return
	var target_side := int(event.get("side", -1))
	var target_slot := int(event.get("slot", -1))
	var src_side := int(event.get("source_side", -2))
	var src_slot := int(event.get("source_slot", -1))
	if src_side >= 0 and src_slot >= 0 and (src_side != target_side or src_slot != target_slot):
		bump(stats, src_side, src_slot, "healed", amount)
	else:
		bump(stats, target_side, target_slot, "healed", amount)


static func record_shield_absorb(
	stats: Dictionary, attacker: Combatant, target: Combatant, absorbed: int
) -> void:
	## 护盾吸收：受击方记 damage_taken + shield_absorbed，攻击方也记打出的伤害。
	if target == null or absorbed <= 0:
		return
	bump(stats, target.side, target.slot, "shield_absorbed", absorbed)
	bump(stats, target.side, target.slot, "damage_taken", absorbed)
	if attacker != null and attacker != target:
		bump(stats, attacker.side, attacker.slot, "damage_dealt", absorbed)


static func record_hp_damage(
	stats: Dictionary, attacker: Combatant, target: Combatant, lost: int
) -> void:
	## 实际扣血（overkill 与护盾吸收都不算在这里，护盾单独在 record_shield_absorb 记）。
	if target == null or lost <= 0:
		return
	bump(stats, target.side, target.slot, "damage_taken", lost)
	if attacker != null and attacker != target:
		bump(stats, attacker.side, attacker.slot, "damage_dealt", lost)


static func record_kill(
	stats: Dictionary, attacker: Combatant, target: Combatant, beat: int
) -> void:
	if attacker != null and attacker != target:
		bump(stats, attacker.side, attacker.slot, "kills")
	var st := ensure_stat(stats, target.side, target.slot)
	if not st.is_empty() and int(st.get("died_beat", -1)) < 0:
		st["died_beat"] = beat
