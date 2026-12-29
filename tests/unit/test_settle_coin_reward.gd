extends GutTest

## settle-coin-reward 契约：结算卡「本局金币 +N · 余额 M」行（局外金币反馈闭环）
## - 新建 view/settle_coin_reward.gd（全 static，host 为结算卡 VBoxContainer，不反向引用宿主类）：
##   build 建 SettleCoinReward 纸胶囊（SettleCoinIcon / SettleCoinLabel / SettleCoinAmount，无描边）；
##   refresh 按主线/困难关整趟结束（RUN_CLEAR / RUN_OVER）刷新：
##     reward = StallCoins.run_reward(cleared, wins)（cleared = RUN_CLEAR，wins 取 run 快照真实胜场）
##     balance = meta.coins（未入账时 + reward 预览，已入账直接用 meta.coins，两次刷新稳定不双计）；
## - 只读：不改 run 快照/存档字段/RNG/平衡；每日挑战、0 金、中途 SETTLE、无带队人（不落金币）→ 隐藏不占位；
## - 挂在 RunDemoModals 结算区 RunItemCosts 之后 / 主按钮之前，RunDemoPhase.show_settle 刷新；
## - 文案走双表 settle.coin_label / settle.coin_amount（zh/en），en_US 无中文残留、720×1560 不溢出。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const HELPER_SRC := "res://view/settle_coin_reward.gd"
const MODALS_SRC := "res://view/run_demo_modals.gd"
const PHASE_SRC := "res://view/run_demo_phase.gd"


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


func _texts(node: Node) -> Array:
	var out: Array = []
	_walk_texts(node, out)
	return out


func _walk_texts(node: Node, out: Array) -> void:
	if node is Label:
		out.append((node as Label).text)
	for c in node.get_children():
		_walk_texts(c, out)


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
	assert_true(src.find("static func build(") >= 0, "build 为 static")
	assert_true(src.find("static func refresh(") >= 0, "refresh 为 static")
	assert_true(src.find("static func compute(") >= 0, "compute 为 static")
	assert_true(src.find("\nfunc ") < 0, "helper 不得有非 static 顶层函数")
	assert_true(src.find("RunDemoModals") < 0, "不反向引用 RunDemoModals")
	assert_true(src.find("RunDemoPhase") < 0, "不反向引用 RunDemoPhase")
	assert_true(src.find("StallCoins.run_reward(") >= 0, "口径走 StallCoins.run_reward")
	var cost_at := modals.find("RunItemCosts.build(panel)")
	var coin_at := modals.find("SettleCoinReward.build(panel)")
	var share_at := modals.find("DailyShareCard.build(")
	var btn_at := modals.find('btn.name = "SettlePrimaryBtn"')
	assert_true(cost_at >= 0 and coin_at > cost_at, "RunItemCosts 之后建 SettleCoinReward")
	assert_true(share_at > coin_at and btn_at > coin_at, "SettleCoinReward 在主按钮之前")
	assert_true(phase.find("SettleCoinReward.refresh(") >= 0, "show_settle 里 refresh")


func test_build_nodes_capsule_and_no_stroke() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	var box := SettleCoinReward.build(panel)
	assert_not_null(box)
	assert_eq(box.name, "SettleCoinReward")
	assert_false(box.visible, "未刷新前隐藏不占位")
	assert_eq(SettleCoinReward.build(panel), box, "build 幂等")
	for node_name in ["SettleCoinIcon", "SettleCoinLabel", "SettleCoinAmount"]:
		assert_not_null(box.find_child(node_name, true, false), "节点 %s 存在" % node_name)
	var icon := box.find_child("SettleCoinIcon", true, false) as TextureRect
	assert_not_null(icon)
	if icon != null:
		assert_not_null(icon.texture, "coin 图标走 UiIcons")
	var sb := box.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "纸胶囊是 StyleBoxFlat")
	if sb != null:
		assert_eq(sb.border_width_left, 0, "无描边")
		assert_eq(sb.border_width_top, 0, "无描边")


func test_compute_rules() -> void:
	var run_clear := FakeRun.new()
	run_clear.snap = {"phase": RunLoop.Phase.RUN_CLEAR, "wins": 6, "leader_id": "warm_pad_keeper"}
	var info := SettleCoinReward.compute(run_clear, {"meta": {"coins": 4}, "recorded": false})
	assert_true(bool(info.get("visible", false)))
	assert_eq(int(info.get("reward", 0)), 9, "通关 = 6 胜 + 通关奖励 3")
	assert_eq(int(info.get("balance", 0)), 13, "未入账时余额 = 当前 + 本局")
	var after := SettleCoinReward.compute(run_clear, {"meta": {"coins": 13}, "recorded": true})
	assert_eq(int(after.get("balance", 0)), 13, "已入账（finish_run 已跑）直接用 meta.coins，不双计")
	var run_over := FakeRun.new()
	run_over.snap = {"phase": RunLoop.Phase.RUN_OVER, "wins": 1, "leader_id": "warm_pad_keeper"}
	var lost := SettleCoinReward.compute(run_over, {"meta": {"coins": 0}})
	assert_true(bool(lost.get("visible", false)))
	assert_eq(int(lost.get("reward", 0)), 1, "失败仍按真实胜场计（无通关奖励）")
	assert_eq(int(lost.get("balance", 0)), 1)
	var zero := FakeRun.new()
	zero.snap = {"phase": RunLoop.Phase.RUN_OVER, "wins": 0, "leader_id": "warm_pad_keeper"}
	assert_false(
		bool(SettleCoinReward.compute(zero, {"meta": {"coins": 5}}).get("visible", false)), "0 金不占位"
	)
	assert_false(
		bool(
			(
				SettleCoinReward
				. compute(run_clear, {"meta": {"coins": 4}, "daily_date": "2026-12-29"})
				. get("visible", false)
			)
		),
		"每日挑战不产金币 → 不显示"
	)
	assert_true(
		bool(
			SettleCoinReward.compute(run_clear, {"meta": {"coins": 4}, "daily_date": ""}).get(
				"visible", false
			)
		),
		"主线（daily 空）可见"
	)
	for phase in [
		RunLoop.Phase.SHOP, RunLoop.Phase.LINEUP, RunLoop.Phase.BATTLE, RunLoop.Phase.SETTLE
	]:
		var mid := FakeRun.new()
		mid.snap = {"phase": phase, "wins": 3, "leader_id": "warm_pad_keeper"}
		assert_false(
			bool(SettleCoinReward.compute(mid, {"meta": {"coins": 0}}).get("visible", false)),
			"中途相位 %d 不显示" % phase
		)
	var no_leader := FakeRun.new()
	no_leader.snap = {"phase": RunLoop.Phase.RUN_CLEAR, "wins": 6, "leader_id": ""}
	assert_false(
		bool(SettleCoinReward.compute(no_leader, {"meta": {"coins": 0}}).get("visible", false)),
		"无带队人（save_breakpoint 不落金币）不显示"
	)
	assert_eq(SettleCoinReward.compute(null, {}).get("visible", false), false, "空 run 安全返回")


func test_run_clear_shows_reward_and_balance_in_settle_card() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	_play_run(demo, 6)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "先走到整趟通关")
	assert_eq(int(run.snapshot()["wins"]), 6)
	demo._refresh_phase()
	await _frames()
	var box := demo._settle_panel.get_node_or_null("SettleCoinReward") as Control
	assert_not_null(box, "结算卡内建 SettleCoinReward")
	if box == null:
		return
	assert_true(box.visible, "主线通关 → 本局金币行可见")
	var label := box.find_child("SettleCoinLabel", true, false) as Label
	var amount := box.find_child("SettleCoinAmount", true, false) as Label
	assert_eq(label.text, "本局金币")
	assert_eq(amount.text, "+9 · 余额 9", "6 胜 + 通关奖励 3，起始 0 金")
	assert_eq(int(box.get_meta("reward")), 9)
	assert_eq(int(box.get_meta("balance")), 9)
	var meta: Dictionary = GameSave.new().load_meta()
	assert_eq(int(meta.get("coins", 0)), 9, "finish_run 已入账本局金币")
	var card := demo._settle_card as Control
	var btn := demo._settle_btn as Control
	assert_true(card.get_global_rect().encloses(box.get_global_rect()), "行在结算卡内")
	assert_true(
		box.get_global_rect().end.y <= btn.get_global_rect().position.y + 0.5,
		"行不挡主按钮：%s vs %s" % [str(box.get_global_rect()), str(btn.get_global_rect())]
	)
	## 再次刷新（recorded=true）：余额稳定，不重复计
	demo._refresh_phase()
	await _frames()
	assert_eq(amount.text, "+9 · 余额 9", "二次刷新余额不双计")
	assert_eq(int(GameSave.new().load_meta().get("coins", 0)), 9, "金币不重复入账")


func test_run_over_counts_real_wins_and_zero_reward_hides() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	_play_run(demo, 1)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_OVER)
	assert_eq(int(run.snapshot()["wins"]), 1)
	demo._refresh_phase()
	await _frames()
	var box := demo._settle_panel.get_node_or_null("SettleCoinReward") as Control
	assert_true(box.visible, "失败仍按真实胜场显示金币")
	var amount := box.find_child("SettleCoinAmount", true, false) as Label
	assert_eq(amount.text, "+1 · 余额 1")
	assert_eq(int(GameSave.new().load_meta().get("coins", 0)), 1)

	var demo2 := _demo()
	_play_run(demo2, 0)
	demo2._refresh_phase()
	await _frames()
	var box2 := demo2._settle_panel.get_node_or_null("SettleCoinReward") as Control
	assert_false(box2.visible, "0 金（0 胜失败）不占位")
	assert_eq(int(GameSave.new().load_meta().get("coins", 0)), 1, "0 金失败不改变余额")


func test_daily_challenge_hides_coin_row() -> void:
	var demo := _demo("warm_pad_keeper", DailyChallenge.today_date_key())
	var run: RunLoop = demo._run
	_play_run(demo, 6)
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR)
	demo._refresh_phase()
	await _frames()
	var box := demo._settle_panel.get_node_or_null("SettleCoinReward") as Control
	assert_not_null(box)
	assert_false(box.visible, "每日挑战不产金币 → 不显示金币行")
	assert_eq(int(GameSave.new().load_meta().get("coins", 0)), 0, "每日挑战不产金币不入账")


func test_mid_settle_and_leaderless_hidden() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	_ensure_field(run)
	run.go_to_lineup()
	run.begin_battle()
	run.debug("finish_battle", {"won": true})
	demo._refresh_phase()
	await _frames()
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
	var box := demo._settle_panel.get_node_or_null("SettleCoinReward") as Control
	assert_false(box.visible, "中途结算不显示本局金币")

	var demo2 := _demo("")
	_play_run(demo2, 6)
	assert_eq(int(demo2._run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR)
	demo2._refresh_phase()
	await _frames()
	var box2 := demo2._settle_panel.get_node_or_null("SettleCoinReward") as Control
	assert_false(box2.visible, "无带队人（不落金币）不显示")
	assert_eq(int(GameSave.new().load_meta().get("coins", 0)), 0, "无带队人整趟结束不入账金币")


func test_en_us_text_and_layout_720x1560() -> void:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	host.add_child(panel)
	SettleCoinReward.build(panel)
	var run := FakeRun.new()
	run.snap = {"phase": RunLoop.Phase.RUN_CLEAR, "wins": 6, "leader_id": "warm_pad_keeper"}
	SettleCoinReward.refresh(panel, run, {"meta": {"coins": 1234}, "recorded": false})
	await _frames()
	var box := panel.get_node("SettleCoinReward") as Control
	assert_true(box.visible)
	assert_true(_texts(box).has("本局金币"), "zh 标签")
	assert_true(_texts(box).has("+9 · 余额 1243"), "zh 金额行：+N · 余额 M")
	var zh_amount := box.find_child("SettleCoinAmount", true, false) as Label
	assert_true(box.get_global_rect().encloses(zh_amount.get_global_rect()), "zh 金额行在行框内")
	assert_true(
		zh_amount.size.x >= zh_amount.get_minimum_size().x - 0.5,
		"zh 金额文本未被裁：%s vs %s" % [str(zh_amount.size), str(zh_amount.get_minimum_size())]
	)
	var rect := box.get_global_rect()
	assert_true(
		(
			rect.position.x >= panel.get_global_rect().position.x - 1.0
			and rect.end.x <= panel.get_global_rect().end.x + 1.0
		),
		"中文行在 540 卡宽内不溢出：%s" % str(rect)
	)
	I18n.set_locale("en_US")
	SettleCoinReward.refresh(panel, run, {"meta": {"coins": 1234}, "recorded": false})
	await _frames()
	var label := box.find_child("SettleCoinLabel", true, false) as Label
	var amount := box.find_child("SettleCoinAmount", true, false) as Label
	assert_eq(label.text, "Run coins", "en 标签")
	assert_eq(amount.text, "+9 · Balance 1243", "en 金额行")
	for t in _texts(box):
		assert_false(_has_cjk(str(t)), "en_US 无中文残留：%s" % str(t))
	var rect_en := box.get_global_rect()
	assert_true(
		(
			rect_en.position.x >= panel.get_global_rect().position.x - 1.0
			and rect_en.end.x <= panel.get_global_rect().end.x + 1.0
		),
		"英文行在 540 卡宽内不溢出：%s" % str(rect_en)
	)
	assert_lte(rect_en.size.y, 64.0, "单行高度受控：%s" % str(rect_en))
	assert_gt(amount.get_global_rect().size.x, 40.0, "金额文本有宽（非空标签）")
	assert_true(box.get_global_rect().encloses(amount.get_global_rect()), "en 金额行在行框内")
	assert_true(
		amount.size.x >= amount.get_minimum_size().x - 0.5,
		"en 金额文本未被裁：%s vs %s" % [str(amount.size), str(amount.get_minimum_size())]
	)
	I18n.reset()
