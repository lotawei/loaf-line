class_name ShopSheet
extends RefCounted

## 商店整屏木框：事件带 + 货架 + 备战席 + 底部「去上阵」。
## 不再做贴底半透明 sheet；冻结仍走长按手势。

var card: PanelContainer
var body: VBoxContainer
var title: Label
var phase: Label
var reroll: Button
var event_panel: PanelContainer
var event_row: HBoxContainer
var event_label: Label
var accept: Button
var skip: Button
var offers_row: HBoxContainer
var actions_row: HBoxContainer
var auto: Button
var sell: Button
var go: Button
var hint: Label
var bench_title: Label
var bench_row: Container


func build(parent: Control, hooks: Dictionary) -> void:
	card = PanelContainer.new()
	card.name = "ShopCard"
	card.add_theme_stylebox_override("panel", _frame_style())
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(card)

	body = VBoxContainer.new()
	body.name = "ShopBody"
	body.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	card.add_child(body)

	_header(hooks)
	_event_band(hooks)
	_shelf()
	_secondary_actions(hooks)
	_bench()
	_go_row(hooks)
	hint = Label.new()
	hint.name = "ShopHint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	body.add_child(hint)


func _frame_style() -> StyleBox:
	return UiArt.wood_frame_style(UiThemeConfig.spacing("lg"), 1.0)


func _header(hooks: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	body.add_child(row)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stack)
	title = Label.new()
	title.name = "ShopTitle"
	title.text = "货架"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	stack.add_child(title)
	phase = Label.new()
	phase.name = "ShopPhase"
	phase.text = "第 1 回合"
	phase.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	phase.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.82))
	stack.add_child(phase)
	reroll = _ghost_button("刷新 1金", Vector2(128, 44), "refresh")
	reroll.tooltip_text = "刷新商店（1 金）"
	reroll.pressed.connect(hooks["on_reroll"])
	row.add_child(reroll)


func _event_band(hooks: Dictionary) -> void:
	event_panel = PanelContainer.new()
	event_panel.name = "EventBand"
	event_panel.add_theme_stylebox_override(
		"panel", UiArt.wood_frame_style(UiThemeConfig.spacing("md"), 0.98)
	)
	body.add_child(event_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	event_panel.add_child(row)
	event_row = row
	event_label = Label.new()
	event_label.name = "EventLabel"
	event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	event_label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.88))
	row.add_child(event_label)
	accept = _ghost_button("接受 1金", Vector2(128, 42), "accept")
	accept.pressed.connect(hooks["on_accept"])
	row.add_child(accept)
	skip = _ghost_button("跳过", Vector2(92, 42), "skip")
	skip.pressed.connect(hooks["on_skip"])
	row.add_child(skip)


func _shelf() -> void:
	var head := HBoxContainer.new()
	body.add_child(head)
	var label := Label.new()
	label.text = "点一张买入 · 长按冻结"
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	offers_row = HBoxContainer.new()
	offers_row.name = "OffersRow"
	offers_row.alignment = BoxContainer.ALIGNMENT_CENTER
	offers_row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	body.add_child(offers_row)


func _secondary_actions(hooks: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	body.add_child(row)
	actions_row = row
	auto = _ghost_button("一键上阵", Vector2(144, 48), "deploy")
	auto.name = "BtnAutoPlace"
	auto.tooltip_text = "把备战席战力最高的棋子自动填进空位"
	auto.pressed.connect(hooks["on_auto"])
	row.add_child(auto)
	sell = _ghost_button("出售", Vector2(108, 48), "sell")
	sell.name = "SellButton"
	sell.pressed.connect(hooks["on_sell"])
	row.add_child(sell)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)


func _bench() -> void:
	bench_title = Label.new()
	bench_title.name = "BenchTitle"
	bench_title.text = "备战席 · %d" % RunEconomy.bench_slot_count()
	bench_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	bench_title.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	body.add_child(bench_title)
	var host: Dictionary = BenchRowView.make_scroll_row("ShopBenchRow")
	bench_row = host["row"]
	body.add_child(host["scroll"])


func _go_row(hooks: Dictionary) -> void:
	var row := CenterContainer.new()
	row.name = "ShopGoRow"
	body.add_child(row)
	go = Button.new()
	go.name = "BtnGoLineup"
	go.text = "去上阵"
	go.custom_minimum_size = Vector2(220, 52)
	go.tooltip_text = "去上阵：先接受或跳过事件"
	UiArt.set_button_icon(go, "go")
	UiArt.style_button(go, "primary")
	go.pressed.connect(hooks["on_go"])
	row.add_child(go)


func _ghost_button(text: String, min_size: Vector2, icon := "") -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	if icon != "":
		UiArt.set_button_icon(btn, icon)
	UiArt.style_button(btn, "paper")
	return btn
