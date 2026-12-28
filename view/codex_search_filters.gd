class_name CodexSearchFilters
extends RefCounted

## 图鉴「饰品 / 羁绊 / 手记」三个分段的搜索过滤纯函数（队列 `codex-search-all-tabs`）。
## 子串匹配大小写不敏感：条目 id + 原始中文 + 当前语言 I18n.content_text 名字/效果/代价/说明/tier 文案；
## 空 query 原样返回（列表全量）；无命中返回空数组（由 CollectionCards.search_empty_card 落空态）。
## 全 static 纯函数：入参只有 id 列表 / catalog / 字典数组 / 字符串，不碰节点树、不读写存档、不反向引用 CodexSearch。


static func normalize(query: Variant) -> String:
	return str(query).strip_edges().to_lower()


static func entry_matches(entry_id: String, texts: Array, query: String) -> bool:
	## id 或任一文本子串命中即中；空 query 恒真。
	var q := normalize(query)
	if q == "":
		return true
	if entry_id.to_lower().contains(q):
		return true
	for raw in texts:
		if typeof(raw) == TYPE_STRING and str(raw).to_lower().contains(q):
			return true
	return false


static func _item_texts(items: ItemCatalog, item_id: String) -> Array:
	## 饰品：原始名 + 当前语言名字 / 效果 / 代价。
	var def: Dictionary = items.get_item(item_id) if items != null else {}
	var raw_name := str(def.get("name", ""))
	var raw_benefit := str(def.get("benefit", ""))
	var raw_cost := str(def.get("cost", ""))
	return [
		raw_name,
		I18n.content_text("items", item_id, "name", raw_name),
		raw_benefit,
		I18n.content_text("items", item_id, "benefit", raw_benefit),
		raw_cost,
		I18n.content_text("items", item_id, "cost", raw_cost),
	]


static func filter_item_ids(ids: Array, items: ItemCatalog, query: String) -> Array[String]:
	var out: Array[String] = []
	var q := normalize(query)
	for raw_id in ids:
		var item_id := str(raw_id)
		if q == "" or entry_matches(item_id, _item_texts(items, item_id), q):
			out.append(item_id)
	return out


static func _tier_texts(habit_id: String, def: Dictionary) -> Array:
	## 羁绊每档：原始名 / 说明 + 当前语言 tier<count>_name|desc（与图鉴羁绊卡取文案同源）。
	var out: Array = []
	var tiers: Variant = def.get("tiers", [])
	if typeof(tiers) != TYPE_ARRAY:
		return out
	var tier_list: Array = tiers
	for i in tier_list.size():
		var tier: Variant = tier_list[i]
		if typeof(tier) != TYPE_DICTIONARY:
			continue
		var tier_def: Dictionary = tier
		var count := int(tier_def.get("count", 0))
		var suffix := str(count) if count > 0 else str(i)
		var raw_name := str(tier_def.get("name", ""))
		var raw_desc := str(tier_def.get("desc", ""))
		out.append(raw_name)
		out.append(I18n.content_text("habits", habit_id, "tier%s_name" % suffix, raw_name))
		out.append(raw_desc)
		out.append(I18n.content_text("habits", habit_id, "tier%s_desc" % suffix, raw_desc))
	return out


static func _habit_texts(catalog: UnitCatalog, habit_id: String) -> Array:
	## 羁绊：原始 / 当前语言名字 + blurb + 各档名与说明。
	var def: Dictionary = catalog.get_habit(habit_id) if catalog != null else {}
	var raw_name := str(def.get("name", ""))
	var raw_blurb := str(def.get("blurb", ""))
	var out: Array = [
		raw_name,
		I18n.content_text("habits", habit_id, "name", raw_name),
		raw_blurb,
		I18n.content_text("habits", habit_id, "blurb", raw_blurb),
	]
	out.append_array(_tier_texts(habit_id, def))
	return out


static func filter_habit_ids(ids: Array, catalog: UnitCatalog, query: String) -> Array[String]:
	var out: Array[String] = []
	var q := normalize(query)
	for raw_id in ids:
		var habit_id := str(raw_id)
		if q == "" or entry_matches(habit_id, _habit_texts(catalog, habit_id), q):
			out.append(habit_id)
	return out


static func _journal_texts(entry: Dictionary) -> Array:
	## 手记：原始 / 当前语言标题 + 正文（与 CollectionCards.make_journal_card 同源）。
	var entry_id := str(entry.get("id", ""))
	var raw_title := str(entry.get("title", ""))
	var raw_body := str(entry.get("body", ""))
	return [
		raw_title,
		I18n.content_text("meta", entry_id, "title", raw_title),
		raw_body,
		I18n.content_text("meta", entry_id, "body", raw_body),
	]


static func filter_journal_entries(entries: Array, query: String) -> Array:
	var out: Array = []
	var q := normalize(query)
	for raw in entries:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw
		var entry_id := str(entry.get("id", ""))
		if q == "" or entry_matches(entry_id, _journal_texts(entry), q):
			out.append(entry)
	return out
