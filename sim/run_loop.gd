class_name RunLoop
extends RefCounted

## 精益冒险环（24 只商店池）：商店 → 上阵 → 自动战斗 → 结算 → 有心进下一场商店；表现层只消费本状态。

enum Phase { SHOP, LINEUP, BATTLE, SETTLE, RUN_CLEAR, RUN_OVER }

const STARTING_GOLD := RunEconomy.STARTING_GOLD
const GOLD_PER_ROUND := RunEconomy.GOLD_PER_ROUND
const INTEREST_PER_STACK := RunEconomy.INTEREST_PER_STACK
const INTEREST_CAP := RunEconomy.INTEREST_CAP
const REROLL_COST := RunEconomy.REROLL_COST
const GOLD_PER_WIN := RunEconomy.GOLD_PER_WIN
## 单场拍数上限：打满按剩余血量判定，避免无限对磨
const MAX_BEATS := 90
const STARTING_HEARTS := RunEconomy.STARTING_HEARTS
const SHOP_SLOT_COUNT := RunEconomy.SHOP_SLOT_COUNT
## 同一货架里同名单位的上限：既不让 5 张全一样像 bug，也不掐死攒 3★ 的路
const SHOP_MAX_COPIES := 2
const BENCH_SLOT_COUNT := RunEconomy.BENCH_SLOT_COUNT
const MAX_STAR := 3
## 每只棋子的饰品上限：当前只有单个 `item_id` 槽（`_make_piece` / `Combatant.item_id()` 全按单件走，
## 完整多饰品系统后置）。将来扩多槽只改这里 + RunMemory.item_slots_used()，自动穿戴不用动。
const MAX_ITEMS_PER_UNIT := 1
const BANDAGE_COPY := "阵亡的棋子带着创可贴回备战席：下次上场开场少 1 血，但第一次出手直接放技能（跳过普攻）。"

## 最近一次买饰品的自动穿戴结果（空字典 = 这次没买饰品）。只读，表现层拿它出提示条。
var last_item_equip: Dictionary:
	get:
		return _last_item_equip.duplicate(true)
## 上一场战斗结束时的参战者统计快照（只读；结构见 BattleReport.build）。
var last_battle_report: Dictionary = {}
var _catalog: UnitCatalog
var _rng: RandomNumberGenerator
var _stage_tables: StageTables = StageTables.new()
var _stage_id: String = StageTables.DEFAULT_STAGE_ID
var _unit_pool: String = StageTables.DEFAULT_POOL_ID
var _phase: int = Phase.SHOP
var _gold: int = 0
var _hearts: int = 0
var _wins: int = 0
var _round_index: int = 0
var _shop: Array = []
var _bench: Array = []
var _field: Array = []
var _battle: Battle = null
var _last_battle_won: bool = false
var _had_fainted_allies: bool = false
var _settle_note: String = ""
var _event_catalog: ShopEventCatalog
var _item_catalog: ItemCatalog
var _shop_event: Dictionary = {}
var _accepted_effect: String = ""
var _battle_event_notice: String = ""
var _bandage_rules_applied: bool = false
var _next_piece_uid: int = 1
var _mood_notes: Array = []
var _fluff_note: String = ""
var _prev_adjacent_pairs: Array = []  ## [{a, b}] 上一场相邻 uid 对
var _shop_frozen: Array = []  ## 与货架等长的 bool
var _carried_frozen_offers: Array = []  ## 带到下一口商店的冻结货品
var _shop_item_offers_forced: Array = []  ## 本回合强制插入的饰品 id
var _pending_battle_flags: Dictionary = {}  ## 事件/小情绪带到下场的标记
var _glutton_shop_discount: int = 0  ## 本回合贪吃购买减金
var _playdead_shop_discount: int = 0
var _force_snack_next_shop: bool = false
var _snack_price_bonus: int = 0  ## 负值表示减价
var _event_resolved_this_visit: bool = false
var _memory: RunMemory
var _last_item_equip: Dictionary = {}
var _leader_catalog: LeaderCatalog
var _leader_id: String = ""
var _leader_passive_id: String = ""
var _leader_stage_index: int = 0
var _leader_stage_notice: Dictionary = {}


static func lean_unit_ids() -> Array:
	## 兼容旧入口：读默认关卡的 unit_pool 指向的池子表（data/roster/<pool>.json）。
	var stage := StageCatalog.new().load_run_stage(StageTables.DEFAULT_STAGE_ID)
	var pool_id := str(stage.get("unit_pool", StageTables.DEFAULT_POOL_ID))
	return RosterCatalog.pool_ids(pool_id)


func _init(catalog: UnitCatalog, stage_id: String = StageTables.DEFAULT_STAGE_ID) -> void:
	_catalog = catalog
	_stage_id = stage_id
	_event_catalog = ShopEventCatalog.new()
	_event_catalog.load_all()
	_item_catalog = ItemCatalog.new()
	_item_catalog.load_all()
	_leader_catalog = LeaderCatalog.new()
	_leader_catalog.load_all()
	_memory = RunMemory.new(self)
	load_stage_tables()
	_rng = RandomNumberGenerator.new()
	_field = [null, null, null, null, null]


func load_stage_tables(stage_id: String = "") -> void:
	## 关卡敌阵 / 货架权重 / 关长度只读 data/stages/runs/<id>.json；缺数据即报错，不提供内置兜底。
	if stage_id != "":
		_stage_id = stage_id
	var stages := StageCatalog.new()
	var stage := stages.load_run_stage(_stage_id)
	if stage.is_empty():
		push_error("RunLoop: 读不到关卡数据 data/stages/runs/%s.json" % _stage_id)
		assert(false, "RunLoop: 缺少关卡数据 %s" % _stage_id)
		return
	_stage_tables.load_stage(stage)
	_event_catalog.apply_stage_events(_stage_tables.events_config())
	_unit_pool = _stage_tables.unit_pool()


func apply_stage_tables(enemy_plans: Dictionary, shop_weights: Array) -> void:
	## 换表入口：默认表来自关卡数据，测试与关卡配置也走这里，改表即改行为。
	_stage_tables.set_tables(enemy_plans, shop_weights)


func start_run(seed_value: int = 1) -> void:
	_rng.seed = seed_value
	_phase = Phase.SHOP
	_gold = _starting_gold()
	_hearts = _starting_hearts()
	_wins = 0
	_round_index = 1
	_bench.clear()
	_field = [null, null, null, null, null]
	_battle = null
	_last_battle_won = false
	_had_fainted_allies = false
	_settle_note = ""
	_shop_event = {}
	_accepted_effect = ""
	_battle_event_notice = ""
	_bandage_rules_applied = false
	_mood_notes.clear()
	_fluff_note = ""
	_prev_adjacent_pairs.clear()
	_shop_frozen.clear()
	_carried_frozen_offers.clear()
	_shop_item_offers_forced.clear()
	_pending_battle_flags.clear()
	_glutton_shop_discount = 0
	_playdead_shop_discount = 0
	_force_snack_next_shop = false
	_snack_price_bonus = 0
	_event_resolved_this_visit = false
	_next_piece_uid = 1
	_last_item_equip = {}
	last_battle_report = {}
	_leader_id = ""
	_leader_passive_id = ""
	_leader_stage_index = 0
	_leader_stage_notice = {}
	_roll_shop()


func apply_leader(leader_id: String) -> bool:
	## 开局选带队人：写入被动，起始宠物 1 星进备战席，不扣金。
	var def: Dictionary = _leader_catalog.get_leader(leader_id)
	if def.is_empty():
		return false
	_leader_id = leader_id
	_leader_passive_id = str(def.get("passive_id", ""))
	var starter := str(def.get("starter_unit_id", ""))
	if starter != "":
		_debug_add_bench(starter, 1, true)
	## 阶段 1 选人即生效（商店类效果落到当前货架；其余在开战时生效）
	_leader_stage_index = LeaderRuntime.stage_index_for_round(def, _round_index, 0)
	LeaderRuntime.apply_shop_effects(self, def, _round_index)
	return true


func _advance_leader_stage() -> void:
	## 回合边界推进带队人阶段；新激活时记录通知供表现层出横幅。
	if _leader_id == "":
		return
	var def: Dictionary = _leader_catalog.get_leader(_leader_id)
	var next := LeaderRuntime.stage_index_for_round(def, _round_index, _leader_stage_index)
	if next > _leader_stage_index:
		_leader_stage_index = next
		_leader_stage_notice = LeaderRuntime.stage_notice(def, next)


func snapshot() -> Dictionary:
	return {
		"phase": _phase,
		"gold": _gold,
		"hearts": _hearts,
		"max_hearts": _starting_hearts(),
		"wins": _wins,
		"round_index": _round_index,
		"wins_to_clear": _round_cap(),
		"interest": _interest_for_gold(_gold),
		"event_applied": _shop_event.get("state", "") == "accepted",
		"battle_notice": _battle_event_notice,
		"leader_id": _leader_id,
	}


func shop_offers() -> Array:
	return _shop.duplicate(true)


func shop_event() -> Dictionary:
	return _shop_event.duplicate(true)


func accept_shop_event() -> bool:
	if _phase != Phase.SHOP:
		return false
	if _shop_event.is_empty() or str(_shop_event.get("state", "")) != "pending":
		return false
	var cost := int(_shop_event.get("accept_cost", ShopEventCatalog.ACCEPT_COST))
	if _gold < cost:
		return false
	_gold -= cost
	_shop_event["state"] = "accepted"
	_accepted_effect = str(_shop_event.get("effect", ""))
	_event_resolved_this_visit = true
	_memory.apply_accepted_event_to_shop()
	return true


func skip_shop_event() -> bool:
	if _phase != Phase.SHOP:
		return false
	if _shop_event.is_empty() or str(_shop_event.get("state", "")) != "pending":
		return false
	_shop_event["state"] = "skipped"
	_event_resolved_this_visit = true
	return true


func toggle_freeze_shop_slot(index: int) -> bool:
	## 冻结/取消冻结货架格，花费 0 金。
	if _phase != Phase.SHOP:
		return false
	if index < 0 or index >= _shop.size():
		return false
	var offer: Dictionary = _shop[index]
	if offer.is_empty() or bool(offer.get("sold", false)):
		return false
	var frozen := not bool(offer.get("frozen", false))
	offer["frozen"] = frozen
	_shop[index] = offer
	_memory.ensure_shop_frozen_flags()
	_shop_frozen[index] = frozen
	return true


func shop_price_modifier_for_unit(unit_id: String) -> int:
	## 本回合购买修正（负数为减价）。供事件/小情绪查询。
	var def := _catalog.get_unit(unit_id)
	if def.is_empty():
		## 可能是饰品
		var item: Dictionary = _item_catalog.get_item(unit_id)
		if not item.is_empty() and _item_catalog.is_snack(unit_id):
			return _snack_price_bonus
		return 0
	var mod := 0
	if _glutton_shop_discount != 0 and "glutton" in def.get("habits", []):
		mod += _glutton_shop_discount
	if _playdead_shop_discount != 0 and "playdead" in def.get("habits", []):
		mod += _playdead_shop_discount
	return mod


func shop_price_for_offer(offer: Dictionary) -> int:
	var base := int(offer.get("price", 0))
	var unit_id := str(offer.get("unit_id", ""))
	var item_id := str(offer.get("item_id", ""))
	var mod := 0
	if unit_id != "":
		mod = shop_price_modifier_for_unit(unit_id)
	elif item_id != "":
		mod = shop_price_modifier_for_unit(item_id)
		if _snack_price_bonus != 0 and _item_catalog.is_snack(item_id):
			mod = _snack_price_bonus
	return maxi(1, base + mod)


func go_to_lineup() -> bool:
	if _phase != Phase.SHOP:
		return false
	if not shop_event_resolved():
		return false
	## 本回合商店离开后，小情绪零食减价不再带到上阵之后
	_snack_price_bonus = 0
	_phase = Phase.LINEUP
	return true


func shop_event_resolved() -> bool:
	if _shop_event.is_empty():
		return true
	var state := str(_shop_event.get("state", ""))
	return state == "accepted" or state == "skipped"


func can_begin_battle() -> bool:
	return _phase == Phase.LINEUP and _has_any_field_unit()


func return_to_shop_from_lineup() -> bool:
	if _phase != Phase.LINEUP:
		return false
	_phase = Phase.SHOP
	return true


func field_piece(slot: int) -> Dictionary:
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return {}
	var piece: Variant = _field[slot]
	if piece == null:
		return {}
	return (piece as Dictionary).duplicate(true)


func enemy_field_piece(slot: int) -> Dictionary:
	## 本回合预定敌阵，上阵阶段即可读；不提供改敌阵的接口。
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return {}
	for entry in _enemy_plan_for_round():
		if int(entry.get("slot", -1)) != slot:
			continue
		return {
			"unit_id": str(entry.get("unit_id", "")),
			"star": int(entry.get("star", 1)),
		}
	return {}


func bench_count() -> int:
	return _bench.size()


func bench_piece(index: int) -> Dictionary:
	if index < 0 or index >= _bench.size():
		return {}
	return (_bench[index] as Dictionary).duplicate(true)


func field_unit_id(slot: int) -> String:
	var piece: Variant = _field[slot]
	if piece == null:
		return ""
	return str((piece as Dictionary).get("unit_id", ""))


func battle() -> Battle:
	return _battle


func settle_info() -> Dictionary:
	return {
		"won": _last_battle_won,
		"title": _settle_title(),
		"consequence": _settle_note,
		"bandage_rules_applied": _bandage_rules_applied,
		"can_skip_shop": false,
	}


func settle_actions() -> Array:
	if _phase == Phase.RUN_CLEAR or _phase == Phase.RUN_OVER:
		return ["再来一局"]
	if _phase == Phase.SETTLE:
		return ["回商店"]
	return []


func _settle_title() -> String:
	if _phase == Phase.RUN_CLEAR:
		return "本趟通关"
	if _phase == Phase.RUN_OVER:
		return "冒险失败"
	if _phase == Phase.SETTLE:
		return "本场胜利" if _last_battle_won else "本场落败"
	return ""


func buy_shop_slot(index: int) -> bool:
	_last_item_equip = {}
	if _phase != Phase.SHOP or index < 0 or index >= _shop.size():
		return false
	var offer: Dictionary = _shop[index]
	var item_id := str(offer.get("item_id", ""))
	var unit_id := str(offer.get("unit_id", ""))
	if (
		offer.is_empty()
		or bool(offer.get("sold", false))
		or (item_id == "" and unit_id == "")
		or (
			item_id == ""
			and _bench.size() >= RunEconomy.bench_slot_count()
			and not _has_open_field_slot()
		)
	):
		return false
	var price := shop_price_for_offer(offer)
	if _gold < price:
		return false
	_gold -= price
	if item_id != "":
		_last_item_equip = _memory.receive_item(item_id)
		## 事件送来的饰品（如旧纸箱）买下后不再强制回填；本轮未买则刷新仍保留。
		_shop_item_offers_forced.erase(item_id)
	else:
		var piece := _make_piece(unit_id, int(offer.get("star", 1)))
		_receive_piece(piece)
		_try_merge()
	offer["sold"] = true
	offer["frozen"] = false
	offer["unit_id"] = ""
	offer["item_id"] = ""
	offer["name"] = ""
	_shop[index] = offer
	_memory.ensure_shop_frozen_flags()
	_shop_frozen[index] = false
	return true


func reroll_shop() -> bool:
	if _phase != Phase.SHOP:
		return false
	if _gold < _reroll_cost():
		return false
	_gold -= _reroll_cost()
	_roll_shop()
	return true


func place_from_bench(bench_index: int, slot: int) -> bool:
	## 点备战再点站位：空位上阵；占用则原棋回备战。席满时与场上棋互换。
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return false
	if bench_index < 0 or bench_index >= _bench.size():
		return false
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	var piece: Dictionary = _bench[bench_index]
	if _is_loose_item(piece):
		## 纯饰品不是棋子：只能装到该格上没带饰品的棋，不能占站位、不能换下棋子。
		return _memory.equip_loose_item_on_field(bench_index, slot)
	var displaced: Variant = _field[slot]
	_bench.remove_at(bench_index)
	_field[slot] = piece
	if displaced != null:
		if _bench.size() >= RunEconomy.bench_slot_count():
			## 备战仍满：把下来的棋放回刚腾出的席位（两只互换）
			_bench.insert(bench_index, displaced)
		else:
			_bench.append(displaced)
	_try_merge()
	return true


## —— 一键上阵 ——
func piece_power(piece: Dictionary) -> float:
	## 粗略战力：攻速加权 (atk*2 + hp) × 星级 × 稀有度。只用于自动上阵排序，不进战斗结算。
	## 走 Balance.final_stat()，与开战结算同一份乘区。
	var unit_id := str(piece.get("unit_id", ""))
	if unit_id == "":
		return 0.0
	var def := _catalog.get_unit(unit_id)
	if def.is_empty():
		return 0.0
	var star := int(piece.get("star", 1))
	return Balance.final_stat(
		float(int(def.get("atk", 0))) * 2.0 + float(int(def.get("hp", 1))),
		star,
		str(def.get("rarity", "common"))
	)


func _equip_bench_loose_item(item_index: int, target_index: int) -> bool:
	## 备战席纯饰品 → 备战席上没带饰品的棋。每只最多 1 件。
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return false
	return _memory.equip_loose_item_on_bench(item_index, target_index)


func _is_loose_item(piece: Dictionary) -> bool:
	return str(piece.get("unit_id", "")) == "" and str(piece.get("item_id", "")) != ""


func auto_place_best() -> int:
	## 一键上阵：空位从备战席按战力从高到低填。返回实际上了几只。
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return 0
	var empty_slots: Array = []
	for slot in Board.SLOT_COUNT:
		if _field[slot] == null:
			empty_slots.append(slot)
	if empty_slots.is_empty() or _bench.is_empty():
		return 0
	var picks: Array = []
	for i in _bench.size():
		if _is_loose_item(_bench[i]):
			continue
		picks.append({"i": i, "piece": _bench[i], "power": piece_power(_bench[i])})
	picks.sort_custom(func(a, b): return float(a["power"]) > float(b["power"]))
	var take := mini(empty_slots.size(), picks.size())
	var drop: Array = []
	for k in take:
		_field[int(empty_slots[k])] = picks[k]["piece"]
		drop.append(int(picks[k]["i"]))
	drop.sort()
	drop.reverse()
	for i in drop:
		_bench.remove_at(i)
	_try_merge()
	return take


func sell_field(slot: int) -> bool:
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return false
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	if _field[slot] == null:
		return false
	var piece: Dictionary = _field[slot]
	_field[slot] = null
	_gold += _refund_for(piece)
	return true


func sell_bench(index: int) -> bool:
	## 备战席出售：退款按本体重数算（1★ 1×、2★ 1×、3★ 2×，低于重攒成本）。
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return false
	if index < 0 or index >= _bench.size():
		return false
	var piece: Dictionary = _bench[index]
	_bench.remove_at(index)
	_gold += _refund_for(piece)
	return true


func sell_price_for(kind: String, index: int) -> int:
	## kind: "bench" | "field"
	if kind == "bench":
		if index < 0 or index >= _bench.size():
			return 0
		return _refund_for(_bench[index])
	if kind == "field":
		if index < 0 or index >= Board.SLOT_COUNT or _field[index] == null:
			return 0
		return _refund_for(_field[index] as Dictionary)
	return 0


func _refund_for(piece: Dictionary) -> int:
	var unit_id := str(piece.get("unit_id", ""))
	var def := _catalog.get_unit(unit_id)
	var base := RunEconomy.price_for_rarity(str(def.get("rarity", "common")))
	return RunEconomy.sell_refund(base, int(piece.get("star", 1)), _sell_refund_floor())


func recall_field_to_bench(slot: int) -> bool:
	## 点场上再点空备战格：撤回备战席，不卖出。席满则失败且棋留原位。
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return false
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	if _field[slot] == null:
		return false
	if _bench.size() >= RunEconomy.bench_slot_count():
		return false
	var piece: Dictionary = _field[slot]
	_field[slot] = null
	_bench.append(piece)
	_try_merge()
	return true


func move_field(from_slot: int, to_slot: int) -> bool:
	if not _editable_distinct_slots(from_slot, to_slot):
		return false
	if _field[from_slot] == null:
		return false
	if _field[to_slot] != null:
		return swap_field(from_slot, to_slot)
	_field[to_slot] = _field[from_slot]
	_field[from_slot] = null
	return true


func swap_field(slot_a: int, slot_b: int) -> bool:
	if not _editable_distinct_slots(slot_a, slot_b):
		return false
	if _field[slot_a] == null or _field[slot_b] == null:
		return false
	var tmp: Variant = _field[slot_a]
	_field[slot_a] = _field[slot_b]
	_field[slot_b] = tmp
	return true


func _editable_distinct_slots(slot_a: int, slot_b: int) -> bool:
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return false
	if slot_a < 0 or slot_a >= Board.SLOT_COUNT:
		return false
	if slot_b < 0 or slot_b >= Board.SLOT_COUNT:
		return false
	return slot_a != slot_b


func _try_merge() -> void:
	var safety := 0
	while safety < 32:
		safety += 1
		if not _merge_once():
			return


func begin_battle() -> bool:
	if not can_begin_battle():
		return false
	_battle = Battle.new(_catalog)
	for slot in Board.SLOT_COUNT:
		var piece: Variant = _field[slot]
		if piece == null:
			continue
		_place_starred(_battle, Battle.Side.PLAYER, slot, piece as Dictionary)
	_place_enemy_lineup(_battle)
	_battle.start()
	_battle_event_notice = ""
	_memory.apply_accepted_event_to_battle()
	_memory.apply_opening_fluff_and_items()
	_memory.apply_pending_event_flags_to_battle()
	_phase = Phase.BATTLE
	_last_battle_won = false
	_had_fainted_allies = false
	_bandage_rules_applied = false
	_settle_note = ""
	_mood_notes.clear()
	_fluff_note = ""
	return true


func step_battle() -> bool:
	if _phase != Phase.BATTLE or _battle == null:
		return false
	if _battle.is_finished():
		_settle_from_battle()
		return false
	var cont := _battle.step()
	if not _battle.is_finished() and _battle.beat_count() >= MAX_BEATS:
		_battle.force_finish()
	if _battle.is_finished():
		_settle_from_battle()
		return false
	return cont


func forfeit_battle() -> bool:
	## 暂停「放弃本场」：掉 1 心，走既有落败结算，不可跳过商店。
	if _phase != Phase.BATTLE:
		return false
	_last_battle_won = false
	_had_fainted_allies = _any_player_fainted_or_missing() or _has_any_field_unit()
	last_battle_report = BattleReport.build(self, false)
	_memory.apply_bandage_and_memory_from_battle()
	_apply_settle_outcome()
	return true


func return_to_shop() -> bool:
	if _phase != Phase.SETTLE:
		return false
	if _wins >= _round_cap() or _hearts <= 0:
		return false
	_apply_round_payout()
	_round_index += 1
	_advance_leader_stage()
	_phase = Phase.SHOP
	_battle = null
	_settle_note = ""
	_shop_event = {}
	_accepted_effect = ""
	_battle_event_notice = ""
	_event_resolved_this_visit = false
	_glutton_shop_discount = 0
	_playdead_shop_discount = 0
	_shop_item_offers_forced.clear()
	## 把仍冻结的货品带到下一回合
	_carried_frozen_offers.clear()
	for offer in _shop:
		if (
			typeof(offer) == TYPE_DICTIONARY
			and bool(offer.get("frozen", false))
			and not bool(offer.get("sold", false))
		):
			_carried_frozen_offers.append((offer as Dictionary).duplicate(true))
	_shop.clear()
	_roll_shop()
	return true


func debug(op: String, args: Dictionary = {}) -> Variant:
	## 测试钩子：单出口，避免 max-returns。
	var result: Variant = false
	match op:
		"add_bench":
			result = _debug_add_bench(
				str(args.get("unit_id", "")),
				int(args.get("star", 1)),
				bool(args.get("skip_merge", false))
			)
		"set_gold":
			_gold = maxi(int(args.get("amount", 0)), 0)
			result = true
		"finish_battle":
			_debug_finish_battle(bool(args.get("won", false)))
			result = true
		"force_shop_event":
			result = _debug_force_shop_event(str(args.get("id", "")))
		"mark_mood_yawned":
			result = _memory.debug_mark_mood_yawned(int(args.get("slot", -1)))
		"prime_snack_mood":
			## 测试用：模拟「贪吃被分过小鱼干」后的下一口商店效果
			_force_snack_next_shop = true
			_snack_price_bonus = -1
			result = true
		"equip_item", "set_field_item":
			result = _memory.debug_equip_item(
				int(args.get("slot", -1)), str(args.get("item_id", ""))
			)
		"equip_bench_item":
			result = _memory.debug_equip_bench_item(
				int(args.get("index", -1)), str(args.get("item_id", ""))
			)
		_:
			result = false
	return result


func _debug_add_bench(unit_id: String, star: int, skip_merge: bool = false) -> bool:
	if _bench.size() >= RunEconomy.bench_slot_count():
		return false
	if unit_id not in _pool_ids():
		return false
	_bench.append(_make_piece(unit_id, star))
	if not skip_merge:
		_try_merge()
	return true


func _debug_finish_battle(player_won: bool) -> void:
	if _phase != Phase.BATTLE:
		return
	_last_battle_won = player_won
	_had_fainted_allies = _any_player_fainted_or_missing()
	last_battle_report = BattleReport.build(self, player_won)
	_memory.apply_bandage_and_memory_from_battle()
	_apply_settle_outcome()


func _apply_settle_outcome() -> void:
	_settle_note = _memory.compose_settle_note()
	if _last_battle_won:
		_wins += 1
		if _wins >= _round_cap():
			_phase = Phase.RUN_CLEAR
			return
	else:
		_hearts = maxi(_hearts - 1, 0)
		if _hearts <= 0:
			_phase = Phase.RUN_OVER
			return
	_phase = Phase.SETTLE


func _settle_from_battle() -> void:
	if _battle == null:
		return
	_last_battle_won = _battle.winner() == &"player"
	_had_fainted_allies = _any_player_fainted_or_missing()
	last_battle_report = BattleReport.build(self, _last_battle_won)
	_memory.apply_bandage_and_memory_from_battle()
	_apply_settle_outcome()


func _any_player_fainted_or_missing() -> bool:
	if _battle == null:
		return false
	for slot in Board.SLOT_COUNT:
		if _field[slot] == null:
			continue
		var living := _battle.get_combatant(Battle.Side.PLAYER, slot)
		if living == null or living.is_fainted() or not living.is_alive():
			return true
	return false


func _apply_round_payout() -> void:
	_gold += _interest_for_gold(_gold)
	_gold += _gold_per_round()
	if _last_battle_won:
		_gold += _gold_per_win()


func _debug_force_shop_event(event_id: String) -> bool:
	var ev := _event_catalog.get_event(event_id)
	if ev.is_empty():
		return false
	ev["state"] = "pending"
	ev["accept_cost"] = int(ev.get("accept_cost", ShopEventCatalog.ACCEPT_COST))
	_shop_event = ev
	_accepted_effect = ""
	return true


func _roll_shop_event() -> void:
	## 每回合最多一条；精益环每回合都出，便于契约演示。状态 pending，未默认生效。
	var ev := _event_catalog.pick_random(_rng)
	if ev.is_empty():
		_shop_event = {}
		return
	ev["state"] = "pending"
	ev["accept_cost"] = int(ev.get("accept_cost", ShopEventCatalog.ACCEPT_COST))
	_shop_event = ev


func _roll_shop() -> void:
	## 保留冻结格，其余重抽；可插入强制饰品与小情绪必刷零食。
	var kept: Array = []
	for offer in _shop:
		if (
			typeof(offer) == TYPE_DICTIONARY
			and bool(offer.get("frozen", false))
			and not bool(offer.get("sold", false))
		):
			kept.append((offer as Dictionary).duplicate(true))
	for offer2 in _carried_frozen_offers:
		kept.append((offer2 as Dictionary).duplicate(true))
	_carried_frozen_offers.clear()
	_shop.clear()
	## 刷新货架不另开事件；仅在尚无事件时 roll 一次。
	if _shop_event.is_empty():
		_roll_shop_event()
	var preview_offers: Array = _stage_tables.preview_shop_offers(_catalog, _round_index)
	if not preview_offers.is_empty():
		_shop = preview_offers
		_memory.ensure_shop_frozen_flags()
		return
	var band: Array = _shop_weight_band()
	var buckets := _unit_ids_by_rarity()
	var taken: Dictionary = {}
	for k in kept:
		var uid := str(k.get("unit_id", ""))
		if uid != "":
			taken[uid] = int(taken.get(uid, 0)) + 1
		_shop.append(k)
	## 强制饰品（纸箱到货等）：刷新后仍在，不因冻结格/满架被挤掉，也不重复追加。
	for forced in _shop_item_offers_forced:
		_memory.place_forced_item_offer(str(forced))
	## 小情绪：若无零食则必刷 1 件小鱼干（货架满则替换未冻结格）
	if _force_snack_next_shop:
		var has_snack := false
		for o in _shop:
			if str(o.get("item_id", "")) == "dried_fish":
				has_snack = true
				break
		if not has_snack:
			if _shop.size() < RunEconomy.shop_slot_count():
				_shop.append(_memory.make_item_offer("dried_fish"))
			else:
				for i in _shop.size():
					var slot_offer: Dictionary = _shop[i]
					if bool(slot_offer.get("frozen", false)):
						continue
					if bool(slot_offer.get("sold", false)):
						continue
					_shop[i] = _memory.make_item_offer("dried_fish")
					break
		_force_snack_next_shop = false
	while _shop.size() < RunEconomy.shop_slot_count():
		var rarity := _roll_rarity(band)
		var pool: Array = buckets.get(rarity, buckets.get("common", []))
		if pool.is_empty():
			pool = _pool_ids()
		var fresh: Array = []
		for unit_id in pool:
			if int(taken.get(unit_id, 0)) < SHOP_MAX_COPIES:
				fresh.append(unit_id)
		if fresh.is_empty():
			for unit_id2 in _pool_ids():
				if int(taken.get(unit_id2, 0)) < SHOP_MAX_COPIES:
					fresh.append(unit_id2)
		if fresh.is_empty():
			fresh = pool
		var pick := str(fresh[_rng.randi_range(0, fresh.size() - 1)])
		taken[pick] = int(taken.get(pick, 0)) + 1
		var def := _catalog.get_unit(pick)
		var real_rarity := str(def.get("rarity", "common"))
		(
			_shop
			. append(
				{
					"unit_id": pick,
					"item_id": "",
					"name": str(def.get("name", pick)),
					"star": 1,
					"price": RunEconomy.price_for_rarity(real_rarity),
					"sold": false,
					"frozen": false,
				}
			)
		)
	## 普通货架偶尔可出一件零食/饰品（约 15%）；旧纸箱仍只走事件。
	if _rng.randi_range(1, 100) <= 15:
		var pool: Array[String] = _item_catalog.shopable_ids()
		if not pool.is_empty():
			var pick := str(pool[_rng.randi_range(0, pool.size() - 1)])
			for i in _shop.size():
				var o2: Dictionary = _shop[i]
				if bool(o2.get("frozen", false)):
					continue
				if str(o2.get("item_id", "")) != "":
					continue
				_shop[i] = _memory.make_item_offer(pick)
				break
	## 带队人阶段商店效果（暖垫店长按阶段保底零食/小饰品）
	if _leader_id != "":
		LeaderRuntime.apply_shop_effects(self, _leader_catalog.get_leader(_leader_id), _round_index)
	_memory.ensure_shop_frozen_flags()


func _ensure_shop_has_item_offer(count: int = 1, kinds: Variant = "any") -> void:
	## 货架保底统一由 LeaderRuntime 实现（阶段参数：件数 / 种类）。
	LeaderRuntime.ensure_item_offers(self, count, kinds)


func _shop_weight_band() -> Array:
	## 每回合权重逐回合显式写在关卡 rounds[] 里，不再有「超出取最后一档」的 clamp。
	return _stage_tables.band_for_round(_round_index)


func _roll_rarity(band: Array) -> String:
	var total := 0
	for w in band:
		total += int(w)
	var pick := _rng.randi_range(1, maxi(total, 1))
	var acc := 0
	var keys := ["common", "uncommon", "rare"]
	for i in band.size():
		acc += int(band[i])
		if pick <= acc:
			return str(keys[i])
	return "common"


func _unit_ids_by_rarity() -> Dictionary:
	var out: Dictionary = {"common": [], "uncommon": [], "rare": []}
	for unit_id in _pool_ids():
		var def := _catalog.get_unit(str(unit_id))
		var rarity := str(def.get("rarity", "common"))
		if not out.has(rarity):
			out[rarity] = []
		out[rarity].append(str(unit_id))
	return out


func _make_piece(unit_id: String, star: int) -> Dictionary:
	var uid := _next_piece_uid
	_next_piece_uid += 1
	return {
		"unit_id": unit_id,
		"star": clampi(star, 1, MAX_STAR),
		"uid": uid,
		"item_id": "",
		"bandage": false,
		"mood_fed": false,
		"mood_yawned": false,
	}


func _receive_piece(piece: Dictionary) -> void:
	if _bench.size() < RunEconomy.bench_slot_count():
		_bench.append(piece)
		return
	for slot in Board.SLOT_COUNT:
		if _field[slot] == null:
			_field[slot] = piece
			return


func _has_open_field_slot() -> bool:
	for slot in Board.SLOT_COUNT:
		if _field[slot] == null:
			return true
	return false


func _has_any_field_unit() -> bool:
	for slot in Board.SLOT_COUNT:
		if _field[slot] != null:
			return true
	return false


func _merge_once() -> bool:
	## 升星合并：同名同星凑够 RunEconomy.merge_copies() 张（2 合 1）→ 合出一张高一星。
	## 跨备战/场上一起数；3★ 封顶；合成体继承 1 件饰品，多余饰品回备战席。
	var copies := RunEconomy.merge_copies()
	var groups: Dictionary = {}
	for i in _bench.size():
		var piece: Dictionary = _bench[i]
		if _is_loose_item(piece):
			continue
		var key := "%s#%d" % [str(piece.get("unit_id", "")), int(piece.get("star", 1))]
		if not groups.has(key):
			groups[key] = {"bench": [], "field": []}
		groups[key]["bench"].append(i)
	for slot in Board.SLOT_COUNT:
		var piece: Variant = _field[slot]
		if piece == null:
			continue
		var d: Dictionary = piece
		var key2 := "%s#%d" % [str(d.get("unit_id", "")), int(d.get("star", 1))]
		if not groups.has(key2):
			groups[key2] = {"bench": [], "field": []}
		groups[key2]["field"].append(slot)
	for key in groups.keys():
		var g: Dictionary = groups[key]
		var bench_idxs: Array = g["bench"]
		var field_slots: Array = g["field"]
		if bench_idxs.size() + field_slots.size() < copies:
			continue
		var parts := str(key).split("#")
		var unit_id := parts[0]
		var star := int(parts[1])
		if star >= MAX_STAR:
			continue
		var take_bench: Array = []
		var take_field: Array = []
		for idx in bench_idxs:
			if take_bench.size() + take_field.size() >= copies:
				break
			take_bench.append(idx)
		for slot in field_slots:
			if take_bench.size() + take_field.size() >= copies:
				break
			take_field.append(slot)
		if take_bench.size() + take_field.size() < copies:
			continue
		take_bench.sort()
		var inherited_items: Array = []
		for idx_b in take_bench:
			var bp: Dictionary = _bench[int(idx_b)]
			var iid := str(bp.get("item_id", ""))
			if iid != "":
				inherited_items.append(iid)
		for slot_f in take_field:
			var fp: Dictionary = _field[int(slot_f)]
			var iid2 := str(fp.get("item_id", ""))
			if iid2 != "":
				inherited_items.append(iid2)
		for i in range(take_bench.size() - 1, -1, -1):
			_bench.remove_at(int(take_bench[i]))
		for slot in take_field:
			_field[int(slot)] = null
		var merged := _make_piece(unit_id, star + 1)
		if not inherited_items.is_empty():
			merged["item_id"] = str(inherited_items[0])
			## 多余饰品回备战席（允许软溢出），不装到场上其他棋。
			for extra_i in range(1, inherited_items.size()):
				(
					_bench
					. append(
						{
							"unit_id": "",
							"star": 0,
							"uid": _next_piece_uid,
							"item_id": str(inherited_items[extra_i]),
							"bandage": false,
							"mood_fed": false,
							"mood_yawned": false,
						}
					)
				)
				_next_piece_uid += 1
		if not take_field.is_empty():
			_field[int(take_field[0])] = merged
		elif _bench.size() < RunEconomy.bench_slot_count():
			_bench.append(merged)
		else:
			_receive_piece(merged)
		return true
	return false


func _star_multiplier(star: int) -> float:
	## 数值只有一份：data/balance/tuning.json（兜底 Balance.FALLBACK_STAR_MULT）；3★ = 4.2×：
	## 2 合 1 下 4 张换 4.2× + 腾出 3 格再放 3 只 1.0× ⇒ 7.2×，攒大件仍然划算但不再遥不可及。
	return Balance.star_multiplier(star)


func _place_starred(battle: Battle, side: int, slot: int, piece: Dictionary) -> void:
	var unit_id := str(piece.get("unit_id", ""))
	var star := int(piece.get("star", 1))
	var def := _catalog.get_unit(unit_id)
	var rarity := str(def.get("rarity", "common"))
	var scaled_hp := maxi(
		1, int(round(Balance.final_stat(float(int(def.get("hp", 1))), star, rarity)))
	)
	var skill_def := _catalog.get_skill_for_star(str(def.get("skill_id", "")), star)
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


func _place_enemy_lineup(battle: Battle) -> void:
	for entry in _enemy_plan_for_round():
		var slot := int(entry["slot"])
		var unit_id := str(entry["unit_id"])
		var star := int(entry.get("star", 1))
		_place_starred(battle, Battle.Side.ENEMY, slot, _make_piece(unit_id, star))


func _enemy_plan_for_round() -> Array:
	## 本回合敌阵逐回合来自关卡 rounds[]；缺回合报错，不静默复用上一回合。
	return _stage_tables.enemy_plan_for_round(_round_index)


func _round_cap() -> int:
	return _stage_tables.round_cap()


func _pool_ids() -> Array:
	return RosterCatalog.pool_ids(_unit_pool)


func _starting_gold() -> int:
	return _stage_tables.economy_override("starting_gold", RunEconomy.starting_gold())


func _starting_hearts() -> int:
	return _stage_tables.economy_override("starting_hearts", RunEconomy.starting_hearts())


func _gold_per_round() -> int:
	return _stage_tables.economy_override("gold_per_round", RunEconomy.gold_per_round())


func _gold_per_win() -> int:
	return _stage_tables.economy_override("gold_per_win", RunEconomy.gold_per_win())


func _reroll_cost() -> int:
	return _stage_tables.economy_override("reroll_cost", RunEconomy.reroll_cost())


func _interest_per_stack() -> int:
	return _stage_tables.economy_override("interest_per_stack", RunEconomy.interest_per_stack())


func _interest_cap() -> int:
	return _stage_tables.economy_override("interest_cap", RunEconomy.interest_cap())


func _sell_refund_floor() -> int:
	return _stage_tables.economy_override("sell_refund_floor", RunEconomy.sell_refund_floor())


func _interest_for_gold(amount: int) -> int:
	var per_stack := _interest_per_stack()
	if per_stack <= 0:
		return 0
	if amount < per_stack:
		return 0
	return mini(int(amount / per_stack), _interest_cap())
