extends GutTest

## 每日挑战（daily-challenge）：
## 日期 → 确定性 seed（命名流派生契约、跨日/时区本地日期边界）；当日最佳记录只升不降；
## 独立于主线存档（不写/不清 run 槽、不记主线 runs_*、不覆盖进行中的主线）；
## 标题入口「今日挑战」显示日期与今日最佳；开新局走日期 seed（主线 seed 仍为 1）。

const APP_SHELL := preload("res://view/app_shell.tscn")

var _save: GameSave


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	StageService.reset_for_tests()
	_save = GameSave.new()


func after_each() -> void:
	DailyChallenge.override_today("")
	StageService.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


# —— seed / 日期 ——


func test_seed_for_date_is_stable_and_date_specific() -> void:
	var a := DailyChallenge.seed_for_date("2026-12-21")
	var b := DailyChallenge.seed_for_date("2026-12-21")
	assert_eq(a, b, "同日期 seed 永远一致")
	assert_eq(a, 535055343, "seed 算法是锁定契约（改算法 = 改全部每日挑战结果）")
	assert_true(a >= 1 and a <= RngStreams.SEED_MASK, "seed 落在 31 位非负范围")
	assert_ne(a, DailyChallenge.seed_for_date("2026-12-22"), "不同日期 seed 不同")
	assert_ne(
		DailyChallenge.seed_for_date("2027-01-01"),
		DailyChallenge.seed_for_date("2026-12-21"),
		"跨年日期也独立"
	)


func test_seed_uses_named_stream_derivation_contract() -> void:
	## 每日 seed 复用 RngStreams 命名流派生算法（不碰主线 rng 序列）。
	for date_key in ["2026-12-21", "2027-02-28", "2026-01-01"]:
		var expect := maxi(
			RngStreams.derive_seed(
				DailyChallenge.MASTER_SEED, DailyChallenge.STREAM_PREFIX + date_key
			),
			1
		)
		assert_eq(DailyChallenge.seed_for_date(date_key), expect)


func test_local_date_boundary_and_timezone() -> void:
	## UTC 15:59:59 = 东八区 23:59:59（当天）；UTC 16:00:00 = 东八区次日 00:00:00。
	var before := int(Time.get_unix_time_from_datetime_string("2026-12-21T15:59:59"))
	var after := int(Time.get_unix_time_from_datetime_string("2026-12-21T16:00:00"))
	assert_eq(DailyChallenge.date_key_for_unix(before, 480), "2026-12-21", "东八区 23:59:59 仍当天")
	assert_eq(DailyChallenge.date_key_for_unix(after, 480), "2026-12-22", "东八区午夜跨日")
	assert_eq(DailyChallenge.date_key_for_unix(before, 0), "2026-12-21", "UTC 当天 15:59")
	assert_eq(DailyChallenge.date_key_for_unix(after, 0), "2026-12-21", "UTC 还是 12-21")
	assert_eq(DailyChallenge.date_key_for_unix(after, -300), "2026-12-21", "UTC-5 仍是 12-21")
	assert_eq(
		DailyChallenge.date_key_for_unix(
			int(Time.get_unix_time_from_datetime_string("2026-12-22T05:00:00")), -300
		),
		"2026-12-22",
		"UTC-5 到了 12-22 00:00"
	)
	assert_eq(
		DailyChallenge.date_key_for_unix(
			int(Time.get_unix_time_from_datetime_string("2026-12-21T15:00:00")), 540
		),
		"2026-12-22",
		"东九区 12-22 00:00"
	)


func test_today_date_key_matches_system_local_date() -> void:
	var key := DailyChallenge.today_date_key()
	assert_eq(key.length(), 10, "YYYY-MM-DD")
	assert_eq(key[4], "-")
	assert_eq(key[7], "-")
	assert_true(key.is_valid_int() == false, "日期键不是纯数字")
	assert_eq(key, Time.get_date_string_from_system(false), "用系统本地日期（非 UTC）")


func test_override_today_pins_date_and_bad_or_empty_input_restores_system_date() -> void:
	DailyChallenge.override_today("2026-12-21")
	assert_eq(DailyChallenge.today_date_key(), "2026-12-21", "抽帧/测试可把「今天」固定成某天（visual golden 跨天稳定）")
	DailyChallenge.override_today("2026-12-21 ")
	assert_eq(
		DailyChallenge.today_date_key(), Time.get_date_string_from_system(false), "非法日期键恢复系统时区当天"
	)
	DailyChallenge.override_today("")
	assert_eq(
		DailyChallenge.today_date_key(), Time.get_date_string_from_system(false), "空串恢复系统时区当天"
	)


func test_rules_are_data_driven() -> void:
	assert_eq(DailyChallenge.stage_id(), "stage_1", "每日挑战固定关卡来自 data/daily/daily.json")
	assert_eq(DailyChallenge.title(), "今日挑战")
	var rules := DailyChallenge.rules()
	var score_cfg: Dictionary = rules.get("score", {})
	assert_eq(int(score_cfg.get("clear_bonus", 0)), 1000)
	assert_eq(int(score_cfg.get("win", 0)), 100)
	assert_eq(int(score_cfg.get("round", 0)), 10)
	assert_eq(int(score_cfg.get("star", 0)), 15)
	assert_eq(int(score_cfg.get("heart", 0)), 5)


# —— 记录 / 归一化 / 只升不降 ——


func test_record_fields_and_score_formula() -> void:
	var cleared := (
		DailyChallenge
		. make_record(
			{
				"cleared": true,
				"wins": 6,
				"rounds": 6,
				"stars": 4,
				"hearts": 2,
				"leader": "park_ranger",
			}
		)
	)
	assert_eq(
		cleared.keys(),
		["cleared", "rounds", "stars", "leader", "score"],
		"记录只留 cleared/rounds/stars/leader/score"
	)
	assert_true(bool(cleared["cleared"]))
	assert_eq(int(cleared["rounds"]), 6)
	assert_eq(int(cleared["stars"]), 4)
	assert_eq(str(cleared["leader"]), "park_ranger")
	assert_eq(int(cleared["score"]), 1000 + 600 + 60 + 60 + 10, "通关分 = 加分项总和")
	var failed := DailyChallenge.make_record(
		{
			"cleared": false,
			"wins": 2,
			"rounds": 3,
			"stars": 1,
			"hearts": 0,
			"leader": "warm_pad_keeper"
		}
	)
	assert_false(bool(failed["cleared"]))
	assert_eq(int(failed["score"]), 200 + 30 + 15, "失败没有通关加分")
	assert_true(int(cleared["score"]) > int(failed["score"]))


func test_meta_daily_best_roundtrip_and_garbage() -> void:
	assert_eq(_save.load_meta().get("daily_best", {}), {}, "默认没有每日最佳")
	_save.save_meta(
		{
			"daily_best":
			{
				"2026-12-21":
				{
					"cleared": true,
					"rounds": 6,
					"stars": 3,
					"leader": "warm_pad_keeper",
					"score": 1700
				}
			}
		}
	)
	var meta := _save.load_meta()
	var best := _save.daily_best("2026-12-21")
	assert_true(bool(best.get("cleared", false)), "读写往返保留 cleared")
	assert_eq(int(best.get("rounds", 0)), 6)
	assert_eq(int(best.get("stars", 0)), 3)
	assert_eq(str(best.get("leader", "")), "warm_pad_keeper")
	assert_eq(int(best.get("score", 0)), 1700)
	assert_eq(_save.daily_best("2026-12-22"), {}, "别的日期没有记录")
	assert_true(meta.has("daily_best"))

	var raw := GameSave.new(MemorySaveStore.new())
	raw.store.save(GameSave.SLOT_META, {"daily_best": "oops"})
	assert_eq(raw.load_meta().get("daily_best", {}), {}, "非字典字段回落空字典")
	raw.store.save(GameSave.SLOT_META, {"daily_best": {"2026-12-21": "bad", "x": 1}})
	assert_eq(raw.load_meta().get("daily_best", {}), {}, "垃圾条目被丢弃")
	raw.store.save(GameSave.SLOT_META, {"tutorial_done": true})
	assert_eq(raw.load_meta().get("daily_best", {}), {}, "旧存档缺字段回落空字典")
	assert_true(raw.tutorial_done(), "旧字段照常读")


func test_best_only_improves_never_downgrades() -> void:
	_save.save_meta({"unlocked_stages": ["stage_2"], "runs_started": 3})
	var low := DailyChallenge.make_record(
		{
			"cleared": false,
			"wins": 1,
			"rounds": 2,
			"stars": 0,
			"hearts": 0,
			"leader": "warm_pad_keeper"
		}
	)
	var high := DailyChallenge.make_record(
		{"cleared": true, "wins": 6, "rounds": 6, "stars": 4, "hearts": 2, "leader": "park_ranger"}
	)
	var after_low := _save.record_daily_result("2026-12-21", low)
	assert_eq(int(after_low.get("score", 0)), int(low["score"]), "首次记录写入")
	var after_high := _save.record_daily_result("2026-12-21", high)
	assert_true(bool(after_high.get("cleared", false)), "更好成绩替换")
	assert_eq(str(after_high.get("leader", "")), "park_ranger")
	var after_low_again := _save.record_daily_result("2026-12-21", low)
	assert_eq(int(after_low_again.get("score", 0)), int(high["score"]), "差成绩不降级")
	assert_true(bool(after_low_again.get("cleared", false)))
	assert_eq(str(after_low_again.get("leader", "")), "park_ranger")
	## 同分不同带队人也不替换（只升不降）
	var same_score := high.duplicate(true)
	same_score["leader"] = "bath_lifeguard"
	var after_same := _save.record_daily_result("2026-12-21", same_score)
	assert_eq(str(after_same.get("leader", "")), "park_ranger", "同分保持旧记录")
	## 每日记录不动主线字段
	var meta := _save.load_meta()
	assert_eq(meta.get("unlocked_stages", []), ["stage_2"], "不碰主线解锁")
	assert_eq(int(meta.get("runs_started", 0)), 3, "不碰主线战绩")


func test_cross_day_resets_and_prunes_old_dates() -> void:
	var d21 := DailyChallenge.make_record(
		{"cleared": true, "wins": 6, "rounds": 6, "stars": 2, "hearts": 1, "leader": "park_ranger"}
	)
	var d22 := DailyChallenge.make_record(
		{
			"cleared": false,
			"wins": 0,
			"rounds": 1,
			"stars": 0,
			"hearts": 0,
			"leader": "warm_pad_keeper"
		}
	)
	_save.record_daily_result("2026-12-21", d21)
	assert_eq(_save.daily_best("2026-12-22"), {}, "跨日重置：新一天还没有最佳")
	_save.record_daily_result("2026-12-22", d22)
	assert_true(bool(_save.daily_best("2026-12-21").get("cleared", false)), "旧日期记录保留不变")
	assert_false(bool(_save.daily_best("2026-12-22").get("cleared", true)), "新日期独立记录")
	## 日期表有上限：保留最新 MAX_KEPT_DATES 天
	var meta := _save.load_meta()
	for day in range(1, DailyChallenge.MAX_KEPT_DATES + 8):
		var key := "2027-01-%02d" % day
		meta = DailyChallenge.merge_best(meta, key, d22)
	var best_map: Dictionary = meta.get("daily_best", {})
	assert_eq(best_map.size(), DailyChallenge.MAX_KEPT_DATES, "只保留最近 N 天")
	assert_true(best_map.has("2027-01-30"), "最新日期保留")
	assert_false(best_map.has("2026-12-21"), "最旧日期被淘汰")


# —— 标题入口 ——


func test_title_daily_entry_shows_date_and_today_best() -> void:
	var today := DailyChallenge.today_date_key()
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	var btn := shell.find_child("BtnDailyChallenge", true, false) as Button
	assert_not_null(btn, "标题页须有「今日挑战」入口")
	assert_true(btn.visible, "今日挑战默认可见")
	var short_date := today.substr(5)
	assert_true(btn.text.begins_with("今日挑战"), "文案从「今日挑战」开始")
	assert_true(btn.text.find(short_date) >= 0, "显示今天的日期")
	assert_true(btn.text.find("今日最佳") < 0, "还没打时不显示今日最佳")

	var failed := DailyChallenge.make_record(
		{"cleared": false, "wins": 2, "rounds": 3, "stars": 1, "hearts": 0, "leader": "park_ranger"}
	)
	_save.record_daily_result(today, failed)
	shell._refresh_daily_entry()
	assert_true(btn.text.find("今日最佳") >= 0, "有成绩后显示今日最佳")
	assert_true(btn.text.find("第3回合") >= 0, "未通关显示到达回合")

	## 别的日期的最佳不算今天
	_save.save_meta({"daily_best": {}})
	var cleared := DailyChallenge.make_record(
		{"cleared": true, "wins": 6, "rounds": 6, "stars": 3, "hearts": 2, "leader": "park_ranger"}
	)
	_save.record_daily_result(today, cleared)
	_save.record_daily_result("2020-01-01", failed)
	shell._refresh_daily_entry()
	assert_eq(btn.text, "今日挑战 · %s · 今日最佳 通关" % short_date)


# —— 壳层流程：日期 seed / 独立存档 / 只升不降 ——


func test_daily_flow_uses_date_seed_and_leaves_mainline_untouched() -> void:
	## 预置主线进行中的一趟 + 主线战绩/解锁
	_save.save_meta(
		{"runs_started": 3, "runs_cleared": 1, "runs_lost": 0, "unlocked_stages": ["stage_2"]}
	)
	_save.save_run(
		{"round_index": 2, "hearts": 4, "leader_id": "warm_pad_keeper", "phase": RunLoop.Phase.SHOP}
	)
	var today := DailyChallenge.today_date_key()
	var expect_seed := DailyChallenge.seed_for_date(today)
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	(shell.find_child("BtnDailyChallenge", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "今日挑战先选带队人")
	assert_false(shell.is_in_run(), "此时还没开局")
	(shell.find_child("LeaderCard_park_ranger", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "选完带队人直接进每日挑战（不经过选关页）")
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	var run: RunLoop = demo._run
	assert_eq(str(demo._daily_date), today, "记下当天日期")
	assert_eq(run._rng.seed, expect_seed, "开局 seed = 日期 seed")
	assert_eq(str(run.snapshot().get("leader_id", "")), "park_ranger")
	assert_eq(str(run.snapshot().get("stage_id", "")), "stage_1", "每日挑战固定关卡")
	## 与直接用同一日期 seed 起的 RunLoop 货架逐项一致（确定性）
	var ref_catalog := UnitCatalog.new()
	ref_catalog.load_all()
	var ref := RunLoop.new(ref_catalog, DailyChallenge.stage_id())
	ref.start_run(expect_seed)
	assert_eq(run.shop_offers(), ref.shop_offers(), "同一天货架固定")
	## 主线进行中的存档没被覆盖
	assert_eq(_save.load_run().get("round_index", 0), 2, "不覆盖进行中的主线")
	## 失败结算记录当日最佳（未通关），仍不碰主线存档/计数/解锁
	_force_run(demo, false)
	demo._refresh_phase()
	await get_tree().process_frame
	var best := _save.daily_best(today)
	assert_eq(best.size(), 5, "当日最佳已写入")
	assert_false(bool(best.get("cleared", true)), "失败记为未通关")
	assert_eq(str(best.get("leader", "")), "park_ranger")
	assert_true(int(best.get("rounds", 0)) >= 1)
	assert_true(int(best.get("score", 0)) > 0)
	assert_eq(_save.load_run().get("round_index", 0), 2, "失败结算也不清主线断点")
	assert_eq(int(_save.load_meta().get("runs_started", 0)), 3, "不记主线开局计数")
	assert_eq(int(_save.load_meta().get("runs_lost", 0)), 0, "不记主线失败计数")
	assert_eq(_save.load_meta().get("unlocked_stages", []), ["stage_2"], "不碰主线解锁")
	## 回标题也不能清主线断点
	demo.exit_to_title.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "回标题")
	assert_eq(_save.load_run().get("round_index", 0), 2, "每日挑战回标题不清主线断点")


func test_daily_clear_records_best_and_worse_replay_cannot_downgrade() -> void:
	var today := DailyChallenge.today_date_key()
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	await _start_daily_via_shell(shell, "bath_lifeguard")
	var demo: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo)
	_force_run(demo, true)
	demo._refresh_phase()
	await get_tree().process_frame
	var best := _save.daily_best(today)
	assert_true(bool(best.get("cleared", false)), "通关写入当日最佳")
	assert_eq(int(best.get("rounds", 0)), 6, "打满 6 回合")
	assert_eq(str(best.get("leader", "")), "bath_lifeguard")
	assert_eq(int(_save.load_meta().get("runs_cleared", 0)), 0, "每日通关不记主线通关")
	assert_eq(_save.load_meta().get("unlocked_stages", []), [], "每日通关不解锁主线关卡")
	assert_eq(_save.load_run(), {}, "主线 run 槽保持空")
	## 通关后再来一局（每日模式回到带队人页），快速失败不降级
	(demo.find_child("SettlePrimaryBtn", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "每日挑战「再来一局」回带队人页")
	(shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "每日模式再来一局仍直接进每日挑战")
	var demo2: Node = shell.find_child("RunDemo", true, false)
	assert_not_null(demo2)
	assert_eq(str(demo2._daily_date), today)
	_force_run(demo2, false)
	demo2._refresh_phase()
	await get_tree().process_frame
	var best2 := _save.daily_best(today)
	assert_true(bool(best2.get("cleared", false)), "差成绩不覆盖通关记录")
	assert_eq(int(best2.get("score", 0)), int(best.get("score", 0)))
	assert_eq(str(best2.get("leader", "")), "bath_lifeguard", "旧记录带队人不变")


func test_daily_start_with_prebuilt_run_demo_applies_date_seed() -> void:
	## 真渲染路径：标题页空闲时已预建 run_demo（默认 seed 1 / stage_1），
	## 点今日挑战后必须重开成日期 seed 并保留预建实例。
	var today := DailyChallenge.today_date_key()
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	shell._prepare_run_node()
	await get_tree().process_frame
	var prebuilt: Node = shell._run_demo
	assert_not_null(prebuilt, "预建 run_demo 已存在")
	(shell.find_child("BtnDailyChallenge", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(shell.find_child("LeaderCard_warm_pad_keeper", true, false) as Control).gui_input.emit(
		_fake_click()
	)
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_same(shell._run_demo, prebuilt, "复用预建实例")
	var run: RunLoop = prebuilt._run
	assert_eq(run._rng.seed, DailyChallenge.seed_for_date(today), "预建实例也换成日期 seed")
	assert_eq(str(run.snapshot().get("leader_id", "")), "warm_pad_keeper")
	assert_eq(run.bench_count(), 1, "带队人初始棋子保留")
	assert_false(run.shop_offers().is_empty(), "日期 seed 下货架已生成")
	assert_true(shell.is_in_run())


# —— helpers ——


func _start_daily_via_shell(shell: Node, leader_id: String) -> void:
	(shell.find_child("BtnDailyChallenge", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var card: Control = shell.find_child("LeaderCard_%s" % leader_id, true, false) as Control
	card.gui_input.emit(_fake_click())
	await get_tree().process_frame
	(shell.find_child("BtnLeaderGo", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame


func _force_run(demo: Node, win: bool) -> void:
	var run: RunLoop = demo._run
	var target := RunLoop.Phase.RUN_CLEAR if win else RunLoop.Phase.RUN_OVER
	var guard := 0
	while int(run.snapshot()["phase"]) != target:
		guard += 1
		if guard > 64:
			assert_true(false, "run did not reach end within 64 transitions")
			return
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			assert_true(run.go_to_lineup())
		elif phase == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle())
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": win})
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		else:
			assert_true(false, "unexpected phase %d" % phase)
			return


func _fake_click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	return ev
