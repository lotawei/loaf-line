class_name RunLoop
extends RefCounted

## 六人精益冒险环：商店 → 上阵 → 自动战斗 → 结算 → 有心进下一场商店。
## 经济 / 爱心数值对齐玩法策划；表现层只消费本状态，不改规则。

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
const WINS_TO_CLEAR := RunEconomy.WINS_TO_CLEAR
const SHOP_SLOT_COUNT := RunEconomy.SHOP_SLOT_COUNT
## 同一货架里同名单位的上限：既不让 5 张全一样像 bug，也不掐死攒 3★ 的路
const SHOP_MAX_COPIES := 2
const BENCH_SLOT_COUNT := RunEconomy.BENCH_SLOT_COUNT
const MAX_STAR := 3
const BANDAGE_COPY := "阵亡的棋子带着创可贴回备战席：下场开局少一点血，但技能更容易触发。"

## 货架按回合爬升的稀有度权重（common / uncommon / rare）来自 data/stages/shop_weights.json。
## 保留一份同值兜底：读表失败时不至于让整局商店崩掉，但仍会 push_warning 提示修数据。
const _FALLBACK_SHOP_WEIGHTS := [
	[70, 25, 5],
	[70, 25, 5],
	[60, 30, 10],
	[55, 32, 13],
	[50, 34, 16],
	[45, 36, 19],
]

const _LEAN_UNIT_IDS := [
	"snore_cotton",
	"possum_flop",
	"hamster_cheek",
	"corgi_wiggle",
	"otter_towel",
	"sparrow_chorus",
]

## round → [{slot, unit_id, star}, ...] 的敌阵表在 data/stages/enemy_plans.json；
## 代码里不再保留具体敌阵清单，读不到时用 _fallback_enemy_plan() 兜底。

var _catalog: UnitCatalog
var _rng: RandomNumberGenerator
var _enemy_plans: Dictionary = {}
var _shop_weights: Array = []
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


static func lean_unit_ids() -> Array:
	return _LEAN_UNIT_IDS.duplicate()


func _init(catalog: UnitCatalog) -> void:
	_catalog = catalog
	_event_catalog = ShopEventCatalog.new()
	_event_catalog.load_all()
	_item_catalog = ItemCatalog.new()
	_item_catalog.load_all()
	load_stage_tables()
	_rng = RandomNumberGenerator.new()
	_field = [null, null, null, null, null]


func load_stage_tables() -> void:
	## 敌阵与货架权重默认从 data/stages 读；读不到就回退并留警告，不让缺数据静默改玩法。
	var stages := StageCatalog.new()
	var enemy_plans := stages.load_enemy_plans()
	var shop_weights := stages.load_shop_weights()
	if enemy_plans.is_empty():
		push_warning("RunLoop: 读不到 data/stages/enemy_plans.json，回退到最简敌阵")
	if shop_weights.is_empty():
		push_warning("RunLoop: 读不到 data/stages/shop_weights.json，回退到内置权重")
	apply_stage_tables(enemy_plans, shop_weights)


func apply_stage_tables(enemy_plans: Dictionary, shop_weights: Array) -> void:
	## 换表入口：默认表来自 data/stages，测试与关卡配置也走这里，改表即改行为。
	_enemy_plans = enemy_plans.duplicate(true)
	_shop_weights = shop_weights.duplicate(true)


func start_run(seed_value: int = 1) -> void:
	_rng.seed = seed_value
	_phase = Phase.SHOP
	_gold = STARTING_GOLD
	_hearts = STARTING_HEARTS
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
	_roll_shop()


func snapshot() -> Dictionary:
	return {
		"phase": _phase,
		"gold": _gold,
		"hearts": _hearts,
		"wins": _wins,
		"round_index": _round_index,
		"interest": RunEconomy.interest_for_gold(_gold),
		"event_applied": _shop_event.get("state", "") == "accepted",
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
	_apply_accepted_event_to_shop()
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
	_ensure_shop_frozen_flags()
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
	if _phase != Phase.SHOP or index < 0 or index >= _shop.size():
		return false
	var offer: Dictionary = _shop[index]
	var item_id := str(offer.get("item_id", ""))
	var unit_id := str(offer.get("unit_id", ""))
	if (
		offer.is_empty()
		or bool(offer.get("sold", false))
		or (item_id == "" and unit_id == "")
		or (item_id == "" and _bench.size() >= BENCH_SLOT_COUNT and not _has_open_field_slot())
	):
		return false
	var price := shop_price_for_offer(offer)
	if _gold < price:
		return false
	_gold -= price
	if item_id != "":
		_receive_item(item_id)
	else:
		var piece := _make_piece(unit_id, int(offer.get("star", 1)))
		_receive_piece(piece)
		try_merge()
	offer["sold"] = true
	offer["frozen"] = false
	offer["unit_id"] = ""
	offer["item_id"] = ""
	offer["name"] = ""
	_shop[index] = offer
	_ensure_shop_frozen_flags()
	_shop_frozen[index] = false
	return true


func reroll_shop() -> bool:
	if _phase != Phase.SHOP:
		return false
	if _gold < REROLL_COST:
		return false
	_gold -= REROLL_COST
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
	var displaced: Variant = _field[slot]
	_bench.remove_at(bench_index)
	_field[slot] = piece
	if displaced != null:
		if _bench.size() >= BENCH_SLOT_COUNT:
			## 备战仍满：把下来的棋放回刚腾出的席位（两只互换）
			_bench.insert(bench_index, displaced)
		else:
			_bench.append(displaced)
	try_merge()
	return true


## —— 一键上阵 ——
func piece_power(piece: Dictionary) -> float:
	## 粗略战力：攻速加权 (atk*2 + hp) × 星级倍率。只用于自动上阵排序，不进战斗结算。
	## 星级倍率直接调 _star_multiplier()，与开战结算同一份数字。
	var unit_id := str(piece.get("unit_id", ""))
	if unit_id == "":
		return 0.0
	var def := _catalog.get_unit(unit_id)
	if def.is_empty():
		return 0.0
	var star := int(piece.get("star", 1))
	var mult := _star_multiplier(star)
	return (float(int(def.get("atk", 0))) * 2.0 + float(int(def.get("hp", 1)))) * mult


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
	try_merge()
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
	## 备战席出售：退款按本体重数算（1★ 1×、2★ 2×、3★ 4×），低于重攒成本。
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return false
	if index < 0 or index >= _bench.size():
		return false
	var piece: Dictionary = _bench[index]
	_bench.remove_at(index)
	_gold += _refund_for(piece)
	return true


func sell_price_for_bench(index: int) -> int:
	if index < 0 or index >= _bench.size():
		return 0
	return _refund_for(_bench[index])


func sell_price_for_field(slot: int) -> int:
	if slot < 0 or slot >= Board.SLOT_COUNT or _field[slot] == null:
		return 0
	return _refund_for(_field[slot] as Dictionary)


func _refund_for(piece: Dictionary) -> int:
	var unit_id := str(piece.get("unit_id", ""))
	var def := _catalog.get_unit(unit_id)
	var base := RunEconomy.price_for_rarity(str(def.get("rarity", "common")))
	return RunEconomy.sell_refund(base, int(piece.get("star", 1)))


func recall_field_to_bench(slot: int) -> bool:
	## 点场上再点空备战格：撤回备战席，不卖出。席满则失败且棋留原位。
	if _phase != Phase.SHOP and _phase != Phase.LINEUP:
		return false
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	if _field[slot] == null:
		return false
	if _bench.size() >= BENCH_SLOT_COUNT:
		return false
	var piece: Dictionary = _field[slot]
	_field[slot] = null
	_bench.append(piece)
	try_merge()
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


func try_merge() -> void:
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
	_apply_accepted_event_to_battle()
	_apply_opening_fluff_and_items()
	_apply_pending_event_flags_to_battle()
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
	_apply_bandage_and_memory_from_battle()
	_apply_settle_outcome()
	return true


func return_to_shop() -> bool:
	if _phase != Phase.SETTLE:
		return false
	if _wins >= WINS_TO_CLEAR or _hearts <= 0:
		return false
	_apply_round_payout()
	_round_index += 1
	_phase = Phase.SHOP
	_battle = null
	_settle_note = ""
	_shop_event = {}
	_accepted_effect = ""
	_event_resolved_this_visit = false
	_glutton_shop_discount = 0
	_playdead_shop_discount = 0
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
	match op:
		"add_bench":
			return _debug_add_bench(str(args.get("unit_id", "")), int(args.get("star", 1)))
		"set_gold":
			_gold = maxi(int(args.get("amount", 0)), 0)
			return true
		"finish_battle":
			_debug_finish_battle(bool(args.get("won", false)))
			return true
		"force_shop_event":
			return _debug_force_shop_event(str(args.get("id", "")))
		"mark_mood_yawned":
			return _debug_mark_mood_yawned(int(args.get("slot", -1)))
		_:
			return false


func _debug_add_bench(unit_id: String, star: int) -> bool:
	if _bench.size() >= BENCH_SLOT_COUNT:
		return false
	if unit_id not in _LEAN_UNIT_IDS:
		return false
	_bench.append(_make_piece(unit_id, star))
	try_merge()
	return true


func _debug_finish_battle(player_won: bool) -> void:
	if _phase != Phase.BATTLE:
		return
	_last_battle_won = player_won
	_had_fainted_allies = _any_player_fainted_or_missing()
	_apply_bandage_and_memory_from_battle()
	_apply_settle_outcome()


func _apply_settle_outcome() -> void:
	_settle_note = _compose_settle_note()
	if _last_battle_won:
		_wins += 1
		if _wins >= WINS_TO_CLEAR:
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
	_apply_bandage_and_memory_from_battle()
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
	_gold += RunEconomy.interest_for_gold(_gold)
	_gold += GOLD_PER_ROUND
	if _last_battle_won:
		_gold += GOLD_PER_WIN


func _debug_force_shop_event(event_id: String) -> bool:
	var ev := _event_catalog.get_event(event_id)
	if ev.is_empty():
		return false
	ev["state"] = "pending"
	ev["accept_cost"] = int(ev.get("accept_cost", ShopEventCatalog.ACCEPT_COST))
	_shop_event = ev
	_accepted_effect = ""
	return true


func _apply_accepted_event_to_battle() -> void:
	if _battle == null:
		return
	if _accepted_effect == "open_wet_all" or bool(_pending_battle_flags.get("open_wet_all", false)):
		for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
			for slot in Board.SLOT_COUNT:
				var unit: Combatant = _battle.get_combatant(side, slot)
				if unit == null or not unit.is_alive():
					continue
				unit.apply_status("wet", 2)
				## 毛茸茸掉毛变沉：已有掉毛则加重（多掉一团）
				if unit.has_habit("fluffy"):
					_battle._habits._drop_fur(unit)
		_pending_battle_flags.erase("open_wet_all")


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
	var band: Array = _shop_weight_band()
	var buckets := _unit_ids_by_rarity()
	var taken: Dictionary = {}
	for k in kept:
		var uid := str(k.get("unit_id", ""))
		if uid != "":
			taken[uid] = int(taken.get(uid, 0)) + 1
		_shop.append(k)
	## 强制饰品（纸箱到货等）
	for forced in _shop_item_offers_forced:
		if _shop.size() >= SHOP_SLOT_COUNT:
			break
		_shop.append(_make_item_offer(str(forced)))
	_shop_item_offers_forced.clear()
	## 小情绪：若无零食则必刷 1 件小鱼干
	if _force_snack_next_shop:
		var has_snack := false
		for o in _shop:
			if str(o.get("item_id", "")) == "dried_fish":
				has_snack = true
				break
		if not has_snack and _shop.size() < SHOP_SLOT_COUNT:
			_shop.append(_make_item_offer("dried_fish"))
		_force_snack_next_shop = false
	while _shop.size() < SHOP_SLOT_COUNT:
		var rarity := _roll_rarity(band)
		var pool: Array = buckets.get(rarity, buckets.get("common", []))
		if pool.is_empty():
			pool = _LEAN_UNIT_IDS
		var fresh: Array = []
		for unit_id in pool:
			if int(taken.get(unit_id, 0)) < SHOP_MAX_COPIES:
				fresh.append(unit_id)
		if fresh.is_empty():
			for unit_id2 in _LEAN_UNIT_IDS:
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
	## 普通货架偶尔可出小鱼干（约 15%）
	if _rng.randi_range(1, 100) <= 15:
		for i in _shop.size():
			var o2: Dictionary = _shop[i]
			if bool(o2.get("frozen", false)):
				continue
			if str(o2.get("item_id", "")) != "":
				continue
			_shop[i] = _make_item_offer("dried_fish")
			break
	_ensure_shop_frozen_flags()


func _shop_weight_band() -> Array:
	## 按回合取档（沿用旧索引：round 1 落在第 2 档，超出档位取最后一档）。
	var bands: Array = _shop_weights if not _shop_weights.is_empty() else _FALLBACK_SHOP_WEIGHTS
	var band: Variant = bands[clampi(_round_index, 0, bands.size() - 1)]
	if typeof(band) != TYPE_ARRAY:
		return _FALLBACK_SHOP_WEIGHTS[0]
	return band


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
	for unit_id in _LEAN_UNIT_IDS:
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
	if _bench.size() < BENCH_SLOT_COUNT:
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
	var groups: Dictionary = {}
	for i in _bench.size():
		var piece: Dictionary = _bench[i]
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
		if bench_idxs.size() + field_slots.size() < 3:
			continue
		var parts := str(key).split("#")
		var unit_id := parts[0]
		var star := int(parts[1])
		if star >= MAX_STAR:
			continue
		var take_bench: Array = []
		var take_field: Array = []
		for idx in bench_idxs:
			if take_bench.size() + take_field.size() >= 3:
				break
			take_bench.append(idx)
		for slot in field_slots:
			if take_bench.size() + take_field.size() >= 3:
				break
			take_field.append(slot)
		if take_bench.size() + take_field.size() < 3:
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
			for extra_i in range(1, inherited_items.size()):
				_receive_item(str(inherited_items[extra_i]))
		if not take_field.is_empty():
			_field[int(take_field[0])] = merged
		elif _bench.size() < BENCH_SLOT_COUNT:
			_bench.append(merged)
		else:
			_receive_piece(merged)
		return true
	return false


func _star_multiplier(star: int) -> float:
	## 3★ = 4.2×：9 张本体换 1 格 4.2×，对比「3 个 2★ 占 3 格 = 5.7×」，
	## 合成后腾出的 2 格再放 2 只 1.9× ⇒ 8.0× 总战力，攒大件才划算。
	match clampi(star, 1, MAX_STAR):
		1:
			return 1.0
		2:
			return 1.9
		_:
			return 4.2


func _place_starred(battle: Battle, side: int, slot: int, piece: Dictionary) -> void:
	var unit_id := str(piece.get("unit_id", ""))
	var star := int(piece.get("star", 1))
	var def := _catalog.get_unit(unit_id)
	var mult := _star_multiplier(star)
	var scaled_hp := maxi(1, int(round(float(int(def.get("hp", 1))) * mult)))
	var skill_def := _catalog.get_skill_for_star(str(def.get("skill_id", "")), star)
	battle.place_with_skill(side, slot, unit_id, scaled_hp, skill_def)
	var unit := battle.get_combatant(side, slot)
	if unit != null:
		unit.atk = maxi(1, int(round(float(int(def.get("atk", 1))) * mult)))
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
	## 本回合敌阵来自 data/stages/enemy_plans.json；回合超出表长时取最后一档。
	if _enemy_plans.is_empty():
		return _fallback_enemy_plan(_round_index)
	var round_index := mini(maxi(_round_index, 1), _max_enemy_plan_round())
	var plan: Variant = _enemy_plans.get(round_index, [])
	if typeof(plan) != TYPE_ARRAY:
		return _fallback_enemy_plan(round_index)
	return (plan as Array).duplicate(true)


func _max_enemy_plan_round() -> int:
	var top := 1
	for key in _enemy_plans.keys():
		top = maxi(top, int(key))
	return top


func _fallback_enemy_plan(round_index: int) -> Array:
	## 读不到敌阵表时的兜底：用精益六只按回合数摆一条最简敌阵，保证还能开战。
	var count := clampi(round_index, 1, Board.SLOT_COUNT)
	var star := 1 if round_index <= 4 else 2
	var plan: Array = []
	for slot in count:
		(
			plan
			. append(
				{
					"slot": slot,
					"unit_id": str(_LEAN_UNIT_IDS[slot % _LEAN_UNIT_IDS.size()]),
					"star": star,
				}
			)
		)
	return plan


func _compose_settle_note() -> String:
	var parts: Array = []
	if _bandage_rules_applied:
		parts.append(BANDAGE_COPY)
	for note in _mood_notes:
		var s := str(note)
		if s != "" and s not in parts:
			parts.append(s)
	if _fluff_note != "" and _fluff_note not in parts:
		parts.append(_fluff_note)
	return "\n".join(parts)


func _apply_bandage_and_memory_from_battle() -> void:
	## 结算时：阵亡回备战+创可贴；存活留原位；采集小情绪与并肩对。
	_bandage_rules_applied = false
	_mood_notes.clear()
	_fluff_note = ""
	if _battle == null:
		return
	var current_pairs: Array = []
	var yawned_uids: Dictionary = {}
	var fed_glutton := false
	## 从战斗事件里采集：被哈欠（drowsy from skill）、被分鱼干
	for ev in _battle.events():
		var et := str(ev.get("type", ""))
		if et == "status_applied" and str(ev.get("status", "")) == "drowsy":
			if int(ev.get("side", -1)) == Battle.Side.PLAYER:
				var slot := int(ev.get("slot", -1))
				var living := _battle.get_combatant(Battle.Side.PLAYER, slot)
				if living != null:
					yawned_uids[living.meta_uid()] = true
		if et == "heal" and str(ev.get("skill_id", "")) == "share_treat":
			if int(ev.get("side", -1)) == Battle.Side.PLAYER:
				var heal_slot := int(ev.get("slot", -1))
				var src_slot := int(ev.get("source_slot", -1))
				## 被分到的贪吃单位（不含自己喂自己）
				if heal_slot == src_slot:
					continue
				var healed := _battle.get_combatant(Battle.Side.PLAYER, heal_slot)
				if healed != null and healed.has_habit("glutton"):
					fed_glutton = true
	## 并肩：采集本场相邻 uid 对
	var field_uids: Array = []
	for slot in Board.SLOT_COUNT:
		field_uids.append(0)
	for slot in Board.SLOT_COUNT:
		var piece: Variant = _field[slot]
		if piece == null:
			continue
		field_uids[slot] = int((piece as Dictionary).get("uid", 0))
	var adj_map := {
		Board.Slot.FRONT_LEFT:
		[Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE],
		Board.Slot.FRONT_RIGHT:
		[Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE],
		Board.Slot.BACK_LEFT: [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE],
		Board.Slot.BACK_MIDDLE:
		[
			Board.Slot.BACK_LEFT,
			Board.Slot.BACK_RIGHT,
			Board.Slot.FRONT_LEFT,
			Board.Slot.FRONT_RIGHT
		],
		Board.Slot.BACK_RIGHT: [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE],
	}
	var seen_pair: Dictionary = {}
	for slot in Board.SLOT_COUNT:
		var a := int(field_uids[slot])
		if a <= 0:
			continue
		for other in adj_map.get(slot, []):
			var b := int(field_uids[int(other)])
			if b <= 0:
				continue
			var key := "%d-%d" % [mini(a, b), maxi(a, b)]
			if seen_pair.has(key):
				continue
			seen_pair[key] = true
			current_pairs.append({"a": mini(a, b), "b": maxi(a, b)})
	## 并肩结算文案：本场开场若已触发，则留下一句
	if bool(_pending_battle_flags.get("fluff_triggered", false)):
		_fluff_note = "并肩绒球：连打两场的邻居开场互相舔毛，回了一点血。"
		_pending_battle_flags.erase("fluff_triggered")
	## 打散就重置：用本场结束时的相邻对作为下一场的「上场」
	_prev_adjacent_pairs = current_pairs.duplicate(true)

	## 阵容回写：阵亡→备战+创可贴；存活留原位并写回 mood
	for slot in Board.SLOT_COUNT:
		var piece: Variant = _field[slot]
		if piece == null:
			continue
		var d: Dictionary = (piece as Dictionary).duplicate(true)
		var living := _battle.get_combatant(Battle.Side.PLAYER, slot)
		var uid := int(d.get("uid", 0))
		if living == null or living.is_fainted() or not living.is_alive():
			d["bandage"] = true
			_bandage_rules_applied = true
			_field[slot] = null
			if _bench.size() < BENCH_SLOT_COUNT:
				_bench.append(d)
			else:
				_receive_piece(d)
		else:
			## 存活：同步可能的 mood
			if yawned_uids.has(uid):
				d["mood_yawned"] = true
			if fed_glutton and living.has_habit("glutton"):
				d["mood_fed"] = true
			## 继承战斗中仍佩戴的饰品
			d["item_id"] = living.item_id()
			_field[slot] = d
	if fed_glutton:
		_force_snack_next_shop = true
		_snack_price_bonus = -1
		_mood_notes.append("小情绪：分过小鱼干的贪吃鬼，下回合商店零食更便宜或必刷一件。")
	## 被哈欠的小情绪文案（若有人被标）
	var any_yawned := false
	for slot in Board.SLOT_COUNT:
		var p: Variant = _field[slot]
		if p != null and bool((p as Dictionary).get("mood_yawned", false)):
			any_yawned = true
			break
	if not any_yawned:
		for i in _bench.size():
			if bool((_bench[i] as Dictionary).get("mood_yawned", false)):
				any_yawned = true
				break
	## 也标记备战席里本场曾在场且被哈欠的——上面只写了存活场上；阵亡的不需要 yawn mood
	if any_yawned:
		_mood_notes.append("小情绪：被哈欠睡过的棋子下场先伸懒腰，出手晚一拍，并带一层薄护盾。")


func _apply_opening_fluff_and_items() -> void:
	## 开战前：并肩舔毛、小鱼干投喂、旧纸箱钻入。在 battle.start 之后调用。
	if _battle == null:
		return
	var current_pairs := _current_field_adjacent_pairs()
	var fluff: Array = []
	for pair in current_pairs:
		for prev in _prev_adjacent_pairs:
			if int(pair["a"]) == int(prev["a"]) and int(pair["b"]) == int(prev["b"]):
				fluff.append(pair)
				break
	for pair2 in fluff:
		var a_uid := int(pair2.get("a", 0))
		var b_uid := int(pair2.get("b", 0))
		var units: Array = []
		for slot in Board.SLOT_COUNT:
			var u: Combatant = _battle.get_combatant(Battle.Side.PLAYER, slot)
			if u != null and (u.meta_uid() == a_uid or u.meta_uid() == b_uid):
				units.append(u)
		if units.size() < 2:
			continue
		var left: Combatant = units[0]
		var right: Combatant = units[1]
		left.heal(1)
		right.heal(1)
		_battle._emit(
			{"type": "heal", "side": left.side, "slot": left.slot, "amount": 1, "source": "fluff"}
		)
		_battle._emit(
			{"type": "heal", "side": right.side, "slot": right.slot, "amount": 1, "source": "fluff"}
		)
		_battle._skills.friendly_interact(left, right)
		_battle._skills.friendly_interact(right, left)
		_pending_battle_flags["fluff_triggered"] = true
	## 饰品开场
	for slot in Board.SLOT_COUNT:
		var unit: Combatant = _battle.get_combatant(Battle.Side.PLAYER, slot)
		if unit == null or not unit.is_alive():
			continue
		var item := unit.item_id()
		if item == "dried_fish":
			_activate_dried_fish(unit)
		elif item == "old_box":
			unit._enter_hide(1)
			_battle._emit(
				{
					"type": "hide",
					"side": unit.side,
					"slot": unit.slot,
					"unit_id": unit.unit_id,
					"source": "old_box"
				}
			)


func _activate_dried_fish(owner: Combatant) -> void:
	## 开场投喂相邻一只：治疗 + 可喂醒装死；贪吃被喂记 mood。
	var target: Combatant = null
	for adj in [
		Board.Slot.FRONT_LEFT,
		Board.Slot.FRONT_RIGHT,
		Board.Slot.BACK_LEFT,
		Board.Slot.BACK_MIDDLE,
		Board.Slot.BACK_RIGHT
	]:
		pass
	var adj_slots: Array = []
	match owner.slot:
		Board.Slot.FRONT_LEFT:
			adj_slots = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.FRONT_RIGHT:
			adj_slots = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_LEFT:
			adj_slots = [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE]
		Board.Slot.BACK_MIDDLE:
			adj_slots = [
				Board.Slot.BACK_LEFT,
				Board.Slot.BACK_RIGHT,
				Board.Slot.FRONT_LEFT,
				Board.Slot.FRONT_RIGHT
			]
		Board.Slot.BACK_RIGHT:
			adj_slots = [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE]
	for adj in adj_slots:
		var ally: Combatant = _battle.get_combatant(owner.side, int(adj))
		if ally == null:
			continue
		if ally.is_play_dead():
			target = ally
			break
		if ally.is_alive() and (target == null or ally.hp < target.hp):
			target = ally
	if target == null:
		return
	if target.is_play_dead():
		_battle._skills.friendly_interact(owner, target)
	else:
		var healed := target.heal(1)
		(
			_battle
			. _emit(
				{
					"type": "heal",
					"side": target.side,
					"slot": target.slot,
					"amount": healed,
					"source_side": owner.side,
					"source_slot": owner.slot,
					"skill_id": "dried_fish",
				}
			)
		)
	if target.has_habit("glutton"):
		## 记到 piece mood：开战时 piece 仍在 _field
		var piece: Variant = _field[target.slot]
		if piece != null:
			(piece as Dictionary)["mood_fed"] = true
			_field[target.slot] = piece
		_force_snack_next_shop = true
		_snack_price_bonus = -1


func _apply_pending_event_flags_to_battle() -> void:
	## 商店事件带到本场的效果（猫薄荷茶 / 集体午睡铃等）。
	if _battle == null:
		return
	if bool(_pending_battle_flags.get("nap_yawn_guaranteed_late", false)):
		for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
			for slot in Board.SLOT_COUNT:
				var unit: Combatant = _battle.get_combatant(side, slot)
				if unit == null or not unit.is_alive():
					continue
				if unit.has_habit("nap"):
					unit.apply_status("drowsy", 1)
					## 哈欠必触发：给技能加 fail_chance=0 的标记位（本来就无失败）
					unit.skill["guaranteed"] = true
		_pending_battle_flags.erase("nap_yawn_guaranteed_late")
	if bool(_pending_battle_flags.get("both_stretch", false)):
		for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
			for slot in Board.SLOT_COUNT:
				var unit2: Combatant = _battle.get_combatant(side, slot)
				if unit2 == null or not unit2.is_alive():
					continue
				unit2._mark_stretch_ready()
				unit2.apply_status("drowsy", 1)
				if unit2.has_habit("nap") and bool(_pending_battle_flags.get("nap_heal", false)):
					unit2.heal(1)
					(
						_battle
						. _emit(
							{
								"type": "heal",
								"side": unit2.side,
								"slot": unit2.slot,
								"amount": 1,
								"source": "nap_bell",
							}
						)
					)
		_pending_battle_flags.erase("both_stretch")
		_pending_battle_flags.erase("nap_heal")


func _ensure_shop_frozen_flags() -> void:
	_shop_frozen.clear()
	for offer in _shop:
		_shop_frozen.append(
			bool(offer.get("frozen", false)) if typeof(offer) == TYPE_DICTIONARY else false
		)


func _make_item_offer(item_id: String) -> Dictionary:
	var item: Dictionary = _item_catalog.get_item(item_id)
	return {
		"unit_id": "",
		"item_id": item_id,
		"name": str(item.get("name", item_id)),
		"star": 0,
		"price": int(item.get("price", 2)),
		"sold": false,
		"frozen": false,
	}


func _receive_item(item_id: String) -> void:
	## 优先装到没有饰品的棋子；否则作为纯饰品占备战席。
	if item_id == "":
		return
	for slot in Board.SLOT_COUNT:
		var piece: Variant = _field[slot]
		if piece == null:
			continue
		var d: Dictionary = piece
		if str(d.get("item_id", "")) == "":
			d["item_id"] = item_id
			_field[slot] = d
			return
	for i in _bench.size():
		var b: Dictionary = _bench[i]
		if str(b.get("unit_id", "")) == "":
			continue
		if str(b.get("item_id", "")) == "":
			b["item_id"] = item_id
			_bench[i] = b
			return
	if _bench.size() < BENCH_SLOT_COUNT:
		_bench.append(
			{
				"unit_id": "",
				"star": 0,
				"uid": _next_piece_uid,
				"item_id": item_id,
				"bandage": false,
				"mood_fed": false,
				"mood_yawned": false
			}
		)
		_next_piece_uid += 1


func _apply_accepted_event_to_shop() -> void:
	## 接受事件后立刻改本回合商店状态；跨场效果写入 _pending_battle_flags。
	match _accepted_effect:
		"nap_yawn_guaranteed_late":
			_pending_battle_flags["nap_yawn_guaranteed_late"] = true
		"glutton_discount_1":
			_glutton_shop_discount = -1
		"open_wet_all":
			_pending_battle_flags["open_wet_all"] = true
		"box_discount_1":
			_playdead_shop_discount = -1
			_shop_item_offers_forced.append("old_box")
			## 立刻插入旧纸箱到当前货架
			var inserted := false
			for i in _shop.size():
				var o: Dictionary = _shop[i]
				if bool(o.get("frozen", false)) or bool(o.get("sold", false)):
					continue
				if str(o.get("item_id", "")) != "":
					continue
				_shop[i] = _make_item_offer("old_box")
				inserted = true
				break
			if not inserted and _shop.size() < SHOP_SLOT_COUNT:
				_shop.append(_make_item_offer("old_box"))
			_shop_item_offers_forced.clear()
		"both_stretch_nap_heal":
			_pending_battle_flags["both_stretch"] = true
			_pending_battle_flags["nap_heal"] = true
		_:
			pass


func _debug_mark_mood_yawned(slot: int) -> bool:
	if slot < 0 or slot >= Board.SLOT_COUNT:
		return false
	if _field[slot] == null:
		return false
	var d: Dictionary = (_field[slot] as Dictionary).duplicate(true)
	d["mood_yawned"] = true
	_field[slot] = d
	return true


func _current_field_adjacent_pairs() -> Array:
	var field_uids: Array = []
	for slot in Board.SLOT_COUNT:
		field_uids.append(0)
	for slot2 in Board.SLOT_COUNT:
		var piece: Variant = _field[slot2]
		if piece == null:
			continue
		field_uids[slot2] = int((piece as Dictionary).get("uid", 0))
	var adj_map := {
		Board.Slot.FRONT_LEFT:
		[Board.Slot.FRONT_RIGHT, Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE],
		Board.Slot.FRONT_RIGHT:
		[Board.Slot.FRONT_LEFT, Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE],
		Board.Slot.BACK_LEFT: [Board.Slot.FRONT_LEFT, Board.Slot.BACK_MIDDLE],
		Board.Slot.BACK_MIDDLE:
		[
			Board.Slot.BACK_LEFT,
			Board.Slot.BACK_RIGHT,
			Board.Slot.FRONT_LEFT,
			Board.Slot.FRONT_RIGHT
		],
		Board.Slot.BACK_RIGHT: [Board.Slot.FRONT_RIGHT, Board.Slot.BACK_MIDDLE],
	}
	var seen_pair: Dictionary = {}
	var current_pairs: Array = []
	for slot3 in Board.SLOT_COUNT:
		var a := int(field_uids[slot3])
		if a <= 0:
			continue
		for other in adj_map.get(slot3, []):
			var b := int(field_uids[int(other)])
			if b <= 0:
				continue
			var key := "%d-%d" % [mini(a, b), maxi(a, b)]
			if seen_pair.has(key):
				continue
			seen_pair[key] = true
			current_pairs.append({"a": mini(a, b), "b": maxi(a, b)})
	return current_pairs
