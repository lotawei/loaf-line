class_name SynergyBarParts
extends RefCounted

## 羁绊顶条的 chip / 全览卡构建块与静态样式 helper（从 view/synergy_bar.gd 原样迁出，
## 行为 / 文案 / 样式 / 节点名 / 配色 / 字号逐字不变）。
## 全 static：host 为 SynergyBar 实例，动态读 host._chips_host / host._all_flow / host._all_card /
## host._all_title / host._title_label 并调 host._bar_rect / host._on_chip_pressed / host._on_chip_gui_input /
## host.open_all / host.close_all；本文件不反向引用 SynergyBar（避免 class_name 双向引用）。

const MAX_CHIPS := 4
const CHIP_HEIGHT := 28.0
const CHIP_DOT := 22.0
## 超过 MAX_CHIPS 时右侧「+N」按钮展开的全部羁绊卡：与顶条同宽，落在顶条下方。
const ALL_CARD_WIDTH := 672.0
const DETAIL_WIDTH := 448.0
const BANNER_LABEL_WIDTH := 600.0


static func build_all_card(host) -> void:
	## 顶条下方「全部羁绊」展开卡：纸卡 + 标题行（AllTitle + AllClose）+ HFlow 平铺 chip。
	host._all_card = PanelContainer.new()
	host._all_card.name = "SynergyAllCard"
	host._all_card.visible = false
	host._all_card.mouse_filter = Control.MOUSE_FILTER_STOP
	host._all_card.custom_minimum_size.x = ALL_CARD_WIDTH
	host._all_card.add_theme_stylebox_override("panel", UiArt.paper_style(16, 0.98))
	host.add_child(host._all_card)
	var all_body := VBoxContainer.new()
	all_body.name = "AllBody"
	all_body.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	host._all_card.add_child(all_body)
	var all_head := HBoxContainer.new()
	all_head.name = "AllHead"
	all_head.add_theme_constant_override("separation", 8)
	all_body.add_child(all_head)
	host._all_title = Label.new()
	host._all_title.name = "AllTitle"
	host._all_title.text = I18n.t("synergy.all_title")
	host._all_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._all_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host._all_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	host._all_title.add_theme_color_override("font_color", UiArt.COL_INK)
	all_head.add_child(host._all_title)
	var all_close := Button.new()
	all_close.name = "AllClose"
	all_close.text = I18n.t("synergy.close")
	all_close.focus_mode = Control.FOCUS_NONE
	all_close.custom_minimum_size = Vector2(64, 32)
	UiArt.style_button(all_close, "ghost")
	all_close.pressed.connect(host.close_all)
	all_head.add_child(all_close)
	host._all_flow = HFlowContainer.new()
	host._all_flow.name = "AllChips"
	host._all_flow.add_theme_constant_override("h_separation", 6)
	host._all_flow.add_theme_constant_override("v_separation", 6)
	host._all_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all_body.add_child(host._all_flow)


static func build_banner(host) -> void:
	## 顶条下方的首次凑成横幅：居中纸胶囊（BannerText 自动换行 + 左侧随羁绊换色小圆标）。
	host._banner_wrap = CenterContainer.new()
	host._banner_wrap.name = "SynergyBannerWrap"
	host._banner_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._banner_wrap.visible = false
	host.add_child(host._banner_wrap)
	host._banner_panel = PanelContainer.new()
	host._banner_panel.name = "SynergyBanner"
	host._banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._banner_panel.custom_minimum_size = Vector2(0.0, 36.0)
	host._banner_panel.add_theme_stylebox_override("panel", banner_style())
	host._banner_wrap.add_child(host._banner_panel)
	host._banner_row = HBoxContainer.new()
	host._banner_row.name = "BannerRow"
	host._banner_row.add_theme_constant_override("separation", 8)
	host._banner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._banner_panel.add_child(host._banner_row)
	host._banner_label = Label.new()
	host._banner_label.name = "BannerText"
	host._banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host._banner_label.custom_minimum_size.x = BANNER_LABEL_WIDTH
	host._banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._banner_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	host._banner_label.add_theme_color_override("font_color", UiArt.COL_INK)
	host._banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._banner_row.add_child(host._banner_label)


static func rebuild_bar(host) -> void:
	clear_chips(host)
	var entries: Array = host._analysis.get("entries", [])
	if entries.is_empty():
		var hint := small_label(I18n.t("synergy.hint_empty"), 0.60)
		hint.name = "Hint"
		host._chips_host.add_child(hint)
		return
	var shown := mini(entries.size(), MAX_CHIPS)
	fill_chips(host, entries, shown)
	## 4 条以内永不出现「+N」，展示和以前一致；只有溢出时才可能挤，
	## 这时按顶条实际可用宽度收一档，保证「+N」按钮不被挤出条外。
	while entries.size() > shown and shown > 1:
		if host._chips_host.get_combined_minimum_size().x <= chips_available_width(host) + 0.5:
			break
		shown -= 1
		clear_chips(host)
		fill_chips(host, entries, shown)


static func clear_chips(host) -> void:
	for child in host._chips_host.get_children():
		host._chips_host.remove_child(child)
		child.queue_free()


static func fill_chips(host, entries: Array, shown: int) -> void:
	for i in shown:
		host._chips_host.add_child(make_chip(host, entries[i] as Dictionary))
	if entries.size() <= shown:
		return
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._chips_host.add_child(spacer)
	host._chips_host.add_child(make_more_button(host, entries.size() - shown))


static func chips_available_width(host) -> float:
	## 顶条内可给 chip 行的宽度：条宽 - 面板左右 8 边距 - 标题 - 行内 6 间距。
	var title_w: float = (
		host._title_label.get_combined_minimum_size().x if host._title_label != null else 0.0
	)
	return host._bar_rect().size.x - 16.0 - title_w - 6.0


static func rebuild_all(host, entries: Array) -> void:
	for child in host._all_flow.get_children():
		host._all_flow.remove_child(child)
		child.queue_free()
	if host._all_title != null:
		host._all_title.text = I18n.t("synergy.all_title_count", {"count": entries.size()})
	for entry in entries:
		host._all_flow.add_child(make_chip(host, entry as Dictionary))


static func make_more_button(host, hidden: int) -> Button:
	## 超过 MAX_CHIPS 时右侧「+N」：可点展开全部羁绊，不把多出来的条目直接截掉。
	var btn := Button.new()
	btn.name = "More"
	btn.text = "+%d" % hidden
	btn.tooltip_text = I18n.t("synergy.more_tooltip")
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(0.0, CHIP_HEIGHT)
	btn.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	btn.add_theme_stylebox_override("normal", more_style(false))
	btn.add_theme_stylebox_override("hover", more_style(true))
	btn.add_theme_stylebox_override("pressed", more_style(true))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(key, UiArt.COL_INK)
	btn.pressed.connect(host.open_all)
	return btn


static func make_chip(host, entry: Dictionary) -> PanelContainer:
	var habit_id := str(entry.get("id", ""))
	var state := str(entry.get("state", SynergyModel.STATE_IDLE))
	var active := state == SynergyModel.STATE_ACTIVE
	var chip := PanelContainer.new()
	chip.name = "Chip_%s" % habit_id
	chip.custom_minimum_size = Vector2(0.0, CHIP_HEIGHT)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var base_style := chip_style(active, false)
	chip.add_theme_stylebox_override("panel", base_style)
	chip.set_meta("habit_id", habit_id)
	chip.set_meta("state", state)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	row.add_child(HabitBadge.make_dot(habit_id, CHIP_DOT, not active))
	var name_l := small_label(str(entry.get("name", habit_id)), 1.0)
	name_l.name = "NameLabel"
	if active:
		## 已激活：亮纸字压在实心深木底上
		name_l.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	else:
		name_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.82))
	row.add_child(name_l)
	var state_l := small_label("", 1.0)
	state_l.name = "StateLabel"
	if active:
		## 已激活：亮黄「✓档位」，和深木底一起把「成了」说清楚
		state_l.text = "✓%d" % int(entry.get("active_tier", 0))
		state_l.add_theme_color_override("font_color", UiArt.COL_YELLOW)
	else:
		state_l.text = "%d/%d" % [int(entry.get("count", 0)), int(entry.get("first_need", 2))]
		state_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
	row.add_child(state_l)
	if state == SynergyModel.STATE_NEAR:
		var tag := Label.new()
		tag.name = "NearTag"
		tag.text = I18n.t("synergy.near_tag")
		style_near_tag(tag)
		row.add_child(tag)
	var hit := Button.new()
	hit.name = "Hit"
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(st, empty)
	hit.pressed.connect(host._on_chip_pressed.bind(habit_id))
	hit.mouse_entered.connect(
		func() -> void:
			if is_instance_valid(chip):
				chip.add_theme_stylebox_override("panel", SynergyBarParts.chip_style(active, true))
	)
	hit.mouse_exited.connect(
		func() -> void:
			if is_instance_valid(chip):
				chip.add_theme_stylebox_override("panel", base_style)
	)
	chip.add_child(hit)
	chip.gui_input.connect(host._on_chip_gui_input.bind(habit_id))
	return chip


static func style_near_tag(tag: Label) -> void:
	## 「差1」实心焦糖橙小胶囊 + 深墨字（对比 ≥ 4.5:1），淡底 chip 上也能一眼看到。
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tag.add_theme_color_override("font_color", UiArt.COL_INK)
	tag.add_theme_stylebox_override("normal", near_tag_style())
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func small_label(text: String, ink_alpha: float) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, ink_alpha))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func wrap_label(text: String, token: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = DETAIL_WIDTH - 40.0
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size(token))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func find_logical_canvas(host) -> LogicalCanvas:
	var node: Node = host
	while node != null:
		if node is LogicalCanvas:
			return node as LogicalCanvas
		node = node.get_parent()
	return null


static func bar_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER, 0.90)
	sb.set_corner_radius_all(UiThemeConfig.radius("md"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.shadow_color = Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_small_alpha())
	sb.shadow_size = UiThemeConfig.shadow_small_blur()
	sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y() / 2))
	return sb


static func chip_style(active: bool, hover: bool) -> StyleBoxFlat:
	## 已激活 = 实心深木底（不透明）+ 亮纸字 + 亮黄「✓档位」，一眼看出凑成了；
	## 差 1 = 低饱和半透明纸白淡底，靠实心橙色「差1」小胶囊提醒还差一只。
	## 两种都无描边，靠底色明度 / 饱和度拉开差距（沿用既有圆角 = 胶囊）。
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = UiArt.COL_WOOD_DK.lightened(0.10) if hover else UiArt.COL_WOOD_DK
	else:
		sb.bg_color = Color(UiArt.COL_PAPER_HI, 0.70 if hover else 0.46)
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 7.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	if active:
		sb.shadow_color = Color(UiArt.COL_SHADOW, 0.20)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(0.0, 1.0)
	return sb


static func near_tag_style() -> StyleBoxFlat:
	## 「差1」：实心焦糖橙小胶囊（和主 CTA 同色），深墨字对比 ≥ 4.5:1。
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_ACCENT
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	return sb


static func more_style(hover: bool) -> StyleBoxFlat:
	## 「+N」展开按钮：实心焦糖橙小胶囊（可点），深墨字对比 ≥ 4.5:1。
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_ACCENT_LT if hover else UiArt.COL_ACCENT
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 2.0
	return sb


static func banner_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER_HI, 0.97)
	sb.set_corner_radius_all(UiThemeConfig.radius("xl"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 14.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	sb.shadow_color = Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_alpha())
	sb.shadow_size = UiThemeConfig.shadow_blur()
	sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y()))
	return sb
