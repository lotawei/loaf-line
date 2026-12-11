class_name ShopSheet
extends RefCounted

## 贴底商店 sheet：grabber 条 + 左对齐标题 + 事件带 + 货架 + 单个主 CTA。
## 半透明底板（默认 0.88），上方圆角，向上投影；整块不描边。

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
	card.add_theme_stylebox_override("panel", _sheet_style())
	card.size_flags_vertical = Control.SIZE_SHRINK_END
	parent.add_child(card)

	body = VBoxContainer.new()
	body.name = "ShopBody"
	body.add_theme_constant_override("separation", 8)
	card.add_child(body)

	_grabber()
	_header(hooks)
	_event_band(hooks)
	_shelf()
	_actions(hooks)
	hint = Label.new()
	hint.name = "ShopHint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	body.add_child(hint)
	_bench()


func _sheet_style() -> StyleBoxFlat:
	var style := UiArt.sheet_style(18, 0.94)
	style.bg_color = Color(UiArt.COL_PAPER, 0.94)
	return style


func _grabber() -> void:
	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(0, 10)
	body.add_child(center)
	var bar := Panel.new()
	bar.custom_minimum_size = Vector2(56, 5)
	bar.add_theme_stylebox_override("panel", UiArt.grabber_style())
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(bar)


func _header(hooks: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stack)
	title = Label.new()
	title.name = "ShopTitle"
	title.text = "商店"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	stack.add_child(title)
	phase = Label.new()
	phase.name = "ShopPhase"
	phase.text = "第 1 回合"
	phase.add_theme_font_size_override("font_size", 11)
	phase.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.82))
	stack.add_child(phase)
	reroll = _ghost_button("刷新 1 金", Vector2(112, 40))
	reroll.pressed.connect(hooks["on_reroll"])
	row.add_child(reroll)


func _event_band(hooks: Dictionary) -> void:
	event_panel = PanelContainer.new()
	event_panel.name = "EventBand"
	event_panel.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_SURFACE, 0.42), 14, 10)
	)
	body.add_child(event_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	event_panel.add_child(row)
	event_row = row
	event_label = Label.new()
	event_label.name = "EventLabel"
	event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_label.add_theme_font_size_override("font_size", 11)
	event_label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.88))
	row.add_child(event_label)
	accept = _ghost_button("接受 1 金", Vector2(96, 38))
	accept.add_theme_font_size_override("font_size", 11)
	accept.pressed.connect(hooks["on_accept"])
	row.add_child(accept)
	skip = _ghost_button("跳过", Vector2(62, 38))
	skip.add_theme_font_size_override("font_size", 11)
	skip.pressed.connect(hooks["on_skip"])
	row.add_child(skip)


func _shelf() -> void:
	var head := HBoxContainer.new()
	body.add_child(head)
	var label := Label.new()
	label.text = "货架"
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	var tip := Label.new()
	tip.text = "点一张买入"
	tip.add_theme_font_size_override("font_size", 10)
	tip.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	head.add_child(tip)
	offers_row = HBoxContainer.new()
	offers_row.name = "OffersRow"
	offers_row.alignment = BoxContainer.ALIGNMENT_CENTER
	offers_row.add_theme_constant_override("separation", 8)
	body.add_child(offers_row)


func _actions(hooks: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	actions_row = row
	auto = _ghost_button("一键上阵", Vector2(132, 46))
	auto.name = "BtnAutoPlace"
	auto.tooltip_text = "把备战席战力最高的棋子自动填进空位"
	auto.pressed.connect(hooks["on_auto"])
	row.add_child(auto)
	sell = _ghost_button("出售", Vector2(88, 46))
	sell.name = "SellButton"
	sell.pressed.connect(hooks["on_sell"])
	row.add_child(sell)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	go = Button.new()
	go.name = "BtnGoLineup"
	go.text = "去上阵 →"
	go.custom_minimum_size = Vector2(176, 50)
	go.add_theme_font_size_override("font_size", 16)
	UiArt.style_button(go, "primary")
	go.pressed.connect(hooks["on_go"])
	row.add_child(go)


func _bench() -> void:
	bench_title = Label.new()
	bench_title.name = "BenchTitle"
	bench_title.text = "备战席 · %d" % RunEconomy.BENCH_SLOT_COUNT
	bench_title.add_theme_font_size_override("font_size", 11)
	bench_title.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	body.add_child(bench_title)
	bench_row = GridContainer.new()
	bench_row.name = "ShopBenchRow"
	(bench_row as GridContainer).columns = RunEconomy.BENCH_SLOT_COUNT
	bench_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bench_row.add_theme_constant_override("h_separation", 8)
	bench_row.add_theme_constant_override("v_separation", 6)
	body.add_child(bench_row)


func _ghost_button(text: String, min_size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", 13)
	UiArt.style_button(btn, "paper")
	return btn
