class_name StoryBeatToast
extends Control

## 局中叙事节拍短条：单行纸胶囊（说话人 + 一句我方视角短句），压在羁绊条下方、
## 棋盘上沿之间的空白带里。非阻塞：根节点/子节点 MOUSE_FILTER_IGNORE，只有短条本体
## 吃点击（点一下 = 跳过当前条，下一条立刻顶上）；HOLD_SEC 后末段 FADE_SEC 自动淡出。
## 多条按先后排队，逐条展示；不读规则、不改状态，文案由 StoryBeats 给。

const HOLD_SEC := 2.8
const FADE_SEC := 0.4
const HEIGHT := 40.0
const MARGIN_X := 12.0
const DEFAULT_TOP := 140.0

var _wrap: CenterContainer
var _panel: PanelContainer
var _dot: Panel
var _speaker_label: Label
var _line_label: Label
var _queue: Array = []
var _left: float = 0.0
var _current: Dictionary = {}


static func make() -> StoryBeatToast:
	var toast := StoryBeatToast.new()
	toast.name = "StoryBeatToast"
	toast.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.visible = false
	toast._build()
	return toast


func _build() -> void:
	_wrap = CenterContainer.new()
	_wrap.name = "StoryBeatWrap"
	_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wrap)

	_panel = PanelContainer.new()
	_panel.name = "StoryBeatPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_panel.add_theme_stylebox_override("panel", UiArt.flat_style("panel_paper", 16, 8, 16, 8))
	_panel.gui_input.connect(_on_panel_input)
	_wrap.add_child(_panel)

	var row := HBoxContainer.new()
	row.name = "StoryBeatRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_panel.add_child(row)

	_dot = Panel.new()
	_dot.name = "StoryBeatDot"
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.custom_minimum_size = Vector2(12, 12)
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dot.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(UiArt.COL_ACCENT, UiThemeConfig.radius("pill"), 0)
	)
	row.add_child(_dot)

	_speaker_label = Label.new()
	_speaker_label.name = "StoryBeatSpeaker"
	_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	_speaker_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	row.add_child(_speaker_label)

	_line_label = Label.new()
	_line_label.name = "StoryBeatLine"
	_line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_line_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_line_label.add_theme_color_override("font_color", UiArt.COL_INK)
	row.add_child(_line_label)


func show_beat(beat: Dictionary, top_y: float = -1.0) -> void:
	## 入队一条节拍；空闲时立刻展示，否则等前一条结束/被点掉。
	if beat.is_empty() or str(beat.get("line", "")) == "":
		return
	_queue.append({"beat": beat.duplicate(true), "top": top_y})
	if not is_active():
		_show_next()


func tick(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		_show_next()
		return
	modulate.a = clampf(_left / FADE_SEC, 0.0, 1.0)


func skip_current() -> void:
	## 可跳过：点掉当前条（或脚本直调），队列非空立刻切下一条。
	if not is_active():
		return
	_show_next()


func clear() -> void:
	_queue.clear()
	_clear_current()


func is_active() -> bool:
	return _left > 0.0 and visible


func pending_count() -> int:
	return _queue.size()


func current_text() -> String:
	return _line_label.text if is_active() else ""


func current_speaker() -> String:
	return _speaker_label.text if is_active() else ""


func current_key() -> String:
	return str(_current.get("key", "")) if is_active() else ""


func _show_next() -> void:
	if _queue.is_empty():
		_clear_current()
		return
	var item: Dictionary = _queue.pop_front()
	var beat: Variant = item.get("beat", {})
	_current = beat if typeof(beat) == TYPE_DICTIONARY else {}
	_speaker_label.text = str(_current.get("speaker", ""))
	_speaker_label.visible = _speaker_label.text != ""
	_dot.visible = _speaker_label.visible
	_line_label.text = str(_current.get("line", ""))
	var top := float(item.get("top", -1.0))
	if top < 0.0:
		top = DEFAULT_TOP
	_wrap.position = Vector2(MARGIN_X, top)
	_wrap.size = Vector2(720.0 - MARGIN_X * 2.0, HEIGHT)
	_left = HOLD_SEC
	modulate = Color(1, 1, 1, 1)
	visible = true


func _clear_current() -> void:
	_left = 0.0
	_current = {}
	modulate = Color(1, 1, 1, 1)
	visible = false
	if _line_label != null:
		_line_label.text = ""
	if _speaker_label != null:
		_speaker_label.text = ""


func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_panel.accept_event()
			skip_current()
