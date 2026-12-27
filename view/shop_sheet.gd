class_name ShopSheet
extends RefCounted

## 商店整屏浮层：半透明暖木圆角底 + 扁平圆头木栅栏（顶部横栏 + 两侧胶囊立柱，底部开放）。
## 不铺背景贴图；栅栏与面板同一套扁平矢量语言：纯平色块、圆角、无描边、柔和投影。
## 布局自上而下：回合/刷新一行 → 事件条 → 5 张货架卡 → 备战席 → 底部动作条（一键上阵/出售/主 CTA）。
## 分段构建块在 view/shop_sheet_build.gd（ShopSheetBuild，本文件留同名薄委托）。


class FenceCard:
	extends PanelContainer

	## 深色磨砂底：契约 alpha 0.88~0.96；略低于旧 0.95，透一点林屋且不抢货架精灵。
	const FILL := Color(0.141, 0.094, 0.067, 0.90)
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
const EVENT_ACTION_SIZE := ShopSheetBuild.EVENT_ACTION_SIZE
const EVENT_SKIP_SIZE := ShopSheetBuild.EVENT_SKIP_SIZE

var card: PanelContainer
var body: VBoxContainer
var phase: Label
var tip: Label
var reroll: Button
var event_panel: PanelContainer
var event_row: HBoxContainer
var event_scroll: ScrollContainer
var event_label: Label
var accept: Button
var skip: Button
var offers_row: HBoxContainer
var action_row: HBoxContainer
var auto: Button
var sell: Button
var go: Button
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
	_bench()
	_actions(hooks)


func _header(hooks: Dictionary) -> void:
	ShopSheetBuild.header(self, hooks)


func _event_band(hooks: Dictionary) -> void:
	ShopSheetBuild.event_band(self, hooks)


func refresh_event_label_scroll() -> void:
	ShopSheetBuild.refresh_event_label_scroll(self)


func apply_event_action_style(btn: Button) -> void:
	ShopSheetBuild.apply_event_action_style(btn)


func _event_action_button(text: String, min_size: Vector2, icon: String) -> Button:
	return ShopSheetBuild.event_action_button(text, min_size, icon)


func _event_style() -> StyleBox:
	return ShopSheetBuild.event_style()


func _shelf() -> void:
	ShopSheetBuild.shelf(self)


func _bench() -> void:
	ShopSheetBuild.bench(self)


func _actions(hooks: Dictionary) -> void:
	ShopSheetBuild.actions(self, hooks)


func deploy_button() -> Button:
	## 当前可见的「一键上阵」按钮：空场时主 CTA 本身就是一键上阵，有棋时是左侧次按钮。
	if go != null and go.text == cta_auto():
		return go
	if auto != null and auto.visible:
		return auto
	return null


func _text_button(text: String, min_size: Vector2, icon := "") -> Button:
	return ShopSheetBuild.text_button(text, min_size, icon)


static func cta_auto() -> String:
	return I18n.t("shop.cta_auto")


static func cta_start() -> String:
	return I18n.t("shop.cta_start")


static func shelf_tip() -> String:
	## 顶部轻量小字提示（替代原来的货架标题 + 独立提示行，不再占垂直空间）。
	return I18n.t("shop.tip")
