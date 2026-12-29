extends GutTest

## settle-stage-unlock 契约：结算卡「已解锁新关卡」提示（新手通关第一关后看得见下一关入口）
## - 新建 view/settle_stage_unlock.gd（SettleStageUnlock，全 static、host 为结算卡 VBoxContainer、
##   不反向引用宿主类）：build 建 SettleStageUnlock 纸胶囊行（SettleStageUnlockIcon / SettleStageUnlockLabel，
##   无描边、圆角 8、内边距 8×4，默认隐藏）；compute(run, opts) 返回 {visible, ids, text}；
##   refresh(panel, run, opts) 刷文案与显隐。
## - visible 三条件：phase == RUN_CLEAR、daily_date 为空（每日挑战不解锁关卡）、new_stage_ids 非空。
## - 新解锁来源：run_save_bridge.gd:save_breakpoint 主线 RUN_CLEAR 分支在 finish_run 之前读 pre_meta 算
##   StageService.stages_unlocked_by(stage_id) 里 not StageService.is_unlocked(id, pre_meta) 的 id
##   写 run_demo._run_new_stage_unlocks（默认 []，start/restore 清空）；只读展示，不改 sim/快照/存档字段。
## - 接线：RunDemoModals._build_settle_card（RunItemCosts 后、SettleCoinReward 前）+ RunDemoPhase.show_settle 刷新；
##   双表 +1 key settle.stage_unlock（zh/en）。
## - 不改 sim/data 规则与平衡；golden 6/6 零像素差异。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const HELPER_SRC := "res://view/settle_stage_unlock.gd"
const MODALS_SRC := "res://view/run_demo_modals.gd"
const PHASE_SRC := "res://view/run_demo_phase.gd"
const BRIDGE_SRC := "res://view/run_save_bridge.gd"
const RUN_DEMO_SRC := "res://view/run_demo.gd"


class FakeRun:
	var snap: Dictionary

	func snapshot() -> Dictionary:
		return snap


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func after_each() -> void:
	I18n.reset()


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
	var phase := FileAccess.get_file_as_string(PHASE_SRC)
	var bridge := FileAccess.get_file_as_string(BRIDGE_SRC)
	var demo_src := FileAccess.get_file_as_string(RUN_DEMO_SRC)
	for fn in ["static func build(", "static func refresh(", "static func compute("]:
		assert_true(src.find(fn) >= 0, "helper 提供 %s" % fn)
	assert_true(src.find("\nfunc ") < 0, "helper 不得有非 static 顶层函数")
	assert_true(src.find("RunDemoModals") < 0, "不反向引用 RunDemoModals")
	assert_true(src.find("RunDemoPhase") < 0, "不反向引用 RunDemoPhase")
	assert_true(src.find("StageService.stages_unlocked_by(") < 0, "helper 不自己读解锁表")
	var cost_at := modals.find("RunItemCosts.build(panel)")
	var unlock_at := modals.find("SettleStageUnlock.build(panel)")
	var coin_at := modals.find("SettleCoinReward.build(panel)")
	var btn_at := modals.find('btn.name = "SettlePrimaryBtn"')
	assert_true(cost_at >= 0 and unlock_at > cost_at, "RunItemCosts 之后建 SettleStageUnlock")
	assert_true(
		coin_at > unlock_at and btn_at > unlock_at, "SettleStageUnlock 在 SettleCoinReward / 主按钮之前"
	)
	assert_true(phase.find("SettleStageUnlock.refresh(") >= 0, "show_settle 里 refresh")
	assert_true(phase.find("_run_new_stage_unlocks") >= 0, "show_settle 携 _run_new_stage_unlocks")
	assert_true(phase.find("_daily_date") >= 0, "show_settle 携 _daily_date")
	assert_true(
		bridge.find("StageService.stages_unlocked_by(") >= 0,
		"bridge 用 StageService.stages_unlocked_by"
	)
	assert_true(
		bridge.find("StageService.is_unlocked(") >= 0,
		"bridge 用 StageService.is_unlocked 过滤 pre_meta"
	)
	var write_at := bridge.find("_demo._run_new_stage_unlocks =")
	var finish_at := bridge.find("game_save.finish_run(")
	assert_true(
		write_at >= 0 and finish_at > write_at,
		"save_breakpoint 在 finish_run 之前写 _run_new_stage_unlocks"
	)
	assert_true(demo_src.find("var _run_new_stage_unlocks: Array = []") >= 0, "run_demo 加字段默认 []")
	assert_true(
		bridge.find("_demo._run_new_stage_unlocks = []") >= 0, "start_or_resume / restore 清空"
	)


func test_build_nodes_capsule_and_no_stroke() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	var box := SettleStageUnlock.build(panel)
	assert_not_null(box)
	assert_eq(box.name, "SettleStageUnlock")
	assert_false(box.visible, "未刷新前隐藏不占位")
	assert_eq(SettleStageUnlock.build(panel), box, "build 幂等")
	var icon := box.find_child("SettleStageUnlockIcon", true, false) as TextureRect
	var label := box.find_child("SettleStageUnlockLabel", true, false) as Label
	assert_not_null(icon, "图标节点存在")
	assert_not_null(label, "文案节点存在")
	if icon != null:
		assert_not_null(icon.texture, "flag 图标走 UiIcons")
		assert_eq(icon.custom_minimum_size, Vector2(22, 22), "icon 22×22")
	if label != null:
		assert_eq(label.get_theme_font_size("font_size"), 19, "label 19 号粗体")
		assert_eq(label.get_theme_color("font_color"), UiArt.COL_LEAF_DK, "label 深绿叶色")
		var bold := label.get_theme_font("font")
		assert_true(
			bold != null and bold.resource_path == "" and bold is FontVariation, "label 走粗体字"
		)
	var sb := box.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "纸胶囊是 StyleBoxFlat")
	if sb != null:
		assert_eq(
			(
				sb.border_width_left
				+ sb.border_width_top
				+ sb.border_width_right
				+ sb.border_width_bottom
			),
			0,
			"无描边"
		)
		assert_eq(sb.corner_radius_top_left, 8, "圆角 8")
		assert_eq(sb.content_margin_left, 8.0, "内边距 8")
		assert_eq(sb.content_margin_top, 4.0, "内边距 4")
		assert_eq(sb.bg_color, Color(UiArt.COL_LEAF, 0.22), "叶绿 0.22 底")


func test_compute_rules_and_text() -> void:
	var clear := FakeRun.new()
	clear.snap = {"phase": RunLoop.Phase.RUN_CLEAR}
	var info := SettleStageUnlock.compute(clear, {"new_stage_ids": ["stage_2", "stage_1_hard"]})
	assert_true(bool(info.get("visible", false)), "RUN_CLEAR + 非每日 + 非空 ids → 显示")
	assert_eq(str(info.get("text", "")), "已解锁新关卡：夕照河堤·第二站、午睡公园·加练场", "zh 文案与关卡名同源")
	var ids: Array = info.get("ids", [])
	assert_eq(ids, ["stage_2", "stage_1_hard"], "ids 透传")
	assert_true(
		not bool(
			(
				SettleStageUnlock
				. compute(clear, {"new_stage_ids": ["stage_2"], "daily_date": "2026-12-29"})
				. get("visible", false)
			)
		),
		"每日挑战不解锁关卡 → 隐藏"
	)
	assert_false(
		bool(SettleStageUnlock.compute(clear, {"new_stage_ids": []}).get("visible", false)),
		"空 ids 隐藏"
	)
	assert_false(
		bool(SettleStageUnlock.compute(clear, {}).get("visible", false)), "缺 new_stage_ids 隐藏"
	)
	for phase in [
		RunLoop.Phase.SHOP,
		RunLoop.Phase.LINEUP,
		RunLoop.Phase.BATTLE,
		RunLoop.Phase.SETTLE,
		RunLoop.Phase.RUN_OVER,
	]:
		var mid := FakeRun.new()
		mid.snap = {"phase": phase}
		assert_false(
			bool(
				SettleStageUnlock.compute(mid, {"new_stage_ids": ["stage_2"]}).get("visible", false)
			),
			"相位 %d 不显示" % phase
		)
	assert_false(
		SettleStageUnlock.compute(null, {"new_stage_ids": ["stage_2"]}).get("visible", false),
		"空 run 安全返回"
	)


func test_en_us_text_and_layout_no_overflow() -> void:
	assert_true(I18n.set_locale("en_US"), "切到 en_US")
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	panel.size = Vector2(540, 0)
	host.add_child(panel)
	var box := SettleStageUnlock.build(panel)
	var clear := FakeRun.new()
	clear.snap = {"phase": RunLoop.Phase.RUN_CLEAR}
	SettleStageUnlock.refresh(panel, clear, {"new_stage_ids": ["stage_2", "stage_1_hard"]})
	assert_true(box.visible, "en_US 可见")
	var label := box.find_child("SettleStageUnlockLabel", true, false) as Label
	assert_not_null(label)
	var text := label.text
	assert_eq(
		text, "New stages unlocked: Sunset Riverbank · Stop 2, Nap Park · Training Ground", "en 文案"
	)
	assert_false(_has_cjk(text), "en_US 无中文残留")
	await _frames(6)
	assert_true(
		label.get_global_rect().end.x <= panel.get_global_rect().end.x + 0.5,
		"长文本在 540 宽内不溢出：%s vs %s" % [str(label.get_global_rect()), str(panel.get_global_rect())]
	)
	assert_true(box.get_global_rect().end.x <= panel.get_global_rect().end.x + 0.5, "整行不越面板右缘")


func test_i18n_tables_and_key_count() -> void:
	var zh := GameAssets.json("res://data/i18n/zh_CN.json").get("strings", {}) as Dictionary
	var en := GameAssets.json("res://data/i18n/en_US.json").get("strings", {}) as Dictionary
	assert_eq(str(zh.get("settle.stage_unlock", "")), "已解锁新关卡")
	assert_eq(str(en.get("settle.stage_unlock", "")), "New stages unlocked")
	assert_eq(zh.size(), 493, "双表 490 + 图鉴饰品新遇见 3 = 493")
	assert_eq(en.size(), 493)


func test_real_flow_run_clear_shows_unlocked_stages_and_not_blocking() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	_play_run(demo, 6)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "先走到整趟通关")
	demo._refresh_phase()
	await _frames()
	var box := demo._settle_panel.get_node_or_null("SettleStageUnlock") as Control
	assert_not_null(box, "结算卡内建 SettleStageUnlock")
	if box == null:
		return
	assert_true(box.visible, "首次通关 stage_1 → 提示可见")
	var label := box.find_child("SettleStageUnlockLabel", true, false) as Label
	assert_eq(label.text, "已解锁新关卡：夕照河堤·第二站、午睡公园·加练场", "两个新解锁关卡都列出")
	var meta: Dictionary = GameSave.new().load_meta()
	var unlocked: Array = meta.get("unlocked_stages", [])
	assert_true(unlocked.has("stage_2"), "stage_2 已解锁")
	assert_true(unlocked.has("stage_1_hard"), "stage_1_hard 已解锁")
	var card := demo._settle_card as Control
	var btn := demo._settle_btn as Control
	assert_true(card.get_global_rect().encloses(box.get_global_rect()), "行在结算卡内")
	assert_true(
		box.get_global_rect().end.y <= btn.get_global_rect().position.y + 0.5,
		"行不挡主按钮：%s vs %s" % [str(box.get_global_rect()), str(btn.get_global_rect())]
	)
	## 再次刷新（已入账）：提示保持稳定，不重复解锁
	demo._refresh_phase()
	await _frames()
	assert_true(box.visible, "二次刷新仍可见")
	assert_eq(label.text, "已解锁新关卡：夕照河堤·第二站、午睡公园·加练场")
	var unlocked_after: Array = GameSave.new().load_meta().get("unlocked_stages", [])
	assert_eq(unlocked_after.count("stage_2"), 1, "不重复追加解锁")
	assert_eq(unlocked_after.count("stage_1_hard"), 1)


func test_repeat_clear_and_run_over_hide() -> void:
	var demo := _demo()
	_play_run(demo, 6)
	demo._refresh_phase()
	await _frames()
	var box := demo._settle_panel.get_node_or_null("SettleStageUnlock") as Control
	assert_true(box.visible, "首通可见")
	## 同存档再通关一次：已解锁过 → 无新解锁，隐藏
	var demo2 := _demo()
	_play_run(demo2, 6)
	assert_eq(int(demo2._run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR)
	demo2._refresh_phase()
	await _frames()
	var box2 := demo2._settle_panel.get_node_or_null("SettleStageUnlock") as Control
	assert_false(box2.visible, "重复通关无新解锁 → 隐藏")
	var meta: Dictionary = GameSave.new().load_meta()
	assert_eq(int(meta.get("unlocked_stages", []).size()), 2, "解锁表不重复增长")
	## RUN_OVER：失败不解锁关卡，隐藏
	SaveStore.set_shared(MemorySaveStore.new())
	var demo3 := _demo()
	_play_run(demo3, 1)
	assert_eq(int(demo3._run.snapshot()["phase"]), RunLoop.Phase.RUN_OVER)
	demo3._refresh_phase()
	await _frames()
	var box3 := demo3._settle_panel.get_node_or_null("SettleStageUnlock") as Control
	assert_false(box3.visible, "RUN_OVER 隐藏")


func test_daily_challenge_clear_hides_and_does_not_unlock() -> void:
	var demo := _demo("warm_pad_keeper", "2026-12-21")
	var run: RunLoop = demo._run
	_play_run(demo, 6)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "每日挑战也能走到通关")
	demo._refresh_phase()
	await _frames()
	var box := demo._settle_panel.get_node_or_null("SettleStageUnlock") as Control
	assert_not_null(box)
	assert_false(box.visible, "每日挑战不解锁关卡 → 隐藏")
	assert_eq(GameSave.new().load_meta().get("unlocked_stages", []), [], "每日挑战不写解锁表")
