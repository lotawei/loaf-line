class_name CollectionScreen
extends RefCounted

## 图鉴页组件（collection 路由页复用；设计稿 docs/design/ui-redesign/home-codex-redesign.md §3）：
## Header（图鉴 56 + 副标真实计数 + 搜索/筛选占位圆钮）+ 分段标签四页（棋子 / 饰品 / 羁绊 / 手记）
## + 滚动内容 + 底部 HomeTabBar（图鉴 active）。
## 棋子页：CodexUnitsView（2.5D 轮播 + 详情卡 + 图鉴墙 + 完整 24 只网格）；饰品：data/items/*.json 全量；
## 羁绊：data/habits/*.json 全量；手记：data/meta/unlocks.json 局外解锁彩蛋（判定读 hooks.meta 派生）。
## 只读数据 + 传入 hooks（on_back / meta），不读写存档；滚动条隐藏（无灰色条）。
## 「技能详情 ›」接已有 SkillInfoPanel（readonly）；文案全部走 i18n key。

const TABS := ["units", "items", "habits", "journal"]
const TAB_BUTTON_NAMES := {
	"units": "BtnTab_units",
	"items": "BtnTab_items",
	"habits": "BtnTab_habits",
	"journal": "BtnTab_journal",
}
const HEADER_POS := Vector2(28, 44)
const HEADER_SIZE := Vector2(664, 96)
const HEADER_BUTTON_SIZE := 64.0
const TABS_POS := Vector2(28, 158)
const TABS_SIZE := Vector2(664, 76)
const SCROLL_TOP := 246.0
const SCROLL_HEIGHT := 1132.0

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
var _units_view: CodexUnitsView
var _skill_panel: SkillInfoPanel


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

	_build_header()
	_build_tabs()
	_build_scroll()
	_build_tab_bar()
	_build_legacy_back()

	_skill_panel = SkillInfoPanel.new()
	_skill_panel.name = "CodexSkillInfo"
	_content.add_child(_skill_panel)

	_refresh_tabs()
	_rebuild_list()
	## 切页入场：上浮 12px + 淡入 0.24s（参数读 motion.json → page_transition）。
	UiMotionAnimator.attach_rise(_content)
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


static func _flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	if shadow_size > 0 and shadow_color.a > 0.001:
		sb.shadow_color = shadow_color
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_offset
	return sb


static func _transparent_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


func _build_header() -> void:
	var header := Control.new()
	header.name = "CollectionHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.position = HEADER_POS
	header.size = HEADER_SIZE
	_content.add_child(header)

	var title := Label.new()
	title.name = "CollectionTitle"
	title.text = I18n.t("collection.title")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_font_override("font", HomeTabBar.bold_font())
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title.position = Vector2(0, 0)
	title.size = Vector2(440, 74)
	header.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "CollectionSubtitle"
	var total := RosterCatalog.pool_ids("pool_24").size()
	subtitle.text = I18n.t("collection.subtitle", {"total": total, "collected": total})
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	subtitle.position = Vector2(0, 68)
	subtitle.size = Vector2(500, 30)
	header.add_child(subtitle)

	_build_header_round_button(
		header, "BtnCodexSearch", "search", "collection.search_tooltip", 536.0
	)
	_build_header_round_button(
		header, "BtnCodexFilter", "filter", "collection.filter_tooltip", 600.0
	)


func _build_header_round_button(
	header: Control, node_name: String, icon_name: String, tooltip_key: String, x: float
) -> void:
	var btn := Button.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = I18n.t(tooltip_key)
	var radius := int(HEADER_BUTTON_SIZE / 2.0)
	btn.add_theme_stylebox_override(
		"normal",
		_flat(UiArt.COL_PAPER_HI, radius, Color(UiArt.COL_SHADOW, 0.12), 12, Vector2(0, 4))
	)
	btn.add_theme_stylebox_override("hover", _flat(UiArt.COL_PAPER_HI, radius))
	btn.add_theme_stylebox_override("pressed", _flat(UiArt.COL_PAPER, 0.95, Color(0, 0, 0, 0), 0))
	btn.add_theme_stylebox_override("focus", _transparent_style(radius))
	btn.icon = UiIcons.texture(icon_name, UiArt.COL_WOOD_DK)
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 30)
	btn.position = Vector2(x, 16)
	btn.size = Vector2(HEADER_BUTTON_SIZE, HEADER_BUTTON_SIZE)
	header.add_child(btn)


func _build_tabs() -> void:
	var tabs_bg := Panel.new()
	tabs_bg.name = "CollectionTabs"
	tabs_bg.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_PAPER_MID, 0.6), 38, 0)
	)
	tabs_bg.position = TABS_POS
	tabs_bg.size = TABS_SIZE
	_content.add_child(tabs_bg)

	var slot_w := (TABS_SIZE.x - 8.0) / float(TABS.size())
	for i in TABS.size():
		var tab_id := str(TABS[i])
		var btn := Button.new()
		btn.name = str(TAB_BUTTON_NAMES[tab_id])
		btn.focus_mode = Control.FOCUS_NONE
		btn.position = Vector2(4.0 + slot_w * float(i), 4.0)
		btn.size = Vector2(slot_w, TABS_SIZE.y - 8.0)
		btn.add_theme_font_size_override("font_size", 24)
		btn.pressed.connect(func() -> void: select_tab(tab_id))
		tabs_bg.add_child(btn)
		_tab_buttons[tab_id] = btn


func _build_scroll() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "CollectionScroll"
	_scroll.position = Vector2(0, SCROLL_TOP)
	_scroll.size = Vector2(720, SCROLL_HEIGHT)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiArt.style_scroll(_scroll)
	_content.add_child(_scroll)

	_list = VBoxContainer.new()
	_list.name = "CollectionList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	_scroll.add_child(_list)


func _build_tab_bar() -> void:
	var tab_bar := HomeTabBar.new()
	tab_bar.build(
		_content,
		{
			"on_home": func() -> void: _on_back_hook(),
			"on_collection": func() -> void: pass,
			"on_profile": func() -> void: GameRouter.to_scene(GameRouter.ROUTE_PROFILE),
			"on_stall": func() -> void: GameRouter.to_scene(GameRouter.ROUTE_STALL),
		},
		"collection"
	)


func _build_legacy_back() -> void:
	## 旧契约「返回」按钮：视觉入口由底部 HomeTabBar 首页 tab 承担（设计稿无独立返回键），
	## 这里保留隐藏节点与文案供既有测试 / 无障碍定位；点击行为仍走 on_back。
	var back := Button.new()
	back.name = "BtnCollectionBack"
	back.text = I18n.t("collection.back")
	back.visible = false
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func() -> void: _on_back_hook())
	back.position = Vector2(0, 0)
	back.size = Vector2(1, 1)
	_content.add_child(back)


func _on_back_hook() -> void:
	if _hooks.has("on_back"):
		_hooks["on_back"].call()


func _show_all_units() -> void:
	if _units_view != null:
		_scroll.scroll_vertical = _units_view.grid_scroll_target()


func _open_skill_detail(unit_id: String) -> void:
	if _skill_panel == null or _skill_panel.get_card() == null:
		return
	var model := SkillInfoCopy.build(_catalog, unit_id, 1, {})
	if model.is_empty():
		return
	_skill_panel.show_model(model, "readonly", UnitSprites.load_idle_texture(unit_id))


func _refresh_tabs() -> void:
	for tab_id in TABS:
		var btn: Button = _tab_buttons.get(tab_id, null)
		if btn == null:
			continue
		var active := str(tab_id) == _current_tab
		btn.text = _tab_text(str(tab_id))
		btn.set_meta("tab_active", active)
		var color := UiArt.COL_INK if active else UiArt.COL_WOOD_DK
		for color_key in [
			"font_color", "font_hover_color", "font_pressed_color", "font_focus_color"
		]:
			btn.add_theme_color_override(color_key, color)
		btn.add_theme_font_override(
			"font", HomeTabBar.bold_font() if active else HomeTabBar.regular_font()
		)
		if active:
			var active_style := _flat(
				UiArt.COL_PAPER_HI, 34, Color(UiArt.COL_SHADOW, 0.12), 10, Vector2(0, 3)
			)
			btn.add_theme_stylebox_override("normal", active_style)
			btn.add_theme_stylebox_override("hover", active_style)
			btn.add_theme_stylebox_override("pressed", _flat(UiArt.COL_PAPER_HI, 34))
		else:
			btn.add_theme_stylebox_override("normal", _transparent_style(34))
			btn.add_theme_stylebox_override("hover", _flat(Color(UiArt.COL_PAPER_HI, 0.35), 34))
			btn.add_theme_stylebox_override("pressed", _transparent_style(34))
		btn.add_theme_stylebox_override("focus", _transparent_style(34))


static func tab_label(tab: String) -> String:
	## 标签文案走 i18n 表（collection.tab_units|items|habits|journal）。
	var key := "collection.tab_%s" % tab
	return I18n.t(key) if I18n.has(key) else tab


func _tab_text(tab: String) -> String:
	## 手记标签显示「已解锁/总数」；其余标签显示「条目/总数」（设计稿 fraction 格式）。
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
	return (
		I18n
		. t(
			"collection.tab_fraction",
			{
				"label": tab_label(tab),
				"n": _tab_count(tab),
				"total": _tab_total(tab),
			}
		)
	)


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


func _tab_total(tab: String) -> int:
	return _tab_count(tab)


func _rebuild_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_units_view = null
	if _current_tab == "units":
		_units_view = CodexUnitsView.new()
		_units_view.build(
			_list,
			_catalog,
			{
				"on_skill_detail": func(unit_id: String) -> void: _open_skill_detail(unit_id),
				"on_show_all": func() -> void: _show_all_units(),
			}
		)
		return
	var margin := MarginContainer.new()
	margin.name = "CollectionCardsMargin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 28)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 32)
	_list.add_child(margin)
	var cards := VBoxContainer.new()
	cards.name = "CollectionCards"
	cards.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	margin.add_child(cards)
	match _current_tab:
		"items":
			for item_id in _items.all_ids():
				cards.add_child(_make_item_card(str(item_id)))
		"habits":
			for habit_id in _catalog.habit_ids():
				cards.add_child(_make_habit_card(str(habit_id)))
		"journal":
			var entries := UnlockTable.entries()
			if entries.is_empty():
				var empty_l := _body_label("JournalEmpty")
				empty_l.text = I18n.t("collection.journal_empty")
				cards.add_child(empty_l)
			for entry in entries:
				cards.add_child(_make_journal_card(entry))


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
