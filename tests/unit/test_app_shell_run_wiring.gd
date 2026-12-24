extends GutTest

## view/app_shell_run_wiring.gd（从 view/app_shell.gd 迁出的运行 / 会话接线块）直测
## + AppShell 薄委托 / 源码契约。
## 行为零变化：首页真实数据、继续上一局、今日挑战、开场叙事浮层、进 run 与回标题 / 再来一局。

const APP_SHELL := preload("res://view/app_shell.tscn")
const VIEW_SRC := "res://view/app_shell.gd"
const HELPER_SRC := "res://view/app_shell_run_wiring.gd"


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _attached_shell() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	return shell


func test_home_data_and_static_helpers() -> void:
	var shell := await _attached_shell()
	var today := DailyChallenge.today_date_key()
	var save := GameSave.new()
	(
		save
		. save_meta(
			{
				"runs_cleared": 3,
				"coins": 9,
				"best_round": 5,
				"unlocked_stages": ["stage_2"],
				"daily_best": {today: {"cleared": false}},
			}
		)
	)
	var data: Dictionary = AppShellRunWiring.home_data(shell)
	assert_eq(data, shell._home_data(), "壳层薄委托与 helper 同源")
	assert_eq(int(data.get("coins", -1)), 9, "金币读真实 meta.coins")
	assert_eq(int(data.get("wins", -1)), 3, "胜场读 runs_cleared")
	assert_eq(int(data.get("level", -1)), 4, "等级 = 1 + 通关数")
	assert_eq(int(data.get("deepest", -1)), 5, "最深读 best_round")
	assert_eq(int(data.get("stage_no", -1)), 2, "解锁 1 关后是第 2 关")
	var pool_size: int = RunLoop.lean_unit_ids().size()
	assert_eq(int(data.get("codex_done", -1)), pool_size, "图鉴读真实池子数")
	assert_eq(int(data.get("codex_total", -1)), pool_size)
	assert_eq(int(data.get("daily_streak", -1)), 1, "今天有每日成绩 → 连签 1 天")
	## 每日入口文案三模板（短日期 MM-DD）
	assert_eq(shell.daily_button_text("2026-12-21", {}), "今日挑战 · 12-21")
	assert_eq(
		shell.daily_button_text("2026-12-21", {"cleared": true, "rounds": 6}),
		"今日挑战 · 12-21 · 今日最佳 通关"
	)
	assert_eq(
		shell.daily_button_text("2026-12-21", {"cleared": false, "rounds": 3}),
		"今日挑战 · 12-21 · 今日最佳 第3回合"
	)
	## 三位带队人天光色 + 未知回落
	assert_eq(shell._leader_accent("warm_pad_keeper"), UiArt.COL_YELLOW)
	assert_eq(shell._leader_accent("park_ranger"), UiArt.COL_LEAF)
	assert_eq(shell._leader_accent("bath_lifeguard"), UiArt.COL_TEAL_LT)
	assert_eq(shell._leader_accent("nobody"), UiArt.COL_ACCENT_LT)


func test_refresh_continue_entries_and_daily_entry_follow_save() -> void:
	var shell := await _attached_shell()
	var save := GameSave.new()
	var today := DailyChallenge.today_date_key()
	save.record_daily_result(
		today,
		DailyChallenge.make_record(
			{
				"cleared": false,
				"wins": 2,
				"rounds": 3,
				"stars": 1,
				"hearts": 0,
				"leader": "park_ranger"
			}
		)
	)
	shell._refresh_continue_entries()
	var daily_btn := shell._title.find_child("BtnDailyChallenge", true, false) as Button
	assert_true(daily_btn.text.find("今日最佳 第3回合") >= 0, "今日最佳随存档刷新")
	var cont := shell._title.find_child("BtnContinueRun", true, false) as Button
	assert_false(cont.visible, "没有断点时不显示继续")
	## 写进一个可续玩快照 → 继续入口出现并带摘要
	save.save_run(_valid_snapshot(3, 4))
	shell._refresh_continue_entries()
	assert_true(cont.visible, "有断点后显示继续")
	assert_eq(cont.text, "继续上一局 · 第 3 回合 · 4 心", "摘要带回合与血量")
	var leader_cont := shell._leader.find_child("BtnLeaderContinue", true, false) as Button
	assert_true(leader_cont.visible, "带队人页继续入口同步")
	assert_eq(leader_cont.text, cont.text)
	## 坏快照：继续入口清掉存档并收起
	save.save_run({"phase": 999})
	shell._on_continue_run()
	assert_true(GameSave.new().load_run().is_empty(), "坏快照被清掉")
	assert_false(cont.visible, "继续入口收起")
	assert_true(shell.is_on_title(), "不离开标题页")


func test_continue_run_resumes_prebuilt_run_without_intro() -> void:
	var shell := await _attached_shell()
	var save := GameSave.new()
	save.save_run(_valid_snapshot(2, 4))
	shell._prepare_run_node()
	await get_tree().process_frame
	assert_not_null(shell._run_demo, "预建 run_demo 已就绪")
	assert_true(save.save_run(_valid_snapshot(2, 4)) == OK)
	shell._on_continue_run()
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "续玩进 run")
	assert_null(shell.find_child("StoryOverlay", true, false), "断点续玩不弹开场")
	assert_true(shell._pending_resume_snapshot.is_empty(), "快照消费后清空")
	var demo: Node = shell._run_demo
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.SHOP, "恢复到商店相位")


func test_enter_run_new_run_resets_pending_and_shows_run_host() -> void:
	var shell := await _attached_shell()
	shell._pending_leader_id = "park_ranger"
	shell._pending_stage_id = "stage_1"
	shell._pending_daily_date = ""
	shell._pending_resume_snapshot = {}
	shell._enter_run()
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "进 run")
	assert_not_null(shell.find_child("RunDemo", true, false), "RunDemo 挂在 RunHost")
	assert_false(shell._title.visible, "标题隐藏")
	assert_false(shell._settings.visible)
	assert_false(shell._leader.visible)
	assert_false(shell._stage_select.visible)
	assert_true(shell._pending_resume_snapshot.is_empty(), "残快照清空")
	assert_eq(shell._pending_daily_date, "", "每日日期清空")
	var demo: Node = shell._run_demo
	assert_true(demo.exit_to_title.is_connected(shell._on_exit_to_title), "exit_to_title 已接线")
	assert_true(
		demo.replay_requested.is_connected(shell._on_replay_requested), "replay_requested 已接线"
	)
	assert_eq(str(demo._run.snapshot().get("leader_id", "")), "park_ranger", "带队人应用")
	assert_eq(shell._current_daily_date(), "", "主线不是每日挑战")


func test_exit_to_title_clears_mainline_run_and_mainline_breakpoint() -> void:
	var shell := await _attached_shell()
	shell._pending_leader_id = "park_ranger"
	shell._pending_stage_id = "stage_1"
	shell._enter_run()
	await get_tree().process_frame
	assert_true(shell.is_in_run())
	shell._on_exit_to_title()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "回标题")
	assert_false(shell.is_in_run(), "run 已收")
	assert_null(shell._run_demo, "引用清空")
	assert_eq(shell._run_host.get_child_count(), 0, "RunHost 子节点清空")
	assert_true(GameSave.new().load_run().is_empty(), "主线断点清掉")
	assert_eq(shell._pending_leader_id, "")
	assert_eq(shell._pending_stage_id, "")


func test_daily_flow_via_wiring_and_exit_keeps_mainline_breakpoint() -> void:
	var shell := await _attached_shell()
	var save := GameSave.new()
	save.save_run(_valid_snapshot(2, 4))
	shell._on_open_daily_challenge()
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "今日挑战先选带队人")
	assert_true(shell._daily_mode, "进入每日模式")
	shell._on_leader_depart("park_ranger")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(shell.is_in_run(), "选完带队人直接开每日局")
	assert_eq(shell._current_daily_date(), DailyChallenge.today_date_key(), "每日日期写入 run")
	shell._on_exit_to_title()
	await get_tree().process_frame
	assert_true(shell.is_on_title(), "每日局回标题")
	assert_false(GameSave.new().load_run().is_empty(), "每日挑战不能清掉进行中的主线断点")


func test_replay_returns_to_leader_and_preserves_daily_mode() -> void:
	var shell := await _attached_shell()
	shell._pending_leader_id = "park_ranger"
	shell._pending_stage_id = "stage_1"
	shell._enter_run()
	await get_tree().process_frame
	shell._on_replay_requested()
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "再来一局回带队人页")
	assert_false(shell._daily_mode, "主线再来一局不是每日模式")
	assert_eq(shell._pending_leader_id, "")
	assert_eq(shell._pending_stage_id, "")
	## 每日局：保持每日模式，同一日期 seed
	shell._on_open_daily_challenge()
	await get_tree().process_frame
	shell._on_leader_depart("bath_lifeguard")
	await get_tree().process_frame
	await get_tree().process_frame
	shell._on_replay_requested()
	await get_tree().process_frame
	assert_true(shell.is_on_leader(), "每日再来一局回带队人页")
	assert_true(shell._daily_mode, "每日模式保留")
	assert_eq(shell._pending_daily_date, "", "日期待选完带队人后再取")


func test_play_story_intro_creates_overlay_and_dismiss_clears() -> void:
	var shell := await _attached_shell()
	shell._play_story_intro("warm_pad_keeper")
	await get_tree().process_frame
	var overlay := shell.find_child("StoryOverlay", true, false) as StoryOverlay
	assert_not_null(overlay, "开场浮层已挂到外壳")
	assert_true(shell._story_overlay == overlay, "引用指向浮层")
	assert_eq(shell._pending_leader_id, "", "不影响待开局字段")
	shell._on_story_intro_finished()
	assert_null(shell._story_overlay, "完成回调只清引用")
	overlay.queue_free()
	await get_tree().process_frame
	## 再弹一次后直接收起（未读完离开）
	shell._play_story_intro("park_ranger")
	await get_tree().process_frame
	var overlay2 := shell.find_child("StoryOverlay", true, false)
	assert_not_null(overlay2)
	shell._dismiss_story()
	await get_tree().process_frame
	assert_null(shell.find_child("StoryOverlay", true, false), "收起浮层")
	assert_null(shell._story_overlay)
	## 未知带队人无开场数据 → 整块不弹
	shell._play_story_intro("no_such_leader")
	await get_tree().process_frame
	assert_null(shell._story_overlay, "缺数据不弹")


func test_thin_delegates_and_source_contract() -> void:
	var view_src := FileAccess.get_file_as_string(VIEW_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_ne(view_src, "", "读 app_shell.gd")
	assert_ne(helper_src, "", "读 app_shell_run_wiring.gd")
	var view_lines := view_src.split("\n").size()
	assert_lte(view_lines, 430, "app_shell.gd 行数 ≤ 430（实际 %d）" % view_lines)
	for line in [
		"AppShellRunWiring.on_continue_run(self)",
		"AppShellRunWiring.home_data(self)",
		"AppShellRunWiring.refresh_continue_entries(self)",
		"AppShellRunWiring.refresh_daily_entry(self)",
		"AppShellRunWiring.daily_button_text(date_key, best)",
		"AppShellRunWiring.current_daily_date(self)",
		"AppShellRunWiring.on_open_daily_challenge(self)",
		"AppShellRunWiring.start_daily_run(self)",
		"AppShellRunWiring.enter_run(self)",
		"AppShellRunWiring.on_exit_to_title(self)",
		"AppShellRunWiring.on_replay_requested(self)",
		"AppShellRunWiring.play_story_intro(self, leader_id)",
		"AppShellRunWiring.on_story_intro_finished(self)",
		"AppShellRunWiring.dismiss_story(self)",
		"AppShellRunWiring.leader_accent(leader_id)",
		"const RUN_DEMO_SCENE := AppShellRunWiring.RUN_DEMO_SCENE",
	]:
		assert_true(view_src.find(line) >= 0, "薄委托存在：%s" % line)
	for moved in [
		"RUN_DEMO_SCENE.instantiate()",
		"restore_run(",
		"daily_best(today)",
		"DailyChallenge.today_date_key()",
		"overlay.open(story)",
		"RunSnapshot.can_resume(snap)",
		"StageService.stage_ids()",
	]:
		assert_true(view_src.find(moved) < 0, "实现已迁出 app_shell.gd：%s" % moved)
	for fn in [
		"static func home_data(",
		"static func refresh_home_data(",
		"static func refresh_continue_entries(",
		"static func refresh_daily_entry(",
		"static func daily_button_text(",
		"static func current_daily_date(",
		"static func on_continue_run(",
		"static func on_open_daily_challenge(",
		"static func start_daily_run(",
		"static func play_story_intro(",
		"static func on_story_intro_finished(",
		"static func dismiss_story(",
		"static func leader_accent(",
		"static func enter_run(",
		"static func on_exit_to_title(",
		"static func on_replay_requested(",
	]:
		assert_true(helper_src.find(fn) >= 0, "helper 提供 %s" % fn)
	var helper_body := helper_src.replace("AppShellRunWiring", "")
	assert_true(helper_body.find("AppShell") < 0, "helper 不反向引用宿主类（避免 class_name 循环）")
	assert_true(helper_src.find("\nfunc ") < 0, "helper 全部为 static func")


func _valid_snapshot(round_index: int, hearts: int) -> Dictionary:
	return {
		"phase": RunLoop.Phase.SHOP,
		"gold": 3,
		"hearts": hearts,
		"wins": round_index - 1,
		"round_index": round_index,
		"shop": [],
		"bench": [],
		"field": [],
		"leader_id": "park_ranger",
	}
