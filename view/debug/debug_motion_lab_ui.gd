class_name DebugMotionLabUi
extends RefCounted

## 分件动作调试台 UI 构造块（DebugMotionLabUi，全 static）：标题 / 状态摘要 / 控制行 /
## 模式行 / 家族行 / 页脚 + 状态回填。从 view/debug/debug_motion_lab.gd 原样迁出，
## 节点名 / 坐标 / 文案 / 配色 / 字号 / 信号接线逐字不变。
## host 为 DebugMotionLab 实例，动态读写 host._btn_* / _status_label / _mode / _family /
## _speed / _paused 并调 host 既有方法；不反向引用 DebugMotionLab。

const MODES := ["cycle", "idle", "attack", "skill", "hit", "faint"]
const FAMILY_ORDER := ["all", "water", "fire", "ice", "smoke", "mist", "poison", "stun", "mixed"]
const FAMILY_SHORT := {
	"all": "全部",
	"water": "水",
	"fire": "火",
	"ice": "冰",
	"smoke": "烟",
	"mist": "雾",
	"poison": "毒",
	"stun": "眩晕",
	"mixed": "混合",
}
const FAMILY_TAG := {
	"water": "水 WATER",
	"fire": "火 FIRE",
	"ice": "冰 ICE",
	"smoke": "烟 SMOKE",
	"mist": "雾 MIST",
	"poison": "毒 POISON",
	"stun": "眩晕 STUN",
	"mixed": "混合 MIXED",
}
const FAMILY_COLOR := {
	"water": Color("2A96CC"),
	"fire": Color("E2562A"),
	"ice": Color("45CFEA"),
	"smoke": Color("A2958A"),
	"mist": Color("5FC4C8"),
	"poison": Color("B7D62A"),
	"stun": Color("F2A51E"),
	"mixed": Color("EE8640"),
}
const MODE_SHORT := {
	"cycle": "五态循环",
	"idle": "idle",
	"attack": "attack",
	"skill": "skill",
	"hit": "hit",
	"faint": "faint",
}
const COLS := 4
const ROWS := 6
const CELL_W := 168.0
const CELL_H := 220.0
const CELL_GAP := 8.0
const CELL_SIZE := Vector2(168.0, 220.0)
const MARGIN_X := 12.0
const GRID_TOP := 158.0
## 棋子中心在格内的位置（PadArt 的 TOKEN_CENTER 与这里同源）
const TOKEN_OFFSET := Vector2(84.0, 56.0)
const TOKEN_PX := 104.0
## 五态循环里 idle 的展示时长（anim 的 idle 周期 1200~3600ms，统一取 900ms 更好看）
const IDLE_SHOW_MS := 900.0
## faint hold 末帧停留 500ms 后 reset 回 idle
const FAINT_HOLD_MS := 500.0
## 状态摘要里的固定星级字样（动作调试不看星级）
const STAR_NOTE := "2★ 无关"
const SPEED_X2 := 2.0


static func _make_label(
	parent: Node,
	node_name: String,
	text: String,
	pos: Vector2,
	label_size: Vector2,
	font_size_px: int,
	color: Color
) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.position = pos
	label.size = label_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = false
	label.add_theme_font_size_override("font_size", font_size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


static func _make_button(node_name: String, text: String, kind: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	UiArt.style_button(btn, kind)
	return btn


static func _make_row_button(
	parent: Control, node_name: String, text: String, kind: String, height: float
) -> Button:
	var btn := _make_button(node_name, text, kind)
	btn.custom_minimum_size = Vector2(0.0, height)
	parent.add_child(btn)
	return btn


static func _build_ui(host) -> void:
	var bg := ColorRect.new()
	bg.name = "PaperBg"
	bg.color = UiArt.COL_PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)

	host._btn_back = _make_button("BtnBack", "返回", "paper")
	host._btn_back.position = Vector2(12.0, 8.0)
	host._btn_back.size = Vector2(84.0, 34.0)
	host._btn_back.custom_minimum_size = Vector2(84.0, 34.0)
	host._btn_back.add_theme_font_size_override("font_size", 14)
	host.add_child(host._btn_back)
	host._btn_back.pressed.connect(host._on_back_pressed)

	var title := _make_label(
		host,
		"LabTitle",
		"分件动作调试台 · 24 只",
		Vector2(104.0, 4.0),
		Vector2(316.0, 42.0),
		22,
		UiArt.COL_OUTLINE
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	host._status_label = _make_label(
		host, "LabStatus", "", Vector2(420.0, 6.0), Vector2(288.0, 38.0), 12, UiArt.COL_WOOD_DK
	)
	host._status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var controls := HBoxContainer.new()
	controls.name = "ControlRow"
	controls.position = Vector2(12.0, 46.0)
	controls.size = Vector2(696.0, 34.0)
	controls.add_theme_constant_override("separation", 6)
	host.add_child(controls)
	host._btn_replay = _make_row_button(controls, "BtnReplayAll", "重播全部", "primary", 34.0)
	host._btn_replay.custom_minimum_size = Vector2(96.0, 34.0)
	host._btn_pause = _make_row_button(controls, "BtnPause", "暂停", "paper", 34.0)
	host._btn_pause.custom_minimum_size = Vector2(70.0, 34.0)
	host._btn_speed = _make_row_button(controls, "BtnSpeed", "速度 1×", "paper", 34.0)
	host._btn_speed.custom_minimum_size = Vector2(92.0, 34.0)
	for btn in [host._btn_replay, host._btn_pause, host._btn_speed]:
		(btn as Button).add_theme_font_size_override("font_size", 13)
	host._btn_replay.pressed.connect(host.replay_all)
	host._btn_pause.pressed.connect(host._on_pause_pressed)
	host._btn_speed.pressed.connect(host._on_speed_pressed)

	var hint := _make_label(
		controls,
		"LabHint",
		"UnitRig 分件实机 · 五态循环 / 单态循环",
		Vector2.ZERO,
		Vector2(360.0, 34.0),
		11,
		UiArt.COL_GREY
	)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var mode_row := HBoxContainer.new()
	mode_row.name = "ModeRow"
	mode_row.position = Vector2(12.0, 84.0)
	mode_row.size = Vector2(696.0, 30.0)
	mode_row.add_theme_constant_override("separation", 5)
	host.add_child(mode_row)
	var mode_title := _make_label(
		mode_row, "ModeLabel", "状态模式", Vector2.ZERO, Vector2(52.0, 30.0), 12, UiArt.COL_WOOD_DK
	)
	mode_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for key in MODES:
		var mode_btn := _make_row_button(
			mode_row, "BtnMode_%s" % key, str(MODE_SHORT[key]), "paper", 30.0
		)
		mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode_btn.add_theme_font_size_override("font_size", 12)
		mode_btn.pressed.connect(host.set_mode.bind(str(key)))
		host._btn_modes[key] = mode_btn

	var families := HBoxContainer.new()
	families.name = "FamilyRow"
	families.position = Vector2(12.0, 118.0)
	families.size = Vector2(696.0, 30.0)
	families.add_theme_constant_override("separation", 5)
	host.add_child(families)
	for key in FAMILY_ORDER:
		var fam_btn := _make_row_button(
			families, "BtnFamily_%s" % key, str(FAMILY_SHORT[key]), "paper", 30.0
		)
		fam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fam_btn.add_theme_font_size_override("font_size", 12)
		fam_btn.pressed.connect(host.set_family.bind(key))
		host._btn_families[key] = fam_btn


static func _add_footer(host) -> void:
	_make_label(
		host,
		"LabFooter",
		"调试页 · 每格独立 UnitRig 循环演 idle/attack/skill/hit/faint · 仅用于查看分件动作",
		Vector2(12.0, 1530.0),
		Vector2(696.0, 20.0),
		11,
		UiArt.COL_GREY
	)


static func _sync_controls(host) -> void:
	for key in MODES:
		var mode_btn: Button = host._btn_modes.get(key, null)
		if mode_btn != null:
			UiArt.style_button(mode_btn, "primary" if str(key) == host._mode else "paper")
			mode_btn.add_theme_font_size_override("font_size", 12)
	for key in FAMILY_ORDER:
		var fam_btn: Button = host._btn_families.get(key, null)
		if fam_btn != null:
			UiArt.style_button(fam_btn, "primary" if str(key) == host._family else "paper")
			fam_btn.add_theme_font_size_override("font_size", 12)
	if host._btn_pause != null:
		host._btn_pause.text = "继续" if host._paused else "暂停"
	if host._btn_speed != null:
		host._btn_speed.text = "速度 %d×" % int(host._speed)
	if host._status_label != null:
		host._status_label.text = (
			"%s · %s · %d× · %s"
			% [
				STAR_NOTE,
				str(FAMILY_SHORT.get(host._family, host._family)),
				int(host._speed),
				str(MODE_SHORT.get(host._mode, host._mode)),
			]
		)
