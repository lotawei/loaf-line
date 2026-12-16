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
	if _demo._shop_hint != null:
		_demo._shop_hint.text = sell_hint(has_pick)


func _info_panel_open() -> bool:
	## 详情只读浮层打开时底层点击已被遮罩拦住，出售按钮同步置灰（不可点）。
	if _demo._skill_info == null or _demo._skill_info.panel == null:
		return false
	return _demo._skill_info.panel.is_open()


static func shop_phase_line(round_index: int, resolved: bool) -> String:
	return "第 %d 回合 · 事件%s" % [round_index, "待处理" if not resolved else "已处理"]


static func sell_label(has_pick: bool, price: int) -> String:
	if not has_pick:
		return "出售"
	return "出售 +%d" % price


static func sell_hint(has_pick: bool) -> String:
	if has_pick:
		return "已选棋子：点棋盘上的格子放上去，或点「出售」卖掉"
	return "买/点一下备战席的棋子，再点棋盘格子放上去"


static func event_line(state: String, event_name: String, summary: String) -> String:
	match state:
		"pending":
			return "事件 · %s：%s" % [event_name, summary]
		"accepted":
			return "已接受 · %s：%s" % [event_name, summary]
		"skipped":
			return "已跳过 · %s：%s" % [event_name, summary]
		_:
			return "事件 · %s" % event_name


static func accept_event_log(event_name: String, summary: String) -> String:
	## 接受事件的操作流水：名字 + 一句话效果，不只留一句「-1 金」。
	return "接受事件：%s（%s）" % [event_name, summary]


static func item_equip_line(result: Dictionary, catalog: UnitCatalog) -> String:
	## 买饰品的提示条：穿上写「饰品 → 棋子」，装不上就说先放备战席。
	if bool(result.get("equipped", false)):
		var item_name := BenchRowView.item_label(str(result.get("item_id", "")))
		var unit_name := RunNames.unit(catalog, str(result.get("unit_id", "")))
		return "%s → %s" % [item_name, unit_name]
	return "暂无空饰品槽，先放备战席"


static func item_equip_cost_line(result: Dictionary) -> String:
	## 买入提示条第二行：这件饰品的代价；无代价返回空串不占行。
	return SkillInfoCopy.item_cost_line(str(result.get("item_id", "")))


static func item_equip_log(result: Dictionary, catalog: UnitCatalog) -> String:
	if bool(result.get("equipped", false)):
		return "买到饰品并穿上：%s" % item_equip_line(result, catalog)
	return "买到饰品：%s" % item_equip_line(result, catalog)


static func item_slot_full_line() -> String:
	## 手动把散件丢到已经戴满的棋子：明说一句，别让人以为点了没反应。
	return "这只棋子已经戴着饰品，先换下旧的再戴"


static func item_needs_unit_line() -> String:
	return "散件要戴到棋子上：先点一只没有饰品的棋"


static func settle_stats(hearts: int, wins: int, wins_to_clear: int) -> String:
	return "❤ %d/%d　·　胜 %d/%d" % [hearts, RunEconomy.starting_hearts(), wins, wins_to_clear]


static func settle_note(note: String, hearts: int, wins: int, wins_to_clear: int) -> String:
	var stats := settle_stats(hearts, wins, wins_to_clear)
	if note == "":
		return stats
	return "%s\n%s" % [note, stats]


static func settle_log_line(title: String, hearts: int, wins: int, wins_to_clear: int) -> String:
	return (
		"[color=#7A4E3E]%s · ❤%d/%d · 胜%d/%d[/color]"
		% [title, hearts, RunEconomy.starting_hearts(), wins, wins_to_clear]
	)
