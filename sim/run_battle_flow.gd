class_name RunBattleFlow
extends RefCounted

## 局内开战 / 战斗推进 / 放弃 / 结算 / 回商店流程块（原样从 sim/run_loop.gd 迁出，行为零变化）。
## 全 static，`host` 为 RunLoop 实例：动态读 `_battle` / `_field` / `_phase` / `_wins` / `_hearts` /
## `_round_index` / `_gold` / `_catalog` / `_memory` 等字段并调 host 既有 helper
## （`_advance_leader_stage` / `_roll_shop` / `_round_cap` / `_enemy_plan_for_round` / `_make_piece` /
## `_interest_for_gold` / `_gold_per_round` / `_gold_per_win`）与 `host.can_begin_battle()`，
## 不写 `host: RunLoop` 以避免 class_name 循环引用（同 sim/run_shop_actions.gd / sim/run_merge.gd）。
## run_loop.gd 保留同名薄委托，view / 测试 / 探针调用路径不变；RNG 调用顺序与规则语义逐字不变。

## 单场拍数上限：打满按剩余血量判定，避免无限对磨（真值；RunLoop.MAX_BEATS 为常量别名）。
const MAX_BEATS := 90

## RunLoop.Phase 枚举值（独立声明，避免反向引用 RunLoop 造成 class_name 循环）。
const PHASE_SHOP := 0
const PHASE_LINEUP := 1
const PHASE_BATTLE := 2
const PHASE_SETTLE := 3
const PHASE_RUN_CLEAR := 4
const PHASE_RUN_OVER := 5


static func begin_battle(host) -> bool:
	if not host.can_begin_battle():
		return false
	host._battle = Battle.new(host._catalog)
	for slot in Board.SLOT_COUNT:
		var piece: Variant = host._field[slot]
		if piece == null:
			continue
		_place_starred(host, host._battle, Battle.Side.PLAYER, slot, piece as Dictionary)
	_place_enemy_lineup(host, host._battle)
	host._battle.start()
	host._battle_event_notice = ""
	host._memory.apply_accepted_event_to_battle()
	host._memory.apply_opening_fluff_and_items()
	host._memory.apply_pending_event_flags_to_battle()
	## 关卡专属规则（data/stages/runs/<id>.json 的 modifier 段）开战薄接入。
	StageModifiers.apply_battle_opening(host)
	host._phase = PHASE_BATTLE
	host._last_battle_won = false
	host._had_fainted_allies = false
	host._bandage_rules_applied = false
	host._settle_note = ""
	host._mood_notes.clear()
	host._fluff_note = ""
	return true


static func step_battle(host) -> bool:
	if host._phase != PHASE_BATTLE or host._battle == null:
		return false
	if host._battle.is_finished():
		_settle_from_battle(host)
		return false
	var cont: bool = host._battle.step()
	if not host._battle.is_finished() and host._battle.beat_count() >= MAX_BEATS:
		host._battle.force_finish()
	if host._battle.is_finished():
		_settle_from_battle(host)
		return false
	return cont


static func forfeit_battle(host) -> bool:
	## 暂停「放弃本场」：掉 1 心，走既有落败结算，不可跳过商店。
	if host._phase != PHASE_BATTLE:
		return false
	host._last_battle_won = false
	host._had_fainted_allies = _any_player_fainted_or_missing(host) or _has_any_field_unit(host)
	host.last_battle_report = BattleReport.build(host, false)
	host._memory.apply_bandage_and_memory_from_battle()
	_apply_settle_outcome(host)
	return true


static func return_to_shop(host) -> bool:
	if host._phase != PHASE_SETTLE:
		return false
	if host._wins >= host._round_cap() or host._hearts <= 0:
		return false
	_apply_round_payout(host)
	host._round_index += 1
	host._advance_leader_stage()
	host._phase = PHASE_SHOP
	host._battle = null
	host._settle_note = ""
	host._shop_event = {}
	host._accepted_effect = ""
	host._battle_event_notice = ""
	host._event_resolved_this_visit = false
	host._glutton_shop_discount = 0
	host._playdead_shop_discount = 0
	host._shop_item_offers_forced.clear()
	## 把仍冻结的货品带到下一回合
	host._carried_frozen_offers.clear()
	for offer in host._shop:
		if (
			typeof(offer) == TYPE_DICTIONARY
			and bool(offer.get("frozen", false))
			and not bool(offer.get("sold", false))
		):
			host._carried_frozen_offers.append((offer as Dictionary).duplicate(true))
	host._shop.clear()
	host._roll_shop()
	return true


static func go_to_lineup(host) -> bool:
	if host._phase != PHASE_SHOP:
		return false
	if not host.shop_event_resolved():
		return false
	## 本回合商店离开后，小情绪零食减价不再带到上阵之后
	host._snack_price_bonus = 0
	host._phase = PHASE_LINEUP
	return true


static func return_to_shop_from_lineup(host) -> bool:
	if host._phase != PHASE_LINEUP:
		return false
	host._phase = PHASE_SHOP
	return true


static func settle_info(host) -> Dictionary:
	return {
		"won": host._last_battle_won,
		"title": _settle_title(host),
		"consequence": host._settle_note,
		"bandage_rules_applied": host._bandage_rules_applied,
		"can_skip_shop": false,
	}


static func settle_actions(host) -> Array:
	if host._phase == PHASE_RUN_CLEAR or host._phase == PHASE_RUN_OVER:
		return [I18n.t("settle.action.replay")]
	if host._phase == PHASE_SETTLE:
		return [I18n.t("settle.action.back_to_shop")]
	return []


static func _settle_title(host) -> String:
	if host._phase == PHASE_RUN_CLEAR:
		return I18n.t("settle.title.run_clear")
	if host._phase == PHASE_RUN_OVER:
		return I18n.t("settle.title.run_over")
	if host._phase == PHASE_SETTLE:
		return I18n.t("settle.title.win") if host._last_battle_won else I18n.t("settle.title.lose")
	return ""


static func _debug_finish_battle(host, player_won: bool) -> void:
	if host._phase != PHASE_BATTLE:
		return
	host._last_battle_won = player_won
	host._had_fainted_allies = _any_player_fainted_or_missing(host)
	host.last_battle_report = BattleReport.build(host, player_won)
	host._memory.apply_bandage_and_memory_from_battle()
	_apply_settle_outcome(host)


static func _apply_settle_outcome(host) -> void:
	host._settle_note = host._memory.compose_settle_note()
	if host._last_battle_won:
		host._wins += 1
		if host._wins >= host._round_cap():
			host._phase = PHASE_RUN_CLEAR
			return
	else:
		host._hearts = maxi(host._hearts - 1, 0)
		if host._hearts <= 0:
			host._phase = PHASE_RUN_OVER
			return
	host._phase = PHASE_SETTLE


static func _settle_from_battle(host) -> void:
	if host._battle == null:
		return
	host._last_battle_won = host._battle.winner() == &"player"
	host._had_fainted_allies = _any_player_fainted_or_missing(host)
	host.last_battle_report = BattleReport.build(host, host._last_battle_won)
	host._memory.apply_bandage_and_memory_from_battle()
	_apply_settle_outcome(host)


static func _any_player_fainted_or_missing(host) -> bool:
	if host._battle == null:
		return false
	for slot in Board.SLOT_COUNT:
		if host._field[slot] == null:
			continue
		var living: Variant = host._battle.get_combatant(Battle.Side.PLAYER, slot)
		if living == null or living.is_fainted() or not living.is_alive():
			return true
	return false


static func _apply_round_payout(host) -> void:
	host._gold += host._interest_for_gold(host._gold)
	host._gold += host._gold_per_round()
	if host._last_battle_won:
		host._gold += host._gold_per_win()


static func _has_any_field_unit(host) -> bool:
	for slot in Board.SLOT_COUNT:
		if host._field[slot] != null:
			return true
	return false


static func _place_starred(host, battle: Battle, side: int, slot: int, piece: Dictionary) -> void:
	var unit_id := str(piece.get("unit_id", ""))
	var star := int(piece.get("star", 1))
	var def: Dictionary = host._catalog.get_unit(unit_id)
	var rarity := str(def.get("rarity", "common"))
	var scaled_hp := maxi(
		1, int(round(Balance.final_stat(float(int(def.get("hp", 1))), star, rarity)))
	)
	var skill_def: Dictionary = host._catalog.get_skill_for_star(str(def.get("skill_id", "")), star)
	battle.place_with_skill(side, slot, unit_id, scaled_hp, skill_def)
	var unit := battle.get_combatant(side, slot)
	if unit != null:
		unit.atk = maxi(
			1, int(round(Balance.final_stat(float(int(def.get("atk", 1))), star, rarity)))
		)
		unit.max_hp = scaled_hp
		var hp_now := scaled_hp
		if side == Battle.Side.PLAYER and bool(piece.get("bandage", false)):
			hp_now = maxi(1, scaled_hp - 1)
			unit.enable_bandage_first_skill()
			piece["bandage"] = false
		unit.hp = hp_now
		## 小情绪：被哈欠过 → 伸懒腰 + 推迟首动 + 薄护盾
		if side == Battle.Side.PLAYER and bool(piece.get("mood_yawned", false)):
			unit._mark_stretch_ready()
			unit.apply_status("drowsy", 1)
			unit._add_shield(1)
			piece["mood_yawned"] = false
		## 写下 uid 供并肩追踪
		unit.set_meta_uid(int(piece.get("uid", 0)))
		var item_id := str(piece.get("item_id", ""))
		if item_id != "":
			unit.set_item_id(item_id)


static func _place_enemy_lineup(host, battle: Battle) -> void:
	for entry in host._enemy_plan_for_round():
		var slot := int(entry["slot"])
		var unit_id := str(entry["unit_id"])
		var star := int(entry.get("star", 1))
		_place_starred(host, battle, Battle.Side.ENEMY, slot, host._make_piece(unit_id, star))


static func shop_event_resolved(host) -> bool:
	if host._shop_event.is_empty():
		return true
	var state := str(host._shop_event.get("state", ""))
	return state == "accepted" or state == "skipped"


static func _enemy_plan_for_round(host) -> Array:
	## 本回合敌阵逐回合来自关卡 rounds[]；缺回合报错，不静默复用上一回合。
	return host._stage_tables.enemy_plan_for_round(host._round_index)
