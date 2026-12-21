class_name CollectionScreen
extends RefCounted

## 图鉴页组件（collection 路由页复用）：四标签「棋子 / 饰品 / 羁绊 / 手记」全数据驱动。
## 棋子：24 池内棋子（立绘 / 名字 / 稀有度 · 价格 / 羁绊 / 赛后一句 / 1★·2★·3★ 技能文案）；
## 饰品：data/items/*.json 全量（图标 / 名字 / 类型 · 价格 / benefit / cost）；
## 羁绊：data/habits/*.json 全量（名字 / blurb / 两档效果）；
## 手记：data/meta/unlocks.json 局外解锁彩蛋（解锁判定读 hooks.meta 派生；未解锁显示进度提示）。
## 只读数据 + 传入 hooks（on_back / meta），不读写存档；滚动条隐藏（无灰色条）。

const TABS := ["units", "items", "habits", "journal"]
const TAB_BUTTON_NAMES := {
	"units": "BtnTab_units",
	"items": "BtnTab_items",
	"habits": "BtnTab_habits",
	"journal": "BtnTab_journal",
}

var _root: Control
var _canvas: LogicalCanvas
var _content: Control
var _scroll: ScrollContainer
var _list: VBoxContainer
var _tab_buttons: Dictionary = {}
var _current_tab: String = "units"
var _hooks: Dictionary = {}
var _meta: Dictionary = {}
var _catalog: UnitCatalog
var _items: ItemCatalog


func build(parent: Control, hooks: Dictionary = {}) -> Control:
	_hooks = hooks
	_current_tab = "units"
	var raw_meta: Variant = hooks.get("meta", {})
	_meta = raw_meta if typeof(raw_meta) == TYPE_DICTIONARY else {}
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_items = ItemCatalog.new()
	_items.load_all()

	_root = Control.new()
	_root.name = "CollectionScreen"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	parent.add_child(_root)

	_root.add_child(UiArt.make_background())

	## 与选关 / 带队人页同一套安全区：逻辑画布 720×1560 整体缩进刘海 / 底部横条安全区内。
	_canvas = LogicalCanvas.new()
	_canvas.name = "CollectionCanvas"
	_root.add_child(_canvas)
	_canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := _root.get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_insets):
		vp.size_changed.connect(_apply_safe_insets)

	_content = Control.new()
	_content.name = "CollectionContent"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_content)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", UiThemeConfig.spacing("xl"))
	margin.add_theme_constant_override("margin_right", UiThemeConfig.spacing("xl"))
	margin.add_theme_constant_override("margin_top", UiThemeConfig.spacing("xl"))
	margin.add_theme_constant_override("margin_bottom", UiThemeConfig.spacing("xl"))
	_content.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	margin.add_child(col)

	var title_card := PanelContainer.new()
	title_card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))
	col.add_child(title_card)
	var title := Label.new()
	title.name = "CollectionTitle"
	title.text = I18n.t("collection.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title_card.add_child(title)

	var tabs := HBoxContainer.new()
	tabs.name = "CollectionTabs"
	tabs.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	col.add_child(tabs)
	for tab_id in TABS:
		var btn := Button.new()
		btn.name = str(TAB_BUTTON_NAMES[tab_id])
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 46)
		btn.pressed.connect(select_tab.bind(str(tab_id)))
		tabs.add_child(btn)
		_tab_buttons[str(tab_id)] = btn

	_scroll = ScrollContainer.new()
	_scroll.name = "CollectionScroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiArt.style_scroll(_scroll)
	col.add_child(_scroll)

	_list = VBoxContainer.new()
	_list.name = "CollectionList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	_scroll.add_child(_list)

	var bottom := HBoxContainer.new()
	bottom.name = "CollectionBottom"
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bottom)
	var back := Button.new()
	back.name = "BtnCollectionBack"
	back.text = I18n.t("collection.back")
	back.custom_minimum_size = Vector2(140, 48)
	UiArt.set_button_icon(back, "back")
	UiArt.style_button(back, "paper")
	back.pressed.connect(
		func() -> void:
			if _hooks.has("on_back"):
				_hooks["on_back"].call()
	)
	bottom.add_child(back)

	_refresh_tabs()
	_rebuild_list()
	return _root


func current_tab() -> String:
	return _current_tab


func select_tab(tab: String) -> void:
	if not TABS.has(tab):
		return
	if tab == _current_tab and not _list.get_children().is_empty():
		return
	_current_tab = tab
	_scroll.scroll_vertical = 0
	_refresh_tabs()
	_rebuild_list()


func apply_safe_insets(insets: Dictionary) -> void:
	if _canvas == null:
		return
	_canvas.set_safe_insets(insets)


func _apply_safe_insets() -> void:
	apply_safe_insets(DisplayLayout.current_insets())


func _refresh_tabs() -> void:
	for tab_id in TABS:
		var btn: Button = _tab_buttons.get(tab_id, null)
		if btn == null:
			continue
		var active := str(tab_id) == _current_tab
		btn.text = _tab_text(str(tab_id))
		btn.set_meta("tab_active", active)
		UiArt.style_button(btn, "primary" if active else "paper")


static func tab_label(tab: String) -> String:
	## 标签文案走 i18n 表（collection.tab_units|items|habits|journal）。
	var key := "collection.tab_%s" % tab
	return I18n.t(key) if I18n.has(key) else tab


func _tab_text(tab: String) -> String:
	## 手记标签显示「已解锁/总数」；其余标签显示条目数（沿用旧文案格式）。
	if tab == "journal":
		return (
			I18n
			. t(
				"collection.tab_journal_count",
				{
					"label": tab_label(tab),
					"unlocked": UnlockTable.unlocked_count(_meta),
					"total": UnlockTable.entries().size(),
				}
			)
		)
	return I18n.t("collection.tab_count", {"label": tab_label(tab), "count": _tab_count(tab)})


func _tab_count(tab: String) -> int:
	match tab:
		"units":
			return RosterCatalog.pool_ids("pool_24").size()
		"items":
			return _items.all_ids().size()
		"habits":
			return _catalog.habit_ids().size()
		"journal":
			return UnlockTable.entries().size()
	return 0


func _rebuild_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	match _current_tab:
		"units":
			for raw_id in RosterCatalog.pool_ids("pool_24"):
				_list.add_child(_make_unit_card(str(raw_id)))
		"items":
			for item_id in _items.all_ids():
				_list.add_child(_make_item_card(str(item_id)))
		"habits":
			for habit_id in _catalog.habit_ids():
				_list.add_child(_make_habit_card(str(habit_id)))
		"journal":
			var entries := UnlockTable.entries()
			if entries.is_empty():
				var empty_l := _body_label("JournalEmpty")
				empty_l.text = I18n.t("collection.journal_empty")
				_list.add_child(empty_l)
			for entry in entries:
				_list.add_child(_make_journal_card(entry))


func _make_journal_card(entry: Dictionary) -> Control:
	## 局外解锁「手记」卡：已解锁 = 立绘 + 标题 + 「已解锁」+ 彩蛋正文；
	## 未解锁 = 不透明纸底卡 + 标题（弱化色）+ 「未解锁 · 还差 N 次通关」（进度派生自 meta）。
	var entry_id := str(entry.get("id", ""))
	var unlocked := UnlockTable.is_unlocked(entry, _meta)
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
			"collection.locked", {"progress": UnlockTable.progress_text(entry, _meta)}
		)
		status_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.9))
	col.add_child(status_l)

	if unlocked:
		var body_l := _body_label("JournalBody_%s" % entry_id)
		body_l.text = I18n.content_text("meta", entry_id, "body", str(entry.get("body", "")))
		body_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.92))
		col.add_child(body_l)
	return card


func _make_unit_card(unit_id: String) -> Control:
	var def: Dictionary = _catalog.get_unit(unit_id)
	var card := PanelContainer.new()
	card.name = "UnitCard_%s" % unit_id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", UiArt.wood_frame_style(14, 1.0))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	card.add_child(row)

	var sprite := TextureRect.new()
	sprite.name = "UnitSprite_%s" % unit_id
	sprite.custom_minimum_size = Vector2(92, 92)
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

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	col.add_child(head)

	var name_l := Label.new()
	name_l.name = "UnitName_%s" % unit_id
	name_l.text = I18n.content_text("units", unit_id, "name", str(def.get("name", unit_id)))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	name_l.add_theme_color_override("font_color", UiArt.COL_INK)
	head.add_child(name_l)

	var rarity := str(def.get("rarity", "common"))
	var price := Balance.rarity_price(rarity, 1)
	var meta_l := Label.new()
	meta_l.name = "UnitMeta_%s" % unit_id
	meta_l.text = I18n.t(
		"collection.meta_price", {"kind": SkillInfoCopy.rarity_label(rarity), "price": price}
	)
	meta_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	meta_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	head.add_child(meta_l)

	var habit_names: PackedStringArray = PackedStringArray()
	for hid in def.get("habits", []):
		var habit_id := str(hid)
		var hdef: Dictionary = _catalog.get_habit(habit_id)
		habit_names.append(
			I18n.content_text("habits", habit_id, "name", str(hdef.get("name", habit_id)))
		)
	var habit_l := Label.new()
	habit_l.name = "UnitHabit_%s" % unit_id
	habit_l.text = I18n.t("collection.habit_line", {"names": " · ".join(habit_names)})
	habit_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	habit_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	habit_l.add_theme_color_override("font_color", UiArt.COL_TEAL_DK)
	col.add_child(habit_l)

	var line_text := StoryCopy.roster_line(unit_id)
	if line_text != "":
		var line_l := Label.new()
		line_l.name = "UnitLine_%s" % unit_id
		line_l.text = line_text
		line_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
		line_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.92))
		col.add_child(line_l)

	var model := SkillInfoCopy.build(_catalog, unit_id, 1)
	var skill_name := str(model.get("skill_name", ""))
	var body := str(model.get("skill_body", ""))
	var skill1_text := I18n.t("collection.skill_plain", {"star": 1, "text": body})
	if skill_name != "":
		skill1_text = I18n.t(
			"collection.skill_named", {"star": 1, "name": skill_name, "body": body}
		)
	col.add_child(_skill_label("UnitSkill_%s_1" % unit_id, skill1_text, Color(UiArt.COL_INK, 0.86)))
	var star2 := str(model.get("star2", ""))
	if star2 != "":
		col.add_child(
			_skill_label(
				"UnitSkill_%s_2" % unit_id,
				I18n.t("collection.skill_plain", {"star": 2, "text": star2}),
				Color(UiArt.COL_INK, 0.72)
			)
		)
	var star3 := str(model.get("star3", ""))
	if star3 != "":
		col.add_child(
			_skill_label(
				"UnitSkill_%s_3" % unit_id,
				I18n.t("collection.skill_plain", {"star": 3, "text": star3}),
				UiArt.COL_ACCENT_DK
			)
		)
	return card


func _skill_label(node_name: String, text: String, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", color)
	return label


func _make_item_card(item_id: String) -> Control:
	var def: Dictionary = _items.get_item(item_id)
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

	var benefit_l := _body_label("ItemBenefit_%s" % item_id)
	benefit_l.text = I18n.content_text("items", item_id, "benefit", str(def.get("benefit", "")))
	col.add_child(benefit_l)

	var cost_text := I18n.content_text("items", item_id, "cost", str(def.get("cost", "")))
	if cost_text != "":
		var cost_l := _body_label("ItemCost_%s" % item_id)
		cost_l.text = I18n.t("collection.cost", {"cost": cost_text})
		cost_l.add_theme_color_override("font_color", UiArt.COL_PINK)
		col.add_child(cost_l)
	return card


func _body_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	return label


func _make_habit_card(habit_id: String) -> Control:
	var def: Dictionary = _catalog.get_habit(habit_id)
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

	var desc_l := _body_label("HabitDesc_%s" % habit_id)
	desc_l.text = I18n.content_text("habits", habit_id, "blurb", str(def.get("blurb", "")))
	desc_l.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.92))
	col.add_child(desc_l)

	var tiers: Array = def.get("tiers", [])
	for i in tiers.size():
		if typeof(tiers[i]) != TYPE_DICTIONARY:
			continue
		var tier: Dictionary = tiers[i]
		var tier_l := _body_label("HabitTier_%s_%d" % [habit_id, i])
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
