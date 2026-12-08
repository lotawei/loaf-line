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

## 货架按回合爬升的稀有度权重（common / uncommon / rare）。
## 早期给便宜货滚本金，后期给 rare 留出「找大哥」的引力。
const _SHOP_WEIGHTS := [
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

## round → [{slot, unit_id, star}, ...]；只用精益六只。
const _ENEMY_PLANS := {
	1:
	[
		{"slot": 0, "unit_id": "possum_flop", "star": 1},
		{"slot": 3, "unit_id": "hamster_cheek", "star": 1},
	],
	2:
	[
		{"slot": 0, "unit_id": "snore_cotton", "star": 1},
		{"slot": 1, "unit_id": "possum_flop", "star": 1},
		{"slot": 3, "unit_id": "sparrow_chorus", "star": 1},
		{"slot": 4, "unit_id": "hamster_cheek", "star": 1},
	],
	3:
	[
		{"slot": 0, "unit_id": "otter_towel", "star": 1},
		{"slot": 1, "unit_id": "snore_cotton", "star": 1},
		{"slot": 2, "unit_id": "corgi_wiggle", "star": 1},
		{"slot": 3, "unit_id": "sparrow_chorus", "star": 1},
		{"slot": 4, "unit_id": "hamster_cheek", "star": 1},
	],
	4:
	[
		{"slot": 0, "unit_id": "otter_towel", "star": 1},
		{"slot": 1, "unit_id": "snore_cotton", "star": 1},
		{"slot": 2, "unit_id": "corgi_wiggle", "star": 1},
		{"slot": 3, "unit_id": "sparrow_chorus", "star": 1},
		{"slot": 4, "unit_id": "hamster_cheek", "star": 2},
	],
	5:
	[
		{"slot": 0, "unit_id": "otter_towel", "star": 2},
		{"slot": 1, "unit_id": "snore_cotton", "star": 2},
		{"slot": 2, "unit_id": "possum_flop", "star": 2},
		{"slot": 3, "unit_id": "corgi_wiggle", "star": 2},
		{"slot": 4, "unit_id": "sparrow_chorus", "star": 1},
	],
	6:
	[
		{"slot": 0, "unit_id": "otter_towel", "star": 2},
		{"slot": 1, "unit_id": "possum_flop", "star": 2},
		{"slot": 2, "unit_id": "snore_cotton", "star": 2},
		{"slot": 3, "unit_id": "corgi_wiggle", "star": 2},
		{"slot": 4, "unit_id": "sparrow_chorus", "star": 2},
	],
	7:
	[
		{"slot": 0, "unit_id": "otter_towel", "star": 2},
		{"slot": 1, "unit_id": "snore_cotton", "star": 2},
		{"slot": 2, "unit_id": "possum_flop", "star": 2},
		{"slot": 3, "unit_id": "corgi_wiggle", "star": 2},
		{"slot": 4, "unit_id": "sparrow_chorus", "star": 1},
	],
	8:
	[
		{"slot": 0, "unit_id": "snore_cotton", "star": 2},
		{"slot": 1, "unit_id": "possum_flop", "star": 2},
		{"slot": 2, "unit_id": "otter_towel", "star": 2},
		{"slot": 3, "unit_id": "corgi_wiggle", "star": 2},
		{"slot": 4, "unit_id": "sparrow_chorus", "star": 2},
	],
}

var _catalog: UnitCatalog
var _rng: RandomNumberGenerator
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
var _shop_event: Dictionary = {}
var _accepted_effect: String = ""


static func lean_unit_ids() -> Array:
	return _LEAN_UNIT_IDS.duplicate()


func _init(catalog: UnitCatalog) -> void:
	_catalog = catalog
	_event_catalog = ShopEventCatalog.new()
	_event_catalog.load_all()
	_rng = RandomNumberGenerator.new()
	_field = [null, null, null, null, null]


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
	return true


func skip_shop_event() -> bool:
	if _phase != Phase.SHOP:
		return false
	if _shop_event.is_empty() or str(_shop_event.get("state", "")) != "pending":
		return false
	_shop_event["state"] = "skipped"
	return true


func go_to_lineup() -> bool:
	if _phase != Phase.SHOP:
		return false
	if not shop_event_resolved():
		return false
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
		"bandage_rules_applied": false,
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
	if _phase != Phase.SHOP:
		return false
	if index < 0 or index >= _shop.size():
		return false
	var offer: Dictionary = _shop[index]
	if offer.is_empty() or bool(offer.get("sold", false)):
		return false
	if _bench.size() >= BENCH_SLOT_COUNT and not _has_open_field_slot():
		return false
	var price := int(offer.get("price", 0))
	if _gold < price:
		return false
	_gold -= price
	var piece := _make_piece(str(offer.get("unit_id", "")), int(offer.get("star", 1)))
	offer["sold"] = true
	_shop[index] = offer
	_receive_piece(piece)
	try_merge()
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
	var unit_id := str(piece.get("unit_id", ""))
	if unit_id == "":
		return 0.0
	var def := _catalog.get_unit(unit_id)
	if def.is_empty():
		return 0.0
	var star := int(piece.get("star", 1))
	## 星级倍率与战斗层保持一致（sim/battle 里 2★≈1.8×、3★≈3.2×）
	var mult := 1.8 if star == 2 else (3.2 if star >= 3 else 1.0)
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
	## 备战席出售：退款按本体重数算（1★原价，2★三倍，3★九倍）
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
	_phase = Phase.BATTLE
	_last_battle_won = false
	_had_fainted_allies = false
	_settle_note = ""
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
	_had_fainted_allies = not player_won
	_apply_settle_outcome()


func _apply_settle_outcome() -> void:
	if _last_battle_won:
		_wins += 1
		_settle_note = ""
		if _wins >= WINS_TO_CLEAR:
			_phase = Phase.RUN_CLEAR
			return
	else:
		_hearts = maxi(_hearts - 1, 0)
		_settle_note = BANDAGE_COPY if _had_fainted_allies else ""
		if _hearts <= 0:
			_phase = Phase.RUN_OVER
			return
	_phase = Phase.SETTLE


func _settle_from_battle() -> void:
	if _battle == null:
		return
	_last_battle_won = _battle.winner() == &"player"
	_had_fainted_allies = _any_player_fainted_or_missing()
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
	if _accepted_effect != "open_wet_all":
		return
	for side in [Battle.Side.PLAYER, Battle.Side.ENEMY]:
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = _battle.get_combatant(side, slot)
			if unit == null or not unit.is_alive():
				continue
			unit.apply_status("wet", 2)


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
	_shop.clear()
	## 刷新货架不另开事件；仅在尚无事件时 roll 一次。
	if _shop_event.is_empty():
		_roll_shop_event()
	var band: Array = _SHOP_WEIGHTS[clampi(_round_index, 0, _SHOP_WEIGHTS.size() - 1)]
	var buckets := _unit_ids_by_rarity()
	## 同一货架最多 2 张同名：6 只的小池子里有放回抽 5 张很容易「5 张一模一样」像 bug，
	## 但严格不重复又会掐死攒 3★ 的唯一路径（一排最多 1 张，升星只会更慢）。
	var taken: Dictionary = {}
	for _i in SHOP_SLOT_COUNT:
		var rarity := _roll_rarity(band)
		var pool: Array = buckets.get(rarity, buckets.get("common", []))
		if pool.is_empty():
			pool = _LEAN_UNIT_IDS
		var fresh: Array = []
		for unit_id in pool:
			if int(taken.get(unit_id, 0)) < SHOP_MAX_COPIES:
				fresh.append(unit_id)
		if fresh.is_empty():
			## 该稀有度池都抽满了：先看全池还有没有名额，整池都满才退回重复
			for unit_id in _LEAN_UNIT_IDS:
				if int(taken.get(unit_id, 0)) < SHOP_MAX_COPIES:
					fresh.append(unit_id)
		if fresh.is_empty():
			fresh = pool
		var unit_id := str(fresh[_rng.randi_range(0, fresh.size() - 1)])
		taken[unit_id] = int(taken.get(unit_id, 0)) + 1
		var def := _catalog.get_unit(unit_id)
		var real_rarity := str(def.get("rarity", "common"))
		(
			_shop
			. append(
				{
					"unit_id": unit_id,
					"name": str(def.get("name", unit_id)),
					"star": 1,
					"price": RunEconomy.price_for_rarity(real_rarity),
					"sold": false,
				}
			)
		)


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
	return {"unit_id": unit_id, "star": clampi(star, 1, MAX_STAR)}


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
		for i in range(take_bench.size() - 1, -1, -1):
			_bench.remove_at(int(take_bench[i]))
		for slot in take_field:
			_field[int(slot)] = null
		var merged := _make_piece(unit_id, star + 1)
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
	battle.place(side, slot, unit_id, scaled_hp)
	var unit := battle.get_combatant(side, slot)
	if unit != null:
		unit.atk = maxi(1, int(round(float(int(def.get("atk", 1))) * mult)))
		unit.max_hp = scaled_hp
		unit.hp = scaled_hp


func _place_enemy_lineup(battle: Battle) -> void:
	for entry in _enemy_plan_for_round():
		var slot := int(entry["slot"])
		var unit_id := str(entry["unit_id"])
		var star := int(entry.get("star", 1))
		_place_starred(battle, Battle.Side.ENEMY, slot, _make_piece(unit_id, star))


func _enemy_plan_for_round() -> Array:
	return _ENEMY_PLANS.get(clampi(_round_index, 1, 8), _ENEMY_PLANS[8])
