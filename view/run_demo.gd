extends Control

## 六人精益冒险环演示：商店 → 上阵 → 自动战斗 → 结算 → 回商店。
## 表现层只消费 RunLoop / Battle 状态；战斗底栏仅暂停+速度。

const BEAT_INTERVAL_SEC := 0.55
const FRAME_SEC := 0.125
const GOLD_WET_TOWEL := true

const SLOT_LABELS := {
	Board.Slot.FRONT_LEFT: "前左",
	Board.Slot.FRONT_RIGHT: "前右",
	Board.Slot.BACK_LEFT: "后左",
	Board.Slot.BACK_MIDDLE: "后中",
	Board.Slot.BACK_RIGHT: "后右",
}

const UNIT_COLORS := {
	"snore_cotton": Color("F5D15A"),
	"possum_flop": Color("9A8378"),
	"hamster_cheek": Color("EE8640"),
	"corgi_wiggle": Color("B5784E"),
	"otter_towel": Color("7EC8C4"),
	"sparrow_chorus": Color("7DAF5A"),
}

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
var _pad_shake_frames: int = 0

var _root: VBoxContainer
var _title: Label
var _hud: Label
var _phase_panel: VBoxContainer
var _shop_row: HBoxContainer
var _bench_row: HBoxContainer
var _shop_actions: HBoxContainer
var _enemy_slots: Dictionary = {}
var _player_slots: Dictionary = {}
var _log: RichTextLabel
var _battle_bar: HBoxContainer
var _btn_pause: Button
var _btn_speed: Button
var _settle_panel: VBoxContainer
var _settle_title: Label
var _settle_note: Label
var _settle_btn: Button
var _board_wrap: Control
var _highlight: Dictionary = {}
var _status_overlay: Dictionary = {}
var _bubble_text: Dictionary = {}
var _float_text: Dictionary = {}


func _ready() -> void:
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_run = RunLoop.new(_catalog)
	_hooks = AnimHooks.new()
	_feedback = FeedbackScheduler.new()
	_shell = IosShell.new()
	_build_ui()
	_run.start_run(1)
	_refresh_phase()


func _process(delta: float) -> void:
	if _pad_shake_frames > 0:
		_pad_shake_frames -= 1
		if _board_wrap != null:
			_board_wrap.position = Vector2(1 if _pad_shake_frames % 2 == 0 else -1, 0)
		if _pad_shake_frames <= 0 and _board_wrap != null:
			_board_wrap.position = Vector2.ZERO
	if int(_run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		return
	if not _playing:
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


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("3B2A28")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_root = VBoxContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.offset_left = DisplayLayout.SAFE_SIDE
	_root.offset_top = DisplayLayout.SAFE_TOP
	_root.offset_right = -DisplayLayout.SAFE_SIDE
	_root.offset_bottom = -DisplayLayout.SAFE_BOTTOM
	_root.add_theme_constant_override("separation", 8)
	add_child(_root)

	_title = Label.new()
	_title.text = "趴趴战线 · 六人冒险环"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color("FFF3DC"))
	_root.add_child(_title)

	_hud = Label.new()
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_theme_font_size_override("font_size", 16)
	_hud.add_theme_color_override("font_color", Color("F6C7B0"))
	_root.add_child(_hud)

	_phase_panel = VBoxContainer.new()
	_phase_panel.add_theme_constant_override("separation", 6)
	_root.add_child(_phase_panel)

	_shop_row = HBoxContainer.new()
	_shop_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop_row.add_theme_constant_override("separation", 6)
	_phase_panel.add_child(_shop_row)

	_shop_actions = HBoxContainer.new()
	_shop_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_shop_actions.add_theme_constant_override("separation", 10)
	_phase_panel.add_child(_shop_actions)

	var reroll := Button.new()
	reroll.text = "刷新 1 金"
	reroll.pressed.connect(_on_reroll)
	_shop_actions.add_child(reroll)

	var fight := Button.new()
	fight.text = "开战"
	fight.pressed.connect(_on_fight)
	_shop_actions.add_child(fight)

	_bench_row = HBoxContainer.new()
	_bench_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bench_row.add_theme_constant_override("separation", 6)
	_phase_panel.add_child(_bench_row)

	var enemy_title := Label.new()
	enemy_title.text = "敌方（上）"
	enemy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_title.add_theme_color_override("font_color", Color("F29AA8"))
	_root.add_child(enemy_title)
	_enemy_slots = _make_board_row(_root, false)

	var player_title := Label.new()
	player_title.text = "我方（下）前2后3 · 点备战再点站位上阵"
	player_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_title.add_theme_color_override("font_color", Color("7EC8C4"))
	_root.add_child(player_title)
	_player_slots = _make_board_row(_root, true)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(0, 160)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 13)
	_root.add_child(_log)

	_battle_bar = HBoxContainer.new()
	_battle_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_battle_bar.add_theme_constant_override("separation", 12)
	_root.add_child(_battle_bar)
	_btn_pause = Button.new()
	_btn_pause.text = "暂停"
	_btn_pause.pressed.connect(_toggle_pause)
	_battle_bar.add_child(_btn_pause)
	_btn_speed = Button.new()
	_btn_speed.text = "速度 ×1"
	_btn_speed.pressed.connect(_on_speed_pressed)
	_battle_bar.add_child(_btn_speed)

	_settle_panel = VBoxContainer.new()
	_settle_panel.add_theme_constant_override("separation", 8)
	_settle_panel.visible = false
	_root.add_child(_settle_panel)
	_settle_title = Label.new()
	_settle_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settle_title.add_theme_font_size_override("font_size", 22)
	_settle_title.add_theme_color_override("font_color", Color("FFF3DC"))
	_settle_panel.add_child(_settle_title)
	_settle_note = Label.new()
	_settle_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settle_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settle_note.add_theme_font_size_override("font_size", 14)
	_settle_note.add_theme_color_override("font_color", Color("E8B889"))
	_settle_panel.add_child(_settle_note)
	_settle_btn = Button.new()
	_settle_btn.pressed.connect(_on_settle_pressed)
	_settle_panel.add_child(_settle_btn)

	_board_wrap = _root


func _make_board_row(parent: Control, is_player: bool) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	parent.add_child(wrap)
	var back := HBoxContainer.new()
	back.alignment = BoxContainer.ALIGNMENT_CENTER
	back.add_theme_constant_override("separation", 6)
	wrap.add_child(back)
	var front := HBoxContainer.new()
	front.alignment = BoxContainer.ALIGNMENT_CENTER
	front.add_theme_constant_override("separation", 6)
	wrap.add_child(front)
	if is_player:
		wrap.move_child(front, 0)
		wrap.move_child(back, 1)
	var slots: Dictionary = {}
	for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
		slots[slot] = _make_unit_card(back, is_player, slot)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		slots[slot] = _make_unit_card(front, is_player, slot)
	return slots


func _make_unit_card(parent: Control, is_player: bool, slot: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(118, 88)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("6A4338")
	style.border_color = Color("3B2A28")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.name = "VBoxContainer"
	col.add_theme_constant_override("separation", 1)
	panel.add_child(col)
	for child_name in ["Name", "Hp", "Bar", "Status", "Bubble", "Float"]:
		var lab: Control
		if child_name == "Bar":
			var bar := ProgressBar.new()
			bar.name = child_name
			bar.min_value = 0
			bar.max_value = 1
			bar.value = 1
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, 8)
			lab = bar
		else:
			var label := Label.new()
			label.name = child_name
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", 11 if child_name != "Name" else 12)
			label.add_theme_color_override("font_color", Color("FFF3DC"))
			lab = label
		col.add_child(lab)
	if is_player:
		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.pressed.connect(_on_player_slot_pressed.bind(slot))
		panel.add_child(btn)
	parent.add_child(panel)
	return panel


func _refresh_phase() -> void:
	var snap: Dictionary = _run.snapshot()
	var phase := int(snap["phase"])
	_hud.text = (
		"❤ %d/%d · 胜 %d/%d · 第 %d 回合 · %d 金"
		% [
			int(snap["hearts"]),
			RunEconomy.STARTING_HEARTS,
			int(snap["wins"]),
			RunEconomy.WINS_TO_CLEAR,
			int(snap["round_index"]),
			int(snap["gold"]),
		]
	)
	_phase_panel.visible = phase == RunLoop.Phase.SHOP
	_battle_bar.visible = phase == RunLoop.Phase.BATTLE
	_settle_panel.visible = (
		phase == RunLoop.Phase.SETTLE
		or phase == RunLoop.Phase.RUN_CLEAR
		or phase == RunLoop.Phase.RUN_OVER
	)
	if phase == RunLoop.Phase.SHOP:
		_rebuild_shop()
		_rebuild_bench()
		_refresh_shop_field_cards()
		_clear_enemy_cards()
	elif phase == RunLoop.Phase.BATTLE:
		_event_cursor = 0
		_beat_timer = 0.0
		_playing = true
		_btn_pause.text = "暂停"
		_highlight.clear()
		_status_overlay.clear()
		_bubble_text.clear()
		_float_text.clear()
		_drain_events()
		_refresh_battle_cards()
	elif _settle_panel.visible:
		_show_settle()


func _rebuild_shop() -> void:
	for child in _shop_row.get_children():
		child.queue_free()
	var offers: Array = _run.shop_offers()
	for i in offers.size():
		var offer: Dictionary = offers[i]
		var btn := Button.new()
		if bool(offer.get("sold", false)):
			btn.text = "已售"
			btn.disabled = true
		else:
			btn.text = "%s\n%d金" % [str(offer.get("name", "?")), int(offer.get("price", 1))]
			btn.pressed.connect(_on_buy.bind(i))
		btn.custom_minimum_size = Vector2(96, 52)
		_shop_row.add_child(btn)


func _rebuild_bench() -> void:
	for child in _bench_row.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = "备战席"
	title.add_theme_color_override("font_color", Color("E8B889"))
	_bench_row.add_child(title)
	for i in _run.bench_count():
		var piece: Dictionary = _run.bench_piece(i)
		var unit_id := str(piece.get("unit_id", ""))
		var star := int(piece.get("star", 1))
		var btn := Button.new()
		btn.text = "%s★%d" % [_unit_name(unit_id), star]
		if i == _selected_bench:
			btn.text = ">%s<" % btn.text
		btn.pressed.connect(_on_bench_pressed.bind(i))
		_bench_row.add_child(btn)


func _refresh_shop_field_cards() -> void:
	for slot in Board.SLOT_COUNT:
		var panel: PanelContainer = _player_slots[slot]
		var unit_id := _run.field_unit_id(slot)
		_paint_idle_card(panel, unit_id, 1, 1)
	_clear_enemy_cards()


func _clear_enemy_cards() -> void:
	for slot in Board.SLOT_COUNT:
		_paint_idle_card(_enemy_slots[slot], "", 0, 1)


func _paint_idle_card(panel: PanelContainer, unit_id: String, hp: int, max_hp: int) -> void:
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	var st: Label = panel.get_node("VBoxContainer/Status")
	var bubble: Label = panel.get_node("VBoxContainer/Bubble")
	var flo: Label = panel.get_node("VBoxContainer/Float")
	if unit_id == "":
		name_l.text = "空"
		hp_l.text = ""
		bar.value = 0
		st.text = ""
		bubble.text = ""
		flo.text = ""
		return
	name_l.text = _unit_name(unit_id)
	name_l.add_theme_color_override("font_color", UNIT_COLORS.get(unit_id, Color("FFF3DC")))
	hp_l.text = "%d/%d" % [hp, max_hp]
	bar.max_value = maxi(max_hp, 1)
	bar.value = hp
	st.text = ""
	bubble.text = ""
	flo.text = ""


func _on_buy(index: int) -> void:
	if _run.buy_shop_slot(index):
		_append_log("买下货架 %d" % index)
		_selected_bench = _run.bench_count() - 1
		_refresh_phase()
	else:
		_append_log("[color=#F29AA8]买不起或席位已满[/color]")


func _on_reroll() -> void:
	if _run.reroll_shop():
		_append_log("刷新商店")
		_refresh_phase()
	else:
		_append_log("[color=#F29AA8]金币不足，无法刷新[/color]")


func _on_bench_pressed(index: int) -> void:
	_selected_bench = index
	_rebuild_bench()


func _on_player_slot_pressed(slot: int) -> void:
	if int(_run.snapshot()["phase"]) != RunLoop.Phase.SHOP:
		return
	if _selected_bench < 0:
		## 无选中备战：尝试卖出该格
		if _run.field_unit_id(slot) != "":
			_run.sell_field(slot)
			_append_log("卖出 %s" % SLOT_LABELS.get(slot, "?"))
			_refresh_phase()
		return
	if _run.place_from_bench(_selected_bench, slot):
		_append_log("上阵到 %s" % SLOT_LABELS.get(slot, "?"))
		_selected_bench = -1
		_refresh_phase()


func _on_fight() -> void:
	if not _run.begin_battle():
		_append_log("[color=#F29AA8]至少上一只棋再开战[/color]")
		return
	_log.clear()
	_append_log("[color=#7EC8C4]开战[/color]")
	_refresh_phase()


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
		_present_brief(ev)
	if batch.is_empty():
		return
	var cmds: Array = _feedback.schedule(
		batch, {"skill_names": _skill_name_map(), "speed": _speed, "gold_wet_towel": GOLD_WET_TOWEL}
	)
	_apply_feedback_cmds(cmds)


func _present_brief(ev: Dictionary) -> void:
	var etype := str(ev.get("type", ""))
	match etype:
		"tick":
			_hooks.bind_tick(int(ev.get("slot", 0)), int(ev.get("beat", 0)))
			_append_log(
				(
					"拍 %d · %s%s"
					% [
						int(ev.get("beat", 0)),
						"我方" if int(ev.get("side", 0)) == Battle.Side.PLAYER else "敌方",
						_unit_name(str(ev.get("unit_id", ""))),
					]
				)
			)
		"hit":
			_hooks.bind_hit(int(ev.get("slot", 0)), int(ev.get("amount", 0)))
		"battle_end":
			_append_log("[color=#F29AA8]战斗结束 · %s[/color]" % str(ev.get("winner", "")))
		_:
			pass


func _refresh_battle_cards() -> void:
	var battle := _run.battle()
	if battle == null:
		return
	for slot in Board.SLOT_COUNT:
		_refresh_live_card(battle, Battle.Side.ENEMY, slot, _enemy_slots[slot])
		_refresh_live_card(battle, Battle.Side.PLAYER, slot, _player_slots[slot])


func _refresh_live_card(battle: Battle, side: int, slot: int, panel: PanelContainer) -> void:
	var unit := battle.get_combatant(side, slot)
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	var st: Label = panel.get_node("VBoxContainer/Status")
	var bubble: Label = panel.get_node("VBoxContainer/Bubble")
	var flo: Label = panel.get_node("VBoxContainer/Float")
	var key := "%d:%d" % [side, slot]
	if unit == null:
		name_l.text = "空"
		hp_l.text = ""
		bar.value = 0
		st.text = ""
		bubble.text = ""
		flo.text = ""
		return
	name_l.text = _unit_name(unit.unit_id)
	name_l.add_theme_color_override("font_color", UNIT_COLORS.get(unit.unit_id, Color("FFF3DC")))
	hp_l.text = "%d/%d" % [unit.hp, unit.max_hp]
	bar.max_value = maxi(unit.max_hp, 1)
	bar.value = maxi(unit.hp, 0)
	st.text = str(_status_overlay.get(key, ""))
	bubble.text = str(_bubble_text.get(key, ""))
	flo.text = str(_float_text.get(key, ""))
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel").duplicate()
	if bool(_highlight.get(key, false)):
		style.border_color = Color("F5D15A")
		style.set_border_width_all(3)
	else:
		style.border_color = Color("3B2A28")
		style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)


func _show_settle() -> void:
	var snap: Dictionary = _run.snapshot()
	var phase := int(snap["phase"])
	var info: Dictionary = _run.settle_info()
	if phase == RunLoop.Phase.RUN_CLEAR:
		_settle_title.text = "通关！8 胜"
	elif phase == RunLoop.Phase.RUN_OVER:
		_settle_title.text = "本趟结束 · 爱心归零"
	elif bool(info["won"]):
		_settle_title.text = "单场胜利"
	else:
		_settle_title.text = "单场失败"
	var note := str(info.get("consequence", ""))
	_settle_note.visible = note != ""
	_settle_note.text = note
	var actions: Array = _run.settle_actions()
	_settle_btn.text = str(actions[0]) if not actions.is_empty() else "回商店"
	_battle_bar.visible = false


func _on_settle_pressed() -> void:
	var phase := int(_run.snapshot()["phase"])
	if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
		_run.start_run(int(_run.snapshot()["round_index"]) + 1)
		_log.clear()
		_append_log("[color=#7EC8C4]新的一趟[/color]")
		_refresh_phase()
		return
	if _run.return_to_shop():
		_append_log("回商店")
		_refresh_phase()


func _toggle_pause() -> void:
	_playing = not _playing
	_btn_pause.text = "继续" if not _playing else "暂停"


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


func _skill_name_map() -> Dictionary:
	var out := {}
	for unit_id in RunLoop.lean_unit_ids():
		var def := _catalog.get_unit(unit_id)
		var sid := str(def.get("skill_id", ""))
		var skill := _catalog.get_skill(sid)
		if not skill.is_empty():
			out[sid] = str(skill.get("name", sid))
	return out


func _apply_feedback_cmds(cmds: Array) -> void:
	for cmd in cmds:
		var kind := str(cmd.get("type", ""))
		var side := int(cmd.get("side", 0))
		var slot := int(cmd.get("slot", -1))
		var key := "%d:%d" % [side, slot]
		match kind:
			"highlight":
				_highlight[key] = true
			"clear_highlight":
				_highlight.erase(key)
			"bubble":
				_bubble_text[key] = str(cmd.get("text", ""))
			"clear_bubble":
				_bubble_text.erase(key)
			"float":
				_float_text[key] = str(cmd.get("text", ""))
			"clear_float":
				_float_text.erase(key)
			"status":
				_status_overlay[key] = str(cmd.get("text", ""))
			"clear_status":
				_status_overlay.erase(key)
			"pad_shake":
				_pad_shake_frames = maxi(_pad_shake_frames, int(cmd.get("frames", 1)))
			"haptic":
				_shell.play_haptic(str(cmd.get("kind", "light")))
			_:
				pass
	_refresh_battle_cards()


func _unit_name(unit_id: String) -> String:
	var def := _catalog.get_unit(unit_id)
	if def.is_empty():
		return unit_id
	return str(def.get("name", unit_id))


func _append_log(line: String) -> void:
	_log.append_text(line + "\n")
