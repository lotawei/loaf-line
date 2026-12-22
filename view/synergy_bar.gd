class_name SynergyBar
extends Control

## 顶部「我方羁绊」条：只列玩家场上阵容里已激活 / 差 1 的羁绊。
## 计数与档位复用 SynergyModel / Battle.habit_count（不重复 unit_id 规则）；
## 文案（名字 / 档位 desc / blurb）全部读 data/habits/*.json，配色读 data/ui/habit_badges.json。
## 点击任意羁绊弹小详情；首次凑成任意羁绊时弹一条不阻塞横幅（每局每条一次）。

## 布阵/商店相位条落在 HUD 下方：商店在 HUD 与紧凑棋盘上沿之间的空带，
## 布阵在提示条下方、舞台上方；两处都不压棋盘草垫、不越安全区。
const SHOP_RECT := Rect2(12.0, 98.0, 696.0, 36.0)
const LINEUP_RECT := Rect2(12.0, 172.0, 696.0, 36.0)
const MAX_CHIPS := 4
const CHIP_HEIGHT := 28.0
const CHIP_DOT := 22.0
## 超过 MAX_CHIPS 时右侧「+N」按钮展开的全部羁绊卡：与顶条同宽，落在顶条下方。
const ALL_CARD_WIDTH := 672.0
const BANNER_HOLD_SEC := 3.0
const BANNER_FADE_SEC := 0.45
const BANNER_HEIGHT := 64.0
const BANNER_LABEL_WIDTH := 600.0
const DETAIL_WIDTH := 448.0
const DETAIL_TOP_GAP := 6.0

var _catalog: UnitCatalog
var _analysis: Dictionary = {}
var _phase: int = -1
var _bar_panel: PanelContainer
var _bar_row: HBoxContainer
var _chips_host: HBoxContainer
var _title_label: Label
var _detail_mask: ColorRect
var _detail_card: PanelContainer
var _detail_body: VBoxContainer
var _detail_id: String = ""
var _all_card: PanelContainer
var _all_flow: HFlowContainer
var _all_title: Label
var _all_open: bool = false
var _banner_wrap: CenterContainer
var _banner_panel: PanelContainer
var _banner_row: HBoxContainer
var _banner_label: Label
var _banner_queue: Array = []
var _banner_left: float = 0.0
var _banner_id: String = ""
var _announced: Dictionary = {}
var _prev_active: Dictionary = {}


func setup(parent: Control, catalog: UnitCatalog) -> void:
	_catalog = catalog
	name = "SynergyBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	_detail_mask = ColorRect.new()
	_detail_mask.name = "SynergyDetailMask"
	_detail_mask.color = Color(0.10, 0.07, 0.05, 0.16)
	_detail_mask.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_mask.visible = false
	_detail_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail_mask.gui_input.connect(_on_detail_mask_input)
	add_child(_detail_mask)
	var canvas := _find_logical_canvas()
	if canvas != null:
		canvas.register_host_bleed(_detail_mask)

	_bar_panel = PanelContainer.new()
	_bar_panel.name = "SynergyBarPanel"
	_bar_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar_panel.add_theme_stylebox_override("panel", _bar_style())
	add_child(_bar_panel)
	_bar_row = HBoxContainer.new()
	_bar_row.name = "BarRow"
	_bar_row.add_theme_constant_override("separation", 6)
	_bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_panel.add_child(_bar_row)
	var title := _small_label(I18n.t("synergy.title"), 0.72)
	title.name = "Title"
	_title_label = title
	_bar_row.add_child(title)
	_chips_host = HBoxContainer.new()
	_chips_host.name = "Chips"
	_chips_host.add_theme_constant_override("separation", 6)
	_chips_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chips_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_row.add_child(_chips_host)

	_detail_card = PanelContainer.new()
	_detail_card.name = "SynergyDetailCard"
	_detail_card.visible = false
	_detail_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_card.add_theme_stylebox_override("panel", UiArt.paper_style(16, 0.98))
	add_child(_detail_card)
	_detail_body = VBoxContainer.new()
	_detail_body.name = "DetailBody"
	_detail_body.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_detail_card.add_child(_detail_body)

	_all_card = PanelContainer.new()
	_all_card.name = "SynergyAllCard"
	_all_card.visible = false
	_all_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_all_card.custom_minimum_size.x = ALL_CARD_WIDTH
	_all_card.add_theme_stylebox_override("panel", UiArt.paper_style(16, 0.98))
	add_child(_all_card)
	var all_body := VBoxContainer.new()
	all_body.name = "AllBody"
	all_body.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	_all_card.add_child(all_body)
	var all_head := HBoxContainer.new()
	all_head.name = "AllHead"
	all_head.add_theme_constant_override("separation", 8)
	all_body.add_child(all_head)
	_all_title = Label.new()
	_all_title.name = "AllTitle"
	_all_title.text = I18n.t("synergy.all_title")
	_all_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_all_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_all_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_all_title.add_theme_color_override("font_color", UiArt.COL_INK)
	all_head.add_child(_all_title)
	var all_close := Button.new()
	all_close.name = "AllClose"
	all_close.text = I18n.t("synergy.close")
	all_close.focus_mode = Control.FOCUS_NONE
	all_close.custom_minimum_size = Vector2(64, 32)
	UiArt.style_button(all_close, "ghost")
	all_close.pressed.connect(close_all)
	all_head.add_child(all_close)
	_all_flow = HFlowContainer.new()
	_all_flow.name = "AllChips"
	_all_flow.add_theme_constant_override("h_separation", 6)
	_all_flow.add_theme_constant_override("v_separation", 6)
	_all_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all_body.add_child(_all_flow)

	_banner_wrap = CenterContainer.new()
	_banner_wrap.name = "SynergyBannerWrap"
	_banner_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_wrap.visible = false
	add_child(_banner_wrap)
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "SynergyBanner"
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.custom_minimum_size = Vector2(0.0, 36.0)
	_banner_panel.add_theme_stylebox_override("panel", _banner_style())
	_banner_wrap.add_child(_banner_panel)
	_banner_row = HBoxContainer.new()
	_banner_row.name = "BannerRow"
	_banner_row.add_theme_constant_override("separation", 8)
	_banner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(_banner_row)
	_banner_label = Label.new()
	_banner_label.name = "BannerText"
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.custom_minimum_size.x = BANNER_LABEL_WIDTH
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	_banner_label.add_theme_color_override("font_color", UiArt.COL_INK)
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_row.add_child(_banner_label)


func refresh(run: RunLoop, phase: int) -> void:
	_phase = phase
	_analysis = SynergyModel.analyze(_catalog, run)
	if _detail_id != "":
		close_detail()
	if _all_open:
		close_all()
	_rebuild_bar()
	_announce_new()
	_apply_phase_layout(phase)


func open_detail(habit_id: String) -> void:
	var by_habit: Dictionary = _analysis.get("by_habit", {})
	if not by_habit.has(habit_id):
		return
	close_all()
	_detail_id = habit_id
	var entry: Dictionary = by_habit[habit_id]
	_rebuild_detail(entry)
	_detail_mask.visible = true
	_detail_card.visible = true
	_detail_card.custom_minimum_size.x = DETAIL_WIDTH
	_detail_card.size = Vector2(DETAIL_WIDTH, 0.0)
	_sync_detail_size()


func close_detail() -> void:
	_detail_id = ""
	if _detail_card != null:
		_detail_card.visible = false
	if _detail_mask != null and not _all_open:
		_detail_mask.visible = false


func open_all() -> void:
	## 「+N」展开全部：同一套 chip（已激活实心 / 差 1 淡底）平铺在顶条下方的卡里。
	var entries: Array = _analysis.get("entries", [])
	if entries.is_empty():
		return
	close_detail()
	_all_open = true
	_rebuild_all(entries)
	_detail_mask.visible = true
	_all_card.visible = true
	_sync_all_size()


func close_all() -> void:
	_all_open = false
	if _all_card != null:
		_all_card.visible = false
	if _detail_mask != null and _detail_id == "":
		_detail_mask.visible = false


func is_all_open() -> bool:
	return _all_open and _all_card != null and _all_card.visible


func all_chip_ids() -> Array:
	var ids: Array = []
	if _all_flow == null:
		return ids
	for child in _all_flow.get_children():
		if child.has_meta("habit_id") and not child.is_queued_for_deletion():
			ids.append(str(child.get_meta("habit_id")))
	return ids


func close_popovers() -> void:
	close_detail()
	close_all()


func is_detail_open() -> bool:
	return _detail_id != "" and _detail_card != null and _detail_card.visible


func detail_entry() -> Dictionary:
	if _detail_id == "":
		return {}
	return (_analysis.get("by_habit", {}) as Dictionary).get(_detail_id, {})


func chip_ids() -> Array:
	var ids: Array = []
	for child in _chips_host.get_children():
		if child.has_meta("habit_id"):
			ids.append(str(child.get_meta("habit_id")))
	return ids


func is_banner_active() -> bool:
	return _banner_left > 0.0 and _banner_wrap != null and _banner_wrap.visible


func banner_text() -> String:
	return _banner_label.text if is_banner_active() else ""


func pending_banner_count() -> int:
	return _banner_queue.size()


func reset_announcements() -> void:
	## 测试 / 新一局用：清掉「已提示过」记录（正常一局只提示每条羁绊一次）。
	_announced.clear()
	_prev_active.clear()


func _bar_rect() -> Rect2:
	if _phase == RunLoop.Phase.LINEUP:
		return LINEUP_RECT
	return SHOP_RECT


func _rebuild_bar() -> void:
	_clear_chips()
	var entries: Array = _analysis.get("entries", [])
	if entries.is_empty():
		var hint := _small_label(I18n.t("synergy.hint_empty"), 0.60)
		hint.name = "Hint"
		_chips_host.add_child(hint)
		return
	var shown := mini(entries.size(), MAX_CHIPS)
	_fill_chips(entries, shown)
	## 4 条以内永不出现「+N」，展示和以前一致；只有溢出时才可能挤，
	## 这时按顶条实际可用宽度收一档，保证「+N」按钮不被挤出条外。
	while entries.size() > shown and shown > 1:
		if _chips_host.get_combined_minimum_size().x <= _chips_available_width() + 0.5:
			break
		shown -= 1
		_clear_chips()
		_fill_chips(entries, shown)


func _clear_chips() -> void:
	for child in _chips_host.get_children():
		_chips_host.remove_child(child)
		child.queue_free()


func _fill_chips(entries: Array, shown: int) -> void:
	for i in shown:
		_chips_host.add_child(_make_chip(entries[i] as Dictionary))
	if entries.size() <= shown:
		return
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips_host.add_child(spacer)
	_chips_host.add_child(_make_more_button(entries.size() - shown))


func _chips_available_width() -> float:
	## 顶条内可给 chip 行的宽度：条宽 - 面板左右 8 边距 - 标题 - 行内 6 间距。
	var title_w := _title_label.get_combined_minimum_size().x if _title_label != null else 0.0
	return _bar_rect().size.x - 16.0 - title_w - 6.0


func _rebuild_all(entries: Array) -> void:
	for child in _all_flow.get_children():
		_all_flow.remove_child(child)
		child.queue_free()
	if _all_title != null:
		_all_title.text = I18n.t("synergy.all_title_count", {"count": entries.size()})
	for entry in entries:
		_all_flow.add_child(_make_chip(entry as Dictionary))


func _make_more_button(hidden: int) -> Button:
	## 超过 MAX_CHIPS 时右侧「+N」：可点展开全部羁绊，不把多出来的条目直接截掉。
	var btn := Button.new()
	btn.name = "More"
	btn.text = "+%d" % hidden
	btn.tooltip_text = I18n.t("synergy.more_tooltip")
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(0.0, CHIP_HEIGHT)
	btn.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	btn.add_theme_stylebox_override("normal", _more_style(false))
	btn.add_theme_stylebox_override("hover", _more_style(true))
	btn.add_theme_stylebox_override("pressed", _more_style(true))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(key, UiArt.COL_INK)
	btn.pressed.connect(open_all)
	return btn


func _make_chip(entry: Dictionary) -> PanelContainer:
	var habit_id := str(entry.get("id", ""))
	var state := str(entry.get("state", SynergyModel.STATE_IDLE))
	var active := state == SynergyModel.STATE_ACTIVE
	var chip := PanelContainer.new()
	chip.name = "Chip_%s" % habit_id
	chip.custom_minimum_size = Vector2(0.0, CHIP_HEIGHT)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var base_style := _chip_style(active, false)
	chip.add_theme_stylebox_override("panel", base_style)
	chip.set_meta("habit_id", habit_id)
	chip.set_meta("state", state)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	row.add_child(HabitBadge.make_dot(habit_id, CHIP_DOT, not active))
	var name_l := _small_label(str(entry.get("name", habit_id)), 1.0)
	name_l.name = "NameLabel"
	if active:
		## 已激活：亮纸字压在实心深木底上
		name_l.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	else:
		name_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.82))
	row.add_child(name_l)
	var state_l := _small_label("", 1.0)
	state_l.name = "StateLabel"
	if active:
		## 已激活：亮黄「✓档位」，和深木底一起把「成了」说清楚
		state_l.text = "✓%d" % int(entry.get("active_tier", 0))
		state_l.add_theme_color_override("font_color", UiArt.COL_YELLOW)
	else:
		state_l.text = "%d/%d" % [int(entry.get("count", 0)), int(entry.get("first_need", 2))]
		state_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.70))
	row.add_child(state_l)
	if state == SynergyModel.STATE_NEAR:
		var tag := Label.new()
		tag.name = "NearTag"
		tag.text = I18n.t("synergy.near_tag")
		_style_near_tag(tag)
		row.add_child(tag)
	var hit := Button.new()
	hit.name = "Hit"
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(st, empty)
	hit.pressed.connect(_on_chip_pressed.bind(habit_id))
	hit.mouse_entered.connect(
		func() -> void:
			if is_instance_valid(chip):
				chip.add_theme_stylebox_override("panel", _chip_style(active, true))
	)
	hit.mouse_exited.connect(
		func() -> void:
			if is_instance_valid(chip):
				chip.add_theme_stylebox_override("panel", base_style)
	)
	chip.add_child(hit)
	chip.gui_input.connect(_on_chip_gui_input.bind(habit_id))
	return chip


func _style_near_tag(tag: Label) -> void:
	## 「差1」实心焦糖橙小胶囊 + 深墨字（对比 ≥ 4.5:1），淡底 chip 上也能一眼看到。
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tag.add_theme_color_override("font_color", UiArt.COL_INK)
	tag.add_theme_stylebox_override("normal", _near_tag_style())
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _on_chip_pressed(habit_id: String) -> void:
	open_detail(habit_id)


func _on_chip_gui_input(event: InputEvent, habit_id: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			open_detail(habit_id)
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		open_detail(habit_id)


func _on_detail_mask_input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
	if not pressed:
		return
	_detail_mask.accept_event()
	close_popovers()


func _find_logical_canvas() -> LogicalCanvas:
	var node: Node = self
	while node != null:
		if node is LogicalCanvas:
			return node as LogicalCanvas
		node = node.get_parent()
	return null


func _rebuild_detail(entry: Dictionary) -> void:
	for child in _detail_body.get_children():
		_detail_body.remove_child(child)
		child.queue_free()
	var habit_id := str(entry.get("id", ""))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	_detail_body.add_child(head)
	head.add_child(HabitBadge.make_dot(habit_id, 26.0, false))
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	head.add_child(title_col)
	var title := Label.new()
	title.name = "DetailTitle"
	title.text = str(entry.get("name", habit_id))
	title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	title.add_theme_color_override("font_color", UiArt.COL_INK)
	title_col.add_child(title)
	var blurb := str(entry.get("blurb", ""))
	if blurb != "":
		var blurb_l := _wrap_label(blurb, "caption", Color(UiArt.COL_INK, 0.62))
		blurb_l.name = "DetailBlurb"
		title_col.add_child(blurb_l)
	var close_btn := Button.new()
	close_btn.name = "DetailClose"
	close_btn.text = I18n.t("synergy.close")
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(64, 32)
	UiArt.style_button(close_btn, "ghost")
	close_btn.pressed.connect(close_detail)
	head.add_child(close_btn)
	_detail_body.add_child(_make_status_box(entry))
	for t in entry.get("tiers", []):
		if typeof(t) == TYPE_DICTIONARY:
			_detail_body.add_child(_make_tier_row(t as Dictionary))
	var units: Array = entry.get("units", [])
	var names: PackedStringArray = PackedStringArray()
	for u in units:
		names.append(str(u))
	var units_l := _wrap_label(
		I18n.t("synergy.units_line", {"names": I18n.t("synergy.list_sep").join(names)}),
		"caption",
		Color(UiArt.COL_INK, 0.74)
	)
	units_l.name = "DetailUnits"
	_detail_body.add_child(units_l)


func _make_status_box(entry: Dictionary) -> PanelContainer:
	## 「当前队伍 x/2」横条与顶条同心：已激活 = 实心深木底亮字 + 亮黄勾，
	## 差 1 = 淡底 + 橙「差1」小胶囊，弹窗和顶条一套读法。
	var state := str(entry.get("state", ""))
	var active := state == SynergyModel.STATE_ACTIVE
	var near := state == SynergyModel.STATE_NEAR
	var box := PanelContainer.new()
	box.name = "DetailStatusBox"
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = UiArt.COL_WOOD_DK
	elif near:
		sb.bg_color = Color(UiArt.COL_PAPER_MID, 0.62)
	else:
		sb.bg_color = Color(UiArt.COL_PAPER_MID, 0.45)
	sb.set_corner_radius_all(UiThemeConfig.radius("md"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 6.0
	box.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.name = "StatusRow"
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	if active:
		var check := Label.new()
		check.name = "DetailStatusCheck"
		check.text = "✓"
		check.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		check.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
		check.add_theme_color_override("font_color", UiArt.COL_YELLOW)
		check.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(check)
	var status := Label.new()
	status.name = "DetailStatus"
	status.text = _progress_line(entry)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_theme_font_size_override("font_size", UiThemeConfig.font_size("body"))
	if active:
		status.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	elif near:
		status.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	else:
		status.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.78))
	row.add_child(status)
	if near:
		var tag := Label.new()
		tag.name = "DetailNearTag"
		tag.text = I18n.t("synergy.near_tag")
		_style_near_tag(tag)
		row.add_child(tag)
	return box


func _make_tier_row(td: Dictionary) -> PanelContainer:
	var active := bool(td.get("active", false))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override(
		"panel", UiArt.flat_style("chip_paper" if active else "chip_muted", 10, 6, 10, 6)
	)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(col)
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head_row)
	var tier_title := Label.new()
	tier_title.text = I18n.t(
		"synergy.tier_title", {"count": int(td.get("count", 0)), "name": str(td.get("name", ""))}
	)
	tier_title.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	tier_title.add_theme_color_override(
		"font_color", UiArt.COL_INK if active else Color(UiArt.COL_INK, 0.45)
	)
	tier_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(tier_title)
	var state_tag := Label.new()
	state_tag.text = (I18n.t("synergy.tier_active") if active else I18n.t("synergy.tier_inactive"))
	state_tag.add_theme_font_size_override("font_size", UiThemeConfig.font_size("small"))
	state_tag.add_theme_color_override(
		"font_color", UiArt.COL_LEAF_DK if active else Color(UiArt.COL_INK, 0.45)
	)
	state_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(state_tag)
	var desc_l := _wrap_label(
		str(td.get("desc", "")), "body", UiArt.COL_INK if active else Color(UiArt.COL_INK, 0.45)
	)
	desc_l.name = "TierDesc_%d" % int(td.get("count", 0))
	col.add_child(desc_l)
	return box


func _progress_line(entry: Dictionary) -> String:
	var count := int(entry.get("count", 0))
	var first_need := int(entry.get("first_need", 2))
	var active_tier := int(entry.get("active_tier", 0))
	var next_tier := int(entry.get("next_tier", 0))
	var state := str(entry.get("state", ""))
	if state == SynergyModel.STATE_ACTIVE:
		if next_tier > 0:
			return (
				I18n
				. t(
					"synergy.progress_active_next",
					{
						"count": count,
						"active": active_tier,
						"next": next_tier,
						"gap": next_tier - count,
					}
				)
			)
		return I18n.t("synergy.progress_active_max", {"count": count, "active": active_tier})
	if state == SynergyModel.STATE_NEAR:
		return I18n.t(
			"synergy.progress_near", {"count": count, "need": first_need, "tier": first_need}
		)
	return I18n.t("synergy.progress_plain", {"count": count, "need": first_need})


func _announce_new() -> void:
	for entry in _analysis.get("all", []):
		var e: Dictionary = entry
		var hid := str(e.get("id", ""))
		var first_need := int(e.get("first_need", 2))
		var active_tier := int(e.get("active_tier", 0))
		var prev := int(_prev_active.get(hid, 0))
		if active_tier >= first_need and prev < first_need and not _announced.has(hid):
			_announced[hid] = true
			_enqueue_banner(e)
		_prev_active[hid] = active_tier


func _enqueue_banner(entry: Dictionary) -> void:
	var tier_count := int(entry.get("active_tier", 0))
	var desc := ""
	for row in entry.get("tiers", []):
		if (
			typeof(row) == TYPE_DICTIONARY
			and int((row as Dictionary).get("count", 0)) == tier_count
		):
			desc = str((row as Dictionary).get("desc", ""))
			break
	var text := I18n.t(
		"synergy.banner", {"name": str(entry.get("name", "")), "count": tier_count, "desc": desc}
	)
	_banner_queue.append({"id": str(entry.get("id", "")), "text": text})
	if _banner_left <= 0.0:
		_show_next_banner()


func _show_next_banner() -> void:
	if _banner_queue.is_empty():
		_banner_left = 0.0
		_banner_id = ""
		_banner_wrap.visible = false
		_banner_wrap.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return
	var item: Dictionary = _banner_queue.pop_front()
	_banner_id = str(item.get("id", ""))
	_banner_left = BANNER_HOLD_SEC
	_banner_label.text = str(item.get("text", ""))
	# 左侧小圆标随羁绊换色：清掉旧标重建
	for child in _banner_row.get_children():
		_banner_row.remove_child(child)
		if child != _banner_label:
			child.queue_free()
	_banner_row.add_child(HabitBadge.make_dot(_banner_id, 24.0, false))
	_banner_row.add_child(_banner_label)
	_banner_wrap.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_banner_wrap.visible = true
	_place_banner()


func _place_banner() -> void:
	var show_bar := _phase == RunLoop.Phase.SHOP or _phase == RunLoop.Phase.LINEUP
	var top := 104.0
	if show_bar:
		top = _bar_rect().position.y + _bar_rect().size.y + 6.0
	_banner_wrap.position = Vector2(12.0, top)
	_banner_wrap.size = Vector2(696.0, BANNER_HEIGHT)


func _sync_detail_size() -> void:
	## 详情卡按内容自适应高度：autowrap 文案要等布局一帧才有正确最小高度，所以每帧校准。
	if _detail_card == null or not _detail_card.visible:
		return
	var min_size := _detail_card.get_combined_minimum_size()
	var want := Vector2(maxf(DETAIL_WIDTH, min_size.x), min_size.y)
	if _detail_card.size != want:
		_detail_card.size = want
		var rect := _bar_rect()
		_detail_card.position = Vector2(
			(720.0 - want.x) * 0.5, rect.position.y + rect.size.y + DETAIL_TOP_GAP
		)


func _sync_all_size() -> void:
	## 展开卡定宽 672，高度随 HFlow 换行自适应；每帧对齐到顶条下方。
	if _all_card == null or not _all_card.visible:
		return
	var want := Vector2(ALL_CARD_WIDTH, _all_card.get_combined_minimum_size().y)
	if _all_card.size != want:
		_all_card.size = want
	var rect := _bar_rect()
	_all_card.position = Vector2(
		(720.0 - ALL_CARD_WIDTH) * 0.5, rect.position.y + rect.size.y + DETAIL_TOP_GAP
	)


func _process(delta: float) -> void:
	_sync_detail_size()
	_sync_all_size()
	if _banner_left <= 0.0:
		return
	_banner_left -= delta
	if _banner_left <= 0.0:
		_show_next_banner()
		return
	var alpha := clampf(_banner_left / BANNER_FADE_SEC, 0.0, 1.0)
	_banner_wrap.modulate = Color(1.0, 1.0, 1.0, alpha)


func _apply_phase_layout(phase: int) -> void:
	var show_bar := phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP
	_bar_panel.visible = show_bar
	if show_bar:
		var rect := _bar_rect()
		_bar_panel.position = rect.position
		_bar_panel.size = rect.size
	var banner_ok := show_bar or phase == RunLoop.Phase.BATTLE
	if not banner_ok:
		_banner_wrap.visible = false
		_banner_queue.clear()
		_banner_left = 0.0
		_banner_id = ""
	elif _banner_left > 0.0:
		_banner_wrap.visible = true
		_place_banner()


func _small_label(text: String, ink_alpha: float) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, ink_alpha))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _wrap_label(text: String, token: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = DETAIL_WIDTH - 40.0
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size(token))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _bar_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER, 0.90)
	sb.set_corner_radius_all(UiThemeConfig.radius("md"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.shadow_color = Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_small_alpha())
	sb.shadow_size = UiThemeConfig.shadow_small_blur()
	sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y() / 2))
	return sb


func _chip_style(active: bool, hover: bool) -> StyleBoxFlat:
	## 已激活 = 实心深木底（不透明）+ 亮纸字 + 亮黄「✓档位」，一眼看出凑成了；
	## 差 1 = 低饱和半透明纸白淡底，靠实心橙色「差1」小胶囊提醒还差一只。
	## 两种都无描边，靠底色明度 / 饱和度拉开差距（沿用既有圆角 = 胶囊）。
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = UiArt.COL_WOOD_DK.lightened(0.10) if hover else UiArt.COL_WOOD_DK
	else:
		sb.bg_color = Color(UiArt.COL_PAPER_HI, 0.70 if hover else 0.46)
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 7.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	if active:
		sb.shadow_color = Color(UiArt.COL_SHADOW, 0.20)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(0.0, 1.0)
	return sb


func _near_tag_style() -> StyleBoxFlat:
	## 「差1」：实心焦糖橙小胶囊（和主 CTA 同色），深墨字对比 ≥ 4.5:1。
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_ACCENT
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	return sb


func _more_style(hover: bool) -> StyleBoxFlat:
	## 「+N」展开按钮：实心焦糖橙小胶囊（可点），深墨字对比 ≥ 4.5:1。
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiArt.COL_ACCENT_LT if hover else UiArt.COL_ACCENT
	sb.set_corner_radius_all(int(CHIP_HEIGHT * 0.5))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 2.0
	return sb


func _banner_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UiArt.COL_PAPER_HI, 0.97)
	sb.set_corner_radius_all(UiThemeConfig.radius("xl"))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	sb.content_margin_left = 14.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	sb.shadow_color = Color(UiArt.COL_SHADOW, UiThemeConfig.shadow_alpha())
	sb.shadow_size = UiThemeConfig.shadow_blur()
	sb.shadow_offset = Vector2(0.0, float(UiThemeConfig.shadow_offset_y()))
	return sb
