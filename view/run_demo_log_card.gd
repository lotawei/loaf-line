class_name RunDemoLogCard
extends RefCounted

## 战斗底栏与操作流水日志（不参与流式排版）：
##   BattleLog（PanelContainer，LOG_RECT）→ RichTextLabel（bbcode，最多 3 行）
##   BattleDock（磨砂底） + BattleBar（暂停 / 倍速 / 日志 三个按钮，BATTLE_BAR_RECT）
## 显隐与日志清空按相位在 view/run_demo_phase.gd；这里只搭节点、接信号，并承载
## 日志开关与追加 —— run_demo.gd 自限 1000 行，别堆回去。
## build() 用 demo(Node) 直写成员：沿用 RunDemoModals 的既有模式
## （外部测试/脚本直接读 demo._log_card/_log/_log_lines/_log_enabled/_btn_log/
## _battle_dock/_battle_bar/_btn_pause/_btn_speed 字段，字段名不能改）。


static func build(demo: Node, root: Control) -> void:
	demo._log_enabled = DebugOptions.battle_log_enabled()
	_build_log_card(demo, root)
	_build_battle_bar(demo, root)


static func _build_log_card(demo: Node, root: Control) -> void:
	var card := PanelContainer.new()
	card.name = "BattleLog"
	card.add_theme_stylebox_override("panel", UiArt.flat_style("panel_flat", 12, 8, 12, 8))
	root.add_child(card)
	var log := RichTextLabel.new()
	log.bbcode_enabled = true
	log.scroll_following = true
	log.clip_contents = true
	log.custom_minimum_size = Vector2(0, 62)
	log.add_theme_font_size_override("normal_font_size", UiThemeConfig.font_size("caption"))
	log.add_theme_color_override("default_color", Color(UiArt.COL_INK, 0.78))
	log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(log)
	RunDemoLayout.place(card, RunDemoLayout.LOG_RECT)
	demo._log_card = card
	demo._log = log


static func _build_battle_bar(demo: Node, root: Control) -> void:
	var dock := Panel.new()
	dock.name = "BattleDock"
	dock.add_theme_stylebox_override("panel", UiArt.frost_style(0))
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.visible = false
	root.add_child(dock)
	RunDemoLayout.place(dock, RunDemoLayout.BATTLE_DOCK_RECT)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	root.add_child(bar)
	var btn_pause := Button.new()
	btn_pause.text = I18n.t("battle.pause")
	btn_pause.custom_minimum_size = Vector2(104, 44)
	btn_pause.pressed.connect(RunDemoModals.toggle_pause.bind(demo))
	UiArt.set_button_icon(btn_pause, "pause")
	UiArt.style_button(btn_pause, "ghost_light")
	bar.add_child(btn_pause)
	var btn_speed := Button.new()
	btn_speed.text = "×1"
	btn_speed.tooltip_text = I18n.t("battle.speed_tooltip")
	btn_speed.custom_minimum_size = Vector2(88, 44)
	btn_speed.pressed.connect(demo._on_speed_pressed)
	UiArt.set_button_icon(btn_speed, "speed")
	UiArt.style_button(btn_speed, "ghost_light")
	bar.add_child(btn_speed)
	var btn_log := Button.new()
	btn_log.name = "BtnLog"
	btn_log.text = I18n.t("battle.log")
	btn_log.custom_minimum_size = Vector2(104, 44)
	btn_log.pressed.connect(toggle.bind(demo))
	UiArt.set_button_icon(btn_log, "log")
	UiArt.style_button(btn_log, "ghost_light")
	btn_log.visible = DebugOptions.is_debug_build() or demo._log_enabled
	bar.add_child(btn_log)
	RunDemoLayout.place(bar, RunDemoLayout.BATTLE_BAR_RECT)
	demo._battle_dock = dock
	demo._battle_bar = bar
	demo._btn_pause = btn_pause
	demo._btn_speed = btn_speed
	demo._btn_log = btn_log


static func toggle(demo: Node) -> void:
	## 只切显隐与按钮文案：不触发相位刷新（否则会重置事件游标并全量重放战斗历史）。
	demo._log_enabled = not demo._log_enabled
	if demo._btn_log != null:
		demo._btn_log.text = I18n.t("battle.log_on" if demo._log_enabled else "battle.log_off")
	var phase := int(demo._run.snapshot()["phase"])
	demo._log_card.visible = demo._log_enabled and RunPhaseChrome.shows_action_log(phase)
	demo._log.text = "\n".join(demo._log_lines)
	append(demo, I18n.t("battle.oplog.log_on" if demo._log_enabled else "battle.oplog.log_off"))


static func append(demo: Node, line: String) -> void:
	if not demo._log_enabled:
		return
	demo._log_lines.append(line)
	while demo._log_lines.size() > 3:
		demo._log_lines.pop_front()
	demo._log.text = "\n".join(demo._log_lines)
