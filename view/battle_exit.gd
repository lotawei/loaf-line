class_name BattleExit
extends RefCounted

## 顶部环形菜单的离开确认：回主页 / 退出游戏都先弹确认（继续冒险 / 确认），不直接丢进度。
## 确认期间战斗播放暂停；继续冒险恢复原播放状态；回主页复用既有 exit_to_title 出口。
## 入口按钮已并进 view/top_menu.gd 的圆形环形菜单，这里只留确认弹层。

var _demo: Node
var _overlay: Control
var _title: Label
var _note: Label
var _resume_btn: Button
var _confirm_btn: Button
var _open: bool = false
var _kind: String = ""
var _open_phase: int = -1
var _was_playing: bool = false


func setup(demo: Node) -> void:
	_demo = demo


func build(host: Control) -> void:
	## 确认层放进 HUD 层最底下：遮罩盖住棋盘/商店，但 HUD 与顶部菜单按钮仍压在它上面。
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
	## 确认遮罩外扩到宿主视口，避免逻辑画布 letterbox 露缝
	if _demo != null:
		var canvas: LogicalCanvas = _demo.get("_canvas") as LogicalCanvas
		if canvas != null:
			canvas.register_host_bleed(dim)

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

	_title = Label.new()
	_title.name = "ExitConfirmTitle"
	_title.text = I18n.t("battle_exit.home_title")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	_title.add_theme_color_override("font_color", UiArt.COL_INK)
	panel.add_child(_title)

	_note = Label.new()
	_note.name = "ExitConfirmNote"
	_note.text = I18n.t("battle_exit.home_note")
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_note.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.66))
	panel.add_child(_note)

	_resume_btn = Button.new()
	_resume_btn.name = "BtnExitConfirmResume"
	_resume_btn.text = I18n.t("battle_exit.resume")
	_resume_btn.custom_minimum_size = Vector2(0, 50)
	_resume_btn.pressed.connect(close)
	UiArt.set_button_icon(_resume_btn, "go")
	UiArt.style_button(_resume_btn, "primary")
	panel.add_child(_resume_btn)

	_confirm_btn = Button.new()
	_confirm_btn.name = "BtnExitConfirmHome"
	_confirm_btn.text = I18n.t("battle_exit.home_confirm")
	_confirm_btn.custom_minimum_size = Vector2(0, 48)
	_confirm_btn.pressed.connect(_confirm)
	UiArt.set_button_icon(_confirm_btn, "home")
	UiArt.style_button(_confirm_btn, "paper")
	panel.add_child(_confirm_btn)


func refresh(phase: int) -> void:
	## 相位一旦换了（脚本直调 finish_battle / return_to_shop 等），旧确认层自动收起。
	if _open and phase != _open_phase:
		close()


func is_confirm_open() -> bool:
	return _open


func confirm_kind() -> String:
	return _kind


func confirm_layer() -> Control:
	return _overlay


func resume_button() -> Button:
	return _resume_btn


func confirm_button() -> Button:
	return _confirm_btn


func title_text() -> String:
	return _title.text if _title != null else ""


func open_home() -> void:
	_open_confirm("home")


func open_quit() -> void:
	_open_confirm("quit")


func _open_confirm(kind: String) -> void:
	if _demo == null or _overlay == null:
		return
	if not _open:
		_was_playing = bool(_demo._playing)
		_open_phase = int(_demo._run.snapshot()["phase"])
	_open = true
	_kind = kind
	_demo._playing = false
	if kind == "quit":
		_title.text = I18n.t("battle_exit.quit_title")
		_note.text = I18n.t("battle_exit.quit_note")
		_confirm_btn.text = I18n.t("battle_exit.quit_confirm")
		UiArt.set_button_icon(_confirm_btn, "exit")
	else:
		_title.text = I18n.t("battle_exit.home_title")
		_note.text = I18n.t("battle_exit.home_note")
		_confirm_btn.text = I18n.t("battle_exit.home_confirm")
		UiArt.set_button_icon(_confirm_btn, "home")
	UiArt.style_button(_confirm_btn, "paper")
	_overlay.visible = true


func close() -> void:
	if not _open:
		return
	_open = false
	if _overlay != null:
		_overlay.visible = false
	if _demo != null and int(_demo._run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
		_demo._playing = _was_playing


func _confirm() -> void:
	if not _open:
		return
	var kind := _kind
	_open = false
	if _overlay != null:
		_overlay.visible = false
	if kind == "quit":
		_quit_game()
		return
	## 复用整趟结束的「回标题」出口：发 exit_to_title，由 app_shell 清角色回首页。
	RunEndChrome.handle_back_to_title(_demo)


func _quit_game() -> void:
	var tree := _demo.get_tree() if _demo != null else null
	if tree != null:
		tree.quit()
