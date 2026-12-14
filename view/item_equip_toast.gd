class_name ItemEquipToast
extends CenterContainer

## 买入饰品的提示条：穿上就写「暖垫 → 水獭毛巾」，装不上就说明先放备战席。
## 2.5 秒后自动淡出（末段 FADE_SEC 线性降 alpha）。只读 RunLoop.last_item_equip() 的结果，
## 不判断规则、不改棋盘；文案由 RunDemoCopy.item_equip_line 拼。

const HOLD_SEC := 2.5
const FADE_SEC := 0.45
## 默认压在 HUD 下方；上阵相位由调用方传更低的 top（别盖住「先点再点」说明）。
const HEIGHT := 68.0
const DEFAULT_TOP := 176.0

var _panel: PanelContainer
var _label: Label
var _cost_label: Label
var _left: float = 0.0


static func make() -> ItemEquipToast:
	var toast := ItemEquipToast.new()
	toast.name = "ItemEquipToast"
	## 压在 HUD 下方、棋盘上沿：不参与 _root 的纵向排版，也不吃掉点击。
	toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast.offset_top = DEFAULT_TOP
	toast.offset_bottom = DEFAULT_TOP + HEIGHT
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.visible = false
	toast._panel = PanelContainer.new()
	toast._panel.name = "ToastPanel"
	toast._panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toast._panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast._panel.add_theme_stylebox_override(
		"panel", UiArt.pixel_style("panel_paper", 14, 10, 14, 10)
	)
	toast.add_child(toast._panel)
	var col := VBoxContainer.new()
	col.name = "ToastColumn"
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast._panel.add_child(col)
	toast._label = Label.new()
	toast._label.name = "ItemEquipText"
	toast._label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast._label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast._label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	toast._label.add_theme_color_override("font_color", UiArt.COL_INK)
	toast._label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(toast._label)
	toast._cost_label = Label.new()
	toast._cost_label.name = "ItemEquipCost"
	toast._cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast._cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast._cost_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	toast._cost_label.add_theme_color_override("font_color", UiArt.COL_PINK)
	toast._cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast._cost_label.visible = false
	col.add_child(toast._cost_label)
	return toast


func show_line(text: String, top_y: float = -1.0, cost_line: String = "") -> void:
	if text == "":
		clear()
		return
	if top_y >= 0.0:
		offset_top = top_y
		offset_bottom = top_y + HEIGHT
	_label.text = text
	_cost_label.text = cost_line
	_cost_label.visible = cost_line != ""
	_left = HOLD_SEC
	modulate = Color(1, 1, 1, 1)
	visible = true


func tick(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		clear()
		return
	modulate.a = clampf(_left / FADE_SEC, 0.0, 1.0)


func clear() -> void:
	_left = 0.0
	_label.text = ""
	_cost_label.text = ""
	_cost_label.visible = false
	modulate = Color(1, 1, 1, 1)
	visible = false


func is_active() -> bool:
	return _left > 0.0


func line_text() -> String:
	return _label.text if _label != null else ""


func cost_line_text() -> String:
	if _cost_label == null or not _cost_label.visible:
		return ""
	return _cost_label.text
