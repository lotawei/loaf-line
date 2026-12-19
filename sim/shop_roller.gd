class_name ShopRoller
extends RefCounted

## 货架抽取核心（从 RunLoop._roll_shop 抽出）：冻结格保留、按回合权重 roll 稀有度、
## 同稀有度桶内抽、同货架同名上限、强制饰品/必刷零食 hook、15% 随机饰品、带队人 hook，
## 以及 RollModifier 管线（before_roll -> override_slot -> after_roll）。
## 默认空 modifiers 时主 rng 调用顺序/次数与原实现逐字节等价。
##
## ctx 约定（Dictionary）：
##   shop: Array（就地清空并填充；冻结/未售货品保留）、carried_frozen: Array、
##   forced_items: Array[String]、force_snack: bool、rng: RandomNumberGenerator（主 rng）、
##   catalog: UnitCatalog、item_catalog: ItemCatalog、make_item_offer: Callable、
##   round_index: int、pool_ids: Array、band: Array（可被 modifier 修改）、
##   slot_count: int（可选，默认 RunEconomy.shop_slot_count()）、
##   modifiers: Array[RollModifier]、master_seed: int、event_hook / leader_hook: Callable（可选）。
## 输出：返回新货架 Array（与 ctx.shop 同一引用），ctx.reports 收集忽略/降级说明。

const SHOP_MAX_COPIES := 2
const ITEM_ROLL_PERCENT := 15
const SNACK_ITEM_ID := "dried_fish"
const RARITY_KEYS := ["common", "uncommon", "rare"]

## 本次 roll 的忽略/降级/失败说明（测试与上层展示用）。
var reports: Array = []


func roll(ctx: Dictionary) -> Array:
	reports = []
	ctx["reports"] = reports
	ctx["placed_overrides"] = []
	ctx["rate_up"] = {}
	var shop: Array = ctx.get("shop", [])
	var kept: Array = []
	for offer in shop:
		if (
			typeof(offer) == TYPE_DICTIONARY
			and bool(offer.get("frozen", false))
			and not bool(offer.get("sold", false))
		):
			kept.append((offer as Dictionary).duplicate(true))
	var carried: Array = ctx.get("carried_frozen", [])
	for offer2 in carried:
		if typeof(offer2) == TYPE_DICTIONARY:
			kept.append((offer2 as Dictionary).duplicate(true))
	carried.clear()
	shop.clear()
	var event_hook: Callable = ctx.get("event_hook", Callable())
	if event_hook.is_valid():
		event_hook.call()
	var rng: RandomNumberGenerator = ctx["rng"]
	var catalog: UnitCatalog = ctx["catalog"]
	var item_catalog: ItemCatalog = ctx["item_catalog"]
	var pool_ids: Array = ctx.get("pool_ids", [])
	var slot_count := int(ctx.get("slot_count", RunEconomy.shop_slot_count()))
	var band_raw: Variant = ctx.get("band", [])
	var band: Array = band_raw.duplicate() if typeof(band_raw) == TYPE_ARRAY else []
	var buckets := unit_ids_by_rarity(catalog, pool_ids)
	var taken: Dictionary = {}
	for k in kept:
		var uid := str(k.get("unit_id", ""))
		if uid != "":
			taken[uid] = int(taken.get(uid, 0)) + 1
		shop.append(k)
	## 强制饰品（纸箱到货等）：刷新后仍在，不因冻结格/满架被挤掉，也不重复追加。
	for forced in ctx.get("forced_items", []):
		place_forced_item_offer(shop, str(forced), _make_item_offer.bind(ctx, item_catalog))
	## 小情绪：若无零食则必刷 1 件小鱼干（货架满则替换未冻结格）
	if bool(ctx.get("force_snack", false)):
		_ensure_snack(shop, ctx, item_catalog, slot_count)
	ctx["band"] = band
	ctx["buckets"] = buckets
	ctx["taken"] = taken
	ctx["slot_count"] = slot_count
	var modifiers := _valid_modifiers(ctx, catalog, pool_ids)
	ctx["modifiers"] = modifiers
	for raw_mod in modifiers:
		(raw_mod as RollModifier).before_roll(ctx)
	band = ctx["band"]
	var rate_table: Dictionary = ctx.get("rate_up", {})
	while shop.size() < slot_count:
		var slot_index := shop.size()
		var rarity := roll_rarity(rng, band)
		var pool: Array = buckets.get(rarity, buckets.get("common", []))
		if pool.is_empty():
			pool = pool_ids
		var fresh: Array = []
		for unit_id in pool:
			if int(taken.get(unit_id, 0)) < SHOP_MAX_COPIES:
				fresh.append(unit_id)
		if fresh.is_empty():
			for unit_id2 in pool_ids:
				if int(taken.get(unit_id2, 0)) < SHOP_MAX_COPIES:
					fresh.append(unit_id2)
		if fresh.is_empty():
			fresh = pool
		var override_offer := _slot_override(modifiers, ctx, slot_index, taken, pool_ids, catalog)
		if not override_offer.is_empty():
			## 覆盖槽仍照常消费一次主 rng 抽签位，避免后续 rng 序列位移。
			rng.randi_range(0, fresh.size() - 1)
			var ouid := str(override_offer.get("unit_id", ""))
			taken[ouid] = int(taken.get(ouid, 0)) + 1
			shop.append(override_offer)
			continue
		var pick := ""
		if _has_rate_up(fresh, rate_table):
			rng.randi_range(0, fresh.size() - 1)
			pick = _weighted_pick(fresh, rate_table, ctx, slot_index)
		else:
			pick = str(fresh[rng.randi_range(0, fresh.size() - 1)])
		taken[pick] = int(taken.get(pick, 0)) + 1
		shop.append(unit_offer(pick, catalog))
	## 普通货架偶尔可出一件零食/饰品（约 15%）；旧纸箱仍只走事件。
	if rng.randi_range(1, 100) <= ITEM_ROLL_PERCENT:
		var item_pool: Array[String] = item_catalog.shopable_ids()
		if not item_pool.is_empty():
			var pick_item := str(item_pool[rng.randi_range(0, item_pool.size() - 1)])
			for i in shop.size():
				var o2: Dictionary = shop[i]
				if bool(o2.get("frozen", false)):
					continue
				if bool(o2.get("roll_forced", false)):
					continue
				if str(o2.get("item_id", "")) != "":
					continue
				shop[i] = _make_item_offer(pick_item, ctx, item_catalog)
				break
	## 带队人阶段商店效果（暖垫店长按阶段保底零食/小饰品）
	var leader_hook: Callable = ctx.get("leader_hook", Callable())
	if leader_hook.is_valid():
		leader_hook.call(shop)
	for raw_mod in modifiers:
		(raw_mod as RollModifier).after_roll(ctx, shop)
	return shop


static func roll_rarity(rng: RandomNumberGenerator, band: Array) -> String:
	var total := 0
	for w in band:
		total += int(w)
	var pick := rng.randi_range(1, maxi(total, 1))
	var acc := 0
	for i in band.size():
		acc += int(band[i])
		if pick <= acc:
			if i < RARITY_KEYS.size():
				return str(RARITY_KEYS[i])
			return "common"
	return "common"


static func unit_ids_by_rarity(catalog: UnitCatalog, pool_ids: Array) -> Dictionary:
	var out: Dictionary = {"common": [], "uncommon": [], "rare": []}
	for unit_id in pool_ids:
		var def := catalog.get_unit(str(unit_id))
		var rarity := str(def.get("rarity", "common"))
		if not out.has(rarity):
			out[rarity] = []
		out[rarity].append(str(unit_id))
	return out


static func unit_offer(unit_id: String, catalog: UnitCatalog) -> Dictionary:
	var def := catalog.get_unit(unit_id)
	var real_rarity := str(def.get("rarity", "common"))
	return {
		"unit_id": unit_id,
		"item_id": "",
		"name": str(def.get("name", unit_id)),
		"star": 1,
		"price": RunEconomy.price_for_rarity(real_rarity),
		"sold": false,
		"frozen": false,
	}


static func place_forced_item_offer(
	shop: Array, item_id: String, make_item_offer: Callable
) -> void:
	## 优先占空槽 / 已售槽；绝不覆盖在售棋子或饰品；没空槽就追加（允许临时 6 格，不丢商品）。
	for existing in shop:
		if (
			typeof(existing) == TYPE_DICTIONARY
			and str(existing.get("item_id", "")) == item_id
			and not bool(existing.get("sold", false))
		):
			return
	for i in shop.size():
		var o: Variant = shop[i]
		if typeof(o) != TYPE_DICTIONARY:
			shop[i] = make_item_offer.call(item_id)
			return
		var d: Dictionary = o
		var empty := str(d.get("unit_id", "")) == "" and str(d.get("item_id", "")) == ""
		if bool(d.get("sold", false)) or empty:
			shop[i] = make_item_offer.call(item_id)
			return
	shop.append(make_item_offer.call(item_id))


static func derive_seed(master_seed: int, tag: String) -> int:
	## 独立命名 RNG 流的纯函数种子派生（32-bit FNV-1a，跨平台/跨版本确定）。
	## 后续可并入 core-foundations 的 RngStreams；本分支自包含。
	var h := 2166136261
	for i in tag.length():
		h = ((h ^ (tag.unicode_at(i) & 0xFF)) * 16777619) & 0xFFFFFFFF
	h = ((h ^ (master_seed & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
	h = ((h ^ ((master_seed >> 32) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
	return h & 0x7FFFFFFF


static func derive_rng(master_seed: int, tag: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = derive_seed(master_seed, tag)
	return rng


func _valid_modifiers(ctx: Dictionary, catalog: UnitCatalog, pool_ids: Array) -> Array:
	var out: Array = []
	var raw: Variant = ctx.get("modifiers", [])
	if typeof(raw) != TYPE_ARRAY:
		reports.append("modifiers 不是数组，已忽略")
		return out
	for item in raw as Array:
		if not (item is RollModifier):
			reports.append("忽略非 RollModifier: %s" % str(item))
			continue
		var mod: RollModifier = item
		var error := mod.validate(pool_ids, catalog)
		if error != "":
			reports.append("%s: 数据非法，已忽略（%s）" % [mod.id(), error])
			continue
		out.append(mod)
	return out


func _slot_override(
	modifiers: Array,
	ctx: Dictionary,
	slot_index: int,
	taken: Dictionary,
	pool_ids: Array,
	catalog: UnitCatalog
) -> Dictionary:
	for raw_mod in modifiers:
		var mod: RollModifier = raw_mod
		var candidate: Dictionary = mod.override_slot(ctx, slot_index)
		if candidate.is_empty():
			continue
		var uid := str(candidate.get("unit_id", ""))
		if uid == "" or uid not in pool_ids:
			reports.append("%s: 忽略不在池内的覆盖棋子 %s" % [mod.id(), uid])
			continue
		if int(taken.get(uid, 0)) >= SHOP_MAX_COPIES:
			reports.append("%s: %s 已达同货架上限 %d，跳过覆盖" % [mod.id(), uid, SHOP_MAX_COPIES])
			continue
		ctx["placed_overrides"].append(mod.get_instance_id())
		var offer := unit_offer(uid, catalog)
		offer["roll_forced"] = true
		return offer
	return {}


func _has_rate_up(fresh: Array, rate_table: Dictionary) -> bool:
	for unit_id in fresh:
		if rate_table.has(unit_id) and float(rate_table[unit_id]) != 1.0:
			return true
	return false


func _weighted_pick(
	fresh: Array, rate_table: Dictionary, ctx: Dictionary, slot_index: int
) -> String:
	var total := 0.0
	var weights: Array = []
	for unit_id in fresh:
		var w := 1.0
		if rate_table.has(unit_id):
			w = float(rate_table[unit_id])
		weights.append(w)
		total += w
	if total <= 0.0:
		return str(fresh[0])
	var tag := "shop_rate_up:r%d:s%d" % [int(ctx.get("round_index", 1)), slot_index]
	var pick_rng := derive_rng(int(ctx.get("master_seed", 0)), tag)
	var roll_value := pick_rng.randf() * total
	var acc := 0.0
	for i in fresh.size():
		acc += float(weights[i])
		if roll_value < acc:
			return str(fresh[i])
	return str(fresh[fresh.size() - 1])


func _ensure_snack(
	shop: Array, ctx: Dictionary, item_catalog: ItemCatalog, slot_count: int
) -> void:
	var has_snack := false
	for o in shop:
		if str(o.get("item_id", "")) == SNACK_ITEM_ID:
			has_snack = true
			break
	if has_snack:
		return
	if shop.size() < slot_count:
		shop.append(_make_item_offer(SNACK_ITEM_ID, ctx, item_catalog))
		return
	for i in shop.size():
		var slot_offer: Dictionary = shop[i]
		if bool(slot_offer.get("frozen", false)):
			continue
		if bool(slot_offer.get("sold", false)):
			continue
		shop[i] = _make_item_offer(SNACK_ITEM_ID, ctx, item_catalog)
		return


func _make_item_offer(item_id: String, ctx: Dictionary, item_catalog: ItemCatalog) -> Dictionary:
	var cb: Callable = ctx.get("make_item_offer", Callable())
	if cb.is_valid():
		var out: Variant = cb.call(item_id)
		if typeof(out) == TYPE_DICTIONARY:
			return out as Dictionary
	var item: Dictionary = item_catalog.get_item(item_id)
	return {
		"unit_id": "",
		"item_id": item_id,
		"name": str(item.get("name", item_id)),
		"star": 0,
		"price": int(item.get("price", 2)),
		"sold": false,
		"frozen": false,
	}
