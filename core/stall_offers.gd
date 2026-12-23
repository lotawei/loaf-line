class_name StallOffers
extends RefCounted

## 摊位商品与拥有/佩戴逻辑（core 层纯函数，不依赖 sim / platform / view）：
## 数据表 data/stall/offers.json 定义纯外观称号商品（kind=title）；
## 状态存在 meta 字典里（stall_owned / stall_equipped，见 platform/game_save.gd），
## buy 扣 meta.coins 并写 owned（不自动佩戴），equip 须已拥有；
## 表坏 / 坏条目 / 重复 id 一律跳过（不崩、摊位可降级显示空态），validate() 给出错误清单。

const TABLE_PATH := "res://data/stall/offers.json"
const SCHEMA_VERSION := 1
const CONTENT_KIND := "stall"
const META_OWNED := "stall_owned"
const META_EQUIPPED := "stall_equipped"
const TEXT_FIELDS := ["name", "desc"]


## 归一化后的表：{schema_version, offers: [...]}（只留合法条目，按 order 再按 id 排序）。
static func table() -> Dictionary:
	var doc := GameAssets.json(TABLE_PATH)
	return {"schema_version": SCHEMA_VERSION, "offers": _valid_offers(doc)}


## 全部合法商品（按 order 升序）。
static func offers() -> Array:
	var out: Array = table().get("offers", [])
	return out


## 按 id 找商品；不存在 → {}。
static func find(offer_id: String) -> Dictionary:
	if offer_id == "":
		return {}
	for raw in offers():
		var offer: Dictionary = raw
		if str(offer.get("id", "")) == offer_id:
			return offer
	return {}


## 表校验：返回错误说明列表，空数组 = 合法。
static func validate(doc: Dictionary) -> Array:
	var errors: Array = []
	if _int_value(doc.get("schema_version", null)) != SCHEMA_VERSION:
		errors.append("schema_version 须为 %d" % SCHEMA_VERSION)
	var raw_offers: Variant = doc.get("offers", null)
	if typeof(raw_offers) != TYPE_ARRAY:
		errors.append("offers 须是数组")
		return errors
	var seen: Dictionary = {}
	for pos in (raw_offers as Array).size():
		var raw: Variant = (raw_offers as Array)[pos]
		var err := _entry_error(raw)
		if err != "":
			errors.append("offers[%d]: %s" % [pos, err])
			continue
		var offer_id := str((raw as Dictionary).get("id", ""))
		if seen.has(offer_id):
			errors.append("offers[%d]: 重复 id %s" % [pos, offer_id])
			continue
		seen[offer_id] = true
	return errors


## 商品字段的显示文本（数据内容覆写，当前语言；缺译回退表内原文）。
static func text_of(offer: Dictionary, field: String, args: Dictionary = {}) -> String:
	var offer_id := str(offer.get("id", ""))
	if offer_id == "" or not TEXT_FIELDS.has(field):
		return ""
	return I18n.content_text(CONTENT_KIND, offer_id, field, str(offer.get(field, "")), args)


static func text(offer_id: String, field: String, args: Dictionary = {}) -> String:
	return text_of(find(offer_id), field, args)


## 已拥有列表归一化：只留非空字符串、去重、排序；缺字段/垃圾值 → []。
static func normalize_owned(value: Variant) -> Array:
	var out: Array = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for raw in value as Array:
		if typeof(raw) != TYPE_STRING:
			continue
		var offer_id := str(raw).strip_edges()
		if offer_id != "" and not out.has(offer_id):
			out.append(offer_id)
	out.sort()
	return out


## 佩戴 id 归一化：须在 owned 里且商品仍存在，否则回落空串（未佩戴）。
static func normalize_equipped(owned: Array, value: Variant) -> String:
	if typeof(value) != TYPE_STRING:
		return ""
	var offer_id := str(value).strip_edges()
	if offer_id == "" or not owned.has(offer_id) or find(offer_id).is_empty():
		return ""
	return offer_id


static func is_owned(meta: Dictionary, offer_id: String) -> bool:
	return normalize_owned(meta.get(META_OWNED, [])).has(offer_id)


## 可购买：商品存在、未拥有、余额够。
static func can_afford(meta: Dictionary, offer_id: String) -> bool:
	var offer := find(offer_id)
	if offer.is_empty() or is_owned(meta, offer_id):
		return false
	return maxi(_as_int(meta.get("coins", 0), 0), 0) >= int(offer.get("price", 0))


## 还差多少金币（余额够 / 已拥有 / 无此商品 → 0）。
static func gap(meta: Dictionary, offer_id: String) -> int:
	var offer := find(offer_id)
	if offer.is_empty():
		return 0
	return maxi(int(offer.get("price", 0)) - maxi(_as_int(meta.get("coins", 0), 0), 0), 0)


## 购买：存在 / 未拥有 / 余额足 → 扣 coins 写 owned（不自动佩戴）返 true；否则不改 meta 返 false。
static func buy(meta: Dictionary, offer_id: String) -> bool:
	if not can_afford(meta, offer_id):
		return false
	var offer := find(offer_id)
	meta["coins"] = maxi(maxi(_as_int(meta.get("coins", 0), 0), 0) - int(offer.get("price", 0)), 0)
	var owned := normalize_owned(meta.get(META_OWNED, []))
	owned.append(offer_id)
	meta[META_OWNED] = normalize_owned(owned)
	return true


## 佩戴：须已拥有（商品仍存在）；已佩戴同一件幂等 true。
static func equip(meta: Dictionary, offer_id: String) -> bool:
	if find(offer_id).is_empty() or not is_owned(meta, offer_id):
		return false
	meta[META_EQUIPPED] = offer_id
	return true


static func unequip(meta: Dictionary) -> bool:
	meta[META_EQUIPPED] = ""
	return true


static func equipped_id(meta: Dictionary) -> String:
	return normalize_equipped(
		normalize_owned(meta.get(META_OWNED, [])), meta.get(META_EQUIPPED, "")
	)


## 当前佩戴称号的显示名（当前语言内容覆写）；未佩戴 / 商品已被删 → ""。
static func equipped_title(meta: Dictionary, args: Dictionary = {}) -> String:
	var offer_id := equipped_id(meta)
	if offer_id == "":
		return ""
	return text(offer_id, "name", args)


static func _valid_offers(doc: Dictionary) -> Array:
	if _int_value(doc.get("schema_version", null)) != SCHEMA_VERSION:
		return []
	var raw_offers: Variant = doc.get("offers", [])
	if typeof(raw_offers) != TYPE_ARRAY:
		return []
	var out: Array = []
	var seen: Dictionary = {}
	for raw in raw_offers as Array:
		if _entry_error(raw) != "":
			continue
		var entry: Dictionary = raw
		var offer_id := str(entry.get("id", ""))
		if seen.has(offer_id):
			continue
		seen[offer_id] = true
		(
			out
			. append(
				{
					"id": offer_id,
					"kind": str(entry.get("kind", "")),
					"price": _int_value(entry.get("price", 0)),
					"order": _int_value(entry.get("order", 0)),
					"name": str(entry.get("name", "")),
					"desc": str(entry.get("desc", "")),
				}
			)
		)
	out.sort_custom(_compare_offers)
	return out


static func _compare_offers(a: Dictionary, b: Dictionary) -> bool:
	var oa := int(a.get("order", 0))
	var ob := int(b.get("order", 0))
	if oa != ob:
		return oa < ob
	return str(a.get("id", "")) < str(b.get("id", ""))


static func _entry_error(raw: Variant) -> String:
	if typeof(raw) != TYPE_DICTIONARY:
		return "条目须是对象"
	var entry: Dictionary = raw
	for field in ["id", "kind", "name", "desc"]:
		var value: Variant = entry.get(field, null)
		if typeof(value) != TYPE_STRING or str(value).strip_edges() == "":
			return "%s 缺失或为空" % str(field)
	for field in ["price", "order"]:
		if _int_value(entry.get(field, null)) < 0:
			return "%s 须是非负整数" % str(field)
	return ""


static func _int_value(value: Variant) -> int:
	## 整数值（JSON 数字解析为 float，接受 3.0；非整数 / 非数值 / 负数 → -1）。
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return -1
	var f := float(value)
	if f != float(int(f)):
		return -1
	var n := int(f)
	return n if n >= 0 else -1


static func _as_int(value: Variant, fallback: int) -> int:
	var n := _int_value(value)
	return n if n >= 0 else fallback
