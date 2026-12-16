class_name ShopSheet
extends RefCounted

## 商店整屏浮层：半透明暖木圆角底 + 扁平圆头木栅栏（顶部横栏 + 两侧胶囊立柱，底部开放）。
## 不铺背景贴图；栅栏与面板同一套扁平矢量语言：纯平色块、圆角、无描边、柔和投影。


class FenceCard:
	extends PanelContainer

	## 深色磨砂底：alpha 0.95，几乎遮住背后的木屋/小路，浅纸字对比稳定（不再灰蒙蒙透出杂物）。
	const FILL := Color(0.141, 0.094, 0.067, 0.95)
	const WOOD := Color("B5784E")
	const WOOD_LT := Color("E8B889")
	const RAIL_Y := 16.0
	const RAIL_H := 10.0
	const POST_W := 14.0
	const POST_H := 34.0
	const POST_STEP := 62.0
	const SIDE_POST_W := 14.0
	const SIDE_POST_H := 30.0
	const SIDE_POST_STEP := 72.0
	const PAD_X := 18
	const PAD_TOP := 28
	const PAD_BOTTOM := 10

	static var _bar_styles: Dictionary = {}

	func apply_frame() -> void:
		## 深色磨砂容器：大圆角 + 无描边 + 柔和投影（半径 / 投影参数跟 theme.json 走）
		var sb := StyleBoxFlat.new()
		sb.bg_color = FILL
		sb.set_corner_radius_all(UiThemeConfig.radius("xl"))
		sb.set_border_width_all(0)
		sb.anti_aliasing = true
		sb.shadow_color = Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_alpha())
		sb.shadow_size = UiThemeConfig.shadow_blur()
		sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y()))
		sb.content_margin_left = float(PAD_X)
		sb.content_margin_right = float(PAD_X)
		sb.content_margin_top = float(PAD_TOP)
		sb.content_margin_bottom = float(PAD_BOTTOM)
		add_theme_stylebox_override("panel", sb)
		set_meta("shop_fence", true)
		set_meta("panel_frost", true)
		queue_redraw()

	static func _bar_style(color: Color, shadow: bool) -> StyleBoxFlat:
		## 圆头木条（胶囊）：纯平色 + 小柔影，无描边。
		var key := "%s|%s" % [color.to_html(true), shadow]
		if _bar_styles.has(key):
			return _bar_styles[key]
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(UiThemeConfig.radius("pill"))
		sb.set_border_width_all(0)
		sb.anti_aliasing = true
		if shadow:
			sb.shadow_color = Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_small_alpha())
			sb.shadow_size = UiThemeConfig.shadow_small_blur()
			sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y() / 2))
		_bar_styles[key] = sb
		return sb

	func _draw() -> void:
		var w := size.x
		var h := size.y
		_draw_top_fence(w)
		_draw_side_posts(w, h)

	func _draw_top_fence(w: float) -> void:
		# 木桩先画：圆头竖条等距排开，每三根错 2px 高，像手钉的农场栅栏；横栏压在最上面。
		var post_style := _bar_style(WOOD, true)
		var x := 12.0
		var i := 0
		while x + POST_W <= w - 12.0:
			var top := RAIL_Y - 10.0 + (0.0 if i % 3 != 1 else 2.0)
			draw_style_box(post_style, Rect2(x, top, POST_W, POST_H + RAIL_Y - top))
			x += POST_STEP
			i += 1
		# 顶部横栏：浅木色圆头长条（比立柱亮一档，靠明度分层，不描边）
		draw_style_box(_bar_style(WOOD_LT, true), Rect2(10.0, RAIL_Y, w - 20.0, RAIL_H))

	func _draw_side_posts(w: float, h: float) -> void:
		# 两侧只有胶囊立柱、没有竖栏；底部留空，自然融进背景。
		var post_style := _bar_style(WOOD, true)
		var y := 54.0
		while y + SIDE_POST_H <= h - 30.0:
			draw_style_box(post_style, Rect2(3.0, y, SIDE_POST_W, SIDE_POST_H))
			draw_style_box(post_style, Rect2(w - SIDE_POST_W - 3.0, y, SIDE_POST_W, SIDE_POST_H))
			y += SIDE_POST_STEP


## 事件决策按钮固定矮高，避免按下换边距把整行撑抖。
const EVENT_ACTION_SIZE := Vector2(100.0, 28.0)
const EVENT_SKIP_SIZE := Vector2(72.0, 28.0)

var card: PanelContainer
var body: VBoxContainer
var title: Label
var phase: Label
var reroll: Button
var event_panel: PanelContainer
var event_row: HBoxContainer
var event_scroll: ScrollContainer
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
	## 货架区用 sm 间距，把垂直余量还给棋盘，而不是撑开大片磨砂空带
	body.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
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
	hint.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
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
	phase.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.92))
	stack.add_child(phase)
	reroll = _text_button("刷新 1金", Vector2(120, 44), "refresh")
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
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	event_panel.add_child(row)
	event_row = row
	event_scroll = ScrollContainer.new()
	event_scroll.name = "EventTextScroll"
	event_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	event_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	event_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	event_scroll.custom_minimum_size = Vector2(0.0, float(UiThemeConfig.font_size("caption") + 6))
	row.add_child(event_scroll)
	event_label = Label.new()
	event_label.name = "EventLabel"
	## 单行 + 横滑：文案超出时在 ScrollContainer 里水平拖，不折行撑高事件条。
	event_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	event_label.clip_text = false
	event_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	event_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	event_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	event_scroll.add_child(event_label)
	accept = _event_action_button("接受 1金", EVENT_ACTION_SIZE, "accept")
	accept.pressed.connect(hooks["on_accept"])
	row.add_child(accept)
	skip = _event_action_button("跳过", EVENT_SKIP_SIZE, "skip")
	skip.pressed.connect(hooks["on_skip"])
	row.add_child(skip)


func refresh_event_label_scroll() -> void:
	## 文案变更后按实际字宽撑开 Label，ScrollContainer 才能横滑；高度锁在一行。
	if event_label == null:
		return
	var font: Font = event_label.get_theme_font("font")
	var font_size := event_label.get_theme_font_size("font_size")
	var text_w := 0.0
	if font != null:
		text_w = font.get_string_size(event_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	event_label.custom_minimum_size = Vector2(ceili(text_w) + 2, 0.0)
	if event_scroll != null:
		event_scroll.scroll_horizontal = 0


func apply_event_action_style(btn: Button) -> void:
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


func _event_action_button(text: String, min_size: Vector2, icon: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	if icon != "":
		UiArt.set_button_icon(btn, icon)
	apply_event_action_style(btn)
	return btn


func _event_style() -> StyleBox:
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


func _shelf() -> void:
	var head := HBoxContainer.new()
	body.add_child(head)
	var label := Label.new()
	label.text = "点一张买入 · 长按冻结"
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.92))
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
	auto = _text_button("一键上阵", Vector2(136, 46), "deploy")
	auto.name = "BtnAutoPlace"
	auto.tooltip_text = "把备战席战力最高的棋子自动填进空位"
	auto.pressed.connect(hooks["on_auto"])
	row.add_child(auto)
	sell = _text_button("出售", Vector2(100, 46), "sell")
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
	bench_title.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.92))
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
	go.custom_minimum_size = Vector2(240, 54)
	go.tooltip_text = "去上阵：先接受或跳过事件"
	UiArt.set_button_icon(go, "go")
	UiArt.style_button(go, "primary")
	go.pressed.connect(hooks["on_go"])
	row.add_child(go)


func _text_button(text: String, min_size: Vector2, icon := "") -> Button:
	## 次操作文字按钮（深色磨砂底上浅纸字，只悬停垫一层淡底），不与唯一主 CTA 抢眼。
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	if icon != "":
		UiArt.set_button_icon(btn, icon)
	UiArt.style_button(btn, "ghost_light")
	return btn


func _paper_button(text: String, min_size: Vector2, icon := "") -> Button:
	## 纸面淡底：只留给事件带的「接受 / 跳过」两个当前决策，弱于焦糖橙主 CTA。
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	if icon != "":
		UiArt.set_button_icon(btn, icon)
	UiArt.style_button(btn, "paper")
	return btn
