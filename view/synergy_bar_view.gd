class_name SynergyBarView
extends RefCounted

## 羁绊顶条的建树 / 刷新 / 相位布局 / chip 点击分发块（从 view/synergy_bar.gd 原样迁出，
## 节点名 / 文案 key / 配色 / 尺寸 / 信号接线逐字不变）。
## 全 static：host 为 SynergyBar 实例，动态读写 host._catalog / host._analysis / host._phase /
## host._bar_panel / host._bar_row / host._chips_host / host._title_label / host._detail_mask /
## host._detail_card / host._detail_body / host._detail_id / host._all_card / host._all_flow /
## host._all_title / host._all_open 并调 host 既有方法（_on_detail_mask_input / close_detail /
## close_all / _rebuild_bar / _announce_new / open_detail）；
## 本文件不反向引用 SynergyBar（避免 class_name 双向引用）。

const SHOP_RECT := Rect2(12.0, 98.0, 696.0, 36.0)
const LINEUP_RECT := Rect2(12.0, 172.0, 696.0, 36.0)


static func setup(host, parent: Control, catalog: UnitCatalog) -> void:
	host._catalog = catalog
	host.name = "SynergyBar"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build(host)


static func build(host) -> void:
	host._detail_mask = ColorRect.new()
	host._detail_mask.name = "SynergyDetailMask"
	host._detail_mask.color = Color(0.10, 0.07, 0.05, 0.16)
	host._detail_mask.mouse_filter = Control.MOUSE_FILTER_STOP
	host._detail_mask.visible = false
	host._detail_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._detail_mask.gui_input.connect(host._on_detail_mask_input)
	host.add_child(host._detail_mask)
	var canvas := SynergyBarParts.find_logical_canvas(host)
	if canvas != null:
		canvas.register_host_bleed(host._detail_mask)

	host._bar_panel = PanelContainer.new()
	host._bar_panel.name = "SynergyBarPanel"
	host._bar_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	host._bar_panel.add_theme_stylebox_override("panel", SynergyBarParts.bar_style())
	host.add_child(host._bar_panel)
	host._bar_row = HBoxContainer.new()
	host._bar_row.name = "BarRow"
	host._bar_row.add_theme_constant_override("separation", 6)
	host._bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._bar_panel.add_child(host._bar_row)
	var title := SynergyBarParts.small_label(I18n.t("synergy.title"), 0.72)
	title.name = "Title"
	host._title_label = title
	host._bar_row.add_child(title)
	host._chips_host = HBoxContainer.new()
	host._chips_host.name = "Chips"
	host._chips_host.add_theme_constant_override("separation", 6)
	host._chips_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host._chips_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._bar_row.add_child(host._chips_host)

	host._detail_card = PanelContainer.new()
	host._detail_card.name = "SynergyDetailCard"
	host._detail_card.visible = false
	host._detail_card.mouse_filter = Control.MOUSE_FILTER_STOP
	host._detail_card.add_theme_stylebox_override("panel", UiArt.paper_style(16, 0.98))
	host.add_child(host._detail_card)
	host._detail_body = VBoxContainer.new()
	host._detail_body.name = "DetailBody"
	host._detail_body.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	host._detail_card.add_child(host._detail_body)

	SynergyBarParts.build_all_card(host)

	SynergyBarParts.build_banner(host)


static func refresh(host, run: RunLoop, phase: int) -> void:
	host._phase = phase
	host._analysis = SynergyModel.analyze(host._catalog, run)
	if host._detail_id != "":
		host.close_detail()
	if host._all_open:
		host.close_all()
	host._rebuild_bar()
	host._announce_new()
	apply_phase_layout(host, phase)


static func apply_phase_layout(host, phase: int) -> void:
	var show_bar := phase == RunLoop.Phase.SHOP or phase == RunLoop.Phase.LINEUP
	host._bar_panel.visible = show_bar
	if show_bar:
		var rect := bar_rect(host)
		host._bar_panel.position = rect.position
		host._bar_panel.size = rect.size
	SynergyBanner.apply_phase_layout(host, phase, show_bar)


static func bar_rect(host) -> Rect2:
	return LINEUP_RECT if host._phase == RunLoop.Phase.LINEUP else SHOP_RECT


static func on_chip_pressed(host, habit_id: String) -> void:
	host.open_detail(habit_id)


static func on_chip_gui_input(host, event: InputEvent, habit_id: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			host.open_detail(habit_id)
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		host.open_detail(habit_id)
