class_name CodexFilter
extends RefCounted

## 图鉴「棋子」分段稀有度筛选（设计稿 docs/design/ui-redesign/home-codex-redesign.md §3「筛选真接」）。
## 点 Header 的 BtnCodexFilter 弹出/收起 `CodexFilterPanel`（4 枚胶囊：全部 / 常见 / 少见 / 稀有；
## 稀有度文案复用 enum.rarity.*，全部走 collection.filter_all）。选中后棋子分段的轮播 / 圆点 /
## 图鉴墙 / 网格只显示该稀有度棋子（pool_24 真实 rarity 12/8/4），未选 = 全部 24；未知值回落全部。
## 全 static：host 为 CollectionScreen 实例，动态读写 host._content / host._current_tab /
## host._unit_filter / host._filter_panel 并调 host._rebuild_list；不反向引用 CollectionScreen。
## 只读表现层：不改 sim 规则、不写存档。

const RARITIES := ["common", "uncommon", "rare"]
const PANEL_NAME := "CodexFilterPanel"
const PANEL_POS := Vector2(132, 246)
const PANEL_SIZE := Vector2(560, 92)
const CHIP_HEIGHT := 52.0
const CHIP_FONT_SIZE := 20
const CHIP_RADIUS := 26
const ALL_KEY := "all"


static func is_active(host) -> bool:
	return RARITIES.has(str(host._unit_filter))


static func is_panel_open(host) -> bool:
	var panel: Variant = host._filter_panel
	return panel != null and is_instance_valid(panel)


static func close_panel(host) -> void:
	var panel: Variant = host._filter_panel
	if panel != null and is_instance_valid(panel):
		## 先离树再 queue_free：立刻不可 find_child，也避免在胶囊 pressed 信号里释放其父节点。
		var parent: Node = panel.get_parent()
		if parent != null:
			parent.remove_child(panel)
		panel.queue_free()
	host._filter_panel = null


static func wire_button(host) -> void:
	## Header 筛选圆钮接线（BtnCodexFilter → toggle_panel）；按钮缺失安全跳过。
	var btn := host._content.find_child("BtnCodexFilter", true, false) as Button
	if btn != null:
		btn.pressed.connect(func() -> void: toggle_panel(host))


static func toggle_panel(host) -> void:
	## 仅「棋子」分段可弹筛选面板；其它分段点筛选钮不弹（不改当前 tab）。
	if str(host._current_tab) != "units":
		return
	if is_panel_open(host):
		close_panel(host)
		return
	build_panel(host)


static func build_panel(host) -> void:
	close_panel(host)
	var panel := PanelContainer.new()
	panel.name = PANEL_NAME
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", UiArt.paper_style(18, 0.98))
	host._content.add_child(panel)
	panel.position = PANEL_POS
	panel.size = PANEL_SIZE
	host._filter_panel = panel

	var margin := MarginContainer.new()
	margin.name = "CodexFilterMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 12)
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.name = "CodexFilterRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)

	for raw_key in [ALL_KEY] + RARITIES:
		var key := str(raw_key)
		row.add_child(make_chip(host, key))


static func chip_text(key: String) -> String:
	if key == ALL_KEY:
		return I18n.t("collection.filter_all")
	return SkillInfoCopy.rarity_label(key)


static func chip_selected(host, key: String) -> bool:
	var current := str(host._unit_filter)
	if key == ALL_KEY:
		return not RARITIES.has(current)
	return current == key


static func make_chip(host, key: String) -> Button:
	var btn := Button.new()
	btn.name = "FilterChip_%s" % key
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = chip_text(key)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, CHIP_HEIGHT)
	btn.add_theme_font_size_override("font_size", CHIP_FONT_SIZE)
	var selected := chip_selected(host, key)
	btn.set_meta("chip_selected", selected)
	var ink := UiArt.COL_INK if selected else Color(UiArt.COL_INK, 0.72)
	for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(color_key, ink)
	btn.add_theme_font_override(
		"font", HomeTabBar.bold_font() if selected else HomeTabBar.regular_font()
	)
	var normal := chip_style(selected)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", chip_style(true) if not selected else normal)
	btn.add_theme_stylebox_override("pressed", chip_style(true))
	btn.add_theme_stylebox_override("focus", transparent_style())
	btn.pressed.connect(func() -> void: _on_chip_pressed(host, key))
	return btn


static func chip_style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_PAPER_HI if selected else Color(UiArt.COL_PAPER_MID, 0.55)
	sb.set_corner_radius_all(CHIP_RADIUS)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	if selected:
		sb.shadow_color = Color(UiArt.COL_SHADOW, 0.14)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
	return sb


static func transparent_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(CHIP_RADIUS)
	sb.set_border_width_all(0)
	return sb


static func _on_chip_pressed(host, key: String) -> void:
	set_filter(host, "" if key == ALL_KEY else key)


static func set_filter(host, rarity: String) -> void:
	## 选中稀有度（"" 或未知值 = 全部）；同值只收起面板不重建。
	var value := str(rarity)
	if not RARITIES.has(value):
		value = ""
	close_panel(host)
	if value == str(host._unit_filter):
		return
	host._unit_filter = value
	refresh_button(host)
	host._rebuild_list()


static func filtered_ids(catalog: UnitCatalog, rarity: String) -> Array[String]:
	var all_ids: Array[String] = []
	for raw_id in RosterCatalog.pool_ids("pool_24"):
		all_ids.append(str(raw_id))
	var filter := str(rarity)
	if not RARITIES.has(filter):
		return all_ids
	var out: Array[String] = []
	for unit_id in all_ids:
		var def: Dictionary = catalog.get_unit(unit_id) if catalog != null else {}
		if str(def.get("rarity", "common")) == filter:
			out.append(unit_id)
	if out.is_empty():
		return all_ids
	return out


static func refresh_button(host) -> void:
	## 筛选生效：Header 筛选圆钮 meta filter_active=true + 橙色图标；未生效恢复深木色。
	var btn := host._content.find_child("BtnCodexFilter", true, false) as Button
	if btn == null:
		return
	var active := is_active(host)
	btn.set_meta("filter_active", active)
	btn.icon = UiIcons.texture("filter", UiArt.COL_ACCENT if active else UiArt.COL_WOOD_DK)
