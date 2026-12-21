class_name RunDemoCopy
extends RefCounted

## run_demo 的提示条与文案：货架/事件/出售文案、结算备注与统计行、阵容提示。
## 只拼字符串并写 Label，不碰规则；从 run_demo 抽出以守住 max-file-lines。

var _demo: Node


func setup(demo: Node) -> void:
	_demo = demo


func refresh_sell_button() -> void:
	if _demo._btn_sell == null:
		return
	var price := 0
	var has_pick := false
	if _demo._selected_field >= 0 and _demo._run.field_unit_id(_demo._selected_field) != "":
		price = _demo._run.sell_price_for("field", _demo._selected_field)
		has_pick = true
	elif _demo._selected_bench >= 0 and _demo._selected_bench < _demo._run.bench_count():
		price = _demo._run.sell_price_for("bench", _demo._selected_bench)
		has_pick = true
	_demo._btn_sell.disabled = not has_pick or _info_panel_open()
	_demo._btn_sell.text = sell_label(has_pick, price)
	_demo._btn_sell.tooltip_text = (
		I18n.t("shop.tooltip_sell_picked", {"price": price})
		if has_pick
		else I18n.t("shop.tooltip_sell")
	)


func _info_panel_open() -> bool:
	## 详情只读浮层打开时底层点击已被遮罩拦住，出售按钮同步置灰（不可点）。
	if _demo._skill_info == null or _demo._skill_info.panel == null:
		return false
	return _demo._skill_info.panel.is_open()


static func shop_phase_line(round_index: int, resolved: bool) -> String:
	return (
		I18n
		. t(
			"shop.phase_line",
			{
				"round": round_index,
				"status":
				I18n.t("shop.event_pending") if not resolved else I18n.t("shop.event_resolved"),
			}
		)
	)


static func sell_label(has_pick: bool, price: int) -> String:
	if not has_pick:
		return I18n.t("shop.sell")
	return I18n.t("shop.sell_price", {"price": price})


static func event_line(state: String, event_name: String, summary: String) -> String:
	match state:
		"pending":
			return I18n.t("shop.event_line", {"name": event_name, "summary": summary})
		"accepted":
			return I18n.t("shop.event_accepted", {"name": event_name, "summary": summary})
		"skipped":
			return I18n.t("shop.event_skipped", {"name": event_name, "summary": summary})
		_:
			return I18n.t("shop.event_only", {"name": event_name})


static func accept_event_log(event_name: String, summary: String) -> String:
	## 接受事件的操作流水：名字 + 一句话效果，不只留一句「-1 金」。
	return I18n.t("shop.accept_log", {"name": event_name, "summary": summary})


static func item_equip_line(result: Dictionary, catalog: UnitCatalog) -> String:
	## 买饰品的提示条：穿上写「饰品 → 棋子」，装不上就说先放备战席。
	if bool(result.get("equipped", false)):
		var item_name := BenchRowView.item_label(str(result.get("item_id", "")))
		var unit_name := RunNames.unit(catalog, str(result.get("unit_id", "")))
		return "%s → %s" % [item_name, unit_name]
	return I18n.t("shop.item_no_slot")


static func item_equip_cost_line(result: Dictionary) -> String:
	## 买入提示条第二行：这件饰品的代价；无代价返回空串不占行。
	return SkillInfoCopy.item_cost_line(str(result.get("item_id", "")))


static func item_equip_log(result: Dictionary, catalog: UnitCatalog) -> String:
	if bool(result.get("equipped", false)):
		return I18n.t("shop.item_bought_equipped", {"item": item_equip_line(result, catalog)})
	return I18n.t("shop.item_bought", {"item": item_equip_line(result, catalog)})


static func item_slot_full_line() -> String:
	## 手动把散件丢到已经戴满的棋子：明说一句，别让人以为点了没反应。
	return I18n.t("shop.item_slot_full")


static func item_needs_unit_line() -> String:
	return I18n.t("shop.item_needs_unit")


static func settle_stats(hearts: int, max_hearts: int, wins: int, wins_to_clear: int) -> String:
	return (
		I18n
		. t(
			"settle.stats",
			{
				"hearts": hearts,
				"max_hearts": max_hearts,
				"wins": wins,
				"wins_to_clear": wins_to_clear,
			}
		)
	)


static func settle_note(
	note: String, hearts: int, max_hearts: int, wins: int, wins_to_clear: int
) -> String:
	var stats := settle_stats(hearts, max_hearts, wins, wins_to_clear)
	if note == "":
		return stats
	return "%s\n%s" % [note, stats]


static func settle_log_line(
	title: String, hearts: int, max_hearts: int, wins: int, wins_to_clear: int
) -> String:
	return (
		I18n
		. t(
			"battle.oplog.settle_stats",
			{
				"title": title,
				"hearts": hearts,
				"max_hearts": max_hearts,
				"wins": wins,
				"wins_to_clear": wins_to_clear,
			}
		)
	)


static func event_name(ev: Dictionary) -> String:
	## 事件名显示口：data/events/<id>.json 的 name 走内容文本覆写（events.<id>.name）。
	return I18n.content_text("events", str(ev.get("id", "")), "name", str(ev.get("name", "?")))


static func event_summary(ev: Dictionary) -> String:
	## 事件一句话效果：data/events/<id>.json 的 summary 走内容文本覆写（events.<id>.summary）。
	return I18n.content_text("events", str(ev.get("id", "")), "summary", str(ev.get("summary", "")))
