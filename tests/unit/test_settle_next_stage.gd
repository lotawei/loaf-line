extends GutTest

## settle-next-stage 契约：结算卡「下一关」入口（通关 stage_1 后一键去下一关并预选）
## - 新建 view/settle_next_stage.gd（SettleNextStage，全 static、host 为结算卡 VBoxContainer、
##   不反向引用宿主类）：build(panel, callbacks) 建 SettleNextStageRow（CenterContainer）内
##   SettleNextStageBtn（style_button paper + 图标 go，默认 visible=false，信号接 callbacks["on_next_stage"]）；
##   compute(run, opts) 返回 {visible, next_id, text}；refresh(panel, run, opts) 刷文案/显隐/失败回退。
## - visible 四条件：phase == RUN_CLEAR、daily_date 为空、StageService.next_stage_id(stage_id) 非空、
##   StageService.is_unlocked(next_id, meta)（meta 取 opts.meta 否则 GameSave.new().load_meta()）。
## - 接线：RunDemoModals._build_settle_card（SettleCoinReward 之后、SettlePrimaryBtn 之前）+
##   callbacks on_next_stage；RunDemoPhase.show_settle 刷新（首次刷新早于 save_breakpoint → pre_meta 预览）；
##   点击 → GameRouter.to_scene(ROUTE_STAGE_SELECT, {"stage_id": next_id})；stage_select 路由页读参预选。
## - StageSelectScreen 新增公开 select_stage(stage_id) -> bool（未解锁/未知/空返回 false no-op）。
## - 双表 +1 key settle.next_stage（489→490）；不改 sim 规则 / 快照 / 存档字段 / 平衡；golden 6/6 零像素差异。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const HELPER_SRC := "res://view/settle_next_stage.gd"
const MODALS_SRC := "res://view/run_demo_modals.gd"
const UI_BUILD_SRC := "res://view/run_demo_ui_build.gd"
const PHASE_SRC := "res://view/run_demo_phase.gd"
const SCREEN_SRC := "res://view/stage_select_screen.gd"
const ROUTE_SRC := "res://view/stage_select.gd"

var _router_backup: String = ""


class FakeRun:
	var snap: Dictionary

	func snapshot() -> Dictionary:
		return snap


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	I18n.reset()
	StageService.reset_for_tests()
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _frames(count := 4) -> void:
	for _i in count:
		await get_tree().process_frame


func _demo(leader := "warm_pad_keeper", daily := "") -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	demo.pending_leader_id = leader
	demo.pending_daily_date = daily
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _ensure_field(run: RunLoop) -> void:
	if run.field_unit_id(Board.Slot.FRONT_LEFT) != "":
		return
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 1, "skip_merge": true})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)


func _play_run(demo: Node, wins: int) -> void:
	## 用 debug finish_battle 把一趟打完：先赢够 wins 场，之后一路输到 RUN_OVER（wins=6 → RUN_CLEAR）。
	var run: RunLoop = demo._run
	var guard := 0
	while guard < 60:
		guard += 1
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
			break
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			_ensure_field(run)
			run.go_to_lineup()
		elif phase == RunLoop.Phase.LINEUP:
			run.begin_battle()
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": int(run.snapshot()["wins"]) < wins})
		elif phase == RunLoop.Phase.SETTLE:
			run.return_to_shop()


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff:
			return true
	return false


func test_source_contract_static_helper_and_wiring() -> void:
	var src := FileAccess.get_file_as_string(HELPER_SRC)
	var modals := FileAccess.get_file_as_string(MODALS_SRC)
	var ui_build := FileAccess.get_file_as_string(UI_BUILD_SRC)
	var phase := FileAccess.get_file_as_string(PHASE_SRC)
	var screen := FileAccess.get_file_as_string(SCREEN_SRC)
	var route := FileAccess.get_file_as_string(ROUTE_SRC)
	for fn in ["static func build(", "static func refresh(", "static func compute("]:
		assert_true(src.find(fn) >= 0, "helper 提供 %s" % fn)
	assert_true(src.find("\nfunc ") < 0, "helper 不得有非 static 顶层函数")
	assert_true(src.find("RunDemoModals") < 0, "不反向引用 RunDemoModals")
	assert_true(src.find("RunDemoPhase") < 0, "不反向引用 RunDemoPhase")
	var coin_at := modals.find("SettleCoinReward.build(panel)")
	var next_at := modals.find("SettleNextStage.build(panel")
	var btn_at := modals.find('btn.name = "SettlePrimaryBtn"')
	assert_true(coin_at >= 0 and next_at > coin_at, "SettleCoinReward 之后建 SettleNextStage")
	assert_true(btn_at > next_at, "SettleNextStage 在主按钮之前")
	assert_true(ui_build.find('"on_next_stage"') >= 0, "callbacks 带 on_next_stage")
	assert_true(phase.find("SettleNextStage.refresh(") >= 0, "show_settle 里 refresh")
	assert_true(phase.find("_daily_date") >= 0, "show_settle 携 _daily_date")
	assert_true(screen.find("func select_stage(") >= 0, "StageSelectScreen 新增公开 select_stage")
	assert_true(route.find('args.get("stage_id"') >= 0, "stage_select 路由页读 args stage_id")
	assert_true(route.find("select_stage(") >= 0, "stage_select 路由页调 select_stage")
	assert_true(
		modals.find("GameRouter.to_scene(GameRouter.ROUTE_STAGE_SELECT") >= 0,
		"点击走 GameRouter.to_scene(ROUTE_STAGE_SELECT)"
	)


func test_build_nodes_row_and_button() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	var rec := {"n": 0}
	var row := SettleNextStage.build(
		panel, {"on_next_stage": func() -> void: rec["n"] = int(rec.get("n", 0)) + 1}
	)
	assert_not_null(row)
	assert_eq(row.name, "SettleNextStageRow")
	assert_true(row is CenterContainer, "行是 CenterContainer")
	assert_false(row.visible, "未刷新前隐藏不占位")
	assert_eq(SettleNextStage.build(panel, {}), row, "build 幂等")
	var btn := row.find_child("SettleNextStageBtn", true, false) as Button
	assert_not_null(btn, "按钮节点存在")
	if btn == null:
		return
	assert_true(btn is Button)
	assert_false(btn.visible, "按钮默认隐藏")
	var sb := btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(sb)
	if sb != null:
		assert_eq(str(sb.get_meta("flat", "")), "btn_paper_normal", "style_button paper")
		assert_eq(sb.border_width_left, 0, "无描边")
	assert_not_null(btn.icon, "图标 go 走 UiArt.set_button_icon")
	btn.pressed.emit()
	assert_eq(int(rec.get("n", 0)), 1, "pressed 接 callbacks on_next_stage")


func test_compute_rules_and_text() -> void:
	var clear := FakeRun.new()
	clear.snap = {"phase": RunLoop.Phase.RUN_CLEAR, "stage_id": "stage_1"}
	var unlocked_meta := {"unlocked_stages": ["stage_2", "stage_1_hard"]}
	var info := SettleNextStage.compute(clear, {"meta": unlocked_meta})
	assert_true(bool(info.get("visible", false)), "RUN_CLEAR + 已解锁下一关 → 显示")
	assert_eq(str(info.get("next_id", "")), "stage_2", "下一关线性链跳过困难分支")
	assert_eq(str(info.get("text", "")), "下一关：夕照河堤·第二站", "zh 文案与关卡名同源")
	assert_false(
		bool(
			SettleNextStage.compute(clear, {"meta": unlocked_meta, "daily_date": "2026-12-29"}).get(
				"visible", false
			)
		),
		"每日挑战 → 隐藏"
	)
	assert_false(
		bool(SettleNextStage.compute(clear, {"meta": {}}).get("visible", false)), "下一关未解锁 → 隐藏"
	)
	assert_false(
		bool(SettleNextStage.compute(clear, {}).get("visible", false)), "未传 meta 读存档（空存档）→ 隐藏"
	)
	## 空存档但有 stage_2 解锁时（走 load_meta 分支）显示
	GameSave.new().save_meta({"unlocked_stages": ["stage_2"]})
	var via_save := SettleNextStage.compute(clear, {})
	assert_true(bool(via_save.get("visible", false)), "未传 meta 时读存档 unlocked_stages")
	assert_eq(str(via_save.get("next_id", "")), "stage_2")
	## 下一关为空（stage_2 是线性末尾）→ 隐藏
	var last := FakeRun.new()
	last.snap = {"phase": RunLoop.Phase.RUN_CLEAR, "stage_id": "stage_2"}
	assert_false(
		bool(SettleNextStage.compute(last, {"meta": unlocked_meta}).get("visible", false)),
		"没有下一关 → 隐藏"
	)
	var hard := FakeRun.new()
	hard.snap = {"phase": RunLoop.Phase.RUN_CLEAR, "stage_id": "stage_1_hard"}
	assert_false(
		bool(SettleNextStage.compute(hard, {"meta": unlocked_meta}).get("visible", false)),
		"困难关之后无主线下一关 → 隐藏"
	)
	for phase in [
		RunLoop.Phase.SHOP,
		RunLoop.Phase.LINEUP,
		RunLoop.Phase.BATTLE,
		RunLoop.Phase.SETTLE,
		RunLoop.Phase.RUN_OVER,
	]:
		var mid := FakeRun.new()
		mid.snap = {"phase": phase, "stage_id": "stage_1"}
		assert_false(
			bool(SettleNextStage.compute(mid, {"meta": unlocked_meta}).get("visible", false)),
			"相位 %d 不显示" % phase
		)
	assert_false(
		bool(SettleNextStage.compute(null, {"meta": unlocked_meta}).get("visible", false)),
		"空 run 安全返回"
	)


func test_refresh_fallback_and_visibility() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	## 未 build 就 refresh：失败回退不崩
	SettleNextStage.refresh(panel, null, {})
	var row := SettleNextStage.build(panel, {})
	var btn := row.find_child("SettleNextStageBtn", true, false) as Button
	var clear := FakeRun.new()
	clear.snap = {"phase": RunLoop.Phase.RUN_CLEAR, "stage_id": "stage_1"}
	SettleNextStage.refresh(panel, clear, {"meta": {"unlocked_stages": ["stage_2"]}})
	assert_true(row.visible, "刷新后可见")
	assert_true(btn.visible)
	assert_eq(btn.text, "下一关：夕照河堤·第二站")
	assert_eq(SettleNextStage.current_next_id(panel), "stage_2", "行 meta 记 next_id")
	## 再次刷新为隐藏（RUN_OVER）：按钮收起
	SettleNextStage.refresh(
		panel, clear, {"meta": {"unlocked_stages": ["stage_2"]}, "daily_date": "2026-12-29"}
	)
	assert_false(row.visible, "每日挑战刷新后隐藏")
	assert_false(btn.visible)
	assert_eq(SettleNextStage.current_next_id(panel), "", "隐藏时 next_id 清空")


func test_en_us_text_and_layout_no_overflow() -> void:
	assert_true(I18n.set_locale("en_US"), "切到 en_US")
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	panel.size = Vector2(540, 0)
	host.add_child(panel)
	var row := SettleNextStage.build(panel, {})
	var clear := FakeRun.new()
	clear.snap = {"phase": RunLoop.Phase.RUN_CLEAR, "stage_id": "stage_1"}
	SettleNextStage.refresh(panel, clear, {"meta": {"unlocked_stages": ["stage_2"]}})
	assert_true(row.visible, "en_US 可见")
	var btn := row.find_child("SettleNextStageBtn", true, false) as Button
	assert_eq(btn.text, "Next stage: Sunset Riverbank · Stop 2", "en 文案")
	assert_false(_has_cjk(btn.text), "en_US 无中文残留")
	await _frames(6)
	assert_true(
		btn.get_global_rect().end.x <= panel.get_global_rect().end.x + 0.5,
		"按钮在 540 宽内不溢出：%s vs %s" % [str(btn.get_global_rect()), str(panel.get_global_rect())]
	)
	assert_true(row.get_global_rect().end.x <= panel.get_global_rect().end.x + 0.5, "整行不越面板右缘")


func test_i18n_tables_and_key_count() -> void:
	var zh := GameAssets.json("res://data/i18n/zh_CN.json").get("strings", {}) as Dictionary
	var en := GameAssets.json("res://data/i18n/en_US.json").get("strings", {}) as Dictionary
	assert_eq(str(zh.get("settle.next_stage", "")), "下一关：{name}")
	assert_eq(str(en.get("settle.next_stage", "")), "Next stage: {name}")
	assert_eq(zh.size(), 493, "双表 490 + 图鉴饰品新遇见 3 = 493")
	assert_eq(en.size(), 493)


func test_real_flow_run_clear_shows_next_stage_and_not_blocking() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	_play_run(demo, 6)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "先走到整趟通关")
	demo._refresh_phase()
	await _frames()
	var row := demo._settle_panel.get_node_or_null("SettleNextStageRow") as Control
	assert_not_null(row, "结算卡内建 SettleNextStageRow")
	if row == null:
		return
	assert_true(row.visible, "通关 stage_1（首刷早于落盘）→ 下一关按钮可见")
	var btn := row.find_child("SettleNextStageBtn", true, false) as Button
	assert_not_null(btn)
	assert_eq(btn.text, "下一关：夕照河堤·第二站", "下一关文案同源")
	assert_eq(SettleNextStage.current_next_id(demo._settle_panel), "stage_2")
	var meta: Dictionary = GameSave.new().load_meta()
	assert_true(meta.get("unlocked_stages", []).has("stage_2"), "stage_2 已解锁")
	var card := demo._settle_card as Control
	var primary := demo._settle_btn as Control
	assert_true(card.get_global_rect().encloses(row.get_global_rect()), "行在结算卡内")
	assert_true(
		row.get_global_rect().end.y <= primary.get_global_rect().position.y + 0.5,
		"行不挡主按钮：%s vs %s" % [str(row.get_global_rect()), str(primary.get_global_rect())]
	)
	## 二次刷新（已落盘）：结果稳定
	demo._refresh_phase()
	await _frames()
	assert_true(row.visible, "二次刷新仍可见")
	assert_eq(btn.text, "下一关：夕照河堤·第二站")


func test_click_navigates_to_stage_select_preselect_and_back() -> void:
	GameRouter.current_route = "main"
	var demo := _demo()
	_play_run(demo, 6)
	demo._refresh_phase()
	await _frames()
	var btn := demo._settle_panel.find_child("SettleNextStageBtn", true, false) as Button
	assert_not_null(btn)
	if btn == null:
		return
	assert_true(btn.visible, "按钮可见")
	btn.pressed.emit()
	assert_eq(GameRouter.current_route, "stage_select", "点击进选关页路由")
	assert_eq(
		str(GameRouter.route_args_for("stage_select").get("stage_id", "")), "stage_2", "路由参数带下一关 id"
	)
	assert_eq(GameRouter.history[GameRouter.history.size() - 1], "main", "层级页压历史栈（背回 main）")
	## 进选关页路由场景：读参数预选 stage_2 并点亮出发
	var packed := load("res://view/stage_select.tscn") as PackedScene
	var page: Control = packed.instantiate()
	add_child_autofree(page)
	await _frames()
	var go := page.find_child("BtnStageGo", true, false) as Button
	assert_false(go.disabled, "预选后出发键可点")
	var card2 := page.find_child("StageCard_stage_2", true, false) as PanelContainer
	var style2 := card2.get_theme_stylebox("panel") if card2 != null else null
	assert_eq(
		str(style2.get_meta("flat", "")) if style2 != null else "", "card_selected", "stage_2 卡选中态"
	)
	var lock2 := page.find_child("StageLock_stage_2", true, false) as Label
	assert_false(lock2.visible, "已解锁无锁定提示")
	## 返回键：历史有 main → 回首页路由
	(page.find_child("BtnStageBack", true, false) as Button).pressed.emit()
	assert_eq(GameRouter.current_route, "main", "back 回 main")


func test_stage_select_screen_select_stage_refresh_and_locked_noop() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var screen := StageSelectScreen.new()
	var root: Control = screen.build(host, {})
	root.visible = true
	var meta := {"unlocked_stages": ["stage_2"]}
	screen.refresh(meta)
	assert_false(screen.select_stage(""), "空串 no-op")
	assert_false(screen.select_stage("stage_999"), "未知关卡 no-op")
	assert_eq(screen.selected_stage_id(), "", "no-op 不改选中")
	assert_false(screen.select_stage("stage_1_hard"), "未解锁关卡 no-op")
	assert_eq(screen.selected_stage_id(), "")
	assert_true(screen.select_stage("stage_2"), "已解锁关卡可预选")
	assert_eq(screen.selected_stage_id(), "stage_2")
	var go := root.find_child("BtnStageGo", true, false) as Button
	assert_false(go.disabled, "点亮出发 CTA")
	## refresh（如切换语言重建）：保留预选
	screen.refresh(meta)
	assert_eq(screen.selected_stage_id(), "stage_2", "refresh 后仍预选 stage_2")
	assert_false(go.disabled)
	var card2 := root.find_child("StageCard_stage_2", true, false) as PanelContainer
	var style2 := card2.get_theme_stylebox("panel")
	assert_eq(str(style2.get_meta("flat", "")), "card_selected", "选中态保留")
	## 预选关卡在 meta 里被锁（换存档）→ 丢预选不选中
	screen.refresh({})
	assert_eq(screen.selected_stage_id(), "", "预选关卡锁定后不选中")
	assert_true(go.disabled, "CTA 收起")
	## clear_selection 同时清预选
	screen.select_stage("stage_1")
	screen.clear_selection()
	screen.refresh(meta)
	assert_eq(screen.selected_stage_id(), "", "clear_selection 清掉预选")


func test_repeat_clear_still_visible_and_daily_hidden() -> void:
	var demo := _demo()
	_play_run(demo, 6)
	demo._refresh_phase()
	await _frames()
	var row := demo._settle_panel.get_node_or_null("SettleNextStageRow") as Control
	assert_true(row.visible, "首通可见")
	## 同存档再通关一次：已解锁的下一关仍可点
	var demo2 := _demo()
	_play_run(demo2, 6)
	demo2._refresh_phase()
	await _frames()
	var row2 := demo2._settle_panel.get_node_or_null("SettleNextStageRow") as Control
	assert_true(row2 != null and row2.visible, "重复通关仍可见可点")
	var btn2 := row2.find_child("SettleNextStageBtn", true, false) as Button
	assert_eq(btn2.text, "下一关：夕照河堤·第二站")
	## 每日挑战通关：隐藏
	SaveStore.set_shared(MemorySaveStore.new())
	var demo3 := _demo("warm_pad_keeper", "2026-12-21")
	_play_run(demo3, 6)
	assert_eq(int(demo3._run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR)
	demo3._refresh_phase()
	await _frames()
	var row3 := demo3._settle_panel.get_node_or_null("SettleNextStageRow") as Control
	assert_true(row3 != null and not row3.visible, "每日挑战通关 → 下一关按钮隐藏")
	## RUN_OVER（失败）：隐藏
	SaveStore.set_shared(MemorySaveStore.new())
	var demo4 := _demo()
	_play_run(demo4, 1)
	assert_eq(int(demo4._run.snapshot()["phase"]), RunLoop.Phase.RUN_OVER)
	demo4._refresh_phase()
	await _frames()
	var row4 := demo4._settle_panel.get_node_or_null("SettleNextStageRow") as Control
	assert_true(row4 != null and not row4.visible, "RUN_OVER 隐藏")
