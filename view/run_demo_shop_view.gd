class_name RunDemoShopView
extends RefCounted

## 商店相位的货架 / 事件带 / 备战席重画：只按 RunLoop 快照画卡片，不改商店规则。

var _demo: Node


func setup(demo: Node) -> void:
	_demo = demo


func rebuild_event_row() -> void:
	var ev: Dictionary = _demo._run.shop_event()
	if ev.is_empty():
		_demo._event_label.text = "本回合无商店事件"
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
		state, str(ev.get("name", "?")), str(ev.get("summary", ""))
	)
	_demo._shop_sheet.refresh_event_label_scroll()
	match state:
		"pending":
			_demo._btn_accept_event.disabled = false
			_demo._btn_skip_event.disabled = false
		_:
			_demo._btn_accept_event.disabled = true
			_demo._btn_skip_event.disabled = true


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
			hint = "零食" if item_id == "dried_fish" else "饰品"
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
