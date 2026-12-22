class_name RunDemoShopActions
extends RefCounted

## 商店 / 事件 / 买卖 / 备战席动作（原样从 view/run_demo.gd 迁出，行为零变化）：
##   accept_event / skip_event / buy / auto_place / sell / reroll / shop_cta
##   toast_show / clear_selection / refresh_selection_chrome
##   bench_pressed / bench_empty_pressed / item_equip_refused_hint / story_echo
## 全部以 demo(Node) 直写既有字段并调 demo 的既有方法（_refresh_phase / _append_log /
## _on_fight / _skill_info …）；run_demo.gd 里的 `_on_*` 只留一行委托。
## 信号接线与测试直调路径（demo._on_buy(i) 等）不变 —— run_demo.gd 自限 1000 行，别堆回去。


static func accept_event(demo: Node) -> void:
	if demo._run.accept_shop_event():
		var ev: Dictionary = demo._run.shop_event()
		demo._append_log(
			RunDemoCopy.accept_event_log(RunDemoCopy.event_name(ev), RunDemoCopy.event_summary(ev))
		)
		story_echo(demo, ev, true)
		demo._refresh_phase()
	else:
		demo._append_log(I18n.t("battle.oplog.accept_fail"))


static func skip_event(demo: Node) -> void:
	if demo._run.skip_shop_event():
		demo._append_log(I18n.t("battle.oplog.skip_event"))
		story_echo(demo, demo._run.shop_event(), false)
		demo._refresh_phase()
	else:
		demo._append_log(I18n.t("battle.oplog.skip_fail"))


static func buy(demo: Node, index: int) -> void:
	if not demo._run.buy_shop_slot(index):
		demo._append_log(I18n.t("battle.oplog.buy_fail"))
		return
	## 饰品：买入即自动穿戴（规则在 sim/run_memory.gd:auto_equip_item），这里只出提示条
	var equip: Dictionary = demo._run.last_item_equip
	if not equip.is_empty():
		toast_show(
			demo,
			RunDemoCopy.item_equip_line(equip, demo._catalog),
			RunDemoCopy.item_equip_cost_line(equip)
		)
		demo._append_log(RunDemoCopy.item_equip_log(equip, demo._catalog))
		clear_selection(demo)
		demo._refresh_phase()
		return
	demo._selected_bench = demo._run.bench_count() - 1
	if demo._selected_bench < 0:
		for slot in Board.SLOT_COUNT:
			if demo._run.field_unit_id(slot) != "":
				demo._selected_field = slot
	demo._append_log(I18n.t("battle.oplog.bought_hint"))
	## 买到后只选中，不弹详情浮层；若面板还开着（面板内买入）一并关掉
	if demo._skill_info != null:
		demo._skill_info.close_panel()
	demo._refresh_phase()


static func auto_place(demo: Node) -> void:
	var placed: int = demo._run.auto_place_best()  ## 只填空位，不拆已有阵型
	clear_selection(demo)
	demo._refresh_phase()
	if placed > 0:
		demo._sfx.play("click")
	else:
		toast_show(demo, I18n.t("battle.auto_place_empty_toast"))


static func sell(demo: Node) -> void:
	if demo._skill_info != null and demo._skill_info.panel.is_open():
		return
	var price: int = 0
	if demo._selected_field >= 0 and demo._run.field_unit_id(demo._selected_field) != "":
		price = demo._run.sell_price_for("field", demo._selected_field)
		if not demo._run.sell_field(demo._selected_field):
			demo._append_log(I18n.t("battle.oplog.sell_fail"))
			return
	elif demo._selected_bench >= 0:
		price = demo._run.sell_price_for("bench", demo._selected_bench)
		if not demo._run.sell_bench(demo._selected_bench):
			demo._append_log(I18n.t("battle.oplog.sell_fail"))
			return
	else:
		demo._append_log(I18n.t("battle.oplog.pick_before_sell"))
		return
	demo._sfx.play("coin")
	demo._append_log(I18n.t("battle.oplog.sold", {"price": price}))
	clear_selection(demo)
	demo._refresh_phase()


static func reroll(demo: Node) -> void:
	if demo._run.reroll_shop():
		demo._append_log(I18n.t("battle.oplog.reroll"))
		demo._refresh_phase()
	else:
		demo._append_log(I18n.t("battle.oplog.reroll_fail"))


static func shop_cta(demo: Node) -> void:
	## 商店主 CTA（不再进 LINEUP 中间页）：
	##   场上无棋 → 一键上阵（和旧次按钮一致，不受事件待处理约束）；
	##   场上有棋 → 开始本回合（事件须先接受/跳过，直接开战）。
	if not RunDemoShopView.has_field_unit(demo._run):
		auto_place(demo)
		return
	if not demo._run.shop_event_resolved():
		demo._event_label.text = I18n.t("battle.event_block_go")
		demo._shop_sheet.refresh_event_label_scroll()
		return
	demo._on_fight()


static func clear_selection(demo: Node) -> void:
	demo._selected_bench = -1
	demo._selected_field = -1
	if demo._skill_info != null:
		demo._skill_info.close_panel()


static func refresh_selection_chrome(demo: Node) -> void:
	## 选中变化只刷新高亮/出售可用；若详情浮层还开着（脚本直调路径）先关掉，不留残留模态。
	if demo._skill_info != null and demo._skill_info.panel.is_open():
		demo._skill_info.close_panel()
	var phase := int(demo._run.snapshot()["phase"])
	if phase == RunLoop.Phase.SHOP:
		demo._shop_view.rebuild_shop_bench()
		demo._shop_view.refresh_shop_actions()
	else:
		demo._copy.refresh_sell_button()
	demo._refresh_lineup_field_cards()


static func bench_pressed(demo: Node, index: int) -> void:
	if demo._skill_info != null and demo._skill_info.panel.is_open():
		return  ## 详情浮层打开时底层棋子不可点（遮罩之外的脚本路径也拦住）
	if (
		demo._selected_bench >= 0
		and demo._selected_bench != index
		and demo._selected_bench < demo._run.bench_count()
	):
		if str(demo._run.bench_piece(demo._selected_bench).get("unit_id", "")) == "":
			if demo._run._equip_bench_loose_item(demo._selected_bench, index):
				clear_selection(demo)
				demo._refresh_phase()
				return
			item_equip_refused_hint(demo, demo._selected_bench, demo._run.bench_piece(index))
	## 再点同一只：取消选中并关闭说明（与棋盘「先点再点」一致）
	if demo._selected_bench == index:
		clear_selection(demo)
		refresh_selection_chrome(demo)
		return
	var intent: Dictionary = RunDemoGestures.resolve_bench_piece_press(index)
	demo._selected_field = -1
	demo._selected_bench = int(intent.get("bench", index))
	refresh_selection_chrome(demo)


static func player_slot_pressed(demo: Node, slot: int) -> void:
	var phase := int(demo._run.snapshot()["phase"])
	if phase != RunLoop.Phase.SHOP and phase != RunLoop.Phase.LINEUP:
		return
	if demo._skill_info != null and demo._skill_info.panel.is_open():
		return  ## 详情浮层打开时底层棋盘不可点
	var occupied: bool = demo._run.field_unit_id(slot) != ""
	var intent: Dictionary = RunDemoGestures.resolve_field_press(
		demo._selected_bench, demo._selected_field, slot, occupied
	)
	match str(intent.get("op", "")):
		"place_bench":
			if demo._run.place_from_bench(int(intent["bench"]), int(intent["slot"])):
				clear_selection(demo)
				demo._refresh_phase()
			else:
				item_equip_refused_hint(
					demo, int(intent["bench"]), demo._run.field_piece(int(intent["slot"]))
				)
		"clear":
			clear_selection(demo)
			demo._refresh_phase()
		"swap":
			if demo._run.swap_field(int(intent["from"]), int(intent["to"])):
				clear_selection(demo)
				demo._refresh_phase()
		"move":
			if demo._run.move_field(int(intent["from"]), int(intent["to"])):
				clear_selection(demo)
				demo._refresh_phase()
		"select_field":
			if RunPhaseChrome.field_click_without_bench_action() == "select":
				demo._selected_bench = -1
				demo._selected_field = int(intent["slot"])
				refresh_selection_chrome(demo)
		_:
			pass


static func item_equip_refused_hint(demo: Node, item_index: int, target_piece: Dictionary) -> void:
	## 手动把散件丢到装不上的地方：给一句明确提示，否则点了毫无反应，像坏了。
	if not demo._run._is_loose_item(demo._run.bench_piece(item_index)):
		return
	if str(target_piece.get("unit_id", "")) != "" and str(target_piece.get("item_id", "")) != "":
		toast_show(demo, RunDemoCopy.item_slot_full_line())
	else:
		toast_show(demo, RunDemoCopy.item_needs_unit_line())


static func toast_show(demo: Node, line: String, cost_line: String = "") -> void:
	## 商店相位压在 HUD 下方；上阵相位改压在中间「VS」条上，别盖住「先点再点」的布局说明。
	var top_y: float = ItemEquipToast.DEFAULT_TOP
	if int(demo._run.snapshot()["phase"]) != RunLoop.Phase.SHOP:
		## toast 在固定逻辑画布内用逻辑像素；global 坐标含画布缩放，先换算回逻辑空间
		var stage_xf: Transform2D = (
			demo._canvas.get_global_transform().affine_inverse()
			* demo._skill_stage.get_global_transform()
		)
		top_y = stage_xf.origin.y - 1.0
	demo._toast.show_line(line, top_y, cost_line)


static func bench_empty_pressed(demo: Node) -> void:
	if demo._skill_info != null and demo._skill_info.panel.is_open():
		return
	var intent: Dictionary = RunDemoGestures.resolve_bench_empty_press(demo._selected_field)
	if str(intent.get("op", "")) != "recall":
		return
	if demo._run.recall_field_to_bench(int(intent["slot"])):
		clear_selection(demo)
		demo._refresh_phase()
	else:
		toast_show(demo, I18n.t("battle.bench_full_toast"))


static func story_echo(demo: Node, ev: Dictionary, accepted: bool) -> void:
	## 事件风味旁白（data/events 的 flavor_accept / flavor_skip）：只出一条 toast + 日志，
	## 不改按钮、机制与事件条；没有 flavor 就什么都不做。
	var flavor := StoryCopy.event_flavor(str(ev.get("id", "")), accepted)
	if flavor == "":
		return
	toast_show(demo, flavor)
	demo._append_log("[color=#2F7E7A]%s[/color]" % flavor)
