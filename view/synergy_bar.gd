class_name SynergyBar
extends Control

## 顶部「我方羁绊」条：只列玩家场上阵容里已激活 / 差 1 的羁绊。
## 计数与档位复用 SynergyModel / Battle.habit_count（不重复 unit_id 规则）；
## 文案（名字 / 档位 desc / blurb）全部读 data/habits/*.json，配色读 data/ui/habit_badges.json。
## 点击任意羁绊弹小详情；首次凑成任意羁绊时弹一条不阻塞横幅（每局每条一次）。

## 布阵/商店相位条落在 HUD 下方：商店在 HUD 与紧凑棋盘上沿之间的空带，
## 布阵在提示条下方、舞台上方；两处都不压棋盘草垫、不越安全区。
const SHOP_RECT := SynergyBarView.SHOP_RECT
const LINEUP_RECT := SynergyBarView.LINEUP_RECT
const MAX_CHIPS := SynergyBarParts.MAX_CHIPS
const CHIP_HEIGHT := SynergyBarParts.CHIP_HEIGHT
const CHIP_DOT := SynergyBarParts.CHIP_DOT
## 超过 MAX_CHIPS 时右侧「+N」按钮展开的全部羁绊卡：与顶条同宽，落在顶条下方。
const ALL_CARD_WIDTH := SynergyBarParts.ALL_CARD_WIDTH
const BANNER_HOLD_SEC := SynergyBanner.BANNER_HOLD_SEC
const BANNER_FADE_SEC := SynergyBanner.BANNER_FADE_SEC
const BANNER_HEIGHT := SynergyBanner.BANNER_HEIGHT
const BANNER_LABEL_WIDTH := SynergyBarParts.BANNER_LABEL_WIDTH
const DETAIL_WIDTH := SynergyBarParts.DETAIL_WIDTH
const DETAIL_TOP_GAP := SynergyPopovers.DETAIL_TOP_GAP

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
	SynergyBarView.setup(self, parent, catalog)


func _build() -> void:
	SynergyBarView.build(self)


func refresh(run: RunLoop, phase: int) -> void:
	SynergyBarView.refresh(self, run, phase)


func open_detail(habit_id: String) -> void:
	SynergyPopovers.open_detail(self, habit_id)


func close_detail() -> void:
	SynergyPopovers.close_detail(self)


func open_all() -> void:
	SynergyPopovers.open_all(self)


func close_all() -> void:
	SynergyPopovers.close_all(self)


func is_all_open() -> bool:
	return SynergyPopovers.is_all_open(self)


func all_chip_ids() -> Array:
	return SynergyPopovers.all_chip_ids(self)


func close_popovers() -> void:
	SynergyPopovers.close_popovers(self)


func is_detail_open() -> bool:
	return SynergyPopovers.is_detail_open(self)


func detail_entry() -> Dictionary:
	return SynergyPopovers.detail_entry(self)


func chip_ids() -> Array:
	var ids: Array = []
	for child in _chips_host.get_children():
		if child.has_meta("habit_id"):
			ids.append(str(child.get_meta("habit_id")))
	return ids


func is_banner_active() -> bool:
	return SynergyBanner.is_active(self)


func banner_text() -> String:
	return SynergyBanner.banner_text(self)


func pending_banner_count() -> int:
	return SynergyBanner.pending_count(self)


func reset_announcements() -> void:
	SynergyBanner.reset_announcements(self)


func _bar_rect() -> Rect2:
	return SynergyBarView.bar_rect(self)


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
	SynergyBarView.on_chip_pressed(self, habit_id)


func _on_chip_gui_input(event: InputEvent, habit_id: String) -> void:
	SynergyBarView.on_chip_gui_input(self, event, habit_id)


func _on_detail_mask_input(event: InputEvent) -> void:
	SynergyPopovers._on_detail_mask_input(self, event)


func _rebuild_detail(entry: Dictionary) -> void:
	SynergyDetailCard.rebuild_detail(self, entry)


func _make_status_box(entry: Dictionary) -> PanelContainer:
	return SynergyDetailCard.make_status_box(self, entry)


func _make_tier_row(td: Dictionary) -> PanelContainer:
	return SynergyDetailCard.make_tier_row(self, td)


func _progress_line(entry: Dictionary) -> String:
	return SynergyDetailCard.progress_line(entry)


func _announce_new() -> void:
	SynergyBanner.announce(self)


func _enqueue_banner(entry: Dictionary) -> void:
	SynergyBanner.enqueue(self, entry)


func _show_next_banner() -> void:
	SynergyBanner.show_next(self)


func _place_banner() -> void:
	SynergyBanner.place(self)


func _sync_detail_size() -> void:
	SynergyPopovers._sync_detail_size(self)


func _sync_all_size() -> void:
	SynergyPopovers._sync_all_size(self)


func _process(delta: float) -> void:
	_sync_detail_size()
	_sync_all_size()
	SynergyBanner.tick(self, delta)


func _apply_phase_layout(phase: int) -> void:
	SynergyBarView.apply_phase_layout(self, phase)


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
