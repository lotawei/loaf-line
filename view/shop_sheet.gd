class_name ShopSheet
extends RefCounted

## 商店整屏浮层：半透明暖木底 + 木栅栏（顶部横栏 + 两侧立柱，底部开放）。
## 不铺背景贴图；栅栏直接用像素硬边画在卡片 _draw() 里，和棋盘上的木栅栏同色系。
## 内部卡片/按钮仍是像素 9-slice，整体读成「浮在场上的商品栏」而不是表单面板。


class FenceCard:
	extends PanelContainer

	## 半透明暖木暗底：alpha 0.68，透出后面的森林/草地，浅色字仍够对比。
	const FILL := Color(0.157, 0.118, 0.086, 0.68)
	const WOOD_DK := Color("6A4338")
	const WOOD := Color("B5784E")
	const WOOD_LT := Color("E8B889")
	const WOOD_HI := Color("F7D9B0")
	const WOOD_SHADOW := Color("241811")
	const RAIL_Y := 18.0
	const RAIL_H := 8.0
	const RAIL_SEAM := 124.0
	const POST_W := 12.0
	const POST_H := 36.0
	const POST_STEP := 62.0
	const SIDE_POST_W := 12.0
	const SIDE_POST_H := 30.0
	const SIDE_POST_STEP := 72.0
	const PAD_X := 22
	const PAD_TOP := 42
	const PAD_BOTTOM := 16

	func apply_frame() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = FILL
		sb.set_corner_radius_all(0)
		sb.set_border_width_all(0)
		sb.anti_aliasing = false
		sb.content_margin_left = float(PAD_X)
		sb.content_margin_right = float(PAD_X)
		sb.content_margin_top = float(PAD_TOP)
		sb.content_margin_bottom = float(PAD_BOTTOM)
		add_theme_stylebox_override("panel", sb)
		set_meta("shop_fence", true)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		_draw_top_fence(w)
		_draw_side_posts(w, h)

	func _draw_top_fence(w: float) -> void:
		# 顶部横栏：亮面→主色→暗面→硬投影，全部 2px 硬像素，不描边。
		draw_rect(Rect2(0, RAIL_Y, w, RAIL_H), WOOD)
		draw_rect(Rect2(0, RAIL_Y, w, 2.0), WOOD_LT)
		draw_rect(Rect2(0, RAIL_Y + 4.0, w, 2.0), WOOD_DK)
		draw_rect(Rect2(0, RAIL_Y + 6.0, w, 2.0), Color(WOOD_SHADOW, 0.55))
		var seam_x := RAIL_SEAM
		while seam_x < w - 24.0:
			draw_rect(Rect2(seam_x, RAIL_Y + 2.0, 2.0, 4.0), WOOD_DK)
			seam_x += RAIL_SEAM
		# 木桩：等距排开，每三根错 2px 高，像手钉的农场栅栏。
		var x := 8.0
		var i := 0
		while x + POST_W <= w - 8.0:
			var top := 2.0 if i % 3 != 1 else 4.0
			_draw_post(x, top, POST_W, POST_H - (top - 2.0))
			x += POST_STEP
			i += 1

	func _draw_side_posts(w: float, h: float) -> void:
		# 两侧只有立柱、没有竖栏；底部留空，自然融进背景。
		var y := 52.0
		while y + SIDE_POST_H <= h - 14.0:
			_draw_post(0.0, y, SIDE_POST_W, SIDE_POST_H)
			_draw_post(w - SIDE_POST_W, y, SIDE_POST_W, SIDE_POST_H)
			y += SIDE_POST_STEP

	func _draw_post(x: float, y: float, w: float, h: float) -> void:
		draw_rect(Rect2(x + 2.0, y + 2.0, w, h), Color(WOOD_SHADOW, 0.45))
		draw_rect(Rect2(x, y, w, h), WOOD)
		draw_rect(Rect2(x, y, w, 2.0), WOOD_HI)
		draw_rect(Rect2(x, y, 2.0, h), WOOD_LT)
		draw_rect(Rect2(x + w - 2.0, y, 2.0, h), WOOD_DK)
		draw_rect(Rect2(x, y + h - 2.0, w, 2.0), WOOD_DK)
		if h >= 22.0:
			draw_rect(Rect2(x + 4.0, y + 8.0, 2.0, 6.0), WOOD_DK)
			draw_rect(Rect2(x + w - 6.0, y + h - 12.0, 2.0, 4.0), WOOD_DK)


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
	card = FenceCard.new()
	card.name = "ShopCard"
	(card as FenceCard).apply_frame()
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
	hint.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.95))
	body.add_child(hint)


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
	title.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	stack.add_child(title)
	phase = Label.new()
	phase.name = "ShopPhase"
	phase.text = "第 1 回合"
	phase.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	phase.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.86))
	stack.add_child(phase)
	reroll = _ghost_button("刷新 1金", Vector2(128, 44), "refresh")
	reroll.tooltip_text = "刷新商店（1 金）"
	reroll.pressed.connect(hooks["on_reroll"])
	row.add_child(reroll)


func _event_band(hooks: Dictionary) -> void:
	event_panel = PanelContainer.new()
	event_panel.name = "EventBand"
	event_panel.add_theme_stylebox_override("panel", _event_style())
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
	event_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	row.add_child(event_label)
	accept = _ghost_button("接受 1金", Vector2(128, 42), "accept")
	accept.pressed.connect(hooks["on_accept"])
	row.add_child(accept)
	skip = _ghost_button("跳过", Vector2(92, 42), "skip")
	skip.pressed.connect(hooks["on_skip"])
	row.add_child(skip)


func _event_style() -> StyleBox:
	## 事件条也只垫一层半透明暗色块，不再盖整块木牌贴图。
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_SHADOW, 0.36)
	sb.set_corner_radius_all(0)
	sb.set_border_width_all(0)
	sb.anti_aliasing = false
	sb.content_margin_left = float(UiThemeConfig.spacing("md"))
	sb.content_margin_right = float(UiThemeConfig.spacing("md"))
	sb.content_margin_top = float(UiThemeConfig.spacing("sm"))
	sb.content_margin_bottom = float(UiThemeConfig.spacing("sm"))
	return sb


func _shelf() -> void:
	var head := HBoxContainer.new()
	body.add_child(head)
	var label := Label.new()
	label.text = "点一张买入 · 长按冻结"
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.88))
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
	bench_title.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.88))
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
