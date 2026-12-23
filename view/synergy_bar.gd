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
const MAX_CHIPS := SynergyBarParts.MAX_CHIPS
const CHIP_HEIGHT := SynergyBarParts.CHIP_HEIGHT
const CHIP_DOT := SynergyBarParts.CHIP_DOT
## 超过 MAX_CHIPS 时右侧「+N」按钮展开的全部羁绊卡：与顶条同宽，落在顶条下方。
const ALL_CARD_WIDTH := SynergyBarParts.ALL_CARD_WIDTH
const BANNER_HOLD_SEC := 3.0
const BANNER_FADE_SEC := 0.45
const BANNER_HEIGHT := 64.0
const BANNER_LABEL_WIDTH := SynergyBarParts.BANNER_LABEL_WIDTH
const DETAIL_WIDTH := SynergyBarParts.DETAIL_WIDTH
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

	SynergyBarParts.build_all_card(self)

	SynergyBarParts.build_banner(self)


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
	SynergyBarParts.rebuild_bar(self)


func _clear_chips() -> void:
	SynergyBarParts.clear_chips(self)


func _fill_chips(entries: Array, shown: int) -> void:
	SynergyBarParts.fill_chips(self, entries, shown)


func _chips_available_width() -> float:
	return SynergyBarParts.chips_available_width(self)


func _rebuild_all(entries: Array) -> void:
	SynergyBarParts.rebuild_all(self, entries)


func _make_more_button(hidden: int) -> Button:
	return SynergyBarParts.make_more_button(self, hidden)


func _make_chip(entry: Dictionary) -> PanelContainer:
	return SynergyBarParts.make_chip(self, entry)


func _style_near_tag(tag: Label) -> void:
	SynergyBarParts.style_near_tag(tag)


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
	SynergyDetailCard.rebuild_detail(self, entry)


func _make_status_box(entry: Dictionary) -> PanelContainer:
	return SynergyDetailCard.make_status_box(self, entry)


func _make_tier_row(td: Dictionary) -> PanelContainer:
	return SynergyDetailCard.make_tier_row(self, td)


func _progress_line(entry: Dictionary) -> String:
	return SynergyDetailCard.progress_line(entry)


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
	return SynergyBarParts.small_label(text, ink_alpha)


func _wrap_label(text: String, token: String, color: Color) -> Label:
	return SynergyBarParts.wrap_label(text, token, color)


func _bar_style() -> StyleBoxFlat:
	return SynergyBarParts.bar_style()


func _chip_style(active: bool, hover: bool) -> StyleBoxFlat:
	return SynergyBarParts.chip_style(active, hover)


func _near_tag_style() -> StyleBoxFlat:
	return SynergyBarParts.near_tag_style()


func _more_style(hover: bool) -> StyleBoxFlat:
	return SynergyBarParts.more_style(hover)


func _banner_style() -> StyleBoxFlat:
	return SynergyBarParts.banner_style()
