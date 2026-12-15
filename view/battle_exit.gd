class_name BattleExit
extends RefCounted

## 战斗相位「退出战斗」入口：HUD 右上角小按钮 + 确认弹层（继续战斗 / 退出回首页）。
## 不直接丢进度：点按钮先暂停播放并弹确认；退出复用既有 exit_to_title 出口回首页。

var _demo: Node
var _btn: Button
var _overlay: Control
var _open: bool = false
var _was_playing: bool = false


func setup(demo: Node) -> void:
	_demo = demo


func build(host: Control, hud: HBoxContainer) -> void:
	_btn = Button.new()
	_btn.name = "BtnBattleExit"
	_btn.text = ""
	_btn.tooltip_text = "退出战斗"
	_btn.custom_minimum_size = Vector2(48, 44)
	_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiArt.set_button_icon(_btn, "exit")
	UiArt.style_button(_btn, "paper")
	## 只留图标：图标放大到 20px，按钮不带「退出」文字
	_btn.add_theme_constant_override("icon_max_width", 20)
	_btn.pressed.connect(open)
	_btn.visible = false
	hud.add_child(_btn)

	_overlay = Control.new()
	_overlay.name = "BattleExitConfirm"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(_overlay)

	var dim := ColorRect.new()
	dim.name = "ExitConfirmDim"
	dim.color = Color(0.10, 0.07, 0.05, 0.42)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)

	var card := PanelContainer.new()
	card.name = "ExitConfirmCard"
	card.add_theme_stylebox_override("panel", UiArt.paper_style(16, 0.97))
	card.custom_minimum_size = Vector2(460, 0)
	center.add_child(card)

	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	card.add_child(panel)

	var title := Label.new()
	title.text = "退出战斗？"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	panel.add_child(title)

	var note := Label.new()
	note.text = "退出会回到首页，本趟冒险进度不保留。"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	note.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.66))
	panel.add_child(note)

	var resume := Button.new()
	resume.name = "BtnExitConfirmResume"
	resume.text = "继续战斗"
	resume.custom_minimum_size = Vector2(0, 50)
	resume.pressed.connect(close)
	UiArt.set_button_icon(resume, "go")
	UiArt.style_button(resume, "primary")
	panel.add_child(resume)

	var home := Button.new()
	home.name = "BtnExitConfirmHome"
	home.text = "回首页"
	home.custom_minimum_size = Vector2(0, 48)
	home.pressed.connect(_exit_home)
	UiArt.set_button_icon(home, "home")
	UiArt.style_button(home, "paper")
	panel.add_child(home)


func refresh(phase: int) -> void:
	var in_battle := phase == RunLoop.Phase.BATTLE
	if _btn != null:
		_btn.visible = in_battle
	if not in_battle and _open:
		close()


func is_confirm_open() -> bool:
	return _open


func entry_button() -> Button:
	return _btn


func confirm_layer() -> Control:
	return _overlay


func open() -> void:
	if _btn == null or _demo == null or _open:
		return
	if int(_demo._run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		return
	_open = true
	_was_playing = bool(_demo._playing)
	_demo._playing = false
	_overlay.visible = true


func close() -> void:
	if not _open:
		return
	_open = false
	_overlay.visible = false
	if int(_demo._run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
		_demo._playing = _was_playing


func _exit_home() -> void:
	close()
	## 复用整趟结束的「回标题」出口：发 exit_to_title，由 app_shell 清角色回首页。
	RunEndChrome.handle_back_to_title(_demo)
