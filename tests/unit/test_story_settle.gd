extends GutTest

## 结算叙事层（StoryCopy + StorySettlePanel）：
## SETTLE 展示本场代表棋子的一句赛后吐槽；RUN_CLEAR/RUN_OVER 展示对应带队人的结局主副句、
## 「这一站学会了」、1 张感悟卡（最高档习性）与 1 条羁绊彩蛋；全部确定性，无数据不崩；
## 事件接受/跳过后的 flavor 走 toast（不改机制、不挡按钮）。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const LEADERS := ["bath_lifeguard", "park_ranger", "warm_pad_keeper"]


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	StoryCopy.reset()


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	return demo


func _story_box(panel: VBoxContainer) -> VBoxContainer:
	return panel.get_node_or_null(StorySettlePanel.BOX_NAME) as VBoxContainer


func _texts(node: Node) -> Array:
	## 收集子树里所有 Label 文本（含隐藏节点，方便断言）。
	var out: Array = []
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		out.append_array(_texts(child))
	return out


func _report_of(unit_ids: Array) -> Dictionary:
	## 构造与 last_battle_report 同形的参战快照（每条都给 1 点伤害，按 uid 递增）。
	var combatants: Array = []
	var uid := 1
	for unit_id in unit_ids:
		(
			combatants
			. append(
				{
					"uid": uid,
					"unit_id": str(unit_id),
					"slot": uid - 1,
					"damage_dealt": 1,
				}
			)
		)
		uid += 1
	return {"combatants": combatants}


func _place_all_bench(demo: Node) -> void:
	var run: RunLoop = demo._run
	var guard := 0
	while guard < 12:
		guard += 1
		if run.bench_count() == 0:
			break
		var piece: Dictionary = run.bench_piece(0)
		if str(piece.get("unit_id", "")) == "":
			break
		var slot := -1
		for s in Board.SLOT_COUNT:
			if run.field_unit_id(s) == "":
				slot = s
				break
		if slot < 0:
			break
		assert_true(run.place_from_bench(0, slot), "上阵失败")


func _open_story_run(demo: Node, leader_id: String) -> RunLoop:
	var run: RunLoop = demo._run
	if leader_id != "":
		assert_true(run.apply_leader(leader_id), "带队人应生效：%s" % leader_id)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	for unit_id in ["owl_tilt", "fox_envy", "snore_cotton", "capybara_drift"]:
		assert_true(
			bool(run.debug("add_bench", {"unit_id": unit_id, "star": 1})), "加备战 %s" % unit_id
		)
	_place_all_bench(demo)
	demo._refresh_phase()
	return run


func _play_to_end(demo: Node, won: bool) -> void:
	## 走真实相位流转（商店→上阵→战斗→结算/结束），每场用 debug finish 固定胜负。
	var run: RunLoop = demo._run
	for _i in 64:
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER:
			break
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				assert_true(run.skip_shop_event())
			assert_true(run.go_to_lineup(), "应能离开商店")
		elif phase == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle(), "应能开战")
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": won})
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop(), "应能回商店")
		else:
			break
	demo._refresh_phase()


func test_story_box_is_built_hidden_with_settle_panel() -> void:
	var demo := await _demo()
	var box := _story_box(demo._settle_panel)
	assert_not_null(box, "结算面板应预留叙事块")
	assert_false(box.visible, "开局未结算时隐藏")
	demo.queue_free()


func test_representative_unit_prefers_top_damage_then_low_uid_then_first_field() -> void:
	var report := {
		"combatants":
		[
			{"uid": 5, "unit_id": "snore_cotton", "slot": 2, "damage_dealt": 4},
			{"uid": 2, "unit_id": "owl_tilt", "slot": 3, "damage_dealt": 4},
			{"uid": 1, "unit_id": "fox_envy", "slot": 0, "damage_dealt": 3},
		]
	}
	assert_eq(StoryCopy.representative_unit(report, null), "owl_tilt", "同伤害取 uid 小者")
	var zero := {
		"combatants": [{"uid": 1, "unit_id": "snore_cotton", "slot": 0, "damage_dealt": 0}]
	}
	assert_eq(StoryCopy.representative_unit(zero, null), "", "无输出且无场上棋子选不中")
	var run := RunLoop.new(_catalog())
	run.start_run(1)
	assert_true(bool(run.debug("add_bench", {"unit_id": "mole_blur", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.BACK_RIGHT))
	assert_eq(StoryCopy.representative_unit({}, run), "mole_blur", "无战报退回场上第一个")
	assert_eq(StoryCopy.representative_unit(zero, run), "mole_blur", "全员 0 伤害退回场上第一个")


func test_settle_screen_shows_representative_roster_line() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	assert_true(run.skip_shop_event())
	for unit_id in ["otter_towel", "snore_cotton", "hamster_cheek"]:
		assert_true(bool(run.debug("add_bench", {"unit_id": unit_id, "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_RIGHT))
	assert_true(run.place_from_bench(0, Board.Slot.BACK_MIDDLE))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	var guard := 0
	while int(run.snapshot()["phase"]) == RunLoop.Phase.BATTLE and guard < 300:
		run.step_battle()
		guard += 1
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE, "固定对局应打完进结算")
	var box := _story_box(demo._settle_panel)
	assert_true(box.visible, "SETTLE 应显示赛后一句")
	var expected := StoryCopy.settle_line(demo._catalog, run, run.last_battle_report)
	assert_false(expected.is_empty(), "应选得出代表棋子")
	var texts := _texts(box)
	assert_true(texts.has(str(expected.get("name", ""))), "应显示代表棋子名")
	assert_true(texts.has("「%s」" % str(expected.get("text", ""))), "应显示该棋子的赛后一句")
	assert_eq(texts.size(), 3, "SETTLE 只有小标题 + 名字 + 一句（不提前剧透结局）")
	var report: Dictionary = run.last_battle_report
	var top_damage := 0
	var rep_damage := -1
	for entry in report.get("combatants", []):
		var fighter: Dictionary = entry
		top_damage = maxi(top_damage, int(fighter.get("damage_dealt", 0)))
		if str(fighter.get("unit_id", "")) == str(expected.get("unit_id", "")):
			rep_damage = int(fighter.get("damage_dealt", 0))
	assert_eq(rep_damage, top_damage, "代表应是本场输出最高")
	assert_gt(top_damage, 0, "固定对局应有真实输出")
	demo.queue_free()


func test_settle_falls_back_to_first_field_unit_without_damage() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	assert_true(run.skip_shop_event())
	assert_true(bool(run.debug("add_bench", {"unit_id": "mole_blur", "star": 1})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "snail_wait", "star": 1})))
	assert_true(run.place_from_bench(0, Board.Slot.BACK_MIDDLE))
	assert_true(run.place_from_bench(0, Board.Slot.BACK_RIGHT))
	assert_true(run.go_to_lineup())
	assert_true(run.begin_battle())
	run.debug("finish_battle", {"won": true})
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.SETTLE)
	var box := _story_box(demo._settle_panel)
	assert_true(box.visible, "无输出记录也应有赛后一句")
	var texts := _texts(box)
	assert_true(texts.has("「%s」" % StoryCopy.roster_line("mole_blur")), "退回场上第一个棋子的赛后一句")
	demo.queue_free()


func test_habit_snapshot_and_card_pick_are_deterministic() -> void:
	var catalog := _catalog()
	# 4 只午睡（nap 4 档）> 2 只老油条（2 档）→ 取 nap
	var report := _report_of(
		["snore_cotton", "owl_tilt", "capybara_drift", "mole_blur", "fox_envy"]
	)
	var snap := StoryCopy.habit_snapshot(catalog, null, report)
	assert_eq(int((snap["nap"] as Dictionary).get("count", 0)), 4)
	assert_eq(int((snap["nap"] as Dictionary).get("tier", 0)), 4)
	assert_eq(int((snap["laoyoutiao"] as Dictionary).get("tier", 0)), 2)
	var first := StoryCopy.pick_habit_card(catalog, null, report)
	assert_eq(str(first.get("habit_id", "")), "nap", "最高档习性优先")
	assert_eq(str(first.get("title", "")), str(StoryCopy.habit_card("nap").get("title", "")))
	assert_eq(str(first.get("color", "")), str(StoryCopy.habit_card("nap").get("color", "")))
	assert_eq(str(first.get("name", "")), "午睡俱乐部")
	for _i in 5:
		assert_eq(StoryCopy.pick_habit_card(catalog, null, report), first, "同一快照反复选结果一致")
	# 同名单位只算 1 点（与 HabitRuntime 同口径），未触发不出卡
	var dup := StoryCopy.habit_snapshot(catalog, null, _report_of(["snore_cotton", "snore_cotton"]))
	assert_eq(int((dup["nap"] as Dictionary).get("count", 0)), 1)
	assert_eq(int((dup["nap"] as Dictionary).get("tier", 0)), 0)
	assert_true(
		(
			StoryCopy
			. pick_habit_card(catalog, null, _report_of(["snore_cotton", "snore_cotton"]))
			. is_empty()
		),
		"未触发习性不出感悟卡"
	)
	# 全部同档同计数（fluffy / laoyoutiao / lively / nap 各 2）→ 按 habit_id 字典序取 fluffy
	var tied := StoryCopy.pick_habit_card(
		catalog, null, _report_of(["snore_cotton", "owl_tilt", "fox_envy", "corgi_wiggle"])
	)
	assert_eq(str(tied.get("habit_id", "")), "fluffy", "平档按 habit_id 字典序")
	# 空快照不崩
	assert_true(StoryCopy.pick_habit_card(catalog, null, {}).is_empty())
	assert_true(StoryCopy.pick_habit_card(catalog, null, {"combatants": "bogus"}).is_empty())


func test_bond_bonus_takes_first_matching_in_data_order() -> void:
	var catalog := _catalog()
	var nap_bonus := StoryCopy.pick_bond_bonus(
		catalog, null, _report_of(["snore_cotton", "owl_tilt"])
	)
	assert_eq(str(nap_bonus.get("habit_id", "")), "nap", "午睡 2 档触发午睡俱乐部彩蛋")
	assert_eq(str(nap_bonus.get("name", "")), "午睡俱乐部")
	assert_true(str(nap_bonus.get("text", "")) != "")
	var lao_bonus := StoryCopy.pick_bond_bonus(catalog, null, _report_of(["owl_tilt", "fox_envy"]))
	assert_eq(str(lao_bonus.get("habit_id", "")), "laoyoutiao", "数据顺序第一条达标优先")
	assert_true(
		StoryCopy.pick_bond_bonus(catalog, null, _report_of(["snore_cotton"])).is_empty(), "未达标不出"
	)
	assert_true(StoryCopy.pick_bond_bonus(catalog, null, {}).is_empty())


func test_run_clear_shows_ending_for_leader_habit_card_and_bond_bonus() -> void:
	for leader_id in LEADERS:
		var demo := await _demo()
		var run := _open_story_run(demo, str(leader_id))
		_play_to_end(demo, true)
		await get_tree().process_frame
		assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR, "%s 应通关" % str(leader_id))
		var box := _story_box(demo._settle_panel)
		assert_true(box.visible, "RUN_CLEAR 应显示叙事块")
		var texts := _texts(box)
		var ending := StoryCopy.ending(str(leader_id), true)
		assert_true(
			texts.has(str(ending.get("main", ""))), "应显示通关主句：%s" % str(ending.get("main", ""))
		)
		assert_true(texts.has(str(ending.get("sub", ""))), "应显示通关副句")
		assert_true(texts.has(StoryCopy.lesson(true)), "应显示这一站学会了")
		# 阵容：呼噜棉棉/猫头鹰歪头/水豚随波 3 只午睡 + 2 只老油条 → 感悟卡取午睡（3 > 2）
		var card := StoryCopy.pick_habit_card(demo._catalog, run, run.last_battle_report)
		assert_eq(str(card.get("habit_id", "")), "nap", "最高档+最多计数取午睡")
		assert_true(texts.has("感悟卡 · %s" % str(card.get("title", ""))), "应显示感悟卡标题")
		assert_true(texts.has(str(card.get("line", ""))), "应显示感悟卡感悟")
		var bond := StoryCopy.pick_bond_bonus(demo._catalog, run, run.last_battle_report)
		assert_eq(str(bond.get("habit_id", "")), "laoyoutiao", "彩蛋按数据顺序取老油条")
		assert_true(
			texts.has("羁绊彩蛋 · %s：%s" % [str(bond.get("name", "")), str(bond.get("text", ""))]),
			"应显示羁绊彩蛋句"
		)
		assert_not_null(box.find_child("StoryHabitCard", true, false), "应画出感悟卡片")
		var dot := box.find_child("StoryHabitDot", true, false) as Label
		assert_not_null(dot, "感悟卡应带习性图标")
		assert_eq(dot.text, str(HabitBadge.spec("nap")["glyph"]), "图标字形沿用现有 HabitBadge")
		demo.queue_free()
		await get_tree().process_frame


func test_run_over_shows_ending_for_leader_habit_card_and_bond_bonus() -> void:
	for leader_id in LEADERS:
		var demo := await _demo()
		var run := _open_story_run(demo, str(leader_id))
		_play_to_end(demo, false)
		await get_tree().process_frame
		assert_eq(int(run.snapshot()["phase"]), RunLoop.Phase.RUN_OVER, "%s 应冒险失败" % str(leader_id))
		var box := _story_box(demo._settle_panel)
		assert_true(box.visible, "RUN_OVER 应显示叙事块")
		var texts := _texts(box)
		var ending := StoryCopy.ending(str(leader_id), false)
		assert_true(
			texts.has(str(ending.get("main", ""))), "应显示失败主句：%s" % str(ending.get("main", ""))
		)
		assert_true(texts.has(str(ending.get("sub", ""))), "应显示失败副句")
		assert_true(texts.has(StoryCopy.lesson(false)), "应显示这一站学会了")
		assert_true(
			texts.has(
				str(
					StoryCopy.pick_habit_card(demo._catalog, run, run.last_battle_report).get(
						"line", ""
					)
				)
			),
			"应显示感悟卡"
		)
		assert_true(
			(
				texts
				. has(
					(
						"羁绊彩蛋 · %s：%s"
						% [
							str(
								(
									StoryCopy
									. pick_bond_bonus(demo._catalog, run, run.last_battle_report)
									. get("name", "")
								)
							),
							str(
								(
									StoryCopy
									. pick_bond_bonus(demo._catalog, run, run.last_battle_report)
									. get("text", "")
								)
							),
						]
					)
				)
			),
			"应显示羁绊彩蛋句"
		)
		# 失败结局不能串到胜利文案
		var win_ending := StoryCopy.ending(str(leader_id), true)
		assert_false(texts.has(str(win_ending.get("main", ""))), "失败屏不应出现通关主句")
		demo.queue_free()
		await get_tree().process_frame


func test_event_flavor_toast_on_accept_and_skip() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("force_shop_event", {"id": "nap_bell"})))
	demo._refresh_phase()
	demo._on_accept_event()
	await get_tree().process_frame
	assert_eq(str(run.shop_event().get("state", "")), "accepted", "接受事件规则不变")
	assert_eq(demo._toast.line_text(), "铃声一响，整座公园都打了个盹。", "接受后 toast 显示 flavor_accept")
	assert_true(demo._toast.is_active(), "flavor toast 应可见")
	demo.queue_free()
	await get_tree().process_frame

	var demo2 := await _demo()
	var run2: RunLoop = demo2._run
	assert_true(bool(run2.debug("force_shop_event", {"id": "box_delivery"})))
	demo2._refresh_phase()
	demo2._on_skip_event()
	await get_tree().process_frame
	assert_eq(str(run2.shop_event().get("state", "")), "skipped", "跳过事件规则不变")
	assert_eq(demo2._toast.line_text(), "纸箱在门口搁了一天，没人钻进去。", "跳过后 toast 显示 flavor_skip")
	demo2.queue_free()
	await get_tree().process_frame


func test_story_copy_without_data_degrades_silently() -> void:
	StoryCopy.reset()
	StoryCopy._loaded = true
	StoryCopy._roster = {}
	StoryCopy._endings = {}
	StoryCopy._cards = {}
	StoryCopy._intro = {}
	StoryCopy._events = {}
	var catalog := _catalog()
	var report := _report_of(["snore_cotton", "owl_tilt"])
	assert_eq(StoryCopy.roster_line("snore_cotton"), "")
	assert_true(StoryCopy.ending("warm_pad_keeper", true).is_empty())
	assert_eq(StoryCopy.lesson(true), "")
	assert_true(StoryCopy.habit_card("nap").is_empty())
	assert_eq(StoryCopy.event_flavor("nap_bell", true), "")
	assert_eq(StoryCopy.intro_lines("park_ranger").size(), 0)
	assert_true(StoryCopy.settle_line(catalog, null, report).is_empty())
	assert_true(StoryCopy.pick_habit_card(catalog, null, report).is_empty())
	assert_true(StoryCopy.pick_bond_bonus(catalog, null, report).is_empty())
	assert_true(StoryCopy.settle_line(catalog, null, {}).is_empty())
	assert_true(StoryCopy.habit_snapshot(null, null, {}).is_empty())
	var panel := VBoxContainer.new()
	add_child_autofree(panel)
	StorySettlePanel.build(panel)
	StorySettlePanel.refresh(panel, null, catalog, RunLoop.Phase.SETTLE, report)
	StorySettlePanel.refresh(panel, null, catalog, RunLoop.Phase.RUN_CLEAR, report)
	var box := panel.get_node_or_null(StorySettlePanel.BOX_NAME) as Control
	assert_not_null(box, "叙事块节点仍在")
	assert_false(box.visible, "无数据时整块隐藏、不崩")
	StoryCopy.reset()
