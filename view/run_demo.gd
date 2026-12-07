extends Control

## 界面契约演示：商店 / 上阵 / 战场 / 结算四屏对齐美化稿。
## 表现层只消费 RunLoop / Battle；战斗底栏仅暂停+速度；正式 64×64 五态动画挂 art/units。

## —— 手感调参区（改这里就够了）——
## 一拍多少秒：0.9 ≈ 每回合 8~35 秒；想更快就 0.7，想看清每个动作就 1.2
const BEAT_INTERVAL_SEC := 0.9
## 技能横幅/气泡/高亮在高亮位上停留多久（秒），独立于拍长
const SKILL_HOLD_SEC := 1.4
## 跳字（伤害/治疗数字）停留多久
const FLOAT_HOLD_SEC := 0.8
const GOLD_WET_TOWEL := true

const UNIT_COLORS := {
	"snore_cotton": Color("F5D15A"),
	"possum_flop": Color("9A8378"),
	"hamster_cheek": Color("EE8640"),
	"corgi_wiggle": Color("B5784E"),
	"otter_towel": Color("7EC8C4"),
	"sparrow_chorus": Color("7DAF5A"),
}

const COL_PAPER := Color("FFF3DC")
const COL_INK := Color("3B2A28")
const COL_WOOD := Color("6A4338")
const COL_ACCENT := Color("EE8640")
const COL_TEAL := Color("7EC8C4")
const COL_PINK := Color("F29AA8")

var _catalog: UnitCatalog
var _run: RunLoop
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
var _pad_shake_frames: int = 0
var _idle_textures: Dictionary = {}
var _fx: BattleFx = BattleFx.new()

var _root: VBoxContainer
var _title: Label
var _hud: Label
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
var _shop_bench_row: HBoxContainer
var _lineup_panel: VBoxContainer
var _lineup_hint: Label
var _bench_row: HBoxContainer
var _bench_block: VBoxContainer
var _lineup_actions: HBoxContainer
var _enemy_slots: Dictionary = {}
var _player_slots: Dictionary = {}
var _log: RichTextLabel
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
var _board_block: VBoxContainer
var _enemy_wrap: VBoxContainer
var _root_spacer: Control
var _enemy_side_label: Label
var _player_side_label: Label
var _highlight: Dictionary = {}
var _status_overlay: Dictionary = {}  ## side:slot → PackedStringArray 标签
var _bubble_text: Dictionary = {}
var _bubble_ttl: Dictionary = {}
var _float_text: Dictionary = {}
var _float_ttl: Dictionary = {}
var _skill_banner: SkillBanner


func _ready() -> void:
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_run = RunLoop.new(_catalog)
	_hooks = AnimHooks.new()
	_feedback = FeedbackScheduler.new()
	_shell = IosShell.new()
	_sfx = Sfx.new()
	add_child(_sfx)
	_log_enabled = DebugOptions.battle_log_enabled()
	_cache_idle_textures()
	_build_ui()
	_run.start_run(1)
	_refresh_phase()


func _cache_idle_textures() -> void:
	_idle_textures.clear()
	for unit_id in RunLoop.lean_unit_ids():
		var tex := UnitSprites.load_idle_texture(unit_id)
		if tex != null:
			_idle_textures[unit_id] = tex


func _process(delta: float) -> void:
	if _pad_shake_frames > 0:
		_pad_shake_frames -= 1
		if _board_wrap != null:
			_board_wrap.position = Vector2(1 if _pad_shake_frames % 2 == 0 else -1, 0)
		if _pad_shake_frames <= 0 and _board_wrap != null:
			_board_wrap.position = Vector2.ZERO
	_skill_banner.tick(delta)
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
	_step_battle_once()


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
				_append_log("音效已%s" % ("关闭" if Sfx.toggle_mute() else "打开"))


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := UiArt.make_background()
	bg.name = "PaperBg"
	add_child(bg)
	## 实景底图压在纸纹之上：3D 小屋渲染图（art/ui/room_bg.jpg），缺图时自动退回纯纸纹
	var room := UiArt.room_background()
	if room.texture != null:
		add_child(room)

	_root = VBoxContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.offset_left = DisplayLayout.SAFE_SIDE
	_root.offset_top = DisplayLayout.SAFE_TOP
	_root.offset_right = -DisplayLayout.SAFE_SIDE
	_root.offset_bottom = -DisplayLayout.SAFE_BOTTOM
	_root.add_theme_constant_override("separation", 8)
	add_child(_root)

	## 结算/暂停时压一层薄幕，让弹卡成为焦点，同时挡住背后的误点
	_modal_dim = ColorRect.new()
	_modal_dim.name = "ModalDim"
	_modal_dim.color = Color(0.16, 0.11, 0.09, 0.38)
	_modal_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_dim.visible = false
	add_child(_modal_dim)

	## 模态层：结算/暂停卡居中覆盖，不参与 _root 的纵向排版
	_modal_layer = CenterContainer.new()
	_modal_layer.name = "ModalLayer"
	_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_modal_layer)

	_title = Label.new()
	_title.text = "趴趴战线"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", UiArt.COL_INK)
	_title.add_theme_stylebox_override("normal", UiArt.nameplate_style())
	_root.add_child(_title)

	_hud = Label.new()
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_theme_font_size_override("font_size", 15)
	_hud.add_theme_color_override("font_color", UiArt.COL_INK)
	_hud.add_theme_stylebox_override("normal", UiArt.pill_style(UiArt.COL_PAPER))
	_root.add_child(_hud)

	_skill_banner = SkillBanner.new()
	_skill_banner.build(_root, SKILL_HOLD_SEC)

	## —— 商店：接在棋盘下方的一张卡片，棋盘不再被隐藏 ——
	_shop_card = PanelContainer.new()
	_shop_card.name = "ShopCard"
	_shop_card.add_theme_stylebox_override("panel", UiArt.sheet_style(14, 0.85))
	_shop_card.size_flags_vertical = Control.SIZE_SHRINK_END
	_root.add_child(_shop_card)

	_shop_panel = VBoxContainer.new()
	_shop_panel.add_theme_constant_override("separation", 8)
	_shop_panel.alignment = BoxContainer.ALIGNMENT_BEGIN
	_shop_card.add_child(_shop_panel)

	_shop_title = Label.new()
	_shop_title.text = "商店 · 第 1 回合"
	_shop_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop_title.add_theme_font_size_override("font_size", 16)
	_shop_title.add_theme_color_override("font_color", UiArt.COL_WOOD_DARK)
	_shop_panel.add_child(_shop_title)

	_event_card = PanelContainer.new()
	_event_card.add_theme_stylebox_override("panel", UiArt.paper_style(8))
	_shop_panel.add_child(_event_card)

	_event_row = HBoxContainer.new()
	_event_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_event_row.add_theme_constant_override("separation", 8)
	_event_card.add_child(_event_row)
	_event_label = Label.new()
	_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_event_label.add_theme_font_size_override("font_size", 13)
	_event_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_event_row.add_child(_event_label)
	_btn_accept_event = Button.new()
	_btn_accept_event.text = "接受 1 金"
	_btn_accept_event.pressed.connect(_on_accept_event)
	UiArt.style_button(_btn_accept_event, "primary")
	_event_row.add_child(_btn_accept_event)
	_btn_skip_event = Button.new()
	_btn_skip_event.text = "跳过"
	_btn_skip_event.pressed.connect(_on_skip_event)
	UiArt.style_button(_btn_skip_event, "paper")
	_event_row.add_child(_btn_skip_event)

	_shop_panel.add_child(BoardBuilder.shop_gap())
	var shelf_title := Label.new()
	shelf_title.text = "货架 · 5 格"
	shelf_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shelf_title.add_theme_font_size_override("font_size", 13)
	shelf_title.add_theme_color_override("font_color", UiArt.COL_WOOD_DARK)
	_shop_panel.add_child(shelf_title)

	_shop_row = HBoxContainer.new()
	_shop_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_shop_row.add_theme_constant_override("separation", 6)
	_shop_panel.add_child(_shop_row)

	_shop_panel.add_child(BoardBuilder.shop_gap())
	_shop_actions = HBoxContainer.new()
	_shop_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop_actions.add_theme_constant_override("separation", 10)
	_shop_panel.add_child(_shop_actions)
	var reroll := Button.new()
	reroll.text = "刷新 1 金"
	reroll.pressed.connect(_on_reroll)
	UiArt.style_button(reroll, "paper")
	reroll.custom_minimum_size = Vector2(132, 52)
	_shop_actions.add_child(reroll)
	var btn_auto := Button.new()
	btn_auto.name = "BtnAutoPlace"
	btn_auto.text = "一键上阵"
	btn_auto.tooltip_text = "把备战席战力最高的棋子自动填进空位"
	btn_auto.pressed.connect(_on_auto_place)
	UiArt.style_button(btn_auto, "paper")
	btn_auto.custom_minimum_size = Vector2(132, 52)
	_shop_actions.add_child(btn_auto)
	_btn_sell = Button.new()
	_btn_sell.text = "出售"
	_btn_sell.pressed.connect(_on_sell)
	UiArt.style_button(_btn_sell, "paper")
	_btn_sell.custom_minimum_size = Vector2(132, 52)
	_shop_actions.add_child(_btn_sell)
	_btn_go_lineup = Button.new()
	_btn_go_lineup.text = "去上阵"
	_btn_go_lineup.pressed.connect(_on_go_lineup)
	UiArt.style_button(_btn_go_lineup, "primary")
	_btn_go_lineup.custom_minimum_size = Vector2(132, 52)
	_shop_actions.add_child(_btn_go_lineup)
	_shop_hint = Label.new()
	_shop_hint.text = "买/点一下备战席的棋子，再点棋盘格子放上去"
	_shop_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop_hint.add_theme_font_size_override("font_size", 12)
	_shop_hint.add_theme_color_override("font_color", UiArt.COL_WOOD_DARK)
	_shop_panel.add_child(BoardBuilder.shop_gap())
	_shop_panel.add_child(_shop_hint)

	var shop_bench_title := UnitCard.section_label("备战席 · 6")
	_shop_panel.add_child(shop_bench_title)
	_shop_bench_row = HBoxContainer.new()
	_shop_bench_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop_bench_row.add_theme_constant_override("separation", 6)
	_shop_panel.add_child(_shop_bench_row)

	## —— 上阵屏动作区（棋盘复用下方 board） ——
	_lineup_panel = VBoxContainer.new()
	_lineup_panel.add_theme_constant_override("separation", 6)
	_lineup_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lineup_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(_lineup_panel)
	_lineup_hint = Label.new()
	_lineup_hint.text = RunPhaseChrome.lineup_deploy_hint()
	_lineup_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lineup_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_lineup_hint.clip_text = true
	_lineup_hint.add_theme_font_size_override("font_size", 14)
	_lineup_hint.add_theme_color_override("font_color", UiArt.COL_PINK.darkened(0.4))
	_lineup_panel.add_child(_lineup_hint)
	_lineup_actions = HBoxContainer.new()
	_lineup_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_lineup_actions.add_theme_constant_override("separation", 10)
	_lineup_panel.add_child(_lineup_actions)
	var back_shop := Button.new()
	back_shop.text = "回商店"
	back_shop.pressed.connect(_on_back_shop)
	UiArt.style_button(back_shop, "paper")
	_lineup_actions.add_child(back_shop)
	var lineup_auto := Button.new()
	lineup_auto.name = "BtnAutoPlaceLineup"
	lineup_auto.text = "一键上阵"
	lineup_auto.pressed.connect(_on_auto_place)
	UiArt.style_button(lineup_auto, "paper")
	_lineup_actions.add_child(lineup_auto)
	_btn_fight = Button.new()
	_btn_fight.text = "开战"
	_btn_fight.pressed.connect(_on_fight)
	UiArt.style_button(_btn_fight, "primary")
	_lineup_actions.add_child(_btn_fight)

	## —— 棋盘（上阵 / 战场共用；商店预览另有一套只读） ——
	_board_block = VBoxContainer.new()
	_board_block.add_theme_constant_override("separation", 4)
	_board_block.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_block.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(_board_block)
	_enemy_side_label = Label.new()
	_enemy_side_label.text = BoardViewLayout.enemy_side_label()
	_enemy_side_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enemy_side_label.add_theme_font_size_override("font_size", 14)
	_enemy_side_label.add_theme_color_override("font_color", UiArt.COL_PINK.darkened(0.35))
	_board_block.add_child(_enemy_side_label)
	_enemy_slots = BoardBuilder.block(_board_block, false, false, _on_player_slot_pressed)
	_enemy_wrap = (
		_enemy_side_label.get_parent().get_child(_enemy_side_label.get_index() + 1) as VBoxContainer
	)
	_player_side_label = Label.new()
	_player_side_label.text = BoardViewLayout.player_side_label()
	_player_side_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_side_label.add_theme_font_size_override("font_size", 14)
	_player_side_label.add_theme_color_override("font_color", UiArt.COL_TEAL.darkened(0.45))
	_board_block.add_child(_player_side_label)
	_player_slots = BoardBuilder.block(_board_block, true, false, _on_player_slot_pressed)
	## 我方备战席放在我方 5 格下方，避免视觉上被当成敌方备战席。
	_bench_block = VBoxContainer.new()
	_bench_block.name = "BenchBlock"
	_bench_block.add_theme_constant_override("separation", 4)
	_board_block.add_child(_bench_block)
	_bench_block.add_child(UnitCard.section_label("备战席 · 6"))
	_bench_row = HBoxContainer.new()
	_bench_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bench_row.add_theme_constant_override("separation", 6)
	_bench_block.add_child(_bench_row)

	_log_card = PanelContainer.new()
	_log_card.add_theme_stylebox_override("panel", UiArt.paper_style(6))
	_log_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(_log_card)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.clip_contents = true
	_log.custom_minimum_size = Vector2(0, 120)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 13)
	_log.add_theme_color_override("default_color", UiArt.COL_INK)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_card.add_child(_log)

	_battle_bar = HBoxContainer.new()
	_battle_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_battle_bar.add_theme_constant_override("separation", 12)
	_root.add_child(_battle_bar)
	_btn_pause = Button.new()
	_btn_pause.text = "暂停"
	_btn_pause.pressed.connect(_toggle_pause)
	UiArt.style_button(_btn_pause, "paper")
	_battle_bar.add_child(_btn_pause)
	_btn_speed = Button.new()
	_btn_speed.text = "速度 ×1"
	_btn_speed.pressed.connect(_on_speed_pressed)
	UiArt.style_button(_btn_speed, "primary")
	_battle_bar.add_child(_btn_speed)
	_btn_log = Button.new()
	_btn_log.text = "日志"
	_btn_log.pressed.connect(_toggle_log)
	UiArt.style_button(_btn_log, "paper")
	_btn_log.visible = DebugOptions.is_debug_build() or _log_enabled
	_battle_bar.add_child(_btn_log)

	_settle_card = PanelContainer.new()
	_settle_card.add_theme_stylebox_override("panel", UiArt.paper_style(16))
	_settle_card.custom_minimum_size = Vector2(520, 0)
	_settle_card.visible = false
	_modal_layer.add_child(_settle_card)
	_settle_panel = VBoxContainer.new()
	_settle_panel.add_theme_constant_override("separation", 8)
	_settle_card.add_child(_settle_panel)
	_settle_title = Label.new()
	_settle_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settle_title.add_theme_font_size_override("font_size", 26)
	_settle_title.add_theme_color_override("font_color", UiArt.COL_INK)
	_settle_panel.add_child(_settle_title)
	_settle_note = Label.new()
	_settle_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settle_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settle_note.add_theme_font_size_override("font_size", 14)
	_settle_note.add_theme_color_override("font_color", UiArt.COL_WOOD_DARK)
	_settle_panel.add_child(_settle_note)
	_settle_btn = Button.new()
	_settle_btn.pressed.connect(_on_settle_pressed)
	UiArt.style_button(_settle_btn, "primary")
	_settle_panel.add_child(_settle_btn)

	_pause_card = PanelContainer.new()
	_pause_card.add_theme_stylebox_override("panel", UiArt.paper_style(16))
	_pause_card.custom_minimum_size = Vector2(460, 0)
	_pause_card.visible = false
	_modal_layer.add_child(_pause_card)
	_pause_panel = VBoxContainer.new()
	_pause_panel.add_theme_constant_override("separation", 10)
	_pause_card.add_child(_pause_panel)
	var pause_title := Label.new()
	pause_title.text = "暂停"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 26)
	pause_title.add_theme_color_override("font_color", UiArt.COL_INK)
	_pause_panel.add_child(pause_title)
	var btn_resume := Button.new()
	btn_resume.text = "继续"
	btn_resume.pressed.connect(_on_resume_from_pause)
	UiArt.style_button(btn_resume, "primary")
	_pause_panel.add_child(btn_resume)
	var btn_forfeit := Button.new()
	btn_forfeit.text = "放弃本场（掉 1 心）"
	btn_forfeit.pressed.connect(_on_forfeit_battle)
	UiArt.style_button(btn_forfeit, "paper")
	_pause_panel.add_child(btn_forfeit)

	_root_spacer = Control.new()
	_root_spacer.name = "RootSpacer"
	_root_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(_root_spacer)
	_board_wrap = _board_block
	## 商店卡排在棋盘之后（棋盘中段先建，这里统一重排，保证商店在棋盘下方），
	## 弹性 spacer 再插到商店卡前面，把余量放在「我方阵容」与「商店」之间。
	_root.move_child(_shop_card, _board_block.get_index() + 1)
	_root.move_child(_root_spacer, _shop_card.get_index())


func _refresh_phase() -> void:
	var snap: Dictionary = _run.snapshot()
	var phase := int(snap["phase"])
	_hud.text = (
		"❤ %d/%d · 胜 %d/%d · 第 %d 回合 · %d 金 · 利息 +%d"
		% [
			int(snap["hearts"]),
			RunEconomy.STARTING_HEARTS,
			int(snap["wins"]),
			RunEconomy.WINS_TO_CLEAR,
			int(snap["round_index"]),
			int(snap["gold"]),
			int(snap.get("interest", RunEconomy.interest_for_gold(int(snap["gold"])))),
		]
	)
	_shop_card.visible = phase == RunLoop.Phase.SHOP
	if _shop_card.visible:
		_shop_title.text = "商店 · 第 %d 回合" % int(snap["round_index"])
	_lineup_panel.visible = phase == RunLoop.Phase.LINEUP
	_board_block.visible = (
		phase == RunLoop.Phase.SHOP
		or phase == RunLoop.Phase.LINEUP
		or phase == RunLoop.Phase.BATTLE
		or phase == RunLoop.Phase.SETTLE
		or phase == RunLoop.Phase.RUN_CLEAR
		or phase == RunLoop.Phase.RUN_OVER
	)
	_bench_block.visible = phase == RunLoop.Phase.LINEUP
	## 商店 / 布阵不需要看对面：把敌阵整块收起来，避免「我方怎么有空位」的误读
	var show_enemy := phase != RunLoop.Phase.SHOP
	_enemy_side_label.visible = show_enemy
	if _enemy_wrap != null:
		_enemy_wrap.visible = show_enemy
	var shopping := phase == RunLoop.Phase.SHOP
	## 棋盘吃满剩余空间（内容是居中的），商店紧贴底部按内容高度排
	_board_block.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _root_spacer != null:
		_root_spacer.visible = false
	if phase != RunLoop.Phase.BATTLE and _fx != null:
		## 战斗收尾：收掉闪白/星花，保住倒地姿势
		_fx.flush_transients()
		_refresh_battle_cards()
	if phase != RunLoop.Phase.BATTLE:
		_paused = false
		_pause_card.visible = false
	_battle_bar.visible = phase == RunLoop.Phase.BATTLE and not _paused
	_pause_card.visible = phase == RunLoop.Phase.BATTLE and _paused
	_settle_card.visible = (
		phase == RunLoop.Phase.SETTLE
		or phase == RunLoop.Phase.RUN_CLEAR
		or phase == RunLoop.Phase.RUN_OVER
	)
	var modal_on := _settle_card.visible or _pause_card.visible
	_modal_dim.visible = modal_on
	_modal_layer.mouse_filter = (
		Control.MOUSE_FILTER_STOP if modal_on else Control.MOUSE_FILTER_IGNORE
	)
	_refresh_sell_button()
	if not _settle_card.visible:
		_settle_card.scale = Vector2.ONE
		_settle_card.modulate = Color(1, 1, 1, 1)
		_settle_card.pivot_offset = Vector2.ZERO
		_settle_key = ""
	_log_card.visible = _log_enabled and RunPhaseChrome.shows_action_log(phase)
	if phase == RunLoop.Phase.SHOP:
		_sanitize_selection()
		## 从战斗回来时把动画状态机清掉：否则 slot_anims 里的 faint 帧/压暗色会跟着进商店，
		## 表现成「明明上阵了却看不到精灵」。
		_fx.clear()
		_highlight.clear()
		_status_overlay.clear()
		_bubble_text.clear()
		_float_text.clear()
		_rebuild_event_row()
		_rebuild_shop()
		_rebuild_shop_bench()
		## 商店相位没有 Battle，_refresh_battle_cards() 直接 return，必须单独重画我方 5 格
		_refresh_lineup_field_cards()
		_btn_go_lineup.disabled = not _run.shop_event_resolved()
	elif phase == RunLoop.Phase.LINEUP:
		_log.clear()
		_fx.clear()
		_highlight.clear()
		_status_overlay.clear()
		_bubble_text.clear()
		_float_text.clear()
		_event_label.text = ""
		_lineup_hint.text = RunPhaseChrome.lineup_deploy_hint()
		_rebuild_bench()
		_refresh_lineup_field_cards()
		_btn_fight.disabled = not _run.can_begin_battle()
		if _btn_fight.disabled:
			_lineup_hint.text = RunPhaseChrome.empty_field_fight_hint()
	elif phase == RunLoop.Phase.BATTLE:
		_event_cursor = 0
		_beat_timer = 0.0
		_playing = not _paused
		_btn_pause.text = "暂停"
		_highlight.clear()
		_status_overlay.clear()
		_bubble_text.clear()
		_float_text.clear()
		_drain_events()
		_refresh_battle_cards()
	elif _settle_card.visible:
		_show_settle()


func _rebuild_event_row() -> void:
	var ev: Dictionary = _run.shop_event()
	if ev.is_empty():
		_event_label.text = "本回合无商店事件"
		_btn_accept_event.disabled = true
		_btn_skip_event.disabled = true
		return
	var state := str(ev.get("state", ""))
	var name := str(ev.get("name", "?"))
	var summary := str(ev.get("summary", ""))
	match state:
		"pending":
			_event_label.text = "事件 · %s：%s" % [name, summary]
			_btn_accept_event.disabled = false
			_btn_skip_event.disabled = false
		"accepted":
			_event_label.text = "已接受 · %s" % name
			_btn_accept_event.disabled = true
			_btn_skip_event.disabled = true
		"skipped":
			_event_label.text = "已跳过 · %s" % name
			_btn_accept_event.disabled = true
			_btn_skip_event.disabled = true
		_:
			_event_label.text = "事件 · %s" % name
			_btn_accept_event.disabled = true
			_btn_skip_event.disabled = true


func _rebuild_shop() -> void:
	for child in _shop_row.get_children():
		child.queue_free()
	var offers: Array = _run.shop_offers()
	for i in offers.size():
		var offer: Dictionary = offers[i]
		var unit_id := str(offer.get("unit_id", ""))
		var btn: Button = UnitCard.shop_offer_button(
			offer,
			_idle_textures.get(unit_id, null),
			RunDemoGestures.preferred_row_hint(_catalog, unit_id)
		)
		if bool(offer.get("sold", false)):
			btn.text = "已售"
			btn.disabled = true
		else:
			btn.pressed.connect(_on_buy.bind(i))
		_shop_row.add_child(btn)


func _rebuild_bench() -> void:
	_fill_bench_row(_bench_row)


func _rebuild_shop_bench() -> void:
	_fill_bench_row(_shop_bench_row)


func _fill_bench_row(row: HBoxContainer) -> void:
	for child in row.get_children():
		child.queue_free()
	## 格数变化时自动收窄，8 格也不会顶出 720 宽
	var n := RunLoop.BENCH_SLOT_COUNT
	var slot_w := clampf(floorf((692.0 - 6.0 * float(n - 1)) / float(n)), 60.0, 100.0)
	for i in n:
		var btn: Button
		if i < _run.bench_count():
			var piece: Dictionary = _run.bench_piece(i)
			var unit_id := str(piece.get("unit_id", ""))
			var label := "%s★%d" % [RunNames.unit(_catalog, unit_id), int(piece.get("star", 1))]
			var selected := i == _selected_bench
			if selected:
				label = ">%s<" % label
			btn = UnitCard.bench_slot_button(
				label, _idle_textures.get(unit_id, null), selected, slot_w
			)
			btn.pressed.connect(_on_bench_pressed.bind(i))
		else:
			var has_sel := _selected_field >= 0
			btn = UnitCard.bench_slot_button(">空<" if has_sel else "空", null, has_sel, slot_w)
			btn.disabled = not has_sel
			btn.pressed.connect(_on_bench_empty_pressed)
		row.add_child(btn)


func _refresh_lineup_field_cards() -> void:
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = _run.field_piece(slot)
		var unit_id := str(piece.get("unit_id", "")) if not piece.is_empty() else ""
		var star := int(piece.get("star", 1)) if not piece.is_empty() else 1
		_paint_idle_card(_player_slots[slot], unit_id, 1, 1, star)
		if slot == _selected_field and unit_id != "":
			var name_l: Label = _player_slots[slot].get_node("VBoxContainer/Name")
			name_l.text = ">%s<" % name_l.text
	_refresh_lineup_enemy_cards()


func _refresh_lineup_enemy_cards() -> void:
	## 上阵即展示本回合敌阵；空位保持空，不用「布阵中」遮住已上场的敌棋。
	for slot in Board.SLOT_COUNT:
		var piece: Dictionary = _run.enemy_field_piece(slot)
		var unit_id := str(piece.get("unit_id", "")) if not piece.is_empty() else ""
		var star := int(piece.get("star", 1)) if not piece.is_empty() else 1
		_paint_idle_card(_enemy_slots[slot], unit_id, 1, 1, star)


func _paint_idle_card(
	panel: PanelContainer, unit_id: String, hp: int, max_hp: int, star: int = 1
) -> void:
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	var st: Label = panel.get_node("VBoxContainer/Status")
	var decal: Label = panel.find_child("Decal", true, false)
	var bubble: Label = panel.find_child("Bubble", true, false)
	var flo: Label = panel.find_child("Float", true, false)
	BattleFx.reset_sprite(sprite)
	## 战斗会把精灵压暗(self_modulate=0.55 倒地色)，回商店必须清干净，否则「看不到精灵」
	sprite.self_modulate = Color(1, 1, 1, 1)
	sprite.visible = true
	if decal != null:
		decal.text = ""
	if unit_id == "":
		sprite.texture = null
		name_l.text = "空"
		name_l.visible = true
		panel.modulate = Color(1, 1, 1, 0.5)
		BattleFx.hide_card_overlays(panel)
		return
	panel.modulate = Color(1, 1, 1, 1)
	sprite.texture = _idle_textures.get(unit_id, null)
	name_l.text = "%s★%d" % [RunNames.unit(_catalog, unit_id), star]
	name_l.add_theme_color_override(
		"font_color", (UNIT_COLORS.get(unit_id, UiArt.COL_INK) as Color).darkened(0.35)
	)
	name_l.visible = true
	hp_l.text = "%d/%d" % [hp, max_hp]
	hp_l.visible = true
	bar.max_value = maxi(max_hp, 1)
	bar.value = hp
	bar.visible = true
	st.text = ""
	st.visible = false
	bubble.text = ""
	bubble.visible = false
	flo.text = ""
	flo.visible = false


func _on_accept_event() -> void:
	if _run.accept_shop_event():
		_append_log("接受商店事件（-1 金）")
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
	if _run.buy_shop_slot(index):
		_selected_bench = _run.bench_count() - 1
		if _selected_bench < 0:
			for slot in Board.SLOT_COUNT:
				if _run.field_unit_id(slot) != "":
					_selected_field = slot
		_append_log("买到一只：点棋盘格子放上去，或点「出售」卖掉")
		_refresh_phase()
	else:
		_append_log("[color=#B3465C]买不起或席位已满[/color]")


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
	var price := 0
	if _selected_field >= 0 and _run.field_unit_id(_selected_field) != "":
		price = _run.sell_price_for_field(_selected_field)
		if not _run.sell_field(_selected_field):
			_append_log("[color=#B3465C]出售失败[/color]")
			return
	elif _selected_bench >= 0:
		price = _run.sell_price_for_bench(_selected_bench)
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


func _refresh_sell_button() -> void:
	if _btn_sell == null:
		return
	var price := 0
	var has_pick := false
	if _selected_field >= 0 and _run.field_unit_id(_selected_field) != "":
		price = _run.sell_price_for_field(_selected_field)
		has_pick = true
	elif _selected_bench >= 0 and _selected_bench < _run.bench_count():
		price = _run.sell_price_for_bench(_selected_bench)
		has_pick = true
	_btn_sell.disabled = not has_pick
	_btn_sell.text = ("出售 +%d 金" % price) if has_pick else "出售"
	if _shop_hint != null:
		if has_pick:
			_shop_hint.text = "已选棋子：点棋盘上的格子放上去，或点「出售」卖掉"
		else:
			_shop_hint.text = "买/点一下备战席的棋子，再点棋盘格子放上去"


func _on_reroll() -> void:
	if _run.reroll_shop():
		_append_log("刷新商店")
		_refresh_phase()
	else:
		_append_log("[color=#B3465C]金币不足，无法刷新[/color]")


func _sanitize_selection() -> void:
	## 买完/放完刷新相位时校正选择，而不是一律清空 —— 否则刚买的棋子立刻丢失选中，
	## 玩家点棋盘毫无反应（「买了上不了阵」）。
	var phase := int(_run.snapshot()["phase"])
	if phase != RunLoop.Phase.SHOP and phase != RunLoop.Phase.LINEUP:
		_selected_bench = -1
		_selected_field = -1
		return
	if _selected_bench >= _run.bench_count() or _selected_bench < -1:
		_selected_bench = -1
	if _selected_field >= 0 and _run.field_unit_id(_selected_field) == "":
		_selected_field = -1


func _clear_selection() -> void:
	_selected_bench = -1
	_selected_field = -1


func _on_go_lineup() -> void:
	if not _run.shop_event_resolved():
		_event_label.text = "请先接受或跳过商店事件再去上阵"
		return
	if _run.go_to_lineup():
		_clear_selection()
		_refresh_phase()


func _on_back_shop() -> void:
	if _run.return_to_shop_from_lineup():
		_clear_selection()
		_refresh_phase()


func _on_bench_pressed(index: int) -> void:
	var intent: Dictionary = RunDemoGestures.resolve_bench_piece_press(index)
	_selected_field = -1
	_selected_bench = int(intent.get("bench", index))
	_refresh_selection_chrome()


func _on_bench_empty_pressed() -> void:
	var intent: Dictionary = RunDemoGestures.resolve_bench_empty_press(_selected_field)
	if str(intent.get("op", "")) != "recall":
		return
	if _run.recall_field_to_bench(int(intent["slot"])):
		_clear_selection()
		_refresh_phase()
	else:
		_lineup_hint.text = "备战席已满，无法撤回"


func _on_player_slot_pressed(slot: int) -> void:
	var phase := int(_run.snapshot()["phase"])
	if phase != RunLoop.Phase.SHOP and phase != RunLoop.Phase.LINEUP:
		return
	var occupied := _run.field_unit_id(slot) != ""
	var intent: Dictionary = RunDemoGestures.resolve_field_press(
		_selected_bench, _selected_field, slot, occupied
	)
	match str(intent.get("op", "")):
		"place_bench":
			if _run.place_from_bench(int(intent["bench"]), int(intent["slot"])):
				_clear_selection()
				_refresh_phase()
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
	_refresh_sell_button()
	var phase := int(_run.snapshot()["phase"])
	if phase == RunLoop.Phase.SHOP:
		_rebuild_shop_bench()
	else:
		_rebuild_bench()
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
	_clear_selection()
	_event_cursor = 0
	_highlight.clear()
	_status_overlay.clear()
	_bubble_text.clear()
	_float_text.clear()
	_fx.clear()
	_pad_shake_frames = 0
	_fx.bind_battle(_run.battle())
	_refresh_phase()
	_append_log("[color=#2F7E7A]开战[/color]")
	_drain_events()
	_refresh_battle_cards()


func _step_battle_once() -> void:
	var battle := _run.battle()
	if battle == null:
		return
	var cont := _run.step_battle()
	_drain_events()
	_refresh_battle_cards()
	if not cont or int(_run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		_playing = false
		_refresh_phase()


func _drain_events() -> void:
	var battle := _run.battle()
	if battle == null:
		return
	var evs: Array = battle.events()
	var batch: Array = []
	while _event_cursor < evs.size():
		var ev: Dictionary = evs[_event_cursor]
		_event_cursor += 1
		batch.append(ev)
		_present_event(ev)
	if batch.is_empty():
		return
	var cmds: Array = (
		_feedback
		. schedule(
			batch,
			{
				"skill_names": RunNames.for_battle(_catalog),
				"speed": _speed,
				"gold_wet_towel": GOLD_WET_TOWEL
			},
		)
	)
	var applied: Dictionary = RunDemoBattleFeed.apply_feedback_cmds(
		cmds, _highlight, _status_overlay, _float_text, _fx, _shell
	)
	RunDemoBattleFeed.merge_bubbles(
		_bubble_text, _bubble_ttl, applied.get("bubble_text", {}), SKILL_HOLD_SEC
	)
	_pad_shake_frames = maxi(_pad_shake_frames, int(applied.get("pad_shake", 0)))
	for key in applied.get("float_keys", []):
		_float_ttl[key] = FLOAT_HOLD_SEC
	_refresh_battle_cards()


func _show_skill_banner(side: int, slot: int, skill_id: String) -> void:
	var battle := _run.battle()
	if battle == null:
		return
	var unit: Combatant = battle.get_combatant(side, slot)
	if unit == null:
		return
	var names := RunNames.for_battle(_catalog)
	_skill_banner.show_cast(
		"%s · %s" % [RunNames.unit(_catalog, unit.unit_id), RunNames.skill(names, skill_id)]
	)
	_fx.push_flash("%d:%d" % [side, slot], SKILL_HOLD_SEC)


func _present_event(ev: Dictionary) -> void:
	var etype := str(ev.get("type", ""))
	var side := int(ev.get("side", 0))
	var slot := int(ev.get("slot", 0))
	match etype:
		"tick":
			_hooks.bind_tick(slot, int(ev.get("beat", 0)))
		"basic_attack":
			_fx.play(side, slot, &"attack")
			_sfx.play("attack")
		"skill":
			_fx.play_skill(side, slot)
			_show_skill_banner(side, slot, str(ev.get("skill_id", "")))
			_sfx.play("skill")
		"hit":
			_hooks.bind_hit(slot, int(ev.get("amount", ev.get("damage", 0))))
			_fx.play(side, slot, &"hit")
			var hit_key := "%d:%d" % [side, slot]
			_fx.push_flash(hit_key, 0.32, "hit")
			_fx.push_spark(hit_key, 0.34)
			_fx.push_hit_flash(hit_key, 0.12)
			_pad_shake_frames = maxi(_pad_shake_frames, 2)
			_sfx.play("hit")
		"faint":
			_fx.play(side, slot, &"faint")
			_sfx.play("faint")
		"cancel":
			_hooks.bind_cancel(slot, StringName(str(ev.get("reason", ""))))
			_fx.cancel(side, slot)
		_:
			pass
	var line := RunDemoBattleFeed.format_event(ev, RunNames.for_battle(_catalog))
	if line != "":
		_append_log(line)


func _refresh_battle_cards() -> void:
	var battle := _run.battle()
	if battle == null:
		return
	for side_pair in [[Battle.Side.ENEMY, _enemy_slots], [Battle.Side.PLAYER, _player_slots]]:
		var side: int = side_pair[0]
		var slots: Dictionary = side_pair[1]
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = battle.get_combatant(side, slot)
			var panel: PanelContainer = slots[slot]
			var key := "%d:%d" % [side, slot]
			if unit == null:
				_paint_idle_card(panel, "", 0, 1)
				_fx.clear_card_fx(panel)
				continue
			(
				_fx
				. paint_battle_card(
					panel,
					unit,
					key,
					{
						"idle_tex": _idle_textures.get(unit.unit_id, null),
						"unit_name": RunNames.unit(_catalog, unit.unit_id),
						"unit_color": UNIT_COLORS.get(unit.unit_id, COL_PAPER),
						"highlight": _highlight,
						"status_overlay": _status_overlay,
						"bubble_text": _bubble_text,
						"float_text": _float_text,
						"col_accent": COL_ACCENT,
						"col_ink": COL_INK,
						"col_teal": COL_TEAL,
						"col_pink": COL_PINK,
						"col_paper": COL_PAPER,
					},
				)
			)


func _show_settle() -> void:
	var snap: Dictionary = _run.snapshot()
	var info: Dictionary = _run.settle_info()
	_settle_title.text = str(info.get("title", ""))
	var note := str(info.get("consequence", ""))
	if note == "":
		_settle_note.visible = false
		_settle_note.text = ""
	else:
		_settle_note.visible = true
		_settle_note.text = note
	var actions: Array = _run.settle_actions()
	_settle_btn.text = str(actions[0]) if not actions.is_empty() else "回商店"
	_battle_bar.visible = false
	## 棋盘保留在场上（死亡单位维持倒地姿势），由玩家点「回商店」才进入下一场
	var settle_key := "%d:%d" % [int(snap["round_index"]), int(snap["phase"])]
	if settle_key != _settle_key:
		_settle_key = settle_key
		_play_settle_fx(bool(info.get("won", false)))
	_append_log(
		(
			"[color=#7A4E3E]%s · ❤%d/%d · 胜%d/%d[/color]"
			% [
				_settle_title.text,
				int(snap["hearts"]),
				RunEconomy.STARTING_HEARTS,
				int(snap["wins"]),
				RunEconomy.WINS_TO_CLEAR,
			]
		)
	)


func _play_settle_fx(won: bool) -> void:
	SettleFx.play(self, _settle_card, _settle_title, won)
	_sfx.play("win" if won else "lose")


func _on_settle_pressed() -> void:
	var phase := int(_run.snapshot()["phase"])
	if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		_run.start_run(int(_run.snapshot()["round_index"]) + 1)
		_append_log("[color=#2F7E7A]再来一局[/color]")
		_refresh_phase()
		return
	if _run.return_to_shop():
		_append_log("回商店")
		_refresh_phase()


func _toggle_log() -> void:
	_log_enabled = not _log_enabled
	if _btn_log != null:
		_btn_log.text = "日志 开" if _log_enabled else "日志 关"
	_refresh_phase()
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
	_btn_speed.text = "速度 ×%.0f" % _speed


func _append_log(line: String) -> void:
	_log.append_text(line + "\n")
