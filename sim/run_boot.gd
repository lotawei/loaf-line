class_name RunBoot
extends RefCounted

## 局内会话初始化 / 开局 / 快照块（原样从 sim/run_loop.gd 迁出，行为零变化）。
## 全 static，`host` 为 RunLoop 实例：动态读写 `_catalog` / `_stage_id` / `_event_catalog` / `_item_catalog` /
## `_leader_catalog` / `_memory` / `_stage_tables` / `_rng` / `_master_seed` / `_roll_modifiers` /
## `_last_roll_reports` / `_phase` / `_gold` / `_hearts` / `_wins` / `_round_index` / `_bench` / `_field` /
## `_battle` / `_last_battle_won` / `_had_fainted_allies` / `_settle_note` / `_shop_event` / `_accepted_effect` /
## `_battle_event_notice` / `_bandage_rules_applied` / `_mood_notes` / `_fluff_note` / `_prev_adjacent_pairs` /
## `_shop_frozen` / `_carried_frozen_offers` / `_shop_item_offers_forced` / `_pending_battle_flags` /
## `_glutton_shop_discount` / `_playdead_shop_discount` / `_force_snack_next_shop` / `_snack_price_bonus` /
## `_event_resolved_this_visit` / `_next_piece_uid` / `_last_item_equip` / `last_battle_report` / `_leader_id` /
## `_leader_passive_id` / `_leader_stage_index` / `_leader_stage_notice` / `_unit_pool`
## 并调 host `load_stage_tables()` / `_roll_shop()` / `_debug_add_bench()` / `_starting_gold()` /
## `_starting_hearts()` / `_round_cap()` / `_interest_for_gold()`（不写 `host: RunLoop` 以避免
## class_name 循环引用，同 run_shop_roll.gd / run_battle_flow.gd）。

## 与 RunLoop.Phase.SHOP 对齐（独立常量避免反向引用 RunLoop）。
const PHASE_SHOP := 0
## 与 RunLoop.MAX_STAR 对齐（独立常量避免反向引用 RunLoop）。
const MAX_STAR := 3


static func lean_unit_ids() -> Array:
	## 兼容旧入口：读默认关卡的 unit_pool 指向的池子表（data/roster/<pool>.json）。
	var stage := StageCatalog.new().load_run_stage(StageTables.DEFAULT_STAGE_ID)
	var pool_id := str(stage.get("unit_pool", StageTables.DEFAULT_POOL_ID))
	return RosterCatalog.pool_ids(pool_id)


static func session_init(host, catalog: UnitCatalog, stage_id: String = "") -> void:
	host._catalog = catalog
	host._stage_id = stage_id
	host._event_catalog = ShopEventCatalog.new()
	host._event_catalog.load_all()
	host._item_catalog = ItemCatalog.new()
	host._item_catalog.load_all()
	host._leader_catalog = LeaderCatalog.new()
	host._leader_catalog.load_all()
	host._memory = RunMemory.new(host)
	host.load_stage_tables(stage_id)
	host._rng = RandomNumberGenerator.new()
	host._field = [null, null, null, null, null]


static func load_stage_tables(host, stage_id: String = "") -> void:
	## 关卡敌阵 / 货架权重 / 关长度只读 data/stages/runs/<id>.json；缺数据即报错，不提供内置兜底。
	host._stage_id = stage_id if stage_id != "" else StageService.current_stage_id()
	var stages := StageCatalog.new()
	var stage := stages.load_run_stage(host._stage_id)
	if stage.is_empty():
		push_error("RunLoop: 读不到关卡数据 data/stages/runs/%s.json" % host._stage_id)
		assert(false, "RunLoop: 缺少关卡数据 %s" % host._stage_id)
		return
	host._stage_tables.load_stage(stage)
	host._event_catalog.apply_stage_events(host._stage_tables.events_config())
	host._unit_pool = host._stage_tables.unit_pool()


static func apply_stage_tables(host, enemy_plans: Dictionary, shop_weights: Array) -> void:
	## 换表入口：默认表来自关卡数据，测试与关卡配置也走这里，改表即改行为。
	host._stage_tables.set_tables(enemy_plans, shop_weights)


static func start_run(host, seed_value: int = 1) -> void:
	host._rng.seed = seed_value
	host._master_seed = seed_value
	host._roll_modifiers.clear()
	host._last_roll_reports.clear()
	host._phase = PHASE_SHOP
	host._gold = host._starting_gold()
	host._hearts = host._starting_hearts()
	host._wins = 0
	host._round_index = 1
	host._bench.clear()
	host._field = [null, null, null, null, null]
	host._battle = null
	host._last_battle_won = false
	host._had_fainted_allies = false
	host._settle_note = ""
	host._shop_event = {}
	host._accepted_effect = ""
	host._battle_event_notice = ""
	host._bandage_rules_applied = false
	host._mood_notes.clear()
	host._fluff_note = ""
	host._prev_adjacent_pairs.clear()
	host._shop_frozen.clear()
	host._carried_frozen_offers.clear()
	host._shop_item_offers_forced.clear()
	host._pending_battle_flags.clear()
	host._glutton_shop_discount = 0
	host._playdead_shop_discount = 0
	host._force_snack_next_shop = false
	host._snack_price_bonus = 0
	host._event_resolved_this_visit = false
	host._next_piece_uid = 1
	host._last_item_equip = {}
	host._memory._run_items_seen.clear()
	host.last_battle_report = {}
	host._leader_id = ""
	host._leader_passive_id = ""
	host._leader_stage_index = 0
	host._leader_stage_notice = {}
	host._roll_shop()


static func apply_leader(host, leader_id: String) -> bool:
	## 开局选带队人：写入被动，起始宠物 1 星进备战席，不扣金。
	var def: Dictionary = host._leader_catalog.get_leader(leader_id)
	if def.is_empty():
		return false
	host._leader_id = leader_id
	host._leader_passive_id = str(def.get("passive_id", ""))
	var starter := str(def.get("starter_unit_id", ""))
	if starter != "":
		host._debug_add_bench(starter, 1, true)
	## 阶段 1 选人即生效（商店类效果落到当前货架；其余在开战时生效）
	host._leader_stage_index = LeaderRuntime.stage_index_for_round(def, host._round_index, 0)
	LeaderRuntime.apply_shop_effects(host, def, host._round_index)
	return true


static func advance_leader_stage(host) -> void:
	## 回合边界推进带队人阶段；新激活时记录通知供表现层出横幅。
	if host._leader_id == "":
		return
	var def: Dictionary = host._leader_catalog.get_leader(host._leader_id)
	var next := LeaderRuntime.stage_index_for_round(
		def, host._round_index, host._leader_stage_index
	)
	if next > host._leader_stage_index:
		host._leader_stage_index = next
		host._leader_stage_notice = LeaderRuntime.stage_notice(def, next)


static func make_piece(host, unit_id: String, star: int) -> Dictionary:
	## 开局 uid 递增顺序不变（`start_run` 重置 `_next_piece_uid = 1`）。
	var uid: int = host._next_piece_uid
	host._next_piece_uid += 1
	return {
		"unit_id": unit_id,
		"star": clampi(star, 1, MAX_STAR),
		"uid": uid,
		"item_id": "",
		"bandage": false,
		"mood_fed": false,
		"mood_yawned": false,
	}


static func snapshot(host) -> Dictionary:
	return {
		"stage_id": host._stage_id,
		"phase": host._phase,
		"gold": host._gold,
		"hearts": host._hearts,
		"max_hearts": host._starting_hearts(),
		"wins": host._wins,
		"round_index": host._round_index,
		"wins_to_clear": host._round_cap(),
		"interest": host._interest_for_gold(host._gold),
		"event_applied": host._shop_event.get("state", "") == "accepted",
		"battle_notice": host._battle_event_notice,
		"leader_id": host._leader_id,
		"run_items": host._memory._run_items_seen.duplicate(),
	}
