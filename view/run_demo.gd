extends Control

## 界面契约演示：商店 / 上阵 / 战场 / 结算四屏对齐美化稿。

signal exit_to_title
signal replay_requested

## —— 手感调参区（改这里就够了）——
## 一拍多少秒：0.9 ≈ 每回合 8~35 秒；想更快就 0.7，想看清每个动作就 1.2
const BEAT_INTERVAL_SEC := 0.9
## 技能横幅/气泡/高亮在高亮位上停留多久（秒），独立于拍长
const SKILL_HOLD_SEC := 1.4
## 跳字（伤害/治疗数字）停留多久
const FLOAT_HOLD_SEC := 0.8
const GOLD_WET_TOWEL := true
## 反馈调度给的是「帧数」级屏震；换算成像素后由 VfxPlayer 用衰减曲线摇棋盘
const SHAKE_PX_PER_FRAME := 1.8

const UNIT_COLORS := {
	"snore_cotton": Color("F5D15A"),
	"possum_flop": Color("9A8378"),
	"hamster_cheek": Color("EE8640"),
	"corgi_wiggle": Color("B5784E"),
	"otter_towel": Color("7EC8C4"),
	"sparrow_chorus": Color("7DAF5A"),
	"shiba_sigh": Color("E8A54B"),
	"snakehead_guard": Color("4E7A5A"),
	"capybara_drift": Color("C98E5A"),
	"fox_envy": Color("E0703C"),
	"owl_tilt": Color("D9C8A8"),
	"whale_float": Color("6E8FB0"),
}

const COL_PAPER := Color("FFF3DC")
const COL_INK := Color("3B2A28")
const COL_WOOD := Color("6A4338")
const COL_ACCENT := Color("EE8640")
const COL_TEAL := Color("7EC8C4")
const COL_PINK := Color("F29AA8")
## 战斗相位「退出战斗」入口与确认弹层；逻辑在 view/battle_exit.gd
const BATTLE_EXIT_SCRIPT := preload("res://view/battle_exit.gd")

var pending_leader_id: String = ""
var pending_resume_snapshot: Dictionary = {}
## 每日挑战：非空 = 日期键 YYYY-MM-DD（换日期 seed、不写主线 run 槽、只记 meta.daily_best）。
var pending_daily_date: String = ""
var _daily_date: String = ""
var _catalog: UnitCatalog
var _run: RunLoop
var _save_bridge: RunSaveBridge
var _run_end_recorded: bool = false
var _hooks: AnimHooks
var _feedback: FeedbackScheduler
var _shell: IosShell
var _event_cursor: int = 0
var _playing: bool = false
var _beat_timer: float = 0.0
var _speed: float = 1.0
var _selected_bench: int = -1
var _selected_field: int = -1
var _idle_textures: Dictionary = {}
var _fx: BattleFx = BattleFx.new()
## 攻击冲刺：只动 sprite.position，不碰任何战斗数值
var _lunge: AttackLunge = AttackLunge.new()
var _vfx: VfxPlayer = VfxPlayer.new()  ## 技能特效：id 来自 data/skills 的 vfx

var _root: Control
var _canvas: LogicalCanvas
var _hud_layer: Control
var _hud_bar: HudBar
## HUD 置顶延迟标记：避免在父节点整理子节点途中同步 move_child
var _hud_raise_queued: bool = false
## 顶部常驻环形功能菜单（圆形主按钮 + 环形散开的圆钮）；逻辑在 view/top_menu.gd
var _top_menu: TopMenu
var _shop_sheet: ShopSheet
var _shop_panel: VBoxContainer
var _shop_card: PanelContainer
var _btn_sell: Button
var _event_card: PanelContainer
var _event_row: HBoxContainer
var _event_label: Label
var _btn_accept_event: Button
var _btn_skip_event: Button
var _shop_row: HBoxContainer
var _shop_actions: HBoxContainer
var _btn_shop_cta: Button
var _shop_bench_row: Container
var _enemy_slots: Dictionary = {}
var _player_slots: Dictionary = {}
var _log: RichTextLabel
var _log_lines: Array[String] = []
var _log_card: PanelContainer
var _log_enabled: bool = true
var _btn_log: Button
var _sfx: Sfx
var _settle_key: String = ""
var _battle_bar: HBoxContainer
var _btn_pause: Button
var _btn_speed: Button
var _settle_panel: VBoxContainer
var _settle_card: PanelContainer
var _modal_layer: CenterContainer
var _modal_dim: ColorRect
var _settle_title: Label
var _settle_note: Label
var _settle_btn: Button
var _pause_panel: VBoxContainer
var _pause_card: PanelContainer
var _paused: bool = false
var _board_wrap: Control
var _board_block: Control
var _bench_dock: Panel
var _battle_dock: Panel
var _enemy_wrap: Control
var _enemy_side_label: Label
var _player_side_label: Label
var _highlight: Dictionary = {}
var _status_overlay: Dictionary = {}  ## side:slot → PackedStringArray 标签
var _bubble_text: Dictionary = {}
var _bubble_ttl: Dictionary = {}
var _float_text: Dictionary = {}
var _float_ttl: Dictionary = {}
var _skill_banner: SkillBanner
var _skill_stage: CenterContainer
var _skill_info: RunDemoSkillInfo
## 开战前一瞬的站位快照（slot → 棋子 uid）：阵亡棋子被创可贴规则送回备战席后，
## 靠它把「原本站这格的是哪只」画成幽灵格，不然棋盘空得像棋子丢了。
var _pre_battle_field: Dictionary = {}
## 四屏切换 / 商店视图 / 文案 / 战场播放：run_demo 只做接线，细节在各自脚本里
var _phase: RunDemoPhase
var _shop_view: RunDemoShopView
var _copy: RunDemoCopy
var _playback: RunDemoBattlePlayback
## 战斗相位「退出战斗」入口与确认弹层；逻辑在 view/battle_exit.gd
var _battle_exit: RefCounted
## 买饰品的自动穿戴提示条（2.5s 淡出）；逻辑在 view/item_equip_toast.gd
var _toast: ItemEquipToast
## 局中叙事节拍：触发逻辑 view/story_beats.gd，非阻塞短条 view/story_beat_toast.gd
var _story_beats: StoryBeats
var _story_beat_toast: StoryBeatToast
## 新手引导（第一局）：遮罩挖洞 + 光圈 + 气泡；逻辑在 view/tutorial_overlay.gd
var _tutorial: TutorialOverlay
## 顶部「我方羁绊」条：已激活 / 差 1 / 详情 / 首次凑成横幅；逻辑在 view/synergy_bar.gd
var _synergy_bar: SynergyBar


func _ready() -> void:
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_run = RunLoop.new(_catalog)
	_save_bridge = RunSaveBridge.new()
	_save_bridge.setup(self)
	_hooks = AnimHooks.new()
	_feedback = FeedbackScheduler.new()
	_shell = IosShell.new()
	_save_bridge.apply_settings()
	_sfx = Sfx.new()
	add_child(_sfx)
	_copy = RunDemoCopy.new()
	_copy.setup(self)
	_shop_view = RunDemoShopView.new()
	_shop_view.setup(self)
	_playback = RunDemoBattlePlayback.new()
	_playback.setup(self)
	_phase = RunDemoPhase.new()
	_phase.setup(self)
	_battle_exit = BATTLE_EXIT_SCRIPT.new()
	_battle_exit.setup(self)
	_vfx.panel_provider = Callable(_playback, "side_slot_panel")
	add_child(_vfx)
	_log_enabled = DebugOptions.battle_log_enabled()
	_cache_idle_textures()
	_build_ui()
	_synergy_bar = SynergyBar.new()
	_synergy_bar.setup(_root, _catalog)
	## 旋转 / 分屏 / 外接屏变化时，按新的真实安全区重算内缩。
	get_viewport().size_changed.connect(_apply_safe_insets)
	_skill_info = RunDemoSkillInfo.new()
	_skill_info.setup(_canvas, self)  ## 技能说明浮层，勿再堆进本文件
	## 顶部菜单：圆形主按钮 + 环形散开的圆钮，整层压在 HUD / 弹层 / 技能说明之上；
	## 任何相位（商店/布阵/战斗/结算）都常驻可见。
	_top_menu = TopMenu.new()
	_top_menu.setup(self)
	_top_menu.build(_hud_layer)
	_tutorial = TutorialOverlay.new()
	_tutorial.setup(self)
	_hud_layer.add_child(_tutorial)
	_canvas.child_order_changed.connect(_queue_keep_hud_on_top)
	_keep_hud_on_top()
	_daily_date = pending_daily_date
	_save_bridge.start_or_resume(pending_resume_snapshot, pending_leader_id)


func start_daily(date_key: String, leader_id: String, stage_id: String) -> void:
	## 每日挑战开局（标题页预建实例直接复用）：固定日期 seed + 关卡表 + 带队人。
	_daily_date = date_key
	if stage_id != "" and stage_id != _run._stage_id:
		_run.load_stage_tables(stage_id)
	_save_bridge.start_or_resume({}, leader_id)


func _cache_idle_textures() -> void:
	_idle_textures.clear()
	for unit_id in RunLoop.lean_unit_ids():
		var tex := UnitSprites.load_idle_texture(unit_id)
		if tex != null:
			_idle_textures[unit_id] = tex


func _process(delta: float) -> void:
	## 屏震：幅度递减曲线在 VfxImpact 里，这里只推进一次计时
	_vfx.tick_shake(delta)
	_skill_banner.tick(delta)
	_toast.tick(delta)
	_story_beat_toast.tick(delta)
	RunDemoBattleFeed.tick_bubbles(_bubble_text, _bubble_ttl, delta)
	RunDemoBattleFeed.tick_bubbles(_float_text, _float_ttl, delta)
	var phase := int(_run.snapshot()["phase"])
	if phase == RunLoop.Phase.BATTLE and _fx.advance(delta, _speed):
		_refresh_battle_cards()
	if phase != RunLoop.Phase.BATTLE:
		return
	if not _playing or _paused:
		return
	var dt := delta * _speed
	## 施法前摇 → strike：只推进表现层计时（sim 已经在拍首结算完，不在这里步进）。
	_playback.advance(dt, 1.0)
	_beat_timer += dt
	if not _playback.beat_ready(_beat_timer, BEAT_INTERVAL_SEC):
		return
	_beat_timer = 0.0
	_playback.step_once()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_set_speed(1.0)
			KEY_2:
				_set_speed(2.0)
			KEY_3:
				_set_speed(3.0)
			KEY_P:
				if int(_run.snapshot()["phase"]) == RunLoop.Phase.BATTLE:
					_toggle_pause()
			KEY_F1:
				_toggle_log()
			KEY_M:
				_save_bridge.toggle_sfx_muted()


func _apply_safe_insets(insets_override: Dictionary = {}) -> void:
	## 安全区只交给逻辑画布整体缩放/平移：画布内固定逻辑坐标（720×1560）一律不变。
	## 绝不 offset _root —— 那会把整屏内容推下刘海高度、底部操作栏被推出视口（真机整块消失）。
	if _canvas == null:
		return
	_canvas.set_safe_insets(
		insets_override if not insets_override.is_empty() else DisplayLayout.current_insets()
	)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiArt.use_flat_filter(self)
	UiArt.apply_theme_config(self)
	## L0 背景层：森林底图铺满视口（cover，不拉伸变形），独立于战斗模块/画布缩放。
	var bg := UiArt.make_background()
	bg.name = "PaperBg"
	add_child(bg)
	## L1 固定逻辑画布 720×1560：整体等比缩放并居中，内部全部逻辑像素定位。
	_canvas = LogicalCanvas.new()
	_canvas.name = "LogicalCanvas"
	add_child(_canvas)
	_root = Control.new()
	_root.name = "SafeRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.set_safe_insets(DisplayLayout.current_insets())

	## 结算/暂停时压一层薄幕，让弹卡成为焦点，同时挡住背后的误点。
	## 遮罩挂在逻辑画布下，但外扩到宿主视口（register_host_bleed），避免 letterbox 露缝。
	_modal_dim = ColorRect.new()
	_modal_dim.name = "ModalDim"
	_modal_dim.color = Color(UiArt.COL_SHADOW, 0.58)
	_modal_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_dim.visible = false
	_canvas.add_child(_modal_dim)
	_canvas.register_host_bleed(_modal_dim)

	## 模态层：结算/暂停卡居中覆盖，不参与任何流式排版
	_modal_layer = CenterContainer.new()
	_modal_layer.name = "ModalLayer"
	_modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_modal_layer)
	_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	## 顶部 HUD 单独一层：压在结算/暂停压暗层与弹卡之上，顶部信息在弹窗出现时也常驻可见、不被盖。
	_hud_layer = Control.new()
	_hud_layer.name = "HudLayer"
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_hud_layer)
	_hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	## 确认弹层放在 HUD 层最底下：遮罩盖住棋盘/商店，HUD 与顶部菜单按钮仍压在上面
	_battle_exit.build(_hud_layer)
	_hud_bar = HudBar.new()
	_hud_bar.build(_hud_layer)
	RunDemoLayout.place(_hud_bar, RunDemoLayout.HUD_RECT)
	_toast = ItemEquipToast.make()
	_canvas.add_child(_toast)
	_story_beats = StoryBeats.new()
	_story_beat_toast = StoryBeatToast.make()
	_canvas.add_child(_story_beat_toast)

	## —— 棋盘（商店 / 战斗共用）：自包含战斗模块，固定逻辑像素定位（见 ArenaBoard） ——
	var arena: Dictionary = (
		ArenaBoard
		. build(
			_root,
			{
				"enemy_press": _on_enemy_slot_pressed,
				"enemy_long_press": _on_enemy_slot_long_press,
				"player_press": _on_player_board_pressed,
				"player_long_press": _on_player_slot_long_press,
			}
		)
	)
	_board_block = arena["root"]
	_enemy_slots = arena["enemy_slots"]
	_player_slots = arena["player_slots"]
	_enemy_wrap = arena["enemy_wrap"]
	_enemy_side_label = arena["enemy_label"]
	_player_side_label = arena["player_label"]
	## 技能横幅常驻在竞技场中缝：空场时显示 VS 回合胶囊，施放时炸开技能名
	_skill_stage = arena["skill_stage"]
	_skill_banner = SkillBanner.new()
	_skill_banner.build(_skill_stage, SKILL_HOLD_SEC)

	## 商店整屏木框
	_shop_sheet = ShopSheet.new()
	(
		_shop_sheet
		. build(
			_root,
			{
				"on_reroll": _on_reroll,
				"on_auto": _on_auto_place,
				"on_sell": _on_sell,
				"on_cta": _on_shop_cta,
				"on_accept": _on_accept_event,
				"on_skip": _on_skip_event,
			}
		)
	)
	_shop_card = _shop_sheet.card
	_shop_panel = _shop_sheet.body
	_shop_row = _shop_sheet.offers_row
	_shop_actions = _shop_sheet.action_row
	_btn_sell = _shop_sheet.sell
	_btn_shop_cta = _shop_sheet.go
	_shop_bench_row = _shop_sheet.bench_row
	_event_card = _shop_sheet.event_panel
	_event_row = _shop_sheet.event_row
	_event_label = _shop_sheet.event_label
	_btn_accept_event = _shop_sheet.accept
	_btn_skip_event = _shop_sheet.skip
	RunDemoLayout.place(_shop_card, RunDemoLayout.SHOP_RECT)

	_log_card = PanelContainer.new()
	_log_card.name = "BattleLog"
	_log_card.add_theme_stylebox_override("panel", UiArt.flat_style("panel_flat", 12, 8, 12, 8))
	_root.add_child(_log_card)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.clip_contents = true
	_log.custom_minimum_size = Vector2(0, 62)
	_log.add_theme_font_size_override("normal_font_size", UiThemeConfig.font_size("caption"))
	_log.add_theme_color_override("default_color", Color(UiArt.COL_INK, 0.78))
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_card.add_child(_log)
	RunDemoLayout.place(_log_card, RunDemoLayout.LOG_RECT)

	_battle_dock = Panel.new()
	_battle_dock.name = "BattleDock"
	_battle_dock.add_theme_stylebox_override("panel", UiArt.frost_style(0))
	_battle_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_dock.visible = false
	_root.add_child(_battle_dock)
	RunDemoLayout.place(_battle_dock, RunDemoLayout.BATTLE_DOCK_RECT)
	_battle_bar = HBoxContainer.new()
	_battle_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_battle_bar.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	_root.add_child(_battle_bar)
	_btn_pause = Button.new()
	_btn_pause.text = I18n.t("battle.pause")
	_btn_pause.custom_minimum_size = Vector2(104, 44)
	_btn_pause.pressed.connect(_toggle_pause)
	UiArt.set_button_icon(_btn_pause, "pause")
	UiArt.style_button(_btn_pause, "ghost_light")
	_battle_bar.add_child(_btn_pause)
	_btn_speed = Button.new()
	_btn_speed.text = "×1"
	_btn_speed.tooltip_text = I18n.t("battle.speed_tooltip")
	_btn_speed.custom_minimum_size = Vector2(88, 44)
	_btn_speed.pressed.connect(_on_speed_pressed)
	UiArt.set_button_icon(_btn_speed, "speed")
	UiArt.style_button(_btn_speed, "ghost_light")
	_battle_bar.add_child(_btn_speed)
	_btn_log = Button.new()
	_btn_log.text = I18n.t("battle.log")
	_btn_log.custom_minimum_size = Vector2(104, 44)
	_btn_log.pressed.connect(_toggle_log)
	UiArt.set_button_icon(_btn_log, "log")
	UiArt.style_button(_btn_log, "ghost_light")
	_btn_log.visible = DebugOptions.is_debug_build() or _log_enabled
	_battle_bar.add_child(_btn_log)
	RunDemoLayout.place(_battle_bar, RunDemoLayout.BATTLE_BAR_RECT)

	_settle_card = PanelContainer.new()
	_settle_card.add_theme_stylebox_override("panel", UiArt.paper_style(24, 1.0))
	_settle_card.custom_minimum_size = Vector2(540, 0)
	_settle_card.visible = false
	_modal_layer.add_child(_settle_card)
	_settle_panel = VBoxContainer.new()
	_settle_panel.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_settle_card.add_child(_settle_panel)
	var kicker := Label.new()
	kicker.text = I18n.t("settle.kicker")
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	kicker.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	_settle_panel.add_child(kicker)
	_settle_title = Label.new()
	_settle_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settle_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	_settle_title.add_theme_color_override("font_color", UiArt.COL_INK)
	_settle_panel.add_child(_settle_title)
	_settle_note = Label.new()
	_settle_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settle_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settle_note.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_settle_note.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	_settle_panel.add_child(_settle_note)
	RunBattleAwards.build(_settle_panel)
	StorySettlePanel.build(_settle_panel)
	_settle_btn = Button.new()
	_settle_btn.name = "SettlePrimaryBtn"
	_settle_btn.custom_minimum_size = Vector2(220, 54)
	_settle_btn.pressed.connect(_on_settle_pressed)
	UiArt.set_button_icon(_settle_btn, "back")
	UiArt.style_button(_settle_btn, "primary")
	var settle_row := CenterContainer.new()
	settle_row.add_child(_settle_btn)
	_settle_panel.add_child(settle_row)
	RunEndChrome.build(_settle_panel, _on_back_to_title)

	_pause_card = PanelContainer.new()
	_pause_card.add_theme_stylebox_override("panel", UiArt.paper_style(16, 0.97))
	_pause_card.custom_minimum_size = Vector2(460, 0)
	_pause_card.visible = false
	_modal_layer.add_child(_pause_card)
	_pause_panel = VBoxContainer.new()
	_pause_panel.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	_pause_card.add_child(_pause_panel)
	var pause_title := Label.new()
	pause_title.text = I18n.t("battle.pause")
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	pause_title.add_theme_color_override("font_color", UiArt.COL_INK)
	_pause_panel.add_child(pause_title)
	var btn_resume := Button.new()
	btn_resume.text = I18n.t("battle.resume")
	btn_resume.custom_minimum_size = Vector2(0, 50)
	btn_resume.pressed.connect(_on_resume_from_pause)
	UiArt.set_button_icon(btn_resume, "go")
	UiArt.style_button(btn_resume, "primary")
	_pause_panel.add_child(btn_resume)
	var btn_forfeit := Button.new()
	btn_forfeit.text = I18n.t("battle.forfeit")
	btn_forfeit.tooltip_text = I18n.t("battle.forfeit_tooltip")
	btn_forfeit.custom_minimum_size = Vector2(0, 48)
	btn_forfeit.pressed.connect(_on_forfeit_battle)
	UiArt.set_button_icon(btn_forfeit, "exit")
	UiArt.style_button(btn_forfeit, "paper")
	_pause_panel.add_child(btn_forfeit)

	_board_wrap = _board_block


func _queue_keep_hud_on_top() -> void:
	## child_order_changed 可能在父节点正在整理子节点时发出（技能说明 move_to_front），
	## 此时同步 move_child 会报「parent busy」，所以延迟到空闲再挪。
	if _hud_raise_queued:
		return
	_hud_raise_queued = true
	call_deferred("_keep_hud_on_top")


func _keep_hud_on_top() -> void:
	## 顶部常驻：技能说明等浮层会 move_to_front，HUD 层每次都重新回到画布最上层。
	_hud_raise_queued = false
	if _canvas == null or _hud_layer == null or _hud_layer.get_parent() != _canvas:
		return
	var last := _canvas.get_child_count() - 1
	if _hud_layer.get_index() != last:
		_canvas.move_child(_hud_layer, last)


func _refresh_phase() -> void:
	## 测试与截图脚本的公开入口；四屏切换的实体在 run_demo_phase.gd。
	_phase.refresh()
	_sync_story_beats()
	_save_bridge.save_breakpoint()


func _sync_story_beats() -> void:
	## 局中叙事节拍：只读 run 快照，播不挡操作的短条（文案在 data/story/beats.json）。
	## 放在 _phase.refresh() 之后，这样首次凑成羁绊横幅已在播时短条能自动避让。
	if _story_beats == null or _story_beat_toast == null:
		return
	var phase := int(_run.snapshot()["phase"])
	var won := bool(_run.settle_info().get("won", false))
	for beat in _story_beats.on_phase(_run, phase, _catalog, won):
		_story_beat_toast.show_beat(beat, _story_beat_top_y())


func queue_unlock_toasts(ids: Array) -> void:
	## 局外解锁（图鉴「手记」彩蛋）新解锁提示：复用叙事节拍短条（非阻塞、2.8s 淡出、可点掉）。
	## 只在 RUN_CLEAR / RUN_OVER 结算相位由 RunSaveBridge 触发；文案只读 UnlockTable 数据。
	if _story_beat_toast == null:
		return
	for raw_id in ids:
		var entry := UnlockTable.entry(str(raw_id))
		if entry.is_empty():
			continue
		(
			_story_beat_toast
			. show_beat(
				{
					"key": "unlock:%s" % str(entry.get("id", "")),
					"speaker": I18n.t("story.unlock_speaker"),
					"line": I18n.t("story.unlock_line", {"title": str(entry.get("title", ""))}),
				},
				_story_beat_top_y()
			)
		)


func _story_beat_top_y() -> float:
	## 短条压在羁绊条下沿与棋盘上沿之间的空白带；羁绊横幅同时在播就下移一格避让。
	var phase := int(_run.snapshot()["phase"])
	var bar_bottom := SynergyBar.SHOP_RECT.end.y
	if phase != RunLoop.Phase.SHOP:
		bar_bottom = SynergyBar.LINEUP_RECT.end.y
	var top := bar_bottom + 2.0
	if _synergy_bar != null and _synergy_bar.is_banner_active():
		top += 72.0
	return top


func restore_run(state: Dictionary) -> bool:
	## 从断点快照恢复（外壳预建好 run_demo 后走这里）；失败返回 false。
	return _save_bridge.restore(state)


func _refresh_lineup_field_cards() -> void:
	LineupCards.refresh_player(
		_run,
		_player_slots,
		_catalog,
		_idle_textures,
		_pre_battle_field,
		_selected_field,
		_selected_bench >= 0
	)
	_refresh_lineup_enemy_cards()


func _refresh_lineup_enemy_cards() -> void:
	LineupCards.refresh_enemy(_run, _enemy_slots, _catalog, _idle_textures)


func _paint_idle_card(
	panel: PanelContainer, unit_id: String, hp: int, max_hp: int, star: int = 1
) -> void:
	IdleCardPainter.paint(panel, unit_id, hp, max_hp, star, _catalog, _idle_textures)


func _on_accept_event() -> void:
	if _run.accept_shop_event():
		var ev: Dictionary = _run.shop_event()
		_append_log(
			RunDemoCopy.accept_event_log(RunDemoCopy.event_name(ev), RunDemoCopy.event_summary(ev))
		)
		_story_echo(ev, true)
		_refresh_phase()
	else:
		_append_log(I18n.t("battle.oplog.accept_fail"))


func _on_skip_event() -> void:
	if _run.skip_shop_event():
		_append_log(I18n.t("battle.oplog.skip_event"))
		_story_echo(_run.shop_event(), false)
		_refresh_phase()
	else:
		_append_log(I18n.t("battle.oplog.skip_fail"))


func _on_buy(index: int) -> void:
	if not _run.buy_shop_slot(index):
		_append_log(I18n.t("battle.oplog.buy_fail"))
		return
	## 饰品：买入即自动穿戴（规则在 sim/run_memory.gd:auto_equip_item），这里只出提示条
	var equip: Dictionary = _run.last_item_equip
	if not equip.is_empty():
		_toast_show(
			RunDemoCopy.item_equip_line(equip, _catalog), RunDemoCopy.item_equip_cost_line(equip)
		)
		_append_log(RunDemoCopy.item_equip_log(equip, _catalog))
		_clear_selection()
		_refresh_phase()
		return
	_selected_bench = _run.bench_count() - 1
	if _selected_bench < 0:
		for slot in Board.SLOT_COUNT:
			if _run.field_unit_id(slot) != "":
				_selected_field = slot
	_append_log(I18n.t("battle.oplog.bought_hint"))
	## 买到后只选中，不弹详情浮层；若面板还开着（面板内买入）一并关掉
	if _skill_info != null:
		_skill_info.close_panel()
	_refresh_phase()


func _on_auto_place() -> void:
	var placed := _run.auto_place_best()  ## 只填空位，不拆已有阵型
	_clear_selection()
	_refresh_phase()
	if placed > 0:
		_sfx.play("click")
	else:
		_toast_show(I18n.t("battle.auto_place_empty_toast"))


func _on_sell() -> void:
	if _skill_info != null and _skill_info.panel.is_open():
		return
	var price := 0
	if _selected_field >= 0 and _run.field_unit_id(_selected_field) != "":
		price = _run.sell_price_for("field", _selected_field)
		if not _run.sell_field(_selected_field):
			_append_log(I18n.t("battle.oplog.sell_fail"))
			return
	elif _selected_bench >= 0:
		price = _run.sell_price_for("bench", _selected_bench)
		if not _run.sell_bench(_selected_bench):
			_append_log(I18n.t("battle.oplog.sell_fail"))
			return
	else:
		_append_log(I18n.t("battle.oplog.pick_before_sell"))
		return
	_sfx.play("coin")
	_append_log(I18n.t("battle.oplog.sold", {"price": price}))
	_clear_selection()
	_refresh_phase()


func _on_reroll() -> void:
	if _run.reroll_shop():
		_append_log(I18n.t("battle.oplog.reroll"))
		_refresh_phase()
	else:
		_append_log(I18n.t("battle.oplog.reroll_fail"))


func _clear_selection() -> void:
	_selected_bench = -1
	_selected_field = -1
	if _skill_info != null:
		_skill_info.close_panel()


func _on_shop_cta() -> void:
	## 商店主 CTA（不再进 LINEUP 中间页）：
	##   场上无棋 → 一键上阵（和旧次按钮一致，不受事件待处理约束）；
	##   场上有棋 → 开始本回合（事件须先接受/跳过，直接开战）。
	if not RunDemoShopView.has_field_unit(_run):
		_on_auto_place()
		return
	if not _run.shop_event_resolved():
		_event_label.text = I18n.t("battle.event_block_go")
		_shop_sheet.refresh_event_label_scroll()
		return
	_on_fight()


func _on_bench_pressed(index: int) -> void:
	if _skill_info != null and _skill_info.panel.is_open():
		return  ## 详情浮层打开时底层棋子不可点（遮罩之外的脚本路径也拦住）
	if _selected_bench >= 0 and _selected_bench != index and _selected_bench < _run.bench_count():
		if str(_run.bench_piece(_selected_bench).get("unit_id", "")) == "":
			if _run._equip_bench_loose_item(_selected_bench, index):
				_clear_selection()
				_refresh_phase()
				return
			_item_equip_refused_hint(_selected_bench, _run.bench_piece(index))
	## 再点同一只：取消选中并关闭说明（与棋盘「先点再点」一致）
	if _selected_bench == index:
		_clear_selection()
		_refresh_selection_chrome()
		return
	var intent: Dictionary = RunDemoGestures.resolve_bench_piece_press(index)
	_selected_field = -1
	_selected_bench = int(intent.get("bench", index))
	_refresh_selection_chrome()


func _item_equip_refused_hint(item_index: int, target_piece: Dictionary) -> void:
	## 手动把散件丢到装不上的地方：给一句明确提示，否则点了毫无反应，像坏了。
	if not _run._is_loose_item(_run.bench_piece(item_index)):
		return
	if str(target_piece.get("unit_id", "")) != "" and str(target_piece.get("item_id", "")) != "":
		_toast_show(RunDemoCopy.item_slot_full_line())
	else:
		_toast_show(RunDemoCopy.item_needs_unit_line())


func _toast_show(line: String, cost_line: String = "") -> void:
	## 商店相位压在 HUD 下方；上阵相位改压在中间「VS」条上，别盖住「先点再点」的布局说明。
	var top_y := ItemEquipToast.DEFAULT_TOP
	if int(_run.snapshot()["phase"]) != RunLoop.Phase.SHOP:
		## toast 在固定逻辑画布内用逻辑像素；global 坐标含画布缩放，先换算回逻辑空间
		var stage_xf := (
			_canvas.get_global_transform().affine_inverse() * _skill_stage.get_global_transform()
		)
		top_y = stage_xf.origin.y - 1.0
	_toast.show_line(line, top_y, cost_line)


func _on_bench_empty_pressed() -> void:
	if _skill_info != null and _skill_info.panel.is_open():
		return
	var intent: Dictionary = RunDemoGestures.resolve_bench_empty_press(_selected_field)
	if str(intent.get("op", "")) != "recall":
		return
	if _run.recall_field_to_bench(int(intent["slot"])):
		_clear_selection()
		_refresh_phase()
	else:
		_toast_show(I18n.t("battle.bench_full_toast"))


func _on_enemy_slot_pressed(_slot: int) -> void:
	## 短按敌方棋子：不能选中也不能动布阵，什么都不做（只读详情走长按）。
	pass


func _on_player_board_pressed(slot: int) -> void:
	_on_player_slot_pressed(slot)


func _on_board_slot_pressed(is_player: bool, slot: int) -> void:
	## 短按语义入口（测试与截图脚本可直接调）；正式点击走上面两个入口。
	if is_player:
		_on_player_board_pressed(slot)
	else:
		_on_enemy_slot_pressed(slot)


func _on_enemy_slot_long_press(slot: int) -> void:
	_on_board_slot_long_press(false, slot)


func _on_player_slot_long_press(slot: int) -> void:
	_on_board_slot_long_press(true, slot)


func _on_board_slot_long_press(is_player: bool, slot: int) -> void:
	## 长按棋盘格 = 开只读详情，不改选中、不落子。
	if _skill_info != null:
		_skill_info.open_slot_detail(is_player, slot)


func _on_player_slot_pressed(slot: int) -> void:
	var phase := int(_run.snapshot()["phase"])
	if phase != RunLoop.Phase.SHOP and phase != RunLoop.Phase.LINEUP:
		return
	if _skill_info != null and _skill_info.panel.is_open():
		return  ## 详情浮层打开时底层棋盘不可点
	var occupied := _run.field_unit_id(slot) != ""
	var intent: Dictionary = RunDemoGestures.resolve_field_press(
		_selected_bench, _selected_field, slot, occupied
	)
	match str(intent.get("op", "")):
		"place_bench":
			if _run.place_from_bench(int(intent["bench"]), int(intent["slot"])):
				_clear_selection()
				_refresh_phase()
			else:
				_item_equip_refused_hint(
					int(intent["bench"]), _run.field_piece(int(intent["slot"]))
				)
		"clear":
			_clear_selection()
			_refresh_phase()
		"swap":
			if _run.swap_field(int(intent["from"]), int(intent["to"])):
				_clear_selection()
				_refresh_phase()
		"move":
			if _run.move_field(int(intent["from"]), int(intent["to"])):
				_clear_selection()
				_refresh_phase()
		"select_field":
			if RunPhaseChrome.field_click_without_bench_action() == "select":
				_selected_bench = -1
				_selected_field = int(intent["slot"])
				_refresh_selection_chrome()
		_:
			pass


func _refresh_selection_chrome() -> void:
	## 选中变化只刷新高亮/出售可用；若详情浮层还开着（脚本直调路径）先关掉，不留残留模态。
	if _skill_info != null and _skill_info.panel.is_open():
		_skill_info.close_panel()
	var phase := int(_run.snapshot()["phase"])
	if phase == RunLoop.Phase.SHOP:
		_shop_view.rebuild_shop_bench()
		_shop_view.refresh_shop_actions()
	else:
		_copy.refresh_sell_button()
	_refresh_lineup_field_cards()


func _on_fight() -> void:
	## 商店 / 测试入口的开战：不再停 LINEUP 页，一步进 BATTLE。
	if int(_run.snapshot()["phase"]) == RunLoop.Phase.SHOP:
		if not RunDemoShopView.has_field_unit(_run):
			_toast_show(RunPhaseChrome.empty_field_fight_hint())
			return
		if not _run.go_to_lineup():
			return
	if not _run.can_begin_battle():
		_toast_show(RunPhaseChrome.empty_field_fight_hint())
		return
	if not _run.begin_battle():
		_toast_show(RunPhaseChrome.empty_field_fight_hint())
		return
	_pre_battle_field = LineupCards.snapshot_field(_run)
	_clear_selection()
	_event_cursor = 0
	_highlight.clear()
	_status_overlay.clear()
	_bubble_text.clear()
	_float_text.clear()
	_fx.clear()
	_playback.cancel_cast()
	_vfx.stop_shake()
	_fx.bind_battle(_run.battle())
	_refresh_phase()
	_append_log(I18n.t("battle.oplog.battle_start"))


func _present_event(ev: Dictionary) -> void:
	## 测试入口：单条战斗事件播放；实体在 run_demo_battle_playback.gd。
	_playback.present_event(ev)


func _refresh_battle_cards() -> void:
	## 测试入口：按 Battle 状态重画双方 5 格；实体在 run_demo_battle_playback.gd。
	_playback.refresh_cards()


func _on_back_to_title() -> void:
	RunEndChrome.handle_back_to_title(self)


func _on_settle_pressed() -> void:
	RunEndChrome.handle_settle_pressed(self)


func _toggle_log() -> void:
	## 只切显隐与按钮文案：不触发相位刷新（否则会重置事件游标并全量重放战斗历史）。
	_log_enabled = not _log_enabled
	if _btn_log != null:
		_btn_log.text = I18n.t("battle.log_on" if _log_enabled else "battle.log_off")
	var phase := int(_run.snapshot()["phase"])
	_log_card.visible = _log_enabled and RunPhaseChrome.shows_action_log(phase)
	_log.text = "\n".join(_log_lines)
	_append_log(I18n.t("battle.oplog.log_on" if _log_enabled else "battle.oplog.log_off"))


func _toggle_pause() -> void:
	if int(_run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		return
	_paused = true
	_playing = false
	_battle_bar.visible = false
	_pause_card.visible = true
	_append_log(I18n.t("battle.oplog.pause"))


func _on_resume_from_pause() -> void:
	if int(_run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		return
	_paused = false
	_playing = true
	_pause_card.visible = false
	_battle_bar.visible = true
	_btn_pause.text = I18n.t("battle.pause")
	_append_log(I18n.t("battle.oplog.resume"))


func _on_forfeit_battle() -> void:
	if not _run.forfeit_battle():
		_append_log(I18n.t("battle.oplog.forfeit_fail"))
		return
	_paused = false
	_playing = false
	_pause_card.visible = false
	_append_log(I18n.t("battle.oplog.forfeit"))
	_refresh_phase()


func _on_speed_pressed() -> void:
	if _speed < 1.5:
		_set_speed(2.0)
	elif _speed < 2.5:
		_set_speed(3.0)
	else:
		_set_speed(1.0)


func _set_speed(v: float) -> void:
	_speed = v
	## 五态代码动效跟战斗倍速同拍（×1/×2/×3 时呼吸/挤压/摊平一起加快）
	UnitMotion.speed_scale = v
	_btn_speed.text = "×%.0f" % _speed


func _append_log(line: String) -> void:
	if not _log_enabled:
		return
	_log_lines.append(line)
	while _log_lines.size() > 3:
		_log_lines.pop_front()
	_log.text = "\n".join(_log_lines)


func _story_echo(ev: Dictionary, accepted: bool) -> void:
	## 事件风味旁白（data/events 的 flavor_accept / flavor_skip）：只出一条 toast + 日志，
	## 不改按钮、机制与事件条；没有 flavor 就什么都不做。
	var flavor := StoryCopy.event_flavor(str(ev.get("id", "")), accepted)
	if flavor == "":
		return
	_toast_show(flavor)
	_append_log("[color=#2F7E7A]%s[/color]" % flavor)
