class_name AppShellRunWiring
extends RefCounted

## 运行 / 会话接线块（从 view/app_shell.gd 原样迁出）：首页真实数据、继续上一局 / 今日挑战入口、
## 开场叙事浮层、进 run（新开 / 续玩 / 每日）、回标题 / 再来一局。
## 全 static：host 为 app_shell.gd 外壳实例，动态读写 host._run_demo / _run_host / _story_overlay /
## _pending_* / _daily_mode 与静态页字段，并调 host 既有方法（_clear_run / _apply_saved_settings_to_run /
## _refresh_continue_entries / _show_title / _show_leader / _show_stage_select / _after_leader_pick）；
## 不写 host: 宿类型也不反向引用 app_shell 的类名（避免 class_name 循环）。
## 行为 / 字段 / 信号接线逐字不变。

const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")


static func home_data(_host) -> Dictionary:
	## 首页数据条 / 顶部胶囊 / CTA 关卡小签的真实值（全部从存档 meta 与池子读，不写死示例数字）。
	var meta: Dictionary = GameSave.new().load_meta()
	## 首页关卡小签只数主线（非困难）已解锁关卡：通关 stage_1 会同时解锁 stage_2 与困难分支
	## stage_1_hard，直接用 unlocked_stages.size() 会把困难关算成一站（小签误跳「第 3 关」）。
	var normal_total := 0
	var normal_unlocked := 0
	for entry in StageService.all_stage_meta(meta):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var stage: Dictionary = entry
		if bool(stage.get("hard", false)):
			continue
		normal_total += 1
		if bool(stage.get("unlocked", false)):
			normal_unlocked += 1
	return {
		"level": 1 + int(meta.get("runs_cleared", 0)),
		"coins": int(meta.get("coins", 0)),
		"stage_no": clampi(normal_unlocked, 1, maxi(normal_total, 1)),
		"wins": int(meta.get("runs_cleared", 0)),
		"codex_done": CodexCollection.collected_count(meta),
		"codex_total": CodexCollection.total(),
		"deepest": int(meta.get("best_round", 0)),
		"daily_streak":
		DailyChallenge.streak_days(meta.get("daily_best", {}), DailyChallenge.today_date_key()),
		## 当前佩戴称号明文（摊位佩戴后回首页 TopBar 胶囊可见；未佩戴空串 → 不显示不占位）。
		"title": GameSave.new().stall_equipped_title(),
	}


static func refresh_home_data(host) -> void:
	if host._title_screen != null:
		host._title_screen.refresh_home(home_data(host))


static func refresh_continue_entries(host) -> void:
	## 标题页 / 带队人页的「继续上一局」：有可续玩存档才显示，带回合与血量摘要。
	var snap: Dictionary = GameSave.new().load_run()
	var available := RunSnapshot.can_resume(snap)
	var text := I18n.t("title.continue")
	if available:
		text = I18n.t(
			"title.continue_summary",
			{"round": int(snap.get("round_index", 1)), "hearts": int(snap.get("hearts", 0))}
		)
	var title_btn := host._title.find_child("BtnContinueRun", true, false) as Button
	if title_btn != null:
		title_btn.visible = available
		title_btn.text = text
	if host._leader != null:
		var leader_btn := host._leader.find_child("BtnLeaderContinue", true, false) as Button
		if leader_btn != null:
			leader_btn.visible = available
			leader_btn.text = text
	refresh_daily_entry(host)
	refresh_home_data(host)


static func refresh_daily_entry(host) -> void:
	## 标题「今日挑战」：显示今天日期与今日最佳（没有成绩只显示日期）。
	var btn := host._title.find_child("BtnDailyChallenge", true, false) as Button
	if btn == null:
		return
	var today := DailyChallenge.today_date_key()
	btn.text = daily_button_text(today, GameSave.new().daily_best(today))


static func daily_button_text(date_key: String, best: Dictionary) -> String:
	## 例：今日挑战 · 12-21 / 今日挑战 · 12-21 · 今日最佳 通关 / … 今日最佳 第3回合
	## 标题单一来源：DailyChallenge.title()（已含当前语言 content 覆写）。
	var title := DailyChallenge.title()
	var short_date := date_key
	var parts := date_key.split("-")
	if parts.size() == 3:
		short_date = "%s-%s" % [parts[1], parts[2]]
	if best.is_empty():
		return I18n.t("title.daily_with_date", {"title": title, "date": short_date})
	if bool(best.get("cleared", false)):
		return I18n.t("title.daily_best_cleared", {"title": title, "date": short_date})
	return I18n.t(
		"title.daily_best_round",
		{"title": title, "date": short_date, "round": int(best.get("rounds", 0))}
	)


static func current_daily_date(host) -> String:
	## 当前这趟是否是每日挑战（run_demo._daily_date 非空）；主线为空串。
	if host._run_demo != null and is_instance_valid(host._run_demo):
		return str(host._run_demo.get("_daily_date"))
	return ""


static func on_continue_run(host) -> void:
	## 继续上一局：读断点快照，恢复不动规则；存档坏了就清掉并收起入口。
	var snap: Dictionary = GameSave.new().load_run()
	if not RunSnapshot.can_resume(snap):
		GameSave.new().clear_run()
		refresh_continue_entries(host)
		return
	host._pending_leader_id = ""
	host._pending_stage_id = ""
	host._pending_daily_date = ""
	host._pending_resume_snapshot = snap
	var snap_stage := str(snap.get("stage_id", ""))
	if snap_stage != "" and StageService.has_stage(snap_stage):
		StageService.select(snap_stage)
	enter_run(host)
	host._pending_resume_snapshot = {}


static func on_open_daily_challenge(host) -> void:
	## 标题「今日挑战」：先选带队人，再直接用当日 seed 开局（固定关卡来自 data/daily/daily.json）。
	host._daily_mode = true
	host._show_leader()


static func apply_route_action(host, args: Dictionary) -> void:
	## 路由参数携带的首页动作（我的页每日挑战卡 → main `action=daily`）：进带队人每日挑战流程；
	## 选关路由页「出发」→ main `action=depart` + `stage_id`：进带队人页，选完直接按该关开局；
	## 缺省 / 未知 action 安全 no-op。
	var action := str(args.get("action", ""))
	if action == "daily":
		on_open_daily_challenge(host)
		return
	if action == "depart":
		begin_stage_depart(host, str(args.get("stage_id", "")))


static func begin_stage_depart(host, stage_id: String) -> void:
	## 选关路由页「出发」带来的关：校验已解锁后记下 pending 并进带队人页（选完带队人直接开局）。
	## 关卡不存在 / 未解锁 / 空串安全 no-op（停在当前页）。
	var meta: Dictionary = GameSave.new().load_meta()
	if (
		stage_id == ""
		or not StageService.has_stage(stage_id)
		or not StageService.is_unlocked(stage_id, meta)
	):
		return
	host._pending_stage_id = stage_id
	host._pending_leader_id = ""
	host._pending_daily_date = ""
	host._pending_resume_snapshot = {}
	host._daily_mode = false
	StageService.select(stage_id)
	host._show_leader()


static func start_daily_run(host) -> void:
	host._daily_mode = false
	var stage_id := DailyChallenge.stage_id()
	if not StageService.has_stage(stage_id):
		stage_id = StageService.default_stage_id()
	host._pending_daily_date = DailyChallenge.today_date_key()
	host._pending_stage_id = stage_id
	StageService.select(stage_id)
	host._after_leader_pick()


static func play_story_intro(host, leader_id: String) -> void:
	## 开场 2 句来自 data/story/intro.json（StoryCopy 只读）；缺数据整块不弹。
	var lines := StoryCopy.intro_lines(leader_id)
	if lines.is_empty():
		return
	var leaders := LeaderCatalog.new()
	leaders.load_all()
	var def: Dictionary = leaders.get_leader(leader_id)
	var story := {
		"speaker": I18n.content_text("leaders", leader_id, "name", str(def.get("name", leader_id))),
		"lines": lines,
		"art_unit_id": str(def.get("starter_unit_id", "")),
		"accent": leader_accent(leader_id),
		"cta": I18n.t("leader.go"),
	}
	dismiss_story(host)
	var overlay := StoryOverlay.new()
	overlay.name = "StoryOverlay"
	host._story_overlay = overlay
	host.add_child(overlay)
	overlay.finished.connect(host._on_story_intro_finished)
	overlay.open(story)


static func on_story_intro_finished(host) -> void:
	## 浮层完成/跳过后自行 queue_free；这里只清引用。
	host._story_overlay = null


static func dismiss_story(host) -> void:
	## 离开当前流程（回标题 / 再来一局 / 清 run）时收起未读完的开场浮层。
	if host._story_overlay != null and is_instance_valid(host._story_overlay):
		host._story_overlay.queue_free()
	host._story_overlay = null


static func leader_accent(leader_id: String) -> Color:
	## 三位带队人的天光色（全部取自 UiArt 24 色板）。
	match leader_id:
		"warm_pad_keeper":
			return UiArt.COL_YELLOW
		"park_ranger":
			return UiArt.COL_LEAF
		"bath_lifeguard":
			return UiArt.COL_TEAL_LT
	return UiArt.COL_ACCENT_LT


static func enter_run(host) -> void:
	var resuming: bool = not host._pending_resume_snapshot.is_empty()
	## 进对局前先记住关卡（续玩读快照、主线读选关、每日读当日关卡），进 run 后按关卡切曲。
	var stage_for_music: String = str(host._pending_stage_id)
	if resuming:
		stage_for_music = str(host._pending_resume_snapshot.get("stage_id", ""))
	var demo = host._run_demo
	if demo != null and is_instance_valid(demo):
		## 已预建好（标题页空闲时搭完 UI 树）：新开补带队人 / 续玩恢复快照 → 重画相位 → 显形。
		if not _enter_prebuilt_run(host, demo, resuming):
			return
	else:
		_enter_fresh_run(host, resuming)
	host._pending_resume_snapshot = {}
	host._pending_daily_date = ""
	host._apply_saved_settings_to_run()
	host._title.visible = false
	host._settings.visible = false
	host._leader.visible = false
	host._stage_select.visible = false
	host._run_host.visible = true
	apply_stage_track(host, stage_for_music)


static func apply_stage_track(host, stage_id: String) -> void:
	## 对局按关卡切曲（stage_2 水洼拨弦 / 困难关林间摇椅 / 其余午后草垫）；关卡未知时读 run 当前关。
	var id: String = stage_id
	var run_demo = host._run_demo
	if id == "" and run_demo != null and is_instance_valid(run_demo):
		id = str(run_demo._run._stage_id)
	var bgm := Bgm.shared()
	if bgm != null:
		bgm.set_stage_track(id)


static func _enter_prebuilt_run(host, demo, resuming: bool) -> bool:
	if resuming:
		if not demo.restore_run(host._pending_resume_snapshot):
			GameSave.new().clear_run()
			host._pending_resume_snapshot = {}
			refresh_continue_entries(host)
			return false
	elif host._pending_daily_date != "":
		demo.start_daily(host._pending_daily_date, host._pending_leader_id, host._pending_stage_id)
	else:
		if host._pending_stage_id != "" and demo._run._stage_id != host._pending_stage_id:
			## 预建的 run_demo 默认跑 stage_1：选了别的关就换表并重开一趟（同关不重开，省一次首屏）。
			demo._run.load_stage_tables(host._pending_stage_id)
			demo._run.start_run(1)
			demo._run_end_recorded = false
			demo._run_new_stage_unlocks = []
		if host._pending_leader_id != "":
			demo._run.apply_leader(host._pending_leader_id)
		if demo.has_method("_refresh_phase"):
			demo._refresh_phase()
	return true


static func _enter_fresh_run(host, resuming: bool) -> void:
	host._clear_run()
	host._run_demo = RUN_DEMO_SCENE.instantiate()
	host._run_demo.name = "RunDemo"
	if resuming:
		host._run_demo.pending_resume_snapshot = host._pending_resume_snapshot.duplicate(true)
	else:
		host._run_demo.pending_daily_date = host._pending_daily_date
		if host._pending_leader_id != "":
			host._run_demo.pending_leader_id = host._pending_leader_id
	if host._run_demo.has_signal("exit_to_title"):
		host._run_demo.exit_to_title.connect(host._on_exit_to_title)
	if host._run_demo.has_signal("replay_requested"):
		host._run_demo.replay_requested.connect(host._on_replay_requested)
	host._run_host.add_child(host._run_demo)


static func on_exit_to_title(host) -> void:
	## 回主页（含局内顶部菜单确认）结束本趟：清掉进行中的断点存档
	## （每日挑战不写主线 run 槽，也不能清掉进行中的主线断点）。
	if current_daily_date(host) == "":
		GameSave.new().clear_run()
	host._pending_resume_snapshot = {}
	host._clear_run()
	host._pending_leader_id = ""
	host._pending_stage_id = ""
	host._show_title()


static func on_replay_requested(host) -> void:
	## 整趟结束「再来一局」：回到带队人选择页；每日挑战保持每日模式（同一日期 seed）。
	var was_daily: bool = current_daily_date(host) != ""
	if not was_daily:
		GameSave.new().clear_run()
	host._pending_resume_snapshot = {}
	host._clear_run()
	host._pending_leader_id = ""
	host._pending_stage_id = ""
	host._pending_daily_date = ""
	host._daily_mode = was_daily
	host._show_leader()
