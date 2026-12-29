class_name CollectionChrome
extends RefCounted

## 图鉴页静态外壳构建块（Header / 分段标签 / 滚动内容 / 底部 HomeTabBar / 旧返回键），
## 从 view/collection_screen.gd 原样迁出，行为 / 文案 / 节点名 / 尺寸 / 配色 / 信号接线逐字不变。
## 全 static：host 为 view/collection_screen.gd 的实例，动态读写 host._content / host._scroll /
## host._list / host._tab_buttons 并调 host.select_tab / host._on_back_hook；不反向引用宿主类。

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


static func flat(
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


static func transparent_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


static func build_header(host) -> void:
	var content: Control = host._content
	var header := Control.new()
	header.name = "CollectionHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.position = HEADER_POS
	header.size = HEADER_SIZE
	content.add_child(header)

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
	var total := CodexCollection.total()
	var collected := CodexCollection.collected_count(host._meta)
	var star3 := CodexCollection.star3_count(host._meta)
	if CodexCollection.is_full(host._meta):
		subtitle.text = I18n.t("collection.subtitle_full", {"total": total, "star3": star3})
	else:
		subtitle.text = I18n.t(
			"collection.subtitle", {"total": total, "collected": collected, "star3": star3}
		)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	subtitle.position = Vector2(0, 68)
	subtitle.size = Vector2(500, 30)
	header.add_child(subtitle)

	build_header_round_button(
		header, "BtnCodexSearch", "search", "collection.search_tooltip", 536.0
	)
	build_header_round_button(
		header, "BtnCodexFilter", "filter", "collection.filter_tooltip", 600.0
	)


static func build_header_round_button(
	header: Control, node_name: String, icon_name: String, tooltip_key: String, x: float
) -> void:
	var btn := Button.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = I18n.t(tooltip_key)
	var radius := int(HEADER_BUTTON_SIZE / 2.0)
	btn.add_theme_stylebox_override(
		"normal", flat(UiArt.COL_PAPER_HI, radius, Color(UiArt.COL_SHADOW, 0.12), 12, Vector2(0, 4))
	)
	btn.add_theme_stylebox_override("hover", flat(UiArt.COL_PAPER_HI, radius))
	btn.add_theme_stylebox_override("pressed", flat(UiArt.COL_PAPER, 0.95, Color(0, 0, 0, 0), 0))
	btn.add_theme_stylebox_override("focus", transparent_style(radius))
	btn.icon = UiIcons.texture(icon_name, UiArt.COL_WOOD_DK)
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 30)
	btn.position = Vector2(x, 16)
	btn.size = Vector2(HEADER_BUTTON_SIZE, HEADER_BUTTON_SIZE)
	header.add_child(btn)


static func build_tabs(host) -> void:
	var content: Control = host._content
	var tabs_bg := Panel.new()
	tabs_bg.name = "CollectionTabs"
	tabs_bg.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_PAPER_MID, 0.6), 38, 0)
	)
	tabs_bg.position = TABS_POS
	tabs_bg.size = TABS_SIZE
	content.add_child(tabs_bg)

	var slot_w := (TABS_SIZE.x - 8.0) / float(TABS.size())
	for i in TABS.size():
		var tab_id := str(TABS[i])
		var btn := Button.new()
		btn.name = str(TAB_BUTTON_NAMES[tab_id])
		btn.focus_mode = Control.FOCUS_NONE
		btn.position = Vector2(4.0 + slot_w * float(i), 4.0)
		btn.size = Vector2(slot_w, TABS_SIZE.y - 8.0)
		btn.add_theme_font_size_override("font_size", 24)
		btn.pressed.connect(func() -> void: host.select_tab(tab_id))
		tabs_bg.add_child(btn)
		host._tab_buttons[tab_id] = btn


static func build_scroll(host) -> void:
	var content: Control = host._content
	var scroll := ScrollContainer.new()
	scroll.name = "CollectionScroll"
	scroll.position = Vector2(0, SCROLL_TOP)
	scroll.size = Vector2(720, SCROLL_HEIGHT)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiArt.style_scroll(scroll)
	content.add_child(scroll)
	host._scroll = scroll

	var list := VBoxContainer.new()
	list.name = "CollectionList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)
	host._list = list


static func build_tab_bar(host) -> void:
	var content: Control = host._content
	var tab_bar := HomeTabBar.new()
	tab_bar.build(
		content,
		{
			"on_home": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_MAIN),
			"on_collection": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION),
			"on_profile": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_PROFILE),
			"on_stall": func() -> void: GameRouter.switch_tab(GameRouter.ROUTE_STALL),
		},
		"collection"
	)


static func build_legacy_back(host) -> void:
	## 旧契约「返回」按钮：视觉入口由底部 HomeTabBar 首页 tab 承担（设计稿无独立返回键），
	## 这里保留隐藏节点与文案供既有测试 / 无障碍定位；点击行为仍走 on_back。
	var content: Control = host._content
	var back := Button.new()
	back.name = "BtnCollectionBack"
	back.text = I18n.t("collection.back")
	back.visible = false
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func() -> void: host._on_back_hook())
	back.position = Vector2(0, 0)
	back.size = Vector2(1, 1)
	content.add_child(back)
