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
	_idle_textures = LineupCards.idle_texture_cache()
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


func _process(delta: float) -> void:
	## 帧循环（屏震/横幅/短条/气泡/特效/BATTLE 步进）委托到 view/run_demo_frame_glue.gd。
	RunDemoFrameGlue.process(self, delta)


func _unhandled_input(event: InputEvent) -> void:
	RunDemoFrameGlue.unhandled_input(self, event)


func _apply_safe_insets(insets_override: Dictionary = {}) -> void:
	RunDemoFrameGlue.apply_safe_insets(self, insets_override)


func _build_ui() -> void:
	## UI 构建原样迁到 view/run_demo_ui_build.gd（行为零变化）。
	RunDemoUiBuild.build_ui(self)


func _queue_keep_hud_on_top() -> void:
	RunDemoFrameGlue.queue_keep_hud_on_top(self)


func _keep_hud_on_top() -> void:
	RunDemoFrameGlue.keep_hud_on_top(self)


func _refresh_phase() -> void:
	## 测试与截图脚本的公开入口；四屏切换的实体在 run_demo_phase.gd，接线在 run_demo_frame_glue.gd。
	RunDemoFrameGlue.refresh_phase(self)


func _sync_story_beats() -> void:
	RunDemoFrameGlue.sync_story_beats(self)


func queue_unlock_toasts(ids: Array) -> void:
	## 局外解锁短条接线：委托到 view/run_demo_frame_glue.gd（原样迁出，行为零变化）。
	RunDemoFrameGlue.queue_unlock_toasts(self, ids)


func _story_beat_top_y() -> float:
	return RunDemoFrameGlue.story_beat_top_y(self)


func restore_run(state: Dictionary) -> bool:
	## 从断点快照恢复（外壳预建好 run_demo 后走这里）；失败返回 false。
	return _save_bridge.restore(state)


func _refresh_lineup_field_cards() -> void:
	LineupCards.refresh_cards(self)


func _paint_idle_card(
	panel: PanelContainer, unit_id: String, hp: int, max_hp: int, star: int = 1
) -> void:
	IdleCardPainter.paint(panel, unit_id, hp, max_hp, star, _catalog, _idle_textures)


func _on_accept_event() -> void:
	## 委托到 view/run_demo_shop_actions.gd（原样迁出，行为零变化）。
	RunDemoShopActions.accept_event(self)


func _on_skip_event() -> void:
	RunDemoShopActions.skip_event(self)


func _on_buy(index: int) -> void:
	RunDemoShopActions.buy(self, index)


func _on_auto_place() -> void:
	RunDemoShopActions.auto_place(self)


func _on_sell() -> void:
	RunDemoShopActions.sell(self)


func _on_reroll() -> void:
	RunDemoShopActions.reroll(self)


func _clear_selection() -> void:
	RunDemoShopActions.clear_selection(self)


func _on_shop_cta() -> void:
	RunDemoShopActions.shop_cta(self)


func _on_bench_pressed(index: int) -> void:
	RunDemoShopActions.bench_pressed(self, index)


func _item_equip_refused_hint(item_index: int, target_piece: Dictionary) -> void:
	RunDemoShopActions.item_equip_refused_hint(self, item_index, target_piece)


func _toast_show(line: String, cost_line: String = "") -> void:
	RunDemoShopActions.toast_show(self, line, cost_line)


func _on_bench_empty_pressed() -> void:
	RunDemoShopActions.bench_empty_pressed(self)


func _on_enemy_slot_pressed(slot: int) -> void:
	## 点击/长按与开战入口委托到 view/run_demo_tap_actions.gd（原样迁出，行为零变化）。
	RunDemoTapActions.enemy_slot_pressed(self, slot)


func _on_player_board_pressed(slot: int) -> void:
	RunDemoTapActions.player_board_pressed(self, slot)


func _on_board_slot_pressed(is_player: bool, slot: int) -> void:
	RunDemoTapActions.board_slot_pressed(self, is_player, slot)


func _on_enemy_slot_long_press(slot: int) -> void:
	RunDemoTapActions.enemy_slot_long_press(self, slot)


func _on_player_slot_long_press(slot: int) -> void:
	RunDemoTapActions.player_slot_long_press(self, slot)


func _on_board_slot_long_press(is_player: bool, slot: int) -> void:
	RunDemoTapActions.board_slot_long_press(self, is_player, slot)


func _on_player_slot_pressed(slot: int) -> void:
	RunDemoShopActions.player_slot_pressed(self, slot)


func _refresh_selection_chrome() -> void:
	RunDemoShopActions.refresh_selection_chrome(self)


func _on_fight() -> void:
	RunDemoTapActions.start_fight(self)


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
	RunDemoLogCard.toggle(self)


func _on_speed_pressed() -> void:
	RunDemoFrameGlue.on_speed_pressed(self)


func _set_speed(v: float) -> void:
	RunDemoFrameGlue.set_speed(self, v)


func _append_log(line: String) -> void:
	## 委托到 view/run_demo_log_card.gd（最多 3 行，未开启不记，原样迁出）。
	RunDemoLogCard.append(self, line)
