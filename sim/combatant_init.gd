class_name CombatantInit
extends RefCounted

## Combatant 的 setup / has_habit 块（原 sim/combatant.gd 原样搬迁，行为逐字不变）。
## 全 static、host 为 Combatant 实例动态读写字段；不反向引用 Combatant 避免 class_name 循环。


static func setup(host, def: Dictionary, p_side: int, p_slot: int, skill_def: Dictionary) -> void:
	host.unit_id = str(def.get("id", ""))
	host.side = p_side
	host.slot = p_slot
	host.star = clampi(int(skill_def.get("star", def.get("star", 1))), 1, 3)
	host.atk = int(def.get("atk", 0))
	host.max_hp = int(def.get("hp", 0))
	host.hp = host.max_hp
	host.skill_id = str(def.get("skill_id", ""))
	host.skill = skill_def.duplicate(true)
	host.habits = []
	for h in def.get("habits", []):
		host.habits.append(str(h))
	CombatantStates.reset_battle_state(host)
	CombatantResources.reset_battle_state(host)
	host._bandage_first_skill = false
	host._piece_uid = 0
	host._item_id = ""
	CombatantStates.reset_immunities(host, host.skill)


static func has_habit(host, habit_id: String) -> bool:
	return host.habits.has(habit_id)
