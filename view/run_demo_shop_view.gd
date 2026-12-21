class_name RunDemoShopView
extends RefCounted

## 商店相位的货架 / 事件带 / 备战席重画：只按 RunLoop 快照画卡片，不改商店规则。

var _demo: Node


func setup(demo: Node) -> void:
	_demo = demo


func rebuild_event_row() -> void:
	var ev: Dictionary = _demo._run.shop_event()
	if ev.is_empty():
		_demo._event_label.text = I18n.t("shop.no_event")
		_demo._btn_accept_event.visible = false
		_demo._btn_skip_event.visible = false
		_demo._shop_sheet.refresh_event_label_scroll()
		return
	var state := str(ev.get("state", ""))
	var pending := state == "pending"
	_demo._btn_accept_event.visible = pending
	_demo._btn_skip_event.visible = pending
	_demo._shop_sheet.apply_event_action_style(_demo._btn_accept_event)
	_demo._shop_sheet.apply_event_action_style(_demo._btn_skip_event)
	_demo._event_label.text = RunDemoCopy.event_line(
		state, RunDemoCopy.event_name(ev), RunDemoCopy.event_summary(ev)
	)
	_demo._shop_sheet.refresh_event_label_scroll()
	match state:
		"pending":
			_demo._btn_accept_event.disabled = false
			_demo._btn_skip_event.disabled = false
		_:
			_demo._btn_accept_event.disabled = true
			_demo._btn_skip_event.disabled = true


static func has_field_unit(run: RunLoop) -> bool:
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) != "":
			return true
	return false


static func can_auto_place(run: RunLoop) -> bool:
	## 一键上阵是否真能上人：有空位 + 备战席里至少一只棋子（纯饰品不算）。
	var has_open := false
	for slot in Board.SLOT_COUNT:
		if run.field_unit_id(slot) == "":
			has_open = true
			break
	if not has_open:
		return false
	for i in run.bench_count():
		if str(run.bench_piece(i).get("unit_id", "")) != "":
			return true
	return false


func refresh_shop_actions() -> void:
	## 商店主 CTA 动态化（替代旧「去上阵」中间页）：
	##   场上无棋 → 主按钮=「一键上阵」（备战席也没棋则禁用 + tooltip）；
	##   场上有棋 → 主按钮=「开始本回合」（事件未处理禁用 + tooltip），次按钮「一键上阵」补位。
	var run: RunLoop = _demo._run
	var sheet: ShopSheet = _demo._shop_sheet
	if sheet == null:
		return
	var has_field := has_field_unit(run)
	var resolved := run.shop_event_resolved()
	var can_auto := can_auto_place(run)
	if has_field:
		sheet.go.text = ShopSheet.cta_start()
		sheet.go.tooltip_text = (
			I18n.t("shop.tooltip_go_resolve") if not resolved else I18n.t("shop.tooltip_go_ready")
		)
		UiArt.set_button_icon(sheet.go, "fight")
		sheet.go.disabled = not resolved
		sheet.auto.visible = true
		sheet.auto.disabled = not can_auto
		sheet.auto.tooltip_text = (
			I18n.t("shop.tooltip_auto") if can_auto else I18n.t("shop.tooltip_auto_full")
		)
	else:
		sheet.go.text = ShopSheet.cta_auto()
		sheet.go.tooltip_text = (
			I18n.t("shop.tooltip_auto") if can_auto else I18n.t("shop.tooltip_auto_empty")
		)
		UiArt.set_button_icon(sheet.go, "deploy")
		sheet.go.disabled = not can_auto
		sheet.auto.visible = false
		sheet.auto.disabled = true
	_demo._copy.refresh_sell_button()


func rebuild_shop() -> void:
	for child in _demo._shop_row.get_children():
		child.queue_free()
	var offers: Array = _demo._run.shop_offers()
	## 纸箱到货可能把货架临时撑到 6 格（不覆盖在售棋子）：只在这时收紧卡宽/间距，常规 5 格不动。
	var compact := offers.size() > 5
	_demo._shop_row.add_theme_constant_override(
		"separation", UiThemeConfig.spacing("xs") if compact else UiThemeConfig.spacing("sm")
	)
	for i in offers.size():
		var offer: Dictionary = (offers[i] as Dictionary).duplicate(true)
		var unit_id := str(offer.get("unit_id", ""))
		var item_id := str(offer.get("item_id", ""))
		offer["price"] = _demo._run.shop_price_for_offer(offer)
		var hint := ""
		if unit_id != "":
			hint = RunDemoGestures.preferred_row_hint(_demo._catalog, unit_id)
			offer["habits"] = _demo._catalog.get_unit(unit_id).get("habits", [])
		elif item_id != "":
			hint = (
				I18n.t("item.kind_snack")
				if item_id == "dried_fish"
				else I18n.t("item.kind_trinket")
			)
			offer["cost"] = SkillInfoCopy.item_cost_text(item_id)
		var btn: Button = UnitCard.shop_offer_button(
			offer, _demo._idle_textures.get(unit_id, null), hint
		)
		if compact:
			btn.custom_minimum_size.x = 102.0
		if bool(offer.get("sold", false)) or (unit_id == "" and item_id == ""):
			UnitCard.mark_sold(btn)
		else:
			btn.pressed.connect(_demo._on_buy.bind(i))  ## 点卡只买入，说明只从「?」打开
			ShopFreezeGestures.wire_offer_button(
				btn,
				_demo._run,
				i,
				Callable(_demo, "_refresh_phase"),
				bool(offer.get("frozen", false))
			)
			_demo._skill_info.wire_shop_button(btn, i)
		_demo._shop_row.add_child(btn)


func rebuild_bench() -> void:
	fill_bench_row(_demo._bench_row)


func rebuild_shop_bench() -> void:
	fill_bench_row(_demo._shop_bench_row)


func fill_bench_row(row: Container) -> void:
	var buttons := BenchRowView.fill(
		row,
		_demo._run,
		_demo._catalog,
		_demo._selected_bench,
		_demo._idle_textures,
		_demo._selected_field >= 0
	)
	_demo._skill_info.wire_bench_buttons(
		buttons, Callable(_demo, "_on_bench_pressed"), Callable(_demo, "_on_bench_empty_pressed")
	)
