class_name CollectionCards
extends RefCounted

## 图鉴页「饰品 / 羁绊 / 手记」分段卡片构建块（从 view/collection_screen.gd 原样迁出，
## 行为 / 文案 / 节点名 / 尺寸 / 配色 / 信号接线逐字不变）。
## 全 static：host 为 view/collection_screen.gd 的实例，动态读 host._catalog / host._meta / host._items；
## 本文件不反向引用宿主类（避免 class_name 双向引用）。


static func make_journal_card(host, entry: Dictionary) -> Control:
	## 局外解锁「手记」卡：已解锁 = 立绘 + 标题 + 「已解锁」+ 彩蛋正文；
	## 未解锁 = 不透明纸底卡 + 标题（弱化色）+ 「未解锁 · 还差 N 次通关」（进度派生自 meta）。
	var meta: Dictionary = host._meta
	var entry_id := str(entry.get("id", ""))
	var unlocked := UnlockTable.is_unlocked(entry, meta)
	var card := PanelContainer.new()
	card.name = "JournalCard_%s" % entry_id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	if unlocked:
		card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))
	else:
		card.add_theme_stylebox_override(
			"panel",
			UiArt.soft_panel_style(Color(UiArt.COL_PAPER_MID, 0.97), UiThemeConfig.radius("lg"), 16)
		)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	card.add_child(row)

	var unit_id := str(entry.get("unit_id", ""))
	if unlocked and unit_id != "":
		var sprite := TextureRect.new()
		sprite.name = "JournalSprite_%s" % entry_id
		sprite.custom_minimum_size = Vector2(84, 84)
		sprite.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex := UnitSprites.load_idle_texture(unit_id)
		sprite.texture_filter = UnitArtFlat.filter_for(tex)
		if tex != null:
			sprite.texture = tex
		row.add_child(sprite)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	row.add_child(col)

	var title_l := Label.new()
	title_l.name = "JournalTitle_%s" % entry_id
	title_l.text = I18n.content_text("meta", entry_id, "title", str(entry.get("title", entry_id)))
	title_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	title_l.add_theme_color_override(
		"font_color", UiArt.COL_INK if unlocked else Color(UiArt.COL_INK, 0.55)
	)
	col.add_child(title_l)

	var status_l := Label.new()
	status_l.name = "JournalStatus_%s" % entry_id
	status_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	if unlocked:
		status_l.text = I18n.t("collection.unlocked")
		status_l.add_theme_color_override("font_color", UiArt.COL_TEAL_DK)
	else:
		status_l.text = I18n.t(
			"collection.locked", {"progress": UnlockTable.progress_text(entry, meta)}
		)
		status_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.9))
	col.add_child(status_l)

	if unlocked:
		var body_l := body_label("JournalBody_%s" % entry_id)
		body_l.text = I18n.content_text("meta", entry_id, "body", str(entry.get("body", "")))
		body_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.92))
		col.add_child(body_l)
	return card


static func make_item_card(host, item_id: String, unseen: bool = false) -> Control:
	var items: ItemCatalog = host._items
	var def: Dictionary = items.get_item(item_id)
	var card := PanelContainer.new()
	card.name = "ItemCard_%s" % item_id
	card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	card.add_child(row)

	var icon := TextureRect.new()
	icon.name = "ItemIcon_%s" % item_id
	icon.custom_minimum_size = Vector2(72, 72)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := ItemArt.texture_for(item_id)
	if tex != null:
		icon.texture = tex
	row.add_child(icon)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	row.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	col.add_child(head)

	var name_l := Label.new()
	name_l.name = "ItemName_%s" % item_id
	name_l.text = I18n.content_text("items", item_id, "name", str(def.get("name", item_id)))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	head.add_child(name_l)

	var kind_label := (
		I18n.t("item.kind_trinket")
		if str(def.get("kind", "")) == "trinket"
		else I18n.t("item.kind_snack")
	)
	var meta_l := Label.new()
	meta_l.name = "ItemMeta_%s" % item_id
	meta_l.text = I18n.t(
		"collection.meta_price", {"kind": kind_label, "price": int(def.get("price", 0))}
	)
	meta_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	meta_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	head.add_child(meta_l)

	if unseen:
		head.add_child(
			CodexUnitsParts.make_unseen_chip(I18n.t("collection.unseen"), "ItemUnseen_%s" % item_id)
		)

	var benefit_l := body_label("ItemBenefit_%s" % item_id)
	benefit_l.text = I18n.content_text("items", item_id, "benefit", str(def.get("benefit", "")))
	col.add_child(benefit_l)

	var cost_text := I18n.content_text("items", item_id, "cost", str(def.get("cost", "")))
	if cost_text != "":
		var cost_l := body_label("ItemCost_%s" % item_id)
		cost_l.text = I18n.t("collection.cost", {"cost": cost_text})
		cost_l.add_theme_color_override("font_color", UiArt.COL_PINK)
		col.add_child(cost_l)
	return card


static func populate_list(host, cards: VBoxContainer, opts: Dictionary = {}) -> void:
	## 非棋子分段卡片列表（饰品 / 羁绊 / 手记）：按 host._unit_search（CodexSearch query）过滤；
	## 搜索生效且无命中 -> `CodexSearchEmpty` 纸卡空态（与棋子分段 CodexEmpty 同款无描边）。
	## 全 static：host 动态读写 _items / _catalog / _current_tab / _unit_search（不反向引用宿主类）。
	## opts 可带 seen_items / is_item_seen（饰品收集目标：未遇见卡右上角标 ItemUnseen_<id>）。
	var query := str(host._unit_search)
	match str(host._current_tab):
		"items":
			var item_ids: Array = CodexSearch.filter_item_ids(
				host._items.all_ids(), host._items, query
			)
			if item_ids.is_empty() and CodexSearch.is_active(host):
				cards.add_child(search_empty_card())
				return
			var seen: Array = opts.get("seen_items", [])
			var is_seen: Variant = opts.get("is_item_seen", null)
			for item_id in item_ids:
				var sid := str(item_id)
				var met := bool(is_seen.call(sid)) if is_seen is Callable else seen.has(sid)
				cards.add_child(make_item_card(host, sid, not met))
		"habits":
			var habit_ids: Array = CodexSearch.filter_habit_ids(
				host._catalog.habit_ids(), host._catalog, query
			)
			if habit_ids.is_empty() and CodexSearch.is_active(host):
				cards.add_child(search_empty_card())
				return
			for habit_id in habit_ids:
				cards.add_child(make_habit_card(host, str(habit_id)))
		"journal":
			var entries: Array = CodexSearch.filter_journal_entries(UnlockTable.entries(), query)
			if entries.is_empty() and CodexSearch.is_active(host):
				cards.add_child(search_empty_card())
				return
			if entries.is_empty():
				var empty_l := body_label("JournalEmpty")
				empty_l.text = I18n.t("collection.journal_empty")
				cards.add_child(empty_l)
			for entry in entries:
				cards.add_child(make_journal_card(host, entry))


static func search_empty_card() -> Control:
	## 非棋子分段搜索无命中空态：与棋子分段 CodexEmpty 同款纸卡（无描边）+ 标题 + 提示。
	var card := PanelContainer.new()
	card.name = "CodexSearchEmpty"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiArt.paper_style(18, 0.98))

	var margin := MarginContainer.new()
	margin.name = "CodexSearchEmptyMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 24)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	card.add_child(margin)

	var col := VBoxContainer.new()
	col.name = "CodexSearchEmptyCol"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var title := Label.new()
	title.name = "CodexSearchEmptyTitle"
	title.text = I18n.t("collection.search_empty_generic")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_font_override("font", HomeTabBar.bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(title)

	var hint := Label.new()
	hint.name = "CodexSearchEmptyHint"
	hint.text = I18n.t("collection.search_empty_hint")
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	col.add_child(hint)
	return card


static func body_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	return label


static func habit_carrier_ids(catalog: UnitCatalog, habit_id: String) -> Array:
	## 池内（pool_24）携带该羁绊的棋子 id：按池顺序、只读 data/units/<id>.json 的 habits；
	## 池外备用名单不计入（图鉴只展示 24 只池内棋子）。空 / 未知 habit → []。
	var out: Array = []
	if habit_id == "" or catalog == null:
		return out
	for raw in CodexCollection.pool_ids():
		var uid := str(raw)
		if not catalog.has_unit(uid):
			continue
		var def: Dictionary = catalog.get_unit(uid)
		var habits: Variant = def.get("habits", [])
		if typeof(habits) == TYPE_ARRAY and (habits as Array).has(habit_id):
			out.append(uid)
	return out


static func habit_carrier_names(catalog: UnitCatalog, habit_id: String) -> Array:
	## 携带者显示名（当前语言走 I18n.content_text("units", id, "name")，与图鉴棋子卡同源）。
	var names: Array = []
	if catalog == null:
		return names
	for raw in habit_carrier_ids(catalog, habit_id):
		var uid := str(raw)
		var def: Dictionary = catalog.get_unit(uid)
		names.append(I18n.content_text("units", uid, "name", str(def.get("name", uid))))
	return names


static func make_habit_card(host, habit_id: String) -> Control:
	var catalog: UnitCatalog = host._catalog
	var def: Dictionary = catalog.get_habit(habit_id)
	var card := PanelContainer.new()
	card.name = "HabitCard_%s" % habit_id
	card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	card.add_child(col)

	var name_l := Label.new()
	name_l.name = "HabitName_%s" % habit_id
	name_l.text = I18n.content_text("habits", habit_id, "name", str(def.get("name", habit_id)))
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(name_l)

	var desc_l := body_label("HabitDesc_%s" % habit_id)
	desc_l.text = I18n.content_text("habits", habit_id, "blurb", str(def.get("blurb", "")))
	desc_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.92))
	col.add_child(desc_l)

	## 携带棋子名单（codex-habit-carriers）：只读展示池内携带者，未知 habit / 无携带者不建节点。
	var carrier_names := habit_carrier_names(catalog, habit_id)
	if not carrier_names.is_empty():
		var carriers_l := body_label("HabitCarriers_%s" % habit_id)
		carriers_l.text = I18n.t(
			"collection.habit_carriers", {"names": " · ".join(PackedStringArray(carrier_names))}
		)
		carriers_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
		col.add_child(carriers_l)

	var tiers: Array = def.get("tiers", [])
	for i in tiers.size():
		if typeof(tiers[i]) != TYPE_DICTIONARY:
			continue
		var tier: Dictionary = tiers[i]
		var tier_l := body_label("HabitTier_%s_%d" % [habit_id, i])
		var tier_count := int(tier.get("count", 0))
		var tier_suffix := str(tier_count) if tier_count > 0 else str(i)
		var tier_name := I18n.content_text(
			"habits", habit_id, "tier%s_name" % tier_suffix, str(tier.get("name", ""))
		)
		var tier_desc := I18n.content_text(
			"habits", habit_id, "tier%s_desc" % tier_suffix, str(tier.get("desc", ""))
		)
		tier_l.text = (
			I18n
			. t(
				"collection.habit_tier",
				{
					"count": tier_count,
					"name": tier_name,
					"desc": tier_desc,
				}
			)
		)
		tier_l.add_theme_color_override("font_color", UiArt.COL_TEAL_DK)
		col.add_child(tier_l)
	return card
