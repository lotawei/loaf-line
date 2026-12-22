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
	if _built:
		return
	_built = true
	_canvas = LogicalCanvas.new()
	_canvas.name = "StoryCanvas"
	add_child(_canvas)

	_dim = ColorRect.new()
	_dim.name = "StoryDim"
	_dim.color = Color(UiArt.COL_SHADOW, 0.62)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_dim)
	_canvas.register_host_bleed(_dim)

	_build_skip_bar()
	_build_card()


func _build_skip_bar() -> void:
	var bar := HBoxContainer.new()
	bar.name = "StoryTopBar"
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_top = 0.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 0.0
	bar.offset_left = float(UiThemeConfig.spacing("xl"))
	bar.offset_top = float(UiThemeConfig.spacing("sm"))
	bar.offset_right = float(-UiThemeConfig.spacing("sm"))
	bar.offset_bottom = float(UiThemeConfig.spacing("sm") + 80)
	_canvas.add_child(bar)

	_btn_skip = Button.new()
	_btn_skip.name = "StoryOverlaySkip"
	_btn_skip.text = I18n.t("story_overlay.skip")
	_btn_skip.focus_mode = Control.FOCUS_NONE
	## 尺寸对齐 run_demo 顶栏右上圆形菜单槽（80×80）：整块压住底层圆钮，避免「跳过」与暗化残影粘连。
	_btn_skip.custom_minimum_size = Vector2(112, 80)
	## 亮纸胶囊：压在暗遮罩上与底层顶栏圆钮明确区分（文字按钮会和底层圆钮糊在一起）。
	UiArt.style_button(_btn_skip, "paper")
	_btn_skip.pressed.connect(skip)
	bar.add_child(_btn_skip)


func _build_card() -> void:
	var center := CenterContainer.new()
	center.name = "StoryCenter"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(center)

	_card = PanelContainer.new()
	_card.name = "StoryOverlayCard"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(600, 0)
	_card.add_theme_stylebox_override("panel", UiArt.paper_style(UiThemeConfig.spacing("xl"), 0.98))
	center.add_child(_card)

	var col := VBoxContainer.new()
	col.name = "StoryOverlayColumn"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	_card.add_child(col)

	_art_window = _build_art_window()
	col.add_child(_art_window)

	_speaker_row = HBoxContainer.new()
	_speaker_row.name = "StoryOverlayHeader"
	_speaker_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	col.add_child(_speaker_row)

	_speaker_dot = Panel.new()
	_speaker_dot.name = "StoryOverlaySpeakerDot"
	_speaker_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_dot.custom_minimum_size = Vector2(14, 14)
	_speaker_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_row.add_child(_speaker_dot)

	_speaker_label = Label.new()
	_speaker_label.name = "StoryOverlaySpeaker"
	_speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	_speaker_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	_speaker_row.add_child(_speaker_label)

	_line_label = Label.new()
	_line_label.name = "StoryOverlayLine"
	_line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## 固定两行高度：翻页时卡片不因句长抖动，中文行间留白；单句时上下均分空白。
	_line_label.custom_minimum_size = Vector2(0, 116)
	_line_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	_line_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_line_label.add_theme_constant_override("line_spacing", UiThemeConfig.spacing("sm"))
	col.add_child(_line_label)

	var foot := HBoxContainer.new()
	foot.name = "StoryOverlayFooter"
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	col.add_child(foot)

	_dots_box = HBoxContainer.new()
	_dots_box.name = "StoryOverlayDots"
	_dots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dots_box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	foot.add_child(_dots_box)

	var spacer := Control.new()
	spacer.name = "StoryOverlaySpacer"
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)

	_btn_cta = Button.new()
	_btn_cta.name = "StoryOverlayCta"
	_btn_cta.text = I18n.t("story_overlay.cta_next")
	_btn_cta.focus_mode = Control.FOCUS_NONE
	_btn_cta.custom_minimum_size = Vector2(156, 54)
	UiArt.set_button_icon(_btn_cta, "go")
	UiArt.style_button(_btn_cta, "primary")
	_btn_cta.pressed.connect(advance)
	foot.add_child(_btn_cta)

	_hint_label = Label.new()
	_hint_label.name = "StoryOverlayHint"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	_hint_label.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.82))
	col.add_child(_hint_label)


func _build_art_window() -> Panel:
	## 静态氛围小景：天光色块 + 太阳 + 云 + 两团草坡 + 领队起始棋子立绘（全部复用现有色板与立绘）。
	var win := Panel.new()
	win.name = "StoryOverlayArt"
	win.custom_minimum_size = Vector2(0, 244)
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.clip_contents = true
	win.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(UiArt.COL_PAPER_HI, UiThemeConfig.radius("xl"), 0)
	)

	var sun := Panel.new()
	sun.name = "StoryOverlaySun"
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sun.offset_left = -140.0
	sun.offset_top = 30.0
	sun.offset_right = -72.0
	sun.offset_bottom = 98.0
	sun.add_theme_stylebox_override(
		"panel",
		UiArt.soft_panel_style(Color(UiArt.COL_YELLOW, 0.88), UiThemeConfig.radius("pill"), 0)
	)
	win.add_child(sun)

	var cloud := Panel.new()
	cloud.name = "StoryOverlayCloud"
	cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cloud.offset_left = 44.0
	cloud.offset_top = 46.0
	cloud.offset_right = 168.0
	cloud.offset_bottom = 76.0
	cloud.add_theme_stylebox_override(
		"panel",
		UiArt.soft_panel_style(Color(UiArt.COL_PAPER_HI, 0.92), UiThemeConfig.radius("pill"), 0)
	)
	win.add_child(cloud)

	var cloud_puff := Panel.new()
	cloud_puff.name = "StoryOverlayCloudPuff"
	cloud_puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud_puff.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cloud_puff.offset_left = 72.0
	cloud_puff.offset_top = 30.0
	cloud_puff.offset_right = 134.0
	cloud_puff.offset_bottom = 56.0
	cloud_puff.add_theme_stylebox_override(
		"panel",
		UiArt.soft_panel_style(Color(UiArt.COL_PAPER_HI, 0.92), UiThemeConfig.radius("pill"), 0)
	)
	win.add_child(cloud_puff)

	var hill_back := Panel.new()
	hill_back.name = "StoryOverlayHillBack"
	hill_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hill_back.anchor_left = 0.0
	hill_back.anchor_top = 1.0
	hill_back.anchor_right = 1.0
	hill_back.anchor_bottom = 1.0
	hill_back.offset_left = 0.0
	hill_back.offset_top = -104.0
	hill_back.offset_right = 0.0
	hill_back.offset_bottom = 0.0
	hill_back.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_LEAF, 0.32), UiThemeConfig.radius("xl"), 0)
	)
	win.add_child(hill_back)

	var hill_front := Panel.new()
	hill_front.name = "StoryOverlayHillFront"
	hill_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hill_front.anchor_left = 0.0
	hill_front.anchor_top = 1.0
	hill_front.anchor_right = 1.0
	hill_front.anchor_bottom = 1.0
	hill_front.offset_left = 220.0
	hill_front.offset_top = -66.0
	hill_front.offset_right = -56.0
	hill_front.offset_bottom = 0.0
	hill_front.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_LEAF, 0.52), UiThemeConfig.radius("xl"), 0)
	)
	win.add_child(hill_front)

	var shadow := TextureRect.new()
	shadow.name = "StoryOverlayShadow"
	shadow.texture = UiArt.soft_shadow()
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.set_anchors_preset(Control.PRESET_CENTER)
	shadow.offset_left = -72.0
	shadow.offset_top = 82.0
	shadow.offset_right = 72.0
	shadow.offset_bottom = 112.0
	win.add_child(shadow)

	_art_sprite = TextureRect.new()
	_art_sprite.name = "StoryOverlaySprite"
	_art_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_sprite.set_anchors_preset(Control.PRESET_CENTER)
	_art_sprite.offset_left = -94.0
	_art_sprite.offset_top = -102.0
	_art_sprite.offset_right = 94.0
	_art_sprite.offset_bottom = 98.0
	win.add_child(_art_sprite)
	return win


func _apply_art() -> void:
	var sky := UiArt.COL_PAPER_HI.lerp(_accent, 0.24)
	_art_window.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(sky, UiThemeConfig.radius("xl"), 0)
	)
	_speaker_dot.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(_accent, UiThemeConfig.radius("pill"), 0)
	)
	var tex: Texture2D = null
	if _art_unit_id != "":
		tex = UnitSprites.load_idle_texture(_art_unit_id)
	_art_sprite.texture = tex
	_art_sprite.texture_filter = UnitArtFlat.filter_for(tex)
	_art_sprite.visible = tex != null


func _render() -> void:
	if _line_label == null:
		return
	_speaker_label.text = _speaker
	_speaker_row.visible = _speaker != ""
	_line_label.text = current_line()
	var last := _index >= _lines.size() - 1
	_btn_cta.text = _cta if last else I18n.t("story_overlay.cta_next")
	_hint_label.text = (
		I18n.t("story_overlay.hint_last") if last else I18n.t("story_overlay.hint_next")
	)
	_render_dots()


func _render_dots() -> void:
	for child in _dots_box.get_children():
		_dots_box.remove_child(child)
		## 摘下的只是无信号的小圆点，立刻释放：翻页/重开不留孤儿节点。
		child.free()
	for i in _lines.size():
		var dot := Panel.new()
		dot.name = "StoryDot%d" % i
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var active := i == _index
		dot.custom_minimum_size = Vector2(28 if active else 12, 12)
		dot.add_theme_stylebox_override(
			"panel",
			UiArt.soft_panel_style(
				_accent if active else UiArt.COL_PAPER_DEEP, UiThemeConfig.radius("pill"), 0
			)
		)
		_dots_box.add_child(dot)
