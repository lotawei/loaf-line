class_name StoryOverlay
extends Control

## 可复用的叙事浮层（带队人开场 / 事件旁白 / 羁绊感悟）：全屏遮罩 + 扁平纸卡 + 逐句推进。
## 只做表现：不碰模拟层、不改 phase、不依赖 run_demo；add_child 到任意页面最上层即可。
## 用法：
##   var overlay := StoryOverlay.new()
##   parent.add_child(overlay)
##   overlay.finished.connect(_on_story_done)
##   overlay.open({"speaker": "浴场救生员", "lines": [...], "art_unit_id": "otter_towel"})
## 交互：点击任意处 / 确定（Enter·空格）下一句；最后一句按钮「出发」关闭；右上「跳过」/ Esc 直接关闭。
## 结束（含跳过）发 finished 并自摘除（free_on_finish，默认 true）；空 lines 立即发 finished 不挡流程。

signal finished
signal skipped
signal line_changed(index: int)

const NODE_NAME := "StoryOverlay"

## 结束是否自行 queue_free；需要反复复用同一实例时设 false，由调用方管理生命周期。
var free_on_finish: bool = true

var _built: bool = false
var _open: bool = false
var _done: bool = false
var _lines: Array[String] = []
var _index: int = 0
var _speaker: String = ""
var _cta: String = ""
var _art_unit_id: String = ""
var _accent: Color = UiArt.COL_ACCENT_LT
var _canvas: LogicalCanvas
var _dim: ColorRect
var _card: PanelContainer
var _art_window: Panel
var _art_sprite: TextureRect
var _speaker_row: HBoxContainer
var _speaker_dot: Panel
var _speaker_label: Label
var _line_label: Label
var _dots_box: HBoxContainer
var _hint_label: Label
var _btn_cta: Button
var _btn_skip: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiArt.use_flat_filter(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	## 即使宿主把树暂停（截图 / 弹层冻结），浮层仍能收输入、正常显示。
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	if _canvas != null:
		_canvas.set_safe_insets(DisplayLayout.current_insets())
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_insets):
		vp.size_changed.connect(_apply_safe_insets)


func open(story: Dictionary) -> bool:
	## 打开一段叙事：{speaker, lines[], art_unit_id?, accent?, cta?}。lines 为空直接发 finished。
	_ensure_built()
	_done = false
	_lines = []
	var raw: Variant = story.get("lines", [])
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			var text := str(item)
			if text != "":
				_lines.append(text)
	_speaker = str(story.get("speaker", ""))
	_cta = str(story.get("cta", I18n.t("story_overlay.cta_last")))
	_art_unit_id = str(story.get("art_unit_id", ""))
	var accent_raw: Variant = story.get("accent", null)
	if accent_raw is Color:
		_accent = accent_raw as Color
	_index = 0
	if _lines.is_empty():
		_open = false
		visible = false
		_finish(false)
		return false
	_open = true
	visible = true
	_apply_art()
	_render()
	return true


func open_lines(speaker: String, lines: Array, art_unit_id: String = "") -> bool:
	## 便捷入口：直接给说话人 + 台词数组。
	return open({"speaker": speaker, "lines": lines, "art_unit_id": art_unit_id})


func is_open() -> bool:
	return _open


func line_count() -> int:
	return _lines.size()


func current_index() -> int:
	return _index


func current_line() -> String:
	if _index < 0 or _index >= _lines.size():
		return ""
	return _lines[_index]


func speaker_name() -> String:
	return _speaker


func advance() -> void:
	## 下一句；已在最后一句则关闭并发 finished。
	if not _open or _done:
		return
	if _index < _lines.size() - 1:
		_index += 1
		_render()
		line_changed.emit(_index)
		return
	_finish(false)


func skip() -> void:
	## 跳过整段：发 skipped + finished 并关闭。
	if not _open or _done:
		return
	_finish(true)


func _finish(was_skipped: bool) -> void:
	if _done:
		return
	_done = true
	_open = false
	visible = false
	if was_skipped:
		skipped.emit()
	finished.emit()
	if free_on_finish:
		queue_free()


func _apply_safe_insets() -> void:
	if _canvas == null:
		return
	_canvas.set_safe_insets(DisplayLayout.current_insets())


func _gui_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		advance()


func _input(event: InputEvent) -> void:
	## 键盘 / 手柄：确定键下一句，取消键跳过；吃掉事件避免底层页面同时响应。
	if not _open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			skip()
		elif event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			advance()
	elif event is InputEventAction and event.pressed:
		if event.is_action("ui_cancel"):
			get_viewport().set_input_as_handled()
			skip()
		elif event.is_action("ui_accept"):
			get_viewport().set_input_as_handled()
			advance()


func _ensure_built() -> void:
	StoryOverlayView.ensure_built(self)


func _build_skip_bar() -> void:
	StoryOverlayView.build_skip_bar(self)


func _build_card() -> void:
	StoryOverlayView.build_card(self)


func _build_art_window() -> Panel:
	return StoryOverlayView.build_art_window(self)


func _apply_art() -> void:
	StoryOverlayView.apply_art(self)


func _render() -> void:
	StoryOverlayView.render(self)


func _render_dots() -> void:
	StoryOverlayView.render_dots(self)
