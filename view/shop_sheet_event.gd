class_name ShopSheetEvent
extends RefCounted

## 商店浮层事件条块（从 view/shop_sheet_build.gd 原样迁出：行为/文案/节点名/尺寸/配色/信号接线逐字不变）；全 static，不反向引用宿主类。
## host 为宿主实例，动态读写其 body/event_panel/event_row/event_scroll/event_label/accept/skip 节点字段。

## 事件决策按钮固定矮高，避免按下换边距把整行撑抖。
const EVENT_ACTION_SIZE := Vector2(100.0, 28.0)
const EVENT_SKIP_SIZE := Vector2(72.0, 28.0)


static func event_band(host, hooks: Dictionary) -> void:
	var event_panel := PanelContainer.new()
	event_panel.name = "EventBand"
	event_panel.add_theme_stylebox_override("panel", event_style())
	host.body.add_child(event_panel)
	host.event_panel = event_panel
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	event_panel.add_child(row)
	host.event_row = row
	var event_scroll := ScrollContainer.new()
	event_scroll.name = "EventTextScroll"
	event_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	event_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	event_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	event_scroll.custom_minimum_size = Vector2(0.0, float(UiThemeConfig.font_size("caption") + 6))
	row.add_child(event_scroll)
	host.event_scroll = event_scroll
	var event_label := Label.new()
	event_label.name = "EventLabel"
	## 单行 + 横滑：文案超出时在 ScrollContainer 里水平拖，不折行撑高事件条。
	event_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	event_label.clip_text = false
	event_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	event_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	event_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	event_scroll.add_child(event_label)
	host.event_label = event_label
	var accept := event_action_button(I18n.t("shop.accept"), EVENT_ACTION_SIZE, "accept")
	accept.pressed.connect(hooks["on_accept"])
	row.add_child(accept)
	host.accept = accept
	var skip := event_action_button(I18n.t("shop.skip"), EVENT_SKIP_SIZE, "skip")
	skip.pressed.connect(hooks["on_skip"])
	row.add_child(skip)
	host.skip = skip


static func refresh_event_label_scroll(host) -> void:
	## 文案变更后按实际字宽撑开 Label，ScrollContainer 才能横滑；高度锁在一行。
	if host.event_label == null:
		return
	var event_label: Label = host.event_label
	var font: Font = event_label.get_theme_font("font")
	var font_size := event_label.get_theme_font_size("font_size")
	var text_w := 0.0
	if font != null:
		text_w = font.get_string_size(event_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	event_label.custom_minimum_size = Vector2(ceili(text_w) + 2, 0.0)
	if host.event_scroll != null:
		host.event_scroll.scroll_horizontal = 0


static func apply_event_action_style(btn: Button) -> void:
	## 接受/跳过：矮按钮 + 按下不换垂直边距，避免整行高度抖动。
	if btn == null:
		return
	UiArt.style_button(btn, "paper")
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	var h := UiThemeConfig.spacing("sm")
	var v := UiThemeConfig.spacing("xs")
	btn.add_theme_stylebox_override("normal", UiArt.flat_style("btn_paper_normal", h, v, h, v))
	btn.add_theme_stylebox_override("hover", UiArt.flat_style("btn_paper_hover", h, v, h, v))
	btn.add_theme_stylebox_override("pressed", UiArt.flat_style("btn_paper_pressed", h, v, h, v))
	btn.add_theme_stylebox_override("disabled", UiArt.flat_style("btn_paper_disabled", h, v, h, v))
	if btn.icon != null:
		btn.add_theme_constant_override("icon_max_width", 16)


static func event_action_button(text: String, min_size: Vector2, icon: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	if icon != "":
		UiArt.set_button_icon(btn, icon)
	apply_event_action_style(btn)
	return btn


static func event_style() -> StyleBox:
	## 事件条：深磨砂底上抬一档的暖棕圆角块（无描边、无硬投影），把事件小字托起来。
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_WOOD_DK, 0.55)
	sb.set_corner_radius_all(UiThemeConfig.radius("md"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = float(UiThemeConfig.spacing("md"))
	sb.content_margin_right = float(UiThemeConfig.spacing("md"))
	sb.content_margin_top = float(UiThemeConfig.spacing("xs"))
	sb.content_margin_bottom = float(UiThemeConfig.spacing("xs"))
	return sb
