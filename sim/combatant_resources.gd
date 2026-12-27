class_name CombatantResources
extends RefCounted

## 护盾 / 攻击加成 / 减伤 / 伸缩 / 记账计量块（原样从 sim/combatant.gd 迁出，行为零变化）。
## `host` 为 Combatant 实例：动态读写 host 既有字段（`_shield` / `_shield_gained` / `_stretch_ready` /
## `_acted` / `_attack_bonus` / `_temp_damage_reduce` / `_bathing` / `_bath_damage_reduce` /
## `_lay_damage_reduce` / `_just_yawned` / `_last_attacker_side` / `_last_attacker_slot` / `hp` /
## `max_hp` / `_bandage_first_skill` / `_piece_uid` / `_item_id` …）并调 host 既有薄委托
## （`is_alive` / `has_status` / `clear_status`）；不写 `host: Combatant`
## 也不反向引用 Combatant 以避免 class_name 循环（同 sim/combatant_states.gd / sim/battle_actions.gd）。
## combatant.gd 保留 21 个同名薄委托（18 个计量块 + reset_battle_state + 创可贴三件套），既有调用路径不变。


static func heal(host, amount: int) -> int:
	if not host.is_alive() or host._play_dead or amount <= 0:
		return 0
	var before: int = host.hp
	host.hp = mini(int(host.max_hp), int(host.hp) + amount)
	return int(host.hp) - before


static func _add_shield(host, amount: int) -> void:
	if amount > 0:
		host._shield += amount
		host._shield_gained += amount


static func _shield_value(host) -> int:
	return int(host._shield)


static func shield_gained(host) -> int:
	## 本场累计获得的护盾总量（含已消耗与仍在身上的；供战斗结算统计读取）。
	return int(host._shield_gained)


static func _absorb_with_shield(host, amount: int) -> int:
	## 用护盾吸收伤害，返回剩余未吸收伤害。
	if amount <= 0 or int(host._shield) <= 0:
		return amount
	var used: int = mini(int(host._shield), amount)
	host._shield -= used
	return amount - used


static func _mark_stretch_ready(host) -> void:
	host._stretch_ready = true


static func consume_stretch_bonus(host) -> int:
	if not host._stretch_ready or host._acted:
		return 0
	host._stretch_ready = false
	return 1


static func _add_attack_bonus(host, amount: int) -> void:
	## 第三次哲学批次的「下次攻击 +N」通用池：塞翁失马 / 掩耳盗铃 等共用，攻击后清零。
	if amount > 0:
		host._attack_bonus += amount


static func _attack_bonus_value(host) -> int:
	return int(host._attack_bonus)


static func consume_attack_bonus(host) -> int:
	var n: int = host._attack_bonus
	host._attack_bonus = 0
	return n


static func _mark_acted(host) -> void:
	host._acted = true
	host._just_yawned = false


static func _tick_towel_cover(host) -> void:
	## 湿毛巾盖巾减伤按「自己的下一拍开始」消耗：施放当拍不 tick，
	## 中间敌方出手都吃到减伤，下一次轮到自己时清零。
	if host.has_status("towel_cover"):
		host.clear_status("towel_cover")
		host._temp_damage_reduce = 0


static func _mark_just_yawned(host) -> void:
	host._just_yawned = true


static func _has_just_yawned(host) -> bool:
	return host._just_yawned


static func _set_last_attacker(host, p_side: int, p_slot: int) -> void:
	host._last_attacker_side = p_side
	host._last_attacker_slot = p_slot


## 表现层读「上一次打到我的人」做后仰方向；(-1,-1) 表示未知。
static func last_attacker_cell(host) -> Vector2i:
	return Vector2i(int(host._last_attacker_side), int(host._last_attacker_slot))


static func _damage_reduce(host) -> int:
	var n := 0
	if host._bathing:
		n += int(host._bath_damage_reduce)
	if host.has_status("towel_cover"):
		n += int(host._temp_damage_reduce)
	if host.has_status("wuwei_lay"):
		n += int(host._lay_damage_reduce)
	return n


static func set_temp_damage_reduce(host, amount: int) -> void:
	host._temp_damage_reduce = maxi(0, amount)


static func reset_battle_state(host) -> void:
	## setup() 的每场初值（护盾 / 伸缩 / 攻击加成 / 减伤 / 上一攻击者）：与旧 setup 逐字等价。
	host._shield = 0
	host._shield_gained = 0
	host._stretch_ready = false
	host._acted = false
	host._just_yawned = false
	host._last_attacker_side = -1
	host._last_attacker_slot = -1
	host._temp_damage_reduce = 0
	host._attack_bonus = 0


static func enable_bandage_first_skill(host) -> void:
	## 创可贴「首动优先技能 / 判定必成」标记（物品记账）：置位 / 查询 / 消费同属本块。
	host._bandage_first_skill = true


static func has_bandage_first_skill(host) -> bool:
	return host._bandage_first_skill


static func consume_bandage_first_skill(host) -> bool:
	## 消费一次「首动优先技能 / 判定必成」。返回是否刚消费。
	if not host._bandage_first_skill:
		return false
	host._bandage_first_skill = false
	host._piece_uid = 0
	host._item_id = ""
	host._temp_damage_reduce = 0
	return true
