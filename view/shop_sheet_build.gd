class_name ShopSheetBuild
extends RefCounted

## 商店浮层分段构建块（从 view/shop_sheet.gd 原样迁出：行为/文案/节点名/尺寸/配色/信号接线逐字不变）；全 static，不反向引用宿主类。
## host 为宿主实例，动态读写其 body/phase/tip/reroll/offers_row/action_row/auto/sell/go/bench_* 等节点字段。
## 事件条块在 view/shop_sheet_event.gd（ShopSheetEvent，本文件留同名薄委托与常量别名）。

## 事件决策按钮固定矮高，避免按下换边距把整行撑抖。
const EVENT_ACTION_SIZE := ShopSheetEvent.EVENT_ACTION_SIZE
const EVENT_SKIP_SIZE := ShopSheetEvent.EVENT_SKIP_SIZE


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
	ShopSheetEvent.event_band(host, hooks)


static func refresh_event_label_scroll(host) -> void:
	ShopSheetEvent.refresh_event_label_scroll(host)


static func apply_event_action_style(btn: Button) -> void:
	ShopSheetEvent.apply_event_action_style(btn)


static func event_action_button(text: String, min_size: Vector2, icon: String) -> Button:
	return ShopSheetEvent.event_action_button(text, min_size, icon)


static func event_style() -> StyleBox:
	return ShopSheetEvent.event_style()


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
