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
var _btn_fight: Button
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
var _shop_title: Label
var _btn_sell: Button
var _shop_hint: Label
var _event_card: PanelContainer
var _event_row: HBoxContainer
var _event_label: Label
var _btn_accept_event: Button
var _btn_skip_event: Button
var _shop_row: HBoxContainer
var _shop_actions: HBoxContainer
var _btn_go_lineup: Button
var _shop_bench_row: Container
var _lineup_panel: VBoxContainer
var _lineup_hint: Label
var _lineup_hint_chip: PanelContainer
var _lineup_notice: LineupNotice
var _bench_row: Container
var _bench_block: VBoxContainer
var _lineup_actions: HBoxContainer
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
	_save_bridge.start_or_resume(pending_resume_snapshot, pending_leader_id)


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
	RunDemoBattleFeed.tick_bubbles(_bubble_text, _bubble_ttl, delta)
	RunDemoBattleFeed.tick_bubbles(_float_text, _float_ttl, delta)
	var phase := int(_run.snapshot()["phase"])
	if phase == RunLoop.Phase.BATTLE and _fx.advance(delta, _speed):
		_refresh_battle_cards()
	if phase != RunLoop.Phase.BATTLE:
		return
	if not _playing or _paused:
		return
	_beat_timer += delta * _speed
	if _beat_timer < BEAT_INTERVAL_SEC:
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

	## —— 上阵屏动作区（棋盘复用下方 board） ——
	_lineup_panel = VBoxContainer.new()
	_lineup_panel.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_lineup_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(_lineup_panel)
	## 上阵页提示条 + 结算补位提示共用同一个固定高度的槽：
	## 提示条出现/收起只换内容，不改 _lineup_panel 高度 —— 否则第 2/3 回合棋盘会被顶下去、缩放跳变。
	var hint_slot := Control.new()
	hint_slot.name = "LineupHintSlot"
	hint_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lineup_panel.add_child(hint_slot)
	_lineup_hint = Label.new()
	_lineup_hint.text = RunPhaseChrome.lineup_deploy_hint()
	_lineup_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lineup_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lineup_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_lineup_hint.clip_text = true
	_lineup_hint.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	_lineup_hint.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.88))
	## 提示条不再直接飘在房间照片上：垫一层半透明纸片，墨色小字才有足够对比。
	## 纸片必须撑满整行 —— Label 开了 clip_text，最小宽度是 0，SHRINK 会被压成左侧一个小白点。
	_lineup_hint_chip = PanelContainer.new()
	_lineup_hint_chip.name = "LineupHintChip"
	_lineup_hint_chip.add_theme_stylebox_override(
		"panel", UiArt.flat_style("panel_flat", 10, 6, 10, 6)
	)
	_lineup_hint_chip.add_child(_lineup_hint)
	hint_slot.add_child(_lineup_hint_chip)
	_lineup_hint_chip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	## 结算自动补位的那句话（可点关闭）：幽灵格不画了，改在这里说明棋子去哪儿了。
	_lineup_notice = LineupNotice.make()
	hint_slot.add_child(_lineup_notice)
	_lineup_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lineup_notice.dismissed.connect(_sync_lineup_hint)
	hint_slot.custom_minimum_size = Vector2(
		0,
		ceilf(
			maxf(
				_lineup_hint_chip.get_combined_minimum_size().y,
				_lineup_notice.get_combined_minimum_size().y
			)
		)
	)
	_sync_lineup_hint()
	RunDemoLayout.place(_lineup_panel, RunDemoLayout.HINT_RECT)

	## —— 棋盘（上阵 / 战场共用）：自包含战斗模块，固定逻辑像素定位（见 ArenaBoard） ——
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
	## 上阵屏下半部统一深色磨砂塢：备战席 + 底部动作同垫一块暖墨底，浅纸字与浅草窝才稳定可读。
	_bench_dock = Panel.new()
	_bench_dock.name = "LineupDock"
	_bench_dock.add_theme_stylebox_override("panel", UiArt.frost_style(0))
	_bench_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench_dock.visible = false
	_root.add_child(_bench_dock)
	RunDemoLayout.place(_bench_dock, RunDemoLayout.LINEUP_DOCK_RECT)
	## 我方备战席放在我方 5 格下方，固定逻辑像素落位，避免视觉上被当成敌方备战席。
	_bench_block = VBoxContainer.new()
	_bench_block.name = "BenchBlock"
	_bench_block.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	_root.add_child(_bench_block)
	var bench_label := UnitCard.section_label("备战席 · %d" % RunEconomy.bench_slot_count())
	bench_label.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.94))
	_bench_block.add_child(bench_label)
	var bench_host: Dictionary = BenchRowView.make_scroll_row("LineupBenchRow")
	_bench_row = bench_host["row"]
	_bench_block.add_child(bench_host["scroll"])
	RunDemoLayout.place(_bench_block, RunDemoLayout.BENCH_RECT)

	## 上阵主操作在备战席下方（回商店 / 开战）
	_lineup_actions = HBoxContainer.new()
	_lineup_actions.name = "LineupActions"
	_lineup_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_lineup_actions.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_root.add_child(_lineup_actions)
	var back_shop := Button.new()
	back_shop.text = "回商店"
	back_shop.custom_minimum_size = Vector2(124, 46)
	back_shop.pressed.connect(_on_back_shop)
	UiArt.set_button_icon(back_shop, "back")
	UiArt.style_button(back_shop, "ghost_light")
	_lineup_actions.add_child(back_shop)
	var lineup_auto := Button.new()
	lineup_auto.name = "BtnAutoPlaceLineup"
	lineup_auto.text = "一键上阵"
	lineup_auto.custom_minimum_size = Vector2(140, 46)
	lineup_auto.pressed.connect(_on_auto_place)
	UiArt.set_button_icon(lineup_auto, "deploy")
	UiArt.style_button(lineup_auto, "ghost_light")
	_lineup_actions.add_child(lineup_auto)
	_btn_fight = Button.new()
	_btn_fight.text = "开战"
	_btn_fight.custom_minimum_size = Vector2(180, 54)
	_btn_fight.pressed.connect(_on_fight)
	UiArt.set_button_icon(_btn_fight, "fight")
	UiArt.style_button(_btn_fight, "primary")
	_lineup_actions.add_child(_btn_fight)
	RunDemoLayout.place(_lineup_actions, RunDemoLayout.ACTIONS_RECT)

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
				"on_go": _on_go_lineup,
				"on_accept": _on_accept_event,
				"on_skip": _on_skip_event,
			}
		)
	)
	_shop_card = _shop_sheet.card
	_shop_panel = _shop_sheet.body
	_shop_title = _shop_sheet.title
	_shop_row = _shop_sheet.offers_row
	_shop_actions = _shop_sheet.actions_row
	_btn_sell = _shop_sheet.sell
	_btn_go_lineup = _shop_sheet.go
	_shop_hint = _shop_sheet.hint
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
	_btn_pause.text = "暂停"
	_btn_pause.custom_minimum_size = Vector2(104, 44)
	_btn_pause.pressed.connect(_toggle_pause)
	UiArt.set_button_icon(_btn_pause, "pause")
	UiArt.style_button(_btn_pause, "ghost_light")
	_battle_bar.add_child(_btn_pause)
	_btn_speed = Button.new()
	_btn_speed.text = "×1"
	_btn_speed.tooltip_text = "战斗速度（1× / 2× / 3×）"
	_btn_speed.custom_minimum_size = Vector2(88, 44)
	_btn_speed.pressed.connect(_on_speed_pressed)
	UiArt.set_button_icon(_btn_speed, "speed")
	UiArt.style_button(_btn_speed, "ghost_light")
	_battle_bar.add_child(_btn_speed)
	_btn_log = Button.new()
	_btn_log.text = "日志"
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
	kicker.text = "战斗结算"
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
	pause_title.text = "暂停"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	pause_title.add_theme_color_override("font_color", UiArt.COL_INK)
	_pause_panel.add_child(pause_title)
	var btn_resume := Button.new()
	btn_resume.text = "继续"
	btn_resume.custom_minimum_size = Vector2(0, 50)
	btn_resume.pressed.connect(_on_resume_from_pause)
	UiArt.set_button_icon(btn_resume, "go")
	UiArt.style_button(btn_resume, "primary")
	_pause_panel.add_child(btn_resume)
	var btn_forfeit := Button.new()
	btn_forfeit.text = "放弃本场"
	btn_forfeit.tooltip_text = "放弃本场（掉 1 心）"
	btn_forfeit.custom_minimum_size = Vector2(0, 48)
	btn_forfeit.pressed.connect(_on_forfeit_battle)
	UiArt.set_button_icon(btn_forfeit, "exit")
	UiArt.style_button(btn_forfeit, "paper")
	_pause_panel.add_child(btn_forfeit)

	_board_wrap = _board_block


func _sync_lineup_hint() -> void:
	## 结算补位提示可见时让位给提示条：同一槽位只露一条，槽高恒定。
	if _lineup_hint_chip != null and _lineup_notice != null:
		_lineup_hint_chip.visible = not _lineup_notice.visible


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
	_sync_lineup_hint()
	_save_bridge.save_breakpoint()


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
			RunDemoCopy.accept_event_log(str(ev.get("name", "?")), str(ev.get("summary", "")))
		)
		_refresh_phase()
	else:
		_append_log("[color=#B3465C]无法接受事件[/color]")


func _on_skip_event() -> void:
	if _run.skip_shop_event():
		_append_log("跳过商店事件")
		_refresh_phase()
	else:
		_append_log("[color=#B3465C]无法跳过[/color]")


func _on_buy(index: int) -> void:
	if not _run.buy_shop_slot(index):
		_append_log("[color=#B3465C]买不起或席位已满[/color]")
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
	_append_log("买到一只：点棋盘格子放上去，或点「出售」卖掉")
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
		_shop_hint.text = "一键上阵：上了 %d 只" % placed
	else:
		_shop_hint.text = "没有可上阵的棋（备战席空着，或棋盘已满）"


func _on_sell() -> void:
	if _skill_info != null and _skill_info.panel.is_open():
		return
	var price := 0
	if _selected_field >= 0 and _run.field_unit_id(_selected_field) != "":
		price = _run.sell_price_for("field", _selected_field)
		if not _run.sell_field(_selected_field):
			_append_log("[color=#B3465C]出售失败[/color]")
			return
	elif _selected_bench >= 0:
		price = _run.sell_price_for("bench", _selected_bench)
		if not _run.sell_bench(_selected_bench):
			_append_log("[color=#B3465C]出售失败[/color]")
			return
	else:
		_append_log("[color=#7A4E3E]先点一只棋子，再点出售[/color]")
		return
	_sfx.play("coin")
	_append_log("出售棋子 +%d 金" % price)
	_clear_selection()
	_refresh_phase()


func _on_reroll() -> void:
	if _run.reroll_shop():
		_append_log("刷新商店")
		_refresh_phase()
	else:
		_append_log("[color=#B3465C]金币不足，无法刷新[/color]")


func _clear_selection() -> void:
	_selected_bench = -1
	_selected_field = -1
	if _skill_info != null:
		_skill_info.close_panel()


func _on_go_lineup() -> void:
	if not _run.shop_event_resolved():
		_event_label.text = "请先接受或跳过商店事件再去上阵"
		_shop_sheet.refresh_event_label_scroll()
		return
	if _run.go_to_lineup():
		_clear_selection()
		_refresh_phase()


func _on_back_shop() -> void:
	if _run.return_to_shop_from_lineup():
		_clear_selection()
		_refresh_phase()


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
		_lineup_hint.text = "备战席已满，无法撤回"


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
	_copy.refresh_sell_button()
	var phase := int(_run.snapshot()["phase"])
	if phase == RunLoop.Phase.SHOP:
		_shop_view.rebuild_shop_bench()
		## 商店相位也能点场上的棋子：选中圈/可放置圈要同步画到草垫上，否则点了没反馈
		_refresh_lineup_field_cards()
	else:
		_shop_view.rebuild_bench()
		_refresh_lineup_field_cards()


func _on_fight() -> void:
	if not _run.can_begin_battle():
		_lineup_hint.text = RunPhaseChrome.empty_field_fight_hint()
		if _btn_fight != null:
			_btn_fight.disabled = true
		return
	if not _run.begin_battle():
		_lineup_hint.text = RunPhaseChrome.empty_field_fight_hint()
		return
	_pre_battle_field = LineupCards.snapshot_field(_run)
	_clear_selection()
	_event_cursor = 0
	_highlight.clear()
	_status_overlay.clear()
	_bubble_text.clear()
	_float_text.clear()
	_fx.clear()
	_vfx.stop_shake()
	_fx.bind_battle(_run.battle())
	_refresh_phase()
	_append_log("[color=#2F7E7A]开战[/color]")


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
		_btn_log.text = "日志 开" if _log_enabled else "日志 关"
	var phase := int(_run.snapshot()["phase"])
	_log_card.visible = _log_enabled and RunPhaseChrome.shows_action_log(phase)
	_log.text = "\n".join(_log_lines)
	_append_log("[color=#7A4E3E]战斗日志已%s[/color]" % ("打开" if _log_enabled else "关闭"))


func _toggle_pause() -> void:
	if int(_run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		return
	_paused = true
	_playing = false
	_battle_bar.visible = false
	_pause_card.visible = true
	_append_log("暂停")


func _on_resume_from_pause() -> void:
	if int(_run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		return
	_paused = false
	_playing = true
	_pause_card.visible = false
	_battle_bar.visible = true
	_btn_pause.text = "暂停"
	_append_log("继续")


func _on_forfeit_battle() -> void:
	if not _run.forfeit_battle():
		_append_log("[color=#B3465C]无法放弃本场[/color]")
		return
	_paused = false
	_playing = false
	_pause_card.visible = false
	_append_log("[color=#B3465C]放弃本场[/color]")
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
