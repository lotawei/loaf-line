class_name HomeTabBar
extends Control

## 首页 / 图鉴共用底部悬浮 tab 栏（设计稿 docs/design/ui-redesign/home-codex-redesign.md §1）。
## 4 个 tab：house 首页 / book-open 图鉴 / store 摊位 / user-round 我的；
## 图标走 UiIcons 矢量 SDF（无位图、无描边）；选中橙 + 图标上方 34×6 胶囊 + 文字加粗。
## 四个 tab 都是同级顶层页：首页 → main，图鉴 → collection，摊位 → stall，我的 → profile；
## 统一走 GameRouter.switch_tab（不压历史栈，避免「首页」变成退回上一个 tab）。hook 缺省直走 switch_tab。
## 参数常量与 design_tokens.json → tabs 对齐，避免在多个页面各写一份布局数字。

const TAB_BAR_POS := Vector2(32, 1396)
const TAB_BAR_SIZE := Vector2(656, 124)
const TAB_BAR_RADIUS := 44
const TAB_ICON_SIZE := 36.0
const TAB_LABEL_SIZE := 20
const TAB_PILL_SIZE := Vector2(34, 6)
const TAB_DEFS: Array[Dictionary] = [
	{"id": "house", "label_key": "home.tab.home", "icon": "home", "route": ""},
	{
		"id": "collection",
		"label_key": "home.tab.collection",
		"icon": "book_open",
		"route": "collection",
	},
	{"id": "store", "label_key": "home.tab.store", "icon": "store", "route": "stall"},
	{"id": "me", "label_key": "home.tab.me", "icon": "user_round", "route": "profile"},
]

static var _bold_font: Font
static var _regular_font: Font

var _active_id: String = "house"
var _hooks: Dictionary = {}
var _buttons: Dictionary = {}
var _icons: Dictionary = {}
var _labels: Dictionary = {}
var _pills: Dictionary = {}
var _cols: Dictionary = {}
var _bounce_id: String = ""
var _bounce_t: float = -1.0


func _ready() -> void:
	set_process(false)


func build(
	parent: Control,
	hooks: Dictionary = {},
	active_id: String = "house",
	collection_button_name: String = "Tab_collection"
) -> Control:
	_hooks = hooks
	_active_id = active_id
	name = "HomeTabBar"
	position = TAB_BAR_POS
	size = TAB_BAR_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(self)

	var bg := Panel.new()
	bg.name = "TabBarBg"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER_HI, 0.97)
	sb.set_corner_radius_all(TAB_BAR_RADIUS)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.shadow_color = Color(UiArt.COL_SHADOW, 0.18)
	sb.shadow_size = 26
	sb.shadow_offset = Vector2(0.0, 10.0)
	bg.add_theme_stylebox_override("panel", sb)
	add_child(bg)

	var slot_w := TAB_BAR_SIZE.x / float(TAB_DEFS.size())
	for i in TAB_DEFS.size():
		_build_tab(TAB_DEFS[i], i, slot_w, collection_button_name)
	_apply_active_styles()
	return self


func _build_tab(def: Dictionary, index: int, slot_w: float, collection_button_name: String) -> void:
	var id := str(def["id"])
	var btn := Button.new()
	btn.name = collection_button_name if id == "collection" else "Tab_%s" % id
	if id == "collection":
		## 首页旧契约 BtnCollection（text = 图鉴）：文字属性保留但颜色透明（视觉由下方 VBox 标签画），
		## 这样既有测试按旧节点名/文案查得到，又不会画出两层文字。
		btn.text = I18n.t(str(def["label_key"]))
		for color_key in [
			"font_color",
			"font_hover_color",
			"font_pressed_color",
			"font_focus_color",
		]:
			btn.add_theme_color_override(color_key, Color(0, 0, 0, 0))
	btn.position = Vector2(slot_w * float(index), 0.0)
	btn.size = Vector2(slot_w, TAB_BAR_SIZE.y)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", UiArt.soft_panel_style(Color(0, 0, 0, 0), 24, 0))
	btn.add_theme_stylebox_override("hover", UiArt.soft_panel_style(Color(1, 1, 1, 0.28), 24, 0))
	btn.add_theme_stylebox_override("pressed", UiArt.soft_panel_style(Color(1, 1, 1, 0.44), 24, 0))
	btn.add_theme_stylebox_override("focus", UiArt.soft_panel_style(Color(0, 0, 0, 0), 24, 0))
	btn.pressed.connect(_on_tab_pressed.bind(id))
	add_child(btn)
	_buttons[id] = btn

	var col := VBoxContainer.new()
	col.name = "TabCol_%s" % id
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(col)
	_cols[id] = col

	var pill_wrap := CenterContainer.new()
	pill_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := Panel.new()
	pill.name = "TabPill_%s" % id
	pill.custom_minimum_size = TAB_PILL_SIZE
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = UiArt.COL_ACCENT
	pill_sb.set_corner_radius_all(3)
	pill_sb.set_border_width_all(0)
	pill_sb.anti_aliasing = true
	pill.add_theme_stylebox_override("panel", pill_sb)
	pill_wrap.add_child(pill)
	col.add_child(pill_wrap)
	_pills[id] = pill

	var icon_wrap := CenterContainer.new()
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.name = "TabIcon_%s" % id
	icon.custom_minimum_size = Vector2(TAB_ICON_SIZE, TAB_ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_wrap.add_child(icon)
	col.add_child(icon_wrap)
	_icons[id] = icon

	var label_wrap := CenterContainer.new()
	label_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.name = "TabLabel_%s" % id
	label.text = I18n.t(str(def["label_key"]))
	label.add_theme_font_size_override("font_size", TAB_LABEL_SIZE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_wrap.add_child(label)
	col.add_child(label_wrap)
	_labels[id] = label


static func regular_font() -> Font:
	if _regular_font == null:
		_regular_font = (
			load(str(UiThemeConfig.data().get("font_family", "res://fonts/cjk_ui_font.tres")))
			as Font
		)
	return _regular_font


static func bold_font() -> Font:
	if _bold_font == null:
		var fv := FontVariation.new()
		fv.base_font = regular_font()
		fv.variation_embolden = 0.7
		_bold_font = fv
	return _bold_font


func _apply_active_styles() -> void:
	for def in TAB_DEFS:
		var id := str(def["id"])
		var selected := id == _active_id
		var color := UiArt.COL_ACCENT if selected else UiArt.COL_WOOD_DK
		var icon := _icons.get(id) as TextureRect
		if icon != null:
			icon.texture = UiIcons.texture(str(def["icon"]), color)
		var label := _labels.get(id) as Label
		if label != null:
			label.add_theme_color_override("font_color", color)
			label.add_theme_font_override("font", bold_font() if selected else regular_font())
		var pill := _pills.get(id) as Control
		if pill != null:
			pill.visible = selected


func active_tab_id() -> String:
	return _active_id


func set_active(id: String) -> void:
	for def in TAB_DEFS:
		if str(def["id"]) == id:
			var changed := id != _active_id
			_active_id = id
			_apply_active_styles()
			if changed:
				start_bounce(id)
			return


## 选中 tab 上跳 -6px + 胶囊滑入（spring 0.28s，参数读 motion.json）。初始选中不播（保持稳态）。
func start_bounce(id: String) -> void:
	if not UiMotion.enabled:
		return
	_reset_bounce_visuals()
	_bounce_id = id
	_bounce_t = 0.0
	set_process(true)


## 当前是否在播 tab 弹跳（测试/调试可读）。
func is_bouncing() -> bool:
	return _bounce_t >= 0.0


func _reset_bounce_visuals() -> void:
	if _bounce_id != "":
		var prev_col := _cols.get(_bounce_id) as Control
		if prev_col != null:
			prev_col.position = Vector2.ZERO
		var prev_pill := _pills.get(_bounce_id) as Control
		if prev_pill != null:
			prev_pill.scale = Vector2.ONE
	_bounce_id = ""
	_bounce_t = -1.0


func _process(delta: float) -> void:
	if _bounce_t < 0.0:
		set_process(false)
		return
	if not UiMotion.enabled:
		_reset_bounce_visuals()
		set_process(false)
		return
	var cfg := UiMotion.section("tab_select")
	var dur := UiMotion.duration_s(cfg, "duration_ms", 280.0)
	_bounce_t += delta / dur
	var col := _cols.get(_bounce_id) as Control
	if col != null:
		col.position = Vector2(0.0, UiMotion.tab_jump_offset(_bounce_t, cfg))
	var pill := _pills.get(_bounce_id) as Control
	if pill != null:
		pill.pivot_offset = Vector2(0.0, pill.size.y * 0.5)
		var sx := UiMotion.tab_pill_scale_x(_bounce_t, cfg)
		pill.scale = Vector2(sx, 1.0)
	if _bounce_t >= 1.0:
		_reset_bounce_visuals()
		set_process(false)


func _on_tab_pressed(id: String) -> void:
	start_bounce(id)
	if id == "house":
		var cb: Variant = _hooks.get("on_home", null)
		if cb is Callable and (cb as Callable).is_valid():
			(cb as Callable).call()
		elif GameRouter.current_route != GameRouter.ROUTE_MAIN:
			GameRouter.switch_tab(GameRouter.ROUTE_MAIN)
		return
	for def in TAB_DEFS:
		if str(def["id"]) != id:
			continue
		var route := str(def.get("route", ""))
		if route == "collection":
			_call_route_hook("on_collection", GameRouter.ROUTE_COLLECTION)
		elif route == "profile":
			_call_route_hook("on_profile", GameRouter.ROUTE_PROFILE)
		elif route == "stall":
			_call_route_hook("on_stall", GameRouter.ROUTE_STALL)
		return


## 有 hook 走 hook（页面内自定义），否则直走路由（仿 collection 模式）。
func _call_route_hook(hook_key: String, route: String) -> void:
	var cb: Variant = _hooks.get(hook_key, null)
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call()
		return
	GameRouter.switch_tab(route)
