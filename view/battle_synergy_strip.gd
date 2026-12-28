class_name BattleSynergyStrip
extends Control

## 战斗相位「双方羁绊」简洁条（只列已激活的羁绊：图标 + 个数，点图标才出面板）。
## 数据只读：SynergyModel.analyze_side（我方 / 敌方）→ active_entries；计数 / 档位 /
## 携带棋子全部来自 SynergyModel / Battle.habit_count，不在这里另写规则。
## 行 / 面板样式对齐 SynergyBar（bar_style / chip_style / SynergyDetailCard.rebuild_detail），
## 无描边；只在 BATTLE 相位可见，进入战斗时一次性快照（整场不变），离开即隐藏清面板。
## 商店 / 布阵的我方羁绊顶条（view/synergy_bar.gd）保持现状，两套互不干扰。

const MAX_CHIPS := SynergyBarParts.MAX_CHIPS
const CHIP_HEIGHT := SynergyBarParts.CHIP_HEIGHT
const CHIP_DOT := 22.0
const DETAIL_WIDTH := SynergyBarParts.DETAIL_WIDTH
## 详情卡落在条下方 8px（比顶条 popover 的 6px 松一点，棋盘中缝更透气）。
const DETAIL_TOP_GAP := 8.0
const MASK_COLOR := Color(0.10, 0.07, 0.05, 0.16)
const SIDES := [Battle.Side.ENEMY, Battle.Side.PLAYER]

var _catalog: UnitCatalog
var _panel: PanelContainer
var _row: HBoxContainer
var _side_hosts: Dictionary = {}
var _mask: ColorRect
var _detail_card: PanelContainer
var _detail_body: VBoxContainer
var _detail_id: String = ""
var _detail_side: int = -1
var _detail_entry: Dictionary = {}
var _by_habit: Dictionary = {}
var _active: Dictionary = {}
var _built: bool = false


static func side_key(side: int) -> String:
	return "enemy" if side == Battle.Side.ENEMY else "player"


static func side_label_key(side: int) -> String:
	return "synergy.side_enemy" if side == Battle.Side.ENEMY else "synergy.side_player"


func setup(parent: Control, catalog: UnitCatalog) -> void:
	_catalog = catalog
	name = "BattleSynergyStrip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func sync_phase(run: RunLoop, phase: int, entering_battle: bool) -> void:
	## run_demo_phase 每次 refresh 调这里：BATTLE 进入那一次快照双方条目，整场不变；
	## 非 BATTLE 隐藏并清掉打开的面板 / 遮罩。
	if phase != RunLoop.Phase.BATTLE:
		_hide_strip()
		return
	if entering_battle or not _built:
		snapshot(run)
		_rebuild_sides()
	_apply_visible()


func snapshot(run: RunLoop) -> void:
	## 一次性计算双方已激活羁绊（我方 / 敌方各一份 by_habit 供详情面板查询）。
	_by_habit.clear()
	_active.clear()
	for side in SIDES:
		var analysis: Dictionary = SynergyModel.analyze_side(_catalog, run, side)
		_by_habit[side] = analysis.get("by_habit", {})
		_active[side] = SynergyModel.active_entries(analysis)
	_built = true


func open_detail(side: int, habit_id: String) -> void:
	var by: Dictionary = _by_habit.get(side, {})
	if not by.has(habit_id):
		return
	var entry: Dictionary = (by[habit_id] as Dictionary).duplicate(true)
	entry["side_tag"] = side_label_key(side)
	_detail_side = side
	_detail_id = habit_id
	_detail_entry = entry
	SynergyDetailCard.rebuild_detail(self, entry)
	_mask.visible = true
	_detail_card.visible = true
	_detail_card.custom_minimum_size.x = DETAIL_WIDTH
	_detail_card.size = Vector2(DETAIL_WIDTH, 0.0)
	_sync_detail_size()


func close_detail() -> void:
	_detail_id = ""
	_detail_side = -1
	_detail_entry = {}
	if _detail_card != null:
		_detail_card.visible = false
	if _mask != null:
		_mask.visible = false


func is_detail_open() -> bool:
	return _detail_id != "" and _detail_card != null and _detail_card.visible


func detail_entry() -> Dictionary:
	return _detail_entry


func detail_side() -> int:
	return _detail_side


func is_strip_visible() -> bool:
	return _panel != null and _panel.visible


func active_ids(side: int) -> Array:
	var ids: Array = []
	for entry in _active.get(side, []):
		ids.append(str((entry as Dictionary).get("id", "")))
	return ids


func chip_ids(side: int) -> Array:
	var ids: Array = []
	var host: Node = _side_hosts.get(side)
	if host == null:
		return ids
	for child in host.get_children():
		if child.has_meta("habit_id") and not child.is_queued_for_deletion():
			ids.append(str(child.get_meta("habit_id")))
	return ids


func hidden_count(side: int) -> int:
	var host: Node = _side_hosts.get(side)
	if host == null:
		return 0
	var more := host.get_node_or_null("BattleSynergyMore_%s" % side_key(side))
	if more == null:
		return 0
	return int(more.get_meta("hidden", 0))


func _build() -> void:
	_mask = ColorRect.new()
	_mask.name = "BattleSynergyMask"
	_mask.color = MASK_COLOR
	_mask.mouse_filter = Control.MOUSE_FILTER_STOP
	_mask.visible = false
	## 明确逻辑像素落位：全屏遮罩只盖到战斗底栏上沿，不拦暂停 / 倍速 / 日志按钮。
	_mask.position = Vector2.ZERO
	_mask.size = Vector2(RunDemoLayout.CANVAS_SIZE.x, RunDemoLayout.BATTLE_DOCK_RECT.position.y)
	_mask.gui_input.connect(_on_mask_input)
	add_child(_mask)

	_panel = PanelContainer.new()
	_panel.name = "BattleSynergyPanel"
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", SynergyBarParts.bar_style())
	add_child(_panel)
	RunDemoLayout.place(_panel, RunDemoLayout.BATTLE_SYNERGY_RECT)
	_row = HBoxContainer.new()
	_row.name = "BattleSynergyRow"
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 12)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_row)
	for side in SIDES:
		var host := HBoxContainer.new()
		host.name = "BattleSynergySide_%s" % side_key(side)
		host.add_theme_constant_override("separation", 4)
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.visible = false
		_row.add_child(host)
		_side_hosts[side] = host

	_detail_card = PanelContainer.new()
	_detail_card.name = "BattleSynergyDetail"
	_detail_card.visible = false
	_detail_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_card.custom_minimum_size.x = DETAIL_WIDTH
	_detail_card.add_theme_stylebox_override("panel", UiArt.paper_style(16, 0.98))
	add_child(_detail_card)
	_detail_body = VBoxContainer.new()
	_detail_body.name = "DetailBody"
	_detail_body.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_detail_card.add_child(_detail_body)


func _process(_delta: float) -> void:
	_sync_detail_size()


func _hide_strip() -> void:
	if _panel != null:
		_panel.visible = false
	close_detail()
	_built = false
	_by_habit.clear()
	_active.clear()


func _apply_visible() -> void:
	var any_active := not (_active.get(Battle.Side.ENEMY, []) as Array).is_empty()
	any_active = any_active or not (_active.get(Battle.Side.PLAYER, []) as Array).is_empty()
	_panel.visible = any_active
	if not any_active:
		close_detail()


func _rebuild_sides() -> void:
	for side in SIDES:
		var host: HBoxContainer = _side_hosts[side]
		for child in host.get_children():
			host.remove_child(child)
			child.queue_free()
		var entries: Array = _active.get(side, [])
		host.visible = not entries.is_empty()
		if entries.is_empty():
			continue
		var label := SynergyBarParts.small_label(I18n.t(side_label_key(side)), 0.72)
		label.name = "BattleSynergySideLabel"
		host.add_child(label)
		var shown := mini(entries.size(), MAX_CHIPS)
		for i in shown:
			host.add_child(_make_chip(side, entries[i] as Dictionary))
		if entries.size() > shown:
			host.add_child(_make_more(side, entries.size() - shown))


func _make_chip(side: int, entry: Dictionary) -> Button:
	## 图标 + 个数：整枚可点，点开该侧这条羁绊的详情面板。
	var habit_id := str(entry.get("id", ""))
	var count := int(entry.get("count", 0))
	var btn := Button.new()
	btn.name = "BattleSynergyChip_%s_%s" % [side_key(side), habit_id]
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", SynergyBarParts.chip_style(true, false))
	btn.add_theme_stylebox_override("hover", SynergyBarParts.chip_style(true, true))
	btn.add_theme_stylebox_override("pressed", SynergyBarParts.chip_style(true, true))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.set_meta("habit_id", habit_id)
	btn.set_meta("side", side_key(side))
	btn.set_meta("count", count)
	var row := HBoxContainer.new()
	row.name = "ChipRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 7.0
	row.offset_right = -8.0
	btn.add_child(row)
	row.add_child(HabitBadge.make_dot(habit_id, CHIP_DOT, false))
	var count_l := Label.new()
	count_l.name = "CountLabel"
	count_l.text = str(count)
	count_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	count_l.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	count_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(count_l)
	btn.custom_minimum_size = Vector2(
		CHIP_DOT + 4.0 + maxf(count_l.get_minimum_size().x, 10.0) + 15.0, CHIP_HEIGHT
	)
	btn.pressed.connect(open_detail.bind(side, habit_id))
	return btn


func _make_more(side: int, hidden: int) -> Label:
	## 超过 4 枚时的「+N」小标：不可点（点图标才出面板，这里只表示省略）。
	var tag := Label.new()
	tag.name = "BattleSynergyMore_%s" % side_key(side)
	tag.text = "+%d" % hidden
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.custom_minimum_size = Vector2(0.0, CHIP_HEIGHT)
	tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tag.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
	tag.add_theme_stylebox_override("normal", UiArt.flat_style("chip_paper", 6, 3, 6, 3))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.set_meta("hidden", hidden)
	return tag


func _sync_detail_size() -> void:
	## 详情卡按内容自适应高度（autowrap 要等布局一帧），每帧对齐条下方 8px、水平居中。
	if _detail_card == null or not _detail_card.visible:
		return
	var min_size: Vector2 = _detail_card.get_combined_minimum_size()
	var want := Vector2(maxf(DETAIL_WIDTH, min_size.x), min_size.y)
	if _detail_card.size != want:
		_detail_card.size = want
	var rect := RunDemoLayout.BATTLE_SYNERGY_RECT
	_detail_card.position = Vector2(
		(RunDemoLayout.CANVAS_SIZE.x - want.x) * 0.5, rect.position.y + rect.size.y + DETAIL_TOP_GAP
	)


func _on_mask_input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if not pressed:
		return
	_mask.accept_event()
	close_detail()


func _wrap_label(text: String, token: String, color: Color) -> Label:
	## SynergyDetailCard.rebuild_detail / make_tier_row 调用的 host 签名。
	return SynergyBarParts.wrap_label(text, token, color)


func _style_near_tag(tag: Label) -> void:
	## SynergyDetailCard.make_status_box 的 host 签名（已激活条目不会走「差1」分支）。
	SynergyBarParts.style_near_tag(tag)
