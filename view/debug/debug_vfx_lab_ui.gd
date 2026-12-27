class_name DebugVfxLabUi
extends RefCounted

## 技能特效调试台 UI 构造块（DebugVfxLabUi，全 static）：标题 / 状态摘要 / 控制行 /
## 星级行 / 家族行 / 页脚 / 特效 overlay + 状态回填。从 view/debug/debug_vfx_lab.gd 原样迁出，
## 节点名 / 坐标 / 文案 / 配色 / 字号 / 信号接线逐字不变。
## host 为 DebugVfxLab 实例，动态读写 host._btn_* / _status_label / _star / _family /
## _speed / _paused / _overlay 并调 host 既有方法；不反向引用 DebugVfxLab。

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
## 定向技能（湿毛巾 / 打哈欠 / 合唱干扰）出手点在棋子左侧 96px（同 capture_skill_vfx_grid）
const CAST_OFFSET_X := 96.0
## 每格特效播完到下一次重播之间的停顿
const REPLAY_DELAY_MS := 450.0
const STARS := [1, 2, 3]
const DEFAULT_STAR := 2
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
	parent: Control, node_name: String, text: String, kind: String
) -> Button:
	var btn := _make_button(node_name, text, kind)
	btn.custom_minimum_size = Vector2(0.0, 40.0)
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
	host._btn_back.position = Vector2(12.0, 14.0)
	host._btn_back.size = Vector2(84.0, 40.0)
	host._btn_back.custom_minimum_size = Vector2(84.0, 40.0)
	host.add_child(host._btn_back)
	host._btn_back.pressed.connect(host._on_back_pressed)

	var title := _make_label(
		host,
		"LabTitle",
		"技能特效调试台 · 24 只",
		Vector2(104.0, 10.0),
		Vector2(364.0, 44.0),
		24,
		UiArt.COL_OUTLINE
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	host._status_label = _make_label(
		host, "LabStatus", "", Vector2(470.0, 14.0), Vector2(238.0, 36.0), 13, UiArt.COL_WOOD_DK
	)
	host._status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var controls := HBoxContainer.new()
	controls.name = "ControlRow"
	controls.position = Vector2(12.0, 62.0)
	controls.size = Vector2(696.0, 42.0)
	controls.add_theme_constant_override("separation", 8)
	host.add_child(controls)
	host._btn_replay = _make_row_button(controls, "BtnReplayAll", "重播全部", "primary")
	host._btn_pause = _make_row_button(controls, "BtnPause", "暂停", "paper")
	host._btn_speed = _make_row_button(controls, "BtnSpeed", "速度 1×", "paper")
	host._btn_replay.pressed.connect(host.replay_all)
	host._btn_pause.pressed.connect(host._on_pause_pressed)
	host._btn_speed.pressed.connect(host._on_speed_pressed)

	var spacer := Control.new()
	spacer.name = "Spacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(spacer)

	var star_label := Label.new()
	star_label.name = "StarLabel"
	star_label.text = "星级"
	star_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	star_label.add_theme_font_size_override("font_size", 13)
	star_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	controls.add_child(star_label)
	for value in STARS:
		var star_btn := _make_row_button(
			controls, "BtnStar%d" % int(value), "%d★" % int(value), "paper"
		)
		star_btn.pressed.connect(host.set_star.bind(int(value)))
		host._btn_stars[int(value)] = star_btn

	var families := HBoxContainer.new()
	families.name = "FamilyRow"
	families.position = Vector2(12.0, 110.0)
	families.size = Vector2(696.0, 44.0)
	families.add_theme_constant_override("separation", 6)
	host.add_child(families)
	for key in FAMILY_ORDER:
		var fam_btn := _make_row_button(
			families, "BtnFamily_%s" % key, str(FAMILY_SHORT[key]), "paper"
		)
		fam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fam_btn.pressed.connect(host.set_family.bind(key))
		host._btn_families[key] = fam_btn


static func _add_overlay(host) -> void:
	## 页面级 overlay：在格子之上画特效，坐标就用页面坐标（格子中心 / 定向技能出手点）。
	host._overlay = Node2D.new()
	host._overlay.name = "VfxOverlay"
	host._overlay.position = Vector2.ZERO
	host.add_child(host._overlay)


static func _add_footer(host) -> void:
	_make_label(
		host,
		"LabFooter",
		"调试页 · 每格循环播放该棋子的技能元素特效 · 仅用于查看效果",
		Vector2(12.0, 1528.0),
		Vector2(696.0, 20.0),
		11,
		UiArt.COL_GREY
	)


static func _sync_controls(host) -> void:
	for value in STARS:
		var star_btn: Button = host._btn_stars.get(int(value), null)
		if star_btn != null:
			UiArt.style_button(star_btn, "primary" if int(value) == host._star else "paper")
	for key in FAMILY_ORDER:
		var fam_btn: Button = host._btn_families.get(key, null)
		if fam_btn != null:
			UiArt.style_button(fam_btn, "primary" if str(key) == host._family else "paper")
			fam_btn.add_theme_font_size_override("font_size", 14)
	if host._btn_pause != null:
		host._btn_pause.text = "继续" if host._paused else "暂停"
	if host._btn_speed != null:
		host._btn_speed.text = "速度 %d×" % int(host._speed)
	if host._status_label != null:
		host._status_label.text = (
			"%d★ · %s · %d×"
			% [host._star, str(FAMILY_SHORT.get(host._family, host._family)), int(host._speed)]
		)
