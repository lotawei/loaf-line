class_name ShopSheetBuild
extends RefCounted

## 商店浮层分段构建块（从 view/shop_sheet.gd 原样迁出：行为/文案/节点名/尺寸/配色/信号接线逐字不变）；全 static，不反向引用宿主类。
## host 为宿主实例，动态读写其 body/phase/tip/reroll/event_*/accept/skip/offers_row/action_row/auto/sell/go/bench_* 等节点字段。

## 事件决策按钮固定矮高，避免按下换边距把整行撑抖。
const EVENT_ACTION_SIZE := Vector2(100.0, 28.0)
const EVENT_SKIP_SIZE := Vector2(72.0, 28.0)


static func header(host, hooks: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.name = "ShopHeader"
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	host.body.add_child(row)
	var phase := Label.new()
	phase.name = "ShopPhase"
	phase.text = I18n.t("shop.phase", {"round": 1})
	phase.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	phase.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	phase.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	row.add_child(phase)
	host.phase = phase
	var tip := Label.new()
	tip.name = "ShopTip"
	tip.text = I18n.t("shop.tip")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	tip.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.62))
	row.add_child(tip)
	host.tip = tip
	var reroll := text_button(I18n.t("shop.reroll"), Vector2(120, 44), "refresh")
	reroll.tooltip_text = I18n.t("shop.reroll_tooltip")
	reroll.pressed.connect(hooks["on_reroll"])
	row.add_child(reroll)
	host.reroll = reroll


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


static func shelf(host) -> void:
	var offers_row := HBoxContainer.new()
	offers_row.name = "OffersRow"
	offers_row.alignment = BoxContainer.ALIGNMENT_CENTER
	offers_row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	host.body.add_child(offers_row)
	host.offers_row = offers_row


static func bench(host) -> void:
	var bench_title := Label.new()
	bench_title.name = "BenchTitle"
	bench_title.text = I18n.t("shop.bench_title", {"count": RunEconomy.bench_slot_count()})
	bench_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	bench_title.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.92))
	host.body.add_child(bench_title)
	host.bench_title = bench_title
	var host_row: Dictionary = BenchRowView.make_scroll_row("ShopBenchRow")
	host.bench_row = host_row["row"]
	host.body.add_child(host_row["scroll"])


static func actions(host, hooks: Dictionary) -> void:
	## 底部动作条：一键上阵 / 出售 / 主 CTA 同组水平居中，紧贴货架最底部。
	var row := HBoxContainer.new()
	row.name = "ShopActionRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	host.body.add_child(row)
	host.action_row = row
	var auto := text_button(I18n.t("shop.cta_auto"), Vector2(136, 46), "deploy")
	auto.name = "BtnAutoPlace"
	auto.tooltip_text = I18n.t("shop.tooltip_auto")
	auto.pressed.connect(hooks["on_auto"])
	row.add_child(auto)
	host.auto = auto
	var sell := text_button(I18n.t("shop.sell"), Vector2(100, 46), "sell")
	sell.name = "SellButton"
	sell.tooltip_text = I18n.t("shop.tooltip_sell")
	sell.pressed.connect(hooks["on_sell"])
	row.add_child(sell)
	host.sell = sell
	var go := Button.new()
	go.name = "BtnShopCta"
	go.text = I18n.t("shop.cta_auto")
	go.custom_minimum_size = Vector2(240, 54)
	go.tooltip_text = I18n.t("shop.tooltip_auto")
	UiArt.set_button_icon(go, "deploy")
	UiArt.style_button(go, "primary")
	go.pressed.connect(hooks["on_cta"])
	row.add_child(go)
	host.go = go


static func text_button(text: String, min_size: Vector2, icon := "") -> Button:
	## 次操作文字按钮（深色磨砂底上浅纸字，只悬停垫一层淡底），不与唯一主 CTA 抢眼。
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	if icon != "":
		UiArt.set_button_icon(btn, icon)
	UiArt.style_button(btn, "ghost_light")
	return btn
