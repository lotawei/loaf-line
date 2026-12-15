extends Control

## 最小可玩战斗演示：表现层只播 sim 事件，不改规则。
## 预设 5v5（前2后3），自动拍子推进；技能手感由 FeedbackScheduler 调度。

const BEAT_INTERVAL_SEC := 0.55
const AUTO_RESTART_SEC := 2.2
const FRAME_SEC := 0.125  ## 8 fps 本地演出帧
const GOLD_WET_TOWEL := true  ## 金样：三星信息链仅 view 编排，不改 sim

const SLOT_LABELS := {
	Board.Slot.FRONT_LEFT: "前左",
	Board.Slot.FRONT_RIGHT: "前右",
	Board.Slot.BACK_LEFT: "后左",
	Board.Slot.BACK_MIDDLE: "后中",
	Board.Slot.BACK_RIGHT: "后右",
}

## 玩家：展示六只瘦循环里的五只 + 毛茸茸2 / 爱凑热闹2。
const PLAYER_LINEUP := {
	Board.Slot.FRONT_LEFT: "snore_cotton",
	Board.Slot.FRONT_RIGHT: "otter_towel",
	Board.Slot.BACK_LEFT: "corgi_wiggle",
	Board.Slot.BACK_MIDDLE: "hamster_cheek",
	Board.Slot.BACK_RIGHT: "sparrow_chorus",
}

## 敌方：含负鼠翻车，便于看见装死；另含午睡/贪吃等技能。
const ENEMY_LINEUP := {
	Board.Slot.FRONT_LEFT: "possum_flop",
	Board.Slot.FRONT_RIGHT: "snore_cotton",
	Board.Slot.BACK_LEFT: "sparrow_chorus",
	Board.Slot.BACK_MIDDLE: "hamster_cheek",
	Board.Slot.BACK_RIGHT: "corgi_wiggle",
}

const UNIT_COLORS := {
	"snore_cotton": Color("F5D15A"),
	"possum_flop": Color("9A8378"),
	"hamster_cheek": Color("EE8640"),
	"corgi_wiggle": Color("B5784E"),
	"otter_towel": Color("7EC8C4"),
	"sparrow_chorus": Color("7DAF5A"),
}

const HABIT_NAMES := {
	"nap": "午睡",
	"glutton": "贪吃",
	"fluffy": "毛茸茸",
	"soggy": "湿漉漉",
	"lively": "凑热闹",
	"playdead": "装死",
}

const SKILL_NAMES := {
	"yawn": "打哈欠",
	"play_dead": "翻肚皮装死",
	"share_treat": "分小鱼干",
	"tail_guard": "摇尾巴吸伤",
	"wet_towel": "湿毛巾",
	"chorus_distract": "合唱干扰",
}

var _catalog: UnitCatalog
var _battle: Battle
var _hooks: AnimHooks
var _feedback: FeedbackScheduler
var _shell: IosShell
var _event_cursor: int = 0
var _playing: bool = false
var _beat_timer: float = 0.0
var _restart_timer: float = -1.0
var _speed: float = 1.0
var _pad_shake_frames: int = 0
var _board_wrap: Control

var _title: Label
var _status: Label
var _synergy_label: Label
var _log: RichTextLabel
var _btn_start: Button
var _btn_speed: Button
var _enemy_slots: Dictionary = {}
var _player_slots: Dictionary = {}
var _highlight: Dictionary = {}
## side:slot → 状态文案（含金样减伤等 view 叠加，不写回 sim）
var _status_overlay: Dictionary = {}
var _bubble_text: Dictionary = {}
var _float_text: Dictionary = {}


func _ready() -> void:
	_build_ui()
	## 旋转 / 分屏 / 外接屏变化时，按新的真实安全区重算内缩。
	get_viewport().size_changed.connect(_apply_safe_insets)
	_catalog = UnitCatalog.new()
	_catalog.load_all()
	_hooks = AnimHooks.new()
	_feedback = FeedbackScheduler.new()
	_shell = IosShell.new()
	_hooks.tick.connect(_on_hook_tick)
	_hooks.hit.connect(_on_hook_hit)
	_hooks.cancel.connect(_on_hook_cancel)
	_setup_battle()
	_playing = true
	_append_log("[color=#F5D15A]试玩开打：技能手感（气泡/跳字/状态/触觉壳）。空格再来一局，1/2/3=变速，P=暂停。[/color]")


func _process(delta: float) -> void:
	if _pad_shake_frames > 0:
		_pad_shake_frames -= 1
		if _board_wrap != null:
			_board_wrap.position = Vector2(1 if _pad_shake_frames % 2 == 0 else -1, 0)
		if _pad_shake_frames <= 0 and _board_wrap != null:
			_board_wrap.position = Vector2.ZERO
	if _restart_timer >= 0.0:
		_restart_timer -= delta
		if _restart_timer <= 0.0:
			_restart_timer = -1.0
			_setup_battle()
			_playing = true
		return
	if not _playing or _battle == null or _battle.is_finished():
		return
	_beat_timer += delta * _speed
	if _beat_timer < BEAT_INTERVAL_SEC:
		return
	_beat_timer = 0.0
	_step_once()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER:
				_on_restart_pressed()
			KEY_1:
				_set_speed(1.0)
			KEY_2:
				_set_speed(2.0)
			KEY_3:
				_set_speed(3.0)
			KEY_P:
				_playing = not _playing
				_status.text = "已暂停" if not _playing else _status_text()


func _apply_safe_insets() -> void:
	DisplayLayout.apply_insets(_board_wrap, DisplayLayout.current_insets())


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("3B2A28")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	DisplayLayout.apply_insets(root, DisplayLayout.current_insets())
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	_title = Label.new()
	_title.text = "趴趴战线 · 试玩战斗"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	_title.add_theme_color_override("font_color", Color("FFF3DC"))
	root.add_child(_title)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_status.add_theme_color_override("font_color", Color("F6C7B0"))
	root.add_child(_status)

	_synergy_label = Label.new()
	_synergy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_synergy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_synergy_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_synergy_label.add_theme_color_override("font_color", Color("E8B889"))
	root.add_child(_synergy_label)

	var enemy_title := Label.new()
	enemy_title.text = "敌方（上）"
	enemy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_title.add_theme_color_override("font_color", Color("F29AA8"))
	root.add_child(enemy_title)

	_enemy_slots = _make_board_row(root, false)

	var mid := HSeparator.new()
	root.add_child(mid)

	var player_title := Label.new()
	player_title.text = "我方（下）前2后3"
	player_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_title.add_theme_color_override("font_color", Color("7EC8C4"))
	root.add_child(player_title)

	_player_slots = _make_board_row(root, true)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.fit_content = false
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(0, 280)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", UiThemeConfig.font_size("body"))
	root.add_child(_log)

	_board_wrap = root

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	root.add_child(buttons)

	_btn_start = Button.new()
	_btn_start.text = "暂停"
	_btn_start.pressed.connect(_on_toggle_pressed)
	buttons.add_child(_btn_start)

	_btn_speed = Button.new()
	_btn_speed.text = "速度 ×1"
	_btn_speed.pressed.connect(_on_speed_pressed)
	buttons.add_child(_btn_speed)

	var hint := Label.new()
	hint.text = "底栏仅暂停+速度；空格再来一局。手感：气泡/跳字/状态/触觉壳（占位几何）"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	hint.add_theme_color_override("font_color", Color("9A8378"))
	root.add_child(hint)


func _make_board_row(parent: Control, is_player: bool) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 8)
	parent.add_child(wrap)

	var back := HBoxContainer.new()
	back.alignment = BoxContainer.ALIGNMENT_CENTER
	back.add_theme_constant_override("separation", 8)
	wrap.add_child(back)

	var front := HBoxContainer.new()
	front.alignment = BoxContainer.ALIGNMENT_CENTER
	front.add_theme_constant_override("separation", 8)
	wrap.add_child(front)

	## 画面上方是敌方：后排在上、前排在下；我方相反（前排靠近中线）。
	if is_player:
		wrap.move_child(front, 0)
		wrap.move_child(back, 1)

	var slots: Dictionary = {}
	for slot in [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]:
		slots[slot] = _make_unit_card(back)
	for slot in [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT]:
		slots[slot] = _make_unit_card(front)
	return slots


func _make_unit_card(parent: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(120, 92)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("6A4338")
	style.set_border_width_all(0)
	style.set_corner_radius_all(12)
	style.anti_aliasing = true
	style.shadow_color = Color("241811", 0.18)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)

	var name_l := Label.new()
	name_l.name = "Name"
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	name_l.add_theme_color_override("font_color", Color("FFF3DC"))
	col.add_child(name_l)

	var hp_l := Label.new()
	hp_l.name = "Hp"
	hp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	hp_l.add_theme_color_override("font_color", Color("F6C7B0"))
	col.add_child(hp_l)

	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.min_value = 0
	bar.max_value = 1
	bar.value = 1
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	col.add_child(bar)

	var st := Label.new()
	st.name = "Status"
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	st.add_theme_color_override("font_color", Color("F5D15A"))
	col.add_child(st)

	var bubble := Label.new()
	bubble.name = "Bubble"
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	bubble.add_theme_color_override("font_color", Color("FFF3DC"))
	bubble.text = ""
	col.add_child(bubble)

	var flo := Label.new()
	flo.name = "Float"
	flo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flo.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	flo.add_theme_color_override("font_color", Color("F29AA8"))
	flo.text = ""
	col.add_child(flo)

	parent.add_child(panel)
	return panel


func _setup_battle() -> void:
	_battle = Battle.new(_catalog)
	for slot in PLAYER_LINEUP.keys():
		_battle.place(Battle.Side.PLAYER, int(slot), str(PLAYER_LINEUP[slot]))
	for slot in ENEMY_LINEUP.keys():
		_battle.place(Battle.Side.ENEMY, int(slot), str(ENEMY_LINEUP[slot]))
	_event_cursor = 0
	_beat_timer = 0.0
	_highlight.clear()
	_status_overlay.clear()
	_bubble_text.clear()
	_float_text.clear()
	_pad_shake_frames = 0
	_log.clear()
	_battle.start()
	_drain_events()
	_refresh_all_cards()
	_synergy_label.text = _synergy_text()
	_status.text = _status_text()
	_append_log("[color=#7EC8C4]战斗开始[/color]")


func _step_once() -> void:
	if _battle == null or _battle.is_finished():
		return
	_battle.step()
	_drain_events()
	_refresh_all_cards()
	_status.text = _status_text()
	if _battle.is_finished():
		_playing = false
		var winner := str(_battle.winner())
		var msg := "平局"
		if winner == "player":
			msg = "我方获胜"
		elif winner == "enemy":
			msg = "敌方获胜"
		_status.text = "结束：%s（%.1fs 后自动再来一局）" % [msg, AUTO_RESTART_SEC]
		_append_log("[color=#F29AA8]%s[/color]" % msg)
		_restart_timer = AUTO_RESTART_SEC


func _drain_events() -> void:
	var evs: Array = _battle.events()
	var batch: Array = []
	while _event_cursor < evs.size():
		var ev: Dictionary = evs[_event_cursor]
		_event_cursor += 1
		batch.append(ev)
		_present_event(ev)
	if batch.is_empty():
		return
	var skill_names := _skill_name_map()
	var cmds: Array = _feedback.schedule(
		batch, {"skill_names": skill_names, "speed": _speed, "gold_wet_towel": GOLD_WET_TOWEL}
	)
	_apply_feedback_cmds(cmds)


func _present_event(ev: Dictionary) -> void:
	var etype := str(ev.get("type", ""))
	match etype:
		"tick":
			_hooks.bind_tick(int(ev.get("slot", 0)), int(ev.get("beat", 0)))
			_mark_active(int(ev.get("side", 0)), int(ev.get("slot", 0)), "出手")
			_append_log(
				(
					"拍 %d · %s%s 出手"
					% [
						int(ev.get("beat", 0)),
						_side_name(int(ev.get("side", 0))),
						_unit_short(str(ev.get("unit_id", ""))),
					]
				)
			)
		"basic_attack":
			_append_log(
				(
					"  普攻 → %s%s（伤害 %d）"
					% [
						_side_name(int(ev.get("target_side", 0))),
						SLOT_LABELS.get(int(ev.get("target_slot", 0)), "?"),
						int(ev.get("damage", 0)),
					]
				)
			)
		"hit":
			_hooks.bind_hit(int(ev.get("slot", 0)), int(ev.get("amount", 0)))
			_flash_status(
				int(ev.get("side", 0)), int(ev.get("slot", 0)), "受击 -%d" % int(ev.get("amount", 0))
			)
			_append_log(
				(
					"  [color=#F29AA8]命中[/color] %s%s  -%d → HP %d"
					% [
						_side_name(int(ev.get("side", 0))),
						_unit_short(str(ev.get("unit_id", ""))),
						int(ev.get("amount", 0)),
						int(ev.get("hp_after", 0)),
					]
				)
			)
		"skill":
			var sid := str(ev.get("skill_id", ""))
			var sname := str(_skill_name_map().get(sid, SKILL_NAMES.get(sid, sid)))
			_flash_status(int(ev.get("side", 0)), int(ev.get("slot", 0)), "技能")
			_append_log(
				(
					"  [color=#F5D15A]技能[/color] %s（%s）"
					% [_unit_short(str(ev.get("unit_id", ""))), sname]
				)
			)
		"habit", "habit_join":
			var effect := str(ev.get("effect", etype))
			_append_log("  [color=#7DAF5A]系伤[/color] %s" % effect)
			_flash_status(int(ev.get("side", 0)), int(ev.get("slot", 0)), "系伤")
		"heal":
			_append_log(
				(
					"  [color=#7DAF5A]治疗[/color] %s%s +%d"
					% [
						_side_name(int(ev.get("side", 0))),
						SLOT_LABELS.get(int(ev.get("slot", 0)), "?"),
						int(ev.get("amount", 0)),
					]
				)
			)
			_flash_status(int(ev.get("side", 0)), int(ev.get("slot", 0)), "治疗")
		"status_applied":
			_append_log(
				(
					"  状态 %s → %s%s（%d 拍）"
					% [
						str(ev.get("status", "")),
						_side_name(int(ev.get("side", 0))),
						SLOT_LABELS.get(int(ev.get("slot", 0)), "?"),
						int(ev.get("beats", 1)),
					]
				)
			)
		"skip":
			_append_log(
				"  跳过 %s（%s）" % [_unit_short(str(ev.get("unit_id", ""))), str(ev.get("reason", ""))]
			)
			_flash_status(int(ev.get("side", 0)), int(ev.get("slot", 0)), "跳过")
		"play_dead":
			_append_log("  [color=#9A8378]装死[/color] %s" % _unit_short(str(ev.get("unit_id", ""))))
			_flash_status(int(ev.get("side", 0)), int(ev.get("slot", 0)), "装死")
		"revive":
			_append_log(
				"  爬起 %s HP=%d" % [_unit_short(str(ev.get("unit_id", ""))), int(ev.get("hp", 1))]
			)
			_flash_status(int(ev.get("side", 0)), int(ev.get("slot", 0)), "爬起")
		"faint":
			_append_log("  [color=#C85A6A]倒下[/color] %s" % _unit_short(str(ev.get("unit_id", ""))))
			_flash_status(int(ev.get("side", 0)), int(ev.get("slot", 0)), "倒下")
		"miss":
			_append_log("  打空 %s" % _unit_short(str(ev.get("unit_id", ""))))
		"cancel":
			_hooks.bind_cancel(int(ev.get("slot", 0)), StringName(str(ev.get("reason", ""))))
		"fur_drop", "fur_block":
			_append_log("  [color=#E8B889]%s[/color]" % etype)
		"battle_end":
			pass
		"battle_start":
			pass
		_:
			if etype != "":
				_append_log("  · %s" % etype)


func _refresh_all_cards() -> void:
	for slot in range(Board.SLOT_COUNT):
		_refresh_card(Battle.Side.PLAYER, slot, _player_slots.get(slot))
		_refresh_card(Battle.Side.ENEMY, slot, _enemy_slots.get(slot))


func _refresh_card(side: int, slot: int, panel: Variant) -> void:
	if panel == null:
		return
	var card: PanelContainer = panel
	var unit: Combatant = _battle.get_combatant(side, slot)
	var body: VBoxContainer = card.get_child(0)
	var name_l: Label = body.get_node("Name")
	var hp_l: Label = body.get_node("Hp")
	var bar: ProgressBar = body.get_node("Bar")
	var st: Label = body.get_node("Status")
	var bubble: Label = body.get_node("Bubble")
	var flo: Label = body.get_node("Float")
	var style: StyleBoxFlat = card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	var key := "%d:%d" % [side, slot]

	bubble.text = str(_bubble_text.get(key, ""))
	flo.text = str(_float_text.get(key, ""))
	if flo.text.begins_with("+"):
		flo.add_theme_color_override("font_color", Color("7DAF5A"))
	elif flo.text != "":
		flo.add_theme_color_override("font_color", Color("F29AA8"))

	if unit == null:
		name_l.text = SLOT_LABELS.get(slot, "?")
		hp_l.text = "空"
		bar.value = 0
		st.text = ""
		style.bg_color = Color("6A4338")
		style.border_color = Color("3B2A28")
		card.add_theme_stylebox_override("panel", style)
		return

	var short := _unit_short(unit.unit_id)
	name_l.text = short
	if unit.is_fainted():
		hp_l.text = "倒下"
		bar.value = 0
		st.text = "倒下"
		style.bg_color = Color("3B2A28")
		style.border_color = Color("3B2A28")
	elif unit.is_play_dead():
		hp_l.text = "装死"
		bar.value = 0
		st.text = "装死中"
		style.bg_color = Color("9A8378")
		style.border_color = Color("6A4338")
	else:
		hp_l.text = "HP %d/%d" % [unit.hp, unit.max_hp]
		bar.max_value = max(1, unit.max_hp)
		bar.value = unit.hp
		var marks: PackedStringArray = []
		if unit.has_status("drowsy"):
			marks.append("犯困")
		if unit.has_status("miss_prone"):
			marks.append("易空")
		if unit.has_status("wet"):
			marks.append("湿")
		if _status_overlay.has(key):
			for lab in _status_overlay[key]:
				if not marks.has(str(lab)):
					marks.append(str(lab))
		if _highlight.has(key):
			marks.append(str(_highlight[key]))
		st.text = " ".join(marks)
		style.bg_color = UNIT_COLORS.get(unit.unit_id, Color("B5784E"))
		## 出手格高亮：软垫描边抬亮
		if _highlight.has(key) and str(_highlight[key]) == "出手":
			style.border_color = Color("FFF3DC")
			style.set_border_width_all(3)
		else:
			style.border_color = Color("3B2A28")
			style.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", style)


func _mark_active(side: int, slot: int, text: String) -> void:
	_highlight.clear()
	_highlight["%d:%d" % [side, slot]] = text
	_refresh_all_cards()


func _flash_status(side: int, slot: int, text: String) -> void:
	_highlight["%d:%d" % [side, slot]] = text
	_refresh_all_cards()


func _skill_name_map() -> Dictionary:
	var names: Dictionary = {}
	for sid in SKILL_NAMES.keys():
		names[str(sid)] = str(SKILL_NAMES[sid])
	## 优先数据文件 name（与契约 skill.name 一致）
	if _catalog != null:
		for sid in [
			"wet_towel",
			"yawn",
			"play_dead",
			"share_treat",
			"tail_guard",
			"chorus_distract",
		]:
			var def := _catalog.get_skill(sid)
			if not def.is_empty() and def.has("name"):
				names[sid] = str(def["name"])
	return names


func _apply_feedback_cmds(cmds: Array) -> void:
	_float_text.clear()
	## 气泡本拍刷新；状态叠加保留到被清或重开
	var new_bubbles: Dictionary = {}
	for cmd in cmds:
		var kind := str(cmd.get("kind", ""))
		match kind:
			"highlight":
				_mark_active(int(cmd.get("side", 0)), int(cmd.get("slot", 0)), "出手")
			"bubble":
				var bk := "%d:%d" % [int(cmd.get("side", 0)), int(cmd.get("slot", 0))]
				new_bubbles[bk] = str(cmd.get("text", ""))
			"float_number":
				var fk := "%d:%d" % [int(cmd.get("side", 0)), int(cmd.get("slot", 0))]
				var amt := int(cmd.get("amount", 0))
				if bool(cmd.get("is_heal", false)):
					_float_text[fk] = "+%d" % abs(amt)
				else:
					_float_text[fk] = "%d" % amt
			"status_icon":
				var sk := "%d:%d" % [int(cmd.get("side", 0)), int(cmd.get("slot", 0))]
				if not _status_overlay.has(sk):
					_status_overlay[sk] = []
				var lab := str(cmd.get("label", ""))
				if lab != "" and not _status_overlay[sk].has(lab):
					_status_overlay[sk].append(lab)
			"haptic":
				_shell.play_haptic(StringName(str(cmd.get("haptic", ""))))
			"pad_shake":
				_pad_shake_frames = maxi(_pad_shake_frames, int(cmd.get("frames", 2)))
			"decal", "pose", "squash":
				## 占位阶段：贴花/姿势以状态文案与跳字表达；精灵表后置换
				pass
			_:
				pass
	_bubble_text = new_bubbles
	_refresh_all_cards()


func _synergy_text() -> String:
	var parts: PackedStringArray = []
	for habit_id in ["fluffy", "lively", "nap", "glutton", "soggy", "playdead"]:
		var tier := _battle.active_habit_tier(Battle.Side.PLAYER, habit_id)
		if tier >= 2:
			parts.append("我方%s×%d" % [HABIT_NAMES.get(habit_id, habit_id), tier])
	for habit_id in ["fluffy", "lively", "nap", "glutton", "soggy", "playdead"]:
		var tier := _battle.active_habit_tier(Battle.Side.ENEMY, habit_id)
		if tier >= 2:
			parts.append("敌方%s×%d" % [HABIT_NAMES.get(habit_id, habit_id), tier])
	if parts.is_empty():
		return "系伤：本局未激活阈值 2+"
	return "系伤激活：" + " · ".join(parts)


func _status_text() -> String:
	if _battle == null:
		return ""
	if _battle.is_finished():
		return "结束 · 胜者 %s" % str(_battle.winner())
	return "自动战斗中 · 速度 ×%.0f · 空格再来" % _speed


func _unit_short(unit_id: String) -> String:
	var def := _catalog.get_unit(unit_id)
	if def.is_empty():
		return unit_id
	return str(def.get("name", unit_id))


func _side_name(side: int) -> String:
	return "我方" if side == Battle.Side.PLAYER else "敌方"


func _append_log(line: String) -> void:
	_log.append_text(line + "\n")


func _set_speed(v: float) -> void:
	_speed = v
	_btn_speed.text = "速度 ×%.0f" % _speed
	_status.text = _status_text()


func _on_toggle_pressed() -> void:
	if _battle != null and _battle.is_finished():
		_on_restart_pressed()
		return
	_playing = not _playing
	_btn_start.text = "继续" if not _playing else "暂停"
	_status.text = "已暂停" if not _playing else _status_text()


func _on_restart_pressed() -> void:
	_restart_timer = -1.0
	_setup_battle()
	_playing = true
	_append_log("[color=#7EC8C4]再来一局[/color]")


func _on_speed_pressed() -> void:
	if _speed < 1.5:
		_set_speed(2.0)
	elif _speed < 2.5:
		_set_speed(3.0)
	else:
		_set_speed(1.0)


func _on_hook_tick(_slot: int, _beat: int) -> void:
	## 钩子已接到；占位阶段用日志与高亮表现，不播精灵帧。
	pass


func _on_hook_hit(_slot: int, _amount: int) -> void:
	pass


func _on_hook_cancel(_slot: int, _reason: StringName) -> void:
	pass
