extends GutTest

## view/synergy_bar_view.gd（从 view/synergy_bar.gd 原样迁出的建树 / 刷新 / 相位布局 / chip 点击分发）
## 直测 + SynergyBar 薄委托 / 常量别名 / 源码契约。节点名 / 文案 / 尺寸 / 信号接线逐字不变。

const BAR_SRC := "res://view/synergy_bar.gd"
const VIEW_SRC := "res://view/synergy_bar_view.gd"


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _host(parent: Control = null) -> SynergyBar:
	var host_parent: Control = parent if parent != null else Control.new()
	if parent == null:
		add_child_autofree(host_parent)
	var bar := SynergyBar.new()
	bar.setup(host_parent, _catalog())
	return bar


func _entry(habit_id: String, state: String, count: int = 1) -> Dictionary:
	var active := state == SynergyModel.STATE_ACTIVE
	return {
		"id": habit_id,
		"name": "羁绊_%s" % habit_id,
		"blurb": "测试用",
		"state": state,
		"count": count,
		"first_need": 2,
		"active_tier": 2 if active else 0,
		"next_tier": 4 if active else 0,
		"tiers": [{"count": 2, "name": "小憩", "desc": "两只好打盹", "active": active}],
		"units": ["呼噜棉棉"],
	}


func _analysis(entries: Array) -> Dictionary:
	var by_habit := {}
	for e in entries:
		by_habit[str((e as Dictionary).get("id", ""))] = e
	return {"entries": entries, "all": entries, "by_habit": by_habit}


func _run_with_pair() -> RunLoop:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(1)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	# 两只呼噜棉棉（不同星不合并）凑成 nap 2 档
	var stars := [1, 2]
	for i in 2:
		var slot: int = [Board.Slot.FRONT_LEFT, Board.Slot.FRONT_RIGHT][i]
		assert_true(bool(run.debug("add_bench", {"unit_id": "snore_cotton", "star": stars[i]})))
		assert_true(run.place_from_bench(run.bench_count() - 1, slot))
	return run


func test_setup_builds_nodes_baseline() -> void:
	var catalog := _catalog()
	var parent := Control.new()
	parent.size = Vector2(720.0, 1560.0)
	add_child_autofree(parent)
	var bar := SynergyBar.new()
	bar.setup(parent, catalog)
	assert_eq(bar._catalog, catalog)
	assert_eq(bar.name, "SynergyBar")
	assert_eq(bar.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(bar.get_parent(), parent)
	var names: Array = []
	for child in bar.get_children():
		names.append(str(child.name))
	assert_eq(
		names,
		[
			"SynergyDetailMask",
			"SynergyBarPanel",
			"SynergyDetailCard",
			"SynergyAllCard",
			"SynergyBannerWrap"
		],
		"建树节点顺序不变"
	)
	assert_not_null(bar._detail_mask)
	assert_eq(bar._detail_mask.color, Color(0.10, 0.07, 0.05, 0.16))
	assert_eq(bar._detail_mask.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_false(bar._detail_mask.visible)
	assert_not_null(bar._bar_panel)
	assert_eq(bar._bar_panel.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_not_null(bar._bar_row)
	assert_eq(bar._bar_row.get_theme_constant("separation"), 6)
	assert_not_null(bar._title_label)
	assert_eq(bar._title_label.name, "Title")
	assert_eq(bar._title_label.text, I18n.t("synergy.title"))
	assert_eq(bar._title_label.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.72))
	assert_not_null(bar._chips_host)
	assert_eq(bar._chips_host.name, "Chips")
	assert_eq(bar._chips_host.size_flags_horizontal, Control.SIZE_EXPAND_FILL)
	assert_not_null(bar._detail_card)
	assert_false(bar._detail_card.visible)
	assert_not_null(bar._detail_body)
	assert_eq(bar._detail_body.get_theme_constant("separation"), UiThemeConfig.spacing("sm"))
	assert_not_null(bar._all_card)
	assert_not_null(bar._all_flow)
	assert_not_null(bar._banner_wrap)
	assert_false(bar._banner_wrap.visible)


func test_setup_registers_detail_mask_bleed_on_logical_canvas() -> void:
	var canvas := LogicalCanvas.new()
	canvas.size = Vector2(720.0, 1560.0)
	add_child_autofree(canvas)
	var bar := _host(canvas)
	assert_not_null(bar._detail_mask)
	assert_true(canvas._host_bleed.has(bar._detail_mask), "遮罩按原逻辑注册 host bleed")
	# 遮罩 gui_input 仍接宿主 _on_detail_mask_input（点击关闭弹层）
	bar._analysis = _analysis([_entry("nap", SynergyModel.STATE_NEAR, 1)])
	bar.open_detail("nap")
	assert_true(bar.is_detail_open())
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	(bar._detail_mask.gui_input as Signal).emit(ev)
	assert_false(bar.is_detail_open(), "遮罩按下走宿主 _on_detail_mask_input 关详情")


func test_refresh_analyzes_closes_popovers_and_applies_phase() -> void:
	var run := _run_with_pair()
	var bar := _host()
	assert_eq(bar._bar_rect(), SynergyBar.SHOP_RECT, "初始相位 -1 按 SHOP 落位")
	bar.refresh(run, RunLoop.Phase.SHOP)
	assert_eq(bar._phase, RunLoop.Phase.SHOP)
	var analysis := SynergyModel.analyze(bar._catalog, run)
	assert_eq(
		(bar._analysis.get("entries", []) as Array).size(),
		(analysis.get("entries", []) as Array).size(),
		"refresh 重新分析羁绊"
	)
	assert_true(bar._analysis.get("by_habit", {}).has("nap"), "双棉棉凑成 nap")
	assert_true(bar.chip_ids().has("nap"), "顶条摆出 nap chip")
	assert_true(bar._bar_panel.visible)
	assert_eq(bar._bar_panel.position, SynergyBar.SHOP_RECT.position)
	assert_eq(bar._bar_panel.size, SynergyBar.SHOP_RECT.size)

	# refresh 时开着的详情 / 全览都会被关掉
	bar.open_detail("nap")
	assert_true(bar.is_detail_open())
	bar.refresh(run, RunLoop.Phase.SHOP)
	assert_false(bar.is_detail_open(), "refresh 关旧详情")
	assert_eq(bar._detail_id, "")
	bar.open_all()
	assert_true(bar.is_all_open())
	bar.refresh(run, RunLoop.Phase.SHOP)
	assert_false(bar.is_all_open(), "refresh 关旧全览")

	# 相位布局：LINEUP 用 LINEUP_RECT；BATTLE 隐藏顶条
	bar.refresh(run, RunLoop.Phase.LINEUP)
	assert_true(bar._bar_panel.visible)
	assert_eq(bar._bar_panel.position, SynergyBar.LINEUP_RECT.position)
	assert_eq(bar._bar_panel.size, SynergyBar.LINEUP_RECT.size)
	bar.refresh(run, RunLoop.Phase.BATTLE)
	assert_false(bar._bar_panel.visible, "BATTLE 不显示顶条")
	assert_false(bar._banner_wrap.visible, "BATTLE 清横幅显示")
	assert_eq(bar._bar_rect(), SynergyBar.SHOP_RECT, "BATTLE 相位 _bar_rect 回落 SHOP_RECT")


func test_chip_click_and_gui_input_open_detail() -> void:
	var bar := _host()
	var nap := _entry("nap", SynergyModel.STATE_NEAR, 1)
	var shui := _entry("laoyoutiao", SynergyModel.STATE_ACTIVE, 2)
	bar._analysis = _analysis([shui, nap])
	bar._on_chip_pressed("nap")
	assert_true(bar.is_detail_open(), "宿主 _on_chip_pressed 打开详情")
	assert_eq(str(bar.detail_entry().get("id", "")), "nap")
	bar.close_detail()

	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	bar._on_chip_gui_input(mb, "laoyoutiao")
	assert_true(bar.is_detail_open(), "左键按下走 _on_chip_gui_input 打开详情")
	assert_eq(str(bar.detail_entry().get("id", "")), "laoyoutiao")
	bar.close_detail()
	mb.pressed = false
	bar._on_chip_gui_input(mb, "laoyoutiao")
	assert_false(bar.is_detail_open(), "松开不触发")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	bar._on_chip_gui_input(right, "laoyoutiao")
	assert_false(bar.is_detail_open(), "右键不触发")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	bar._on_chip_gui_input(touch, "nap")
	assert_true(bar.is_detail_open(), "触摸按下打开详情")
	assert_eq(str(bar.detail_entry().get("id", "")), "nap")
	bar.close_detail()
	touch.pressed = false
	bar._on_chip_gui_input(touch, "nap")
	assert_false(bar.is_detail_open(), "触摸松开不触发")


func test_helper_direct_matches_host_delegates() -> void:
	assert_eq(SynergyBar.SHOP_RECT, SynergyBarView.SHOP_RECT, "SHOP_RECT 别名同源")
	assert_eq(SynergyBar.LINEUP_RECT, SynergyBarView.LINEUP_RECT, "LINEUP_RECT 别名同源")
	var host_bar := _host()
	var helper_bar := _host()
	# 建树结果一致
	var host_names: Array = []
	var helper_names: Array = []
	for child in host_bar.get_children():
		host_names.append(str(child.name))
	for child in helper_bar.get_children():
		helper_names.append(str(child.name))
	assert_eq(helper_names, host_names, "helper 直调建出的节点与宿主一致")
	assert_eq(helper_bar._bar_row.get_theme_constant("separation"), 6)
	# 相位布局一致
	for phase in [RunLoop.Phase.SHOP, RunLoop.Phase.LINEUP, RunLoop.Phase.BATTLE]:
		host_bar._apply_phase_layout(phase)
		SynergyBarView.apply_phase_layout(helper_bar, phase)
		assert_eq(helper_bar._bar_panel.visible, host_bar._bar_panel.visible, "相位 %d 显示一致" % phase)
		assert_eq(helper_bar._bar_panel.position, host_bar._bar_panel.position)
		assert_eq(helper_bar._bar_panel.size, host_bar._bar_panel.size)
	# bar_rect 薄委托与 helper 同源
	for phase in [RunLoop.Phase.SHOP, RunLoop.Phase.LINEUP, RunLoop.Phase.BATTLE]:
		host_bar._phase = phase
		helper_bar._phase = phase
		assert_eq(
			SynergyBarView.bar_rect(helper_bar), host_bar._bar_rect(), "相位 %d bar_rect" % phase
		)
	host_bar._phase = RunLoop.Phase.LINEUP
	host_bar._analysis = _analysis([_entry("nap", SynergyModel.STATE_NEAR, 1)])
	SynergyBarView.on_chip_pressed(host_bar, "nap")
	assert_true(host_bar.is_detail_open(), "helper 直调 on_chip_pressed 同源")
	host_bar.close_detail()
	SynergyBarView.on_chip_gui_input(host_bar, mb_left(), "nap")
	assert_true(host_bar.is_detail_open(), "helper 直调 on_chip_gui_input 同源")


func mb_left() -> InputEventMouseButton:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	return mb


func test_source_contract_and_line_locks() -> void:
	var bar_src := FileAccess.get_file_as_string(BAR_SRC)
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	assert_ne(bar_src, "", "读到 synergy_bar.gd")
	assert_ne(view_src, "", "读到 synergy_bar_view.gd")
	assert_ne(view_src.find("class_name SynergyBarView"), -1)
	for needle in [
		"SynergyBarView.setup(self, parent, catalog)",
		"SynergyBarView.build(self)",
		"SynergyBarView.refresh(self, run, phase)",
		"SynergyBarView.bar_rect(self)",
		"SynergyBarView.apply_phase_layout(self, phase)",
		"SynergyBarView.on_chip_pressed(self, habit_id)",
		"SynergyBarView.on_chip_gui_input(self, event, habit_id)",
	]:
		assert_ne(bar_src.find(needle), -1, "SynergyBar 保留薄委托：%s" % needle)
	for alias in [
		"const SHOP_RECT := SynergyBarView.SHOP_RECT",
		"const LINEUP_RECT := SynergyBarView.LINEUP_RECT",
	]:
		assert_ne(bar_src.find(alias), -1, "常量别名：%s" % alias)
	for gone in [
		"SynergyDetailMask",
		"BarRow",
		'"Chips"',
		"DetailBody",
		"SynergyModel.analyze",
		"MOUSE_BUTTON_LEFT",
		"show_bar",
	]:
		assert_eq(bar_src.find(gone), -1, "建树/刷新/布局实现已全部迁出：%s" % gone)
	var bar_lines := bar_src.split("\n").size()
	var view_lines := view_src.split("\n").size()
	assert_true(bar_lines <= 250, "synergy_bar.gd 降到 ≤250 行（实际 %d）" % bar_lines)
	assert_true(view_lines <= 140, "synergy_bar_view.gd ≤140 行（实际 %d）" % view_lines)
	var re := RegEx.new()
	re.compile("(:\\s*SynergyBar\\b|->\\s*SynergyBar\\b|\\bSynergyBar\\.)")
	assert_null(re.search(view_src), "helper 不反向引用 SynergyBar（避免 class_name 循环）")
	re.compile("(?m)^func ")
	assert_null(re.search(view_src), "helper 全 static（没有非 static func）")
	var static_count := 0
	for line in view_src.split("\n"):
		if str(line).begins_with("static func "):
			static_count += 1
	assert_true(static_count >= 7, "helper 承接 7 个 static 入口（实际 %d）" % static_count)
