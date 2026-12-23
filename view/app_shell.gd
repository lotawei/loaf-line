extends BaseScene

## 官方启动外壳：标题 → 选带队人 → 一趟 run_demo → 可回标题。
## 设置接 Sfx（音效）与常驻单例 Bgm（背景音乐）；不另做选关地图。
## 继承 BaseScene：满铺锚点 / 扁平过滤 / UI 主题 / 路由参数由基类 _ready 统一处理。

const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")

## 空闲预热是否已跑完（探针 / 调试用；headless 直接为 true）。
var prewarm_done: bool = false
var _title: Control
var _title_screen: TitleScreen
var _settings: Control
var _settings_screen: SettingsScreen
var _leader: Control
var _leader_screen: LeaderScreen
var _stage_select: Control
var _stage_select_screen: StageSelectScreen
var _run_host: Control
var _run_demo: Node
var _pending_leader_id: String = ""
var _pending_stage_id: String = ""
var _pending_resume_snapshot: Dictionary = {}
## 每日挑战流程：选完带队人直接按日期 seed 开局（不走选关页、不记主线开局计数）。
var _daily_mode: bool = false
var _pending_daily_date: String = ""
## 开场叙事浮层（只在「标题→选带队人→开新局」时弹；断点续玩 / 直接进 run_demo 不经过）。
var _story_overlay: StoryOverlay
var _locale_event_handle: int = 0


func _ready() -> void:
	super._ready()
	_load_saved_settings()
	_locale_event_handle = GameEvents.subscribe(
		LocalePrefs.EVENT_LOCALE_CHANGED, _on_locale_changed, "app_shell"
	)
	_run_host = Control.new()
	_run_host.name = "RunHost"
	_run_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_run_host.visible = false
	add_child(_run_host)
	_build_static_pages()
	_show_title()
	## 命令行 `-- --route=<id>`：显式要求进调试页时不预热主流程重资产，直接切路由。
	var cli_route := GameRouter.cli_route()
	if cli_route != "" and cli_route != GameRouter.ROUTE_MAIN:
		_handle_cli_route(cli_route)
		return
	_prewarm_run_assets()


func _on_route_exit() -> void:
	## 离开场景树（切路由 / 被释放）退订语言事件。
	if _locale_event_handle > 0:
		GameEvents.unsubscribe(_locale_event_handle)
		_locale_event_handle = 0


func _build_static_pages() -> void:
	## 搭标题 / 设置 / 带队人 / 选关四个静态页（全部在 build 时按当前 locale 取文案）。
	_title_screen = TitleScreen.new()
	(
		_title_screen
		. build(
			self,
			{
				"on_start": _on_start_adventure,
				"on_settings": _on_open_settings,
				"on_continue": _on_continue_run,
				"on_collection": _on_open_collection,
				"on_profile": _on_open_profile,
				"on_stall": _on_open_stall,
				"on_daily": _on_open_daily_challenge,
				"on_home": Callable(),
			},
			_home_data()
		)
	)
	_title = get_node("TitleScreen") as Control

	_settings_screen = SettingsScreen.new()
	_settings_screen.build(
		self, {"on_back": _on_settings_back, "on_haptics_changed": _on_haptics_changed}
	)
	_settings = get_node("SettingsScreen") as Control

	_leader_screen = LeaderScreen.new()
	(
		_leader_screen
		. build(
			self,
			{
				"on_back": _on_leader_back,
				"on_depart": _on_leader_depart,
				"on_continue": _on_continue_run,
			}
		)
	)
	_leader = get_node("LeaderScreen") as Control

	_stage_select_screen = StageSelectScreen.new()
	_stage_select = _stage_select_screen.build(
		self, {"on_back": _on_stage_back, "on_depart": _on_stage_depart}
	)


func _on_locale_changed(_payload: Dictionary) -> void:
	## LocalePrefs 切语言后按新 locale 重建静态页（标题 / 设置 / 带队人 / 选关）。
	_rebuild_static_pages()


func _rebuild_static_pages() -> void:
	## 只重建静态页并保持当前可见页；局内 run_demo（_run_host）不重建，
	## 避免丢当前局/战斗中状态——局内文案按开局时语言显示，回标题后即新语言。
	var show_title := is_on_title()
	var show_settings := is_on_settings()
	var show_leader := is_on_leader()
	var show_stage := is_on_stage_select()
	_dismiss_story()
	for node in [_title, _settings, _leader, _stage_select]:
		_detach_control(node as Control)
	_title = null
	_title_screen = null
	_settings = null
	_leader = null
	_stage_select = null
	_settings_screen = null
	_leader_screen = null
	_stage_select_screen = null
	_build_static_pages()
	_title.visible = show_title
	_settings.visible = show_settings
	_leader.visible = show_leader
	_stage_select.visible = show_stage
	if show_settings:
		_settings_screen.refresh()
	elif show_stage:
		_stage_select_screen.refresh(GameSave.new().load_meta())
	_refresh_continue_entries()


static func _detach_control(node: Control) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.queue_free()


func _handle_cli_route(route: String) -> void:
	## 未知路由（写错）只提示并保持主流程，不让游戏卡在空白外壳。
	if not GameRouter.has_route(route):
		push_warning("app_shell: 未知路由 --route=%s，保持主流程" % route)
		_prewarm_run_assets()
		return
	prewarm_done = true
	call_deferred("_apply_cli_route", route)


func _apply_cli_route(route: String) -> void:
	GameRouter.to_scene(route)


func _load_saved_settings() -> void:
	## 启动时把存档里的设置应用到全局音效 / 背景音乐 / 语言
	## （触觉壳在 run_demo 启动时读取同一份设置；语言坏值/缺表由 LocalePrefs 回退默认）。
	var settings: Dictionary = GameSave.new().load_settings()
	Sfx.muted = bool(settings.get("sfx_muted", false))
	LocalePrefs.apply_saved()
	var bgm := Bgm.shared()
	if bgm != null:
		bgm.reload_settings()


func _apply_saved_settings_to_run() -> void:
	if _run_demo == null or not is_instance_valid(_run_demo):
		return
	var settings: Dictionary = GameSave.new().load_settings()
	Sfx.muted = bool(settings.get("sfx_muted", false))
	if _run_demo._shell != null:
		_run_demo._shell.haptic_enabled = bool(settings.get("haptics", true))


func _on_haptics_changed(enabled: bool) -> void:
	if _run_demo != null and is_instance_valid(_run_demo) and _run_demo._shell != null:
		_run_demo._shell.haptic_enabled = enabled


func _prewarm_run_assets() -> void:
	## 标题 / 带队人页空闲时，把首次进 run_demo 才会现场算的重资产逐帧预热（每帧一件）。
	## 不预热的话这些全压在点「出发」那一帧：实测同步 0.24s + 首帧 1.6s
	## （草墩 10 张 1.2s、草窝 8 张 0.36s，另有按钮图标的 SDF 光栅化 ~0.1s；探针 scripts/probe_start_hitch.gd）。
	## 顺序按「首屏先用到 → 后面相位才用到」排；进了 run 就停手（剩下的照旧按需现算，不影响正确性）；
	## headless 无绘制，单测不预热。
	if not _prewarm_alive():
		return
	if DisplayServer.get_name() == "headless":
		prewarm_done = true
		return
	await get_tree().process_frame
	if not _prewarm_alive():
		return
	var steps: Array[Callable] = []
	steps.append(Sfx.prewarm)
	steps.append(ArenaBoard.arena_texture)
	steps.append(ArenaBoard.feather_material)
	for unit_id in RunLoop.lean_unit_ids():
		steps.append(UnitSprites.load_idle_texture.bind(str(unit_id)))
	## 首屏（商店）真正要用的先排：紧凑舞台 10 张草墩 → 空窝 / 有棋子的草窝。
	var compact_stage := ArenaLayout.stage_rect(true).size
	var normal_stage := ArenaLayout.stage_rect(false).size
	for side in ArenaPadsDraw.SIDES:
		for slot in ArenaLayout.pad_slots(str(side)):
			steps.append(ArenaPadsDraw.prewarm.bind(str(side), int(slot), compact_stage))
	for slot in RunEconomy.bench_slot_count():
		steps.append(BenchNestArt.prewarm.bind("empty", int(slot)))
		steps.append(BenchNestArt.prewarm.bind("occupied", int(slot)))
	## 按钮图标（首用现场 SDF 光栅化，单张可达几十 ms）+ 上阵 / 战斗要用的标准舞台草墩。
	for icon_name in UiIcons.names():
		steps.append(UiIcons.texture.bind(str(icon_name)))
	steps.append(UiIcons.texture.bind("coin", UiArt.COL_ACCENT))
	steps.append(UiIcons.texture.bind("interest", UiArt.COL_ACCENT))
	for side in ArenaPadsDraw.SIDES:
		for slot in ArenaLayout.pad_slots(str(side)):
			steps.append(ArenaPadsDraw.prewarm.bind(str(side), int(slot), normal_stage))
	for slot in RunEconomy.bench_slot_count():
		steps.append(BenchNestArt.prewarm.bind("selected", int(slot)))
	if not await _prewarm_run_steps(steps):
		return
	if not is_in_run():
		_prepare_run_node()
	prewarm_done = true


func _prewarm_run_steps(steps: Array[Callable]) -> bool:
	## 逐帧预热一步；外壳中途离开场景树/被释放（如标题页点「图鉴」切路由）立即停手返回 false，
	## 不再对空 tree 调 await（曾报 app_shell.gd:229 Parameter "data.tree" is null）。
	for step in steps:
		if not _prewarm_alive():
			return false
		if is_in_run():
			prewarm_done = true
			return false
		step.call()
		if not _prewarm_alive():
			return false
		await get_tree().process_frame
	return _prewarm_alive()


func _prewarm_alive() -> bool:
	## 预热协程每一帧都要确认：外壳还在场景树里且有 tree 可 await。拆成纯函数便于单测。
	return is_inside_tree() and get_tree() != null


func _prepare_run_node() -> void:
	## 预建 run_demo 并挂进隐藏的 RunHost：add_child 时 _ready 一次跑完（搭整棵 UI 树 + start_run(1) +
	## 首次相位），留在标题页空闲时付掉。此时还没带队人，点「出发」时再 apply_leader + 重画相位。
	if _run_demo != null and is_instance_valid(_run_demo):
		return
	_run_demo = RUN_DEMO_SCENE.instantiate()
	_run_demo.name = "RunDemo"
	if _run_demo.has_signal("exit_to_title"):
		_run_demo.exit_to_title.connect(_on_exit_to_title)
	if _run_demo.has_signal("replay_requested"):
		_run_demo.replay_requested.connect(_on_replay_requested)
	_run_host.add_child(_run_demo)


func is_on_title() -> bool:
	return (
		_title != null
		and _title.visible
		and not is_in_run()
		and not is_on_leader()
		and not is_on_stage_select()
	)


func is_on_stage_select() -> bool:
	return _stage_select != null and _stage_select.visible


func is_on_settings() -> bool:
	return _settings != null and _settings.visible


func is_on_leader() -> bool:
	return _leader != null and _leader.visible


func is_in_run() -> bool:
	return _run_demo != null and is_instance_valid(_run_demo) and _run_host.visible


func _on_start_adventure() -> void:
	## 开局前选带队人（插在这里与 _after_leader_pick 之间）。
	_show_leader()


func _after_leader_pick() -> void:
	## 带队人选角插在 _on_start_adventure → 这里之间。
	_enter_run()


func _on_leader_back() -> void:
	_show_title()


func _on_leader_depart(leader_id: String) -> void:
	## 选完带队人 → 选关页（标题 → 带队人 → 选关 → run）；真正开局在 _on_stage_depart。
	_pending_leader_id = leader_id
	_pending_resume_snapshot = {}
	if _daily_mode:
		_start_daily_run()
		return
	_show_stage_select()


func _on_open_daily_challenge() -> void:
	## 标题「今日挑战」：先选带队人，再直接用当日 seed 开局（固定关卡来自 data/daily/daily.json）。
	_daily_mode = true
	_show_leader()


func _start_daily_run() -> void:
	_daily_mode = false
	var stage_id := DailyChallenge.stage_id()
	if not StageService.has_stage(stage_id):
		stage_id = StageService.default_stage_id()
	_pending_daily_date = DailyChallenge.today_date_key()
	_pending_stage_id = stage_id
	StageService.select(stage_id)
	_after_leader_pick()


func _on_stage_back() -> void:
	## 选关页返回带队人页：不保留上次选择（与带队人页返回标题同规则）。
	_pending_leader_id = ""
	_show_leader()


func _on_stage_depart(stage_id: String) -> void:
	var meta: Dictionary = GameSave.new().load_meta()
	if not StageService.has_stage(stage_id) or not StageService.is_unlocked(stage_id, meta):
		return
	_pending_stage_id = stage_id
	_pending_daily_date = ""
	StageService.select(stage_id)
	GameSave.new().record_run_started()
	_after_leader_pick()
	## 新开一局才弹开场（覆盖在刚进入的商店上，关掉后才是可操作的商店）。
	_play_story_intro(_pending_leader_id)


func _play_story_intro(leader_id: String) -> void:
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
		"accent": _leader_accent(leader_id),
		"cta": I18n.t("leader.go"),
	}
	_dismiss_story()
	var overlay := StoryOverlay.new()
	overlay.name = "StoryOverlay"
	_story_overlay = overlay
	add_child(overlay)
	overlay.finished.connect(_on_story_intro_finished)
	overlay.open(story)


func _on_story_intro_finished() -> void:
	## 浮层完成/跳过后自行 queue_free；这里只清引用。
	_story_overlay = null


func _dismiss_story() -> void:
	## 离开当前流程（回标题 / 再来一局 / 清 run）时收起未读完的开场浮层。
	if _story_overlay != null and is_instance_valid(_story_overlay):
		_story_overlay.queue_free()
	_story_overlay = null


static func _leader_accent(leader_id: String) -> Color:
	## 三位带队人的天光色（全部取自 UiArt 24 色板）。
	match leader_id:
		"warm_pad_keeper":
			return UiArt.COL_YELLOW
		"park_ranger":
			return UiArt.COL_LEAF
		"bath_lifeguard":
			return UiArt.COL_TEAL_LT
	return UiArt.COL_ACCENT_LT


func _on_continue_run() -> void:
	## 继续上一局：读断点快照，恢复不动规则；存档坏了就清掉并收起入口。
	var snap: Dictionary = GameSave.new().load_run()
	if not RunSnapshot.can_resume(snap):
		GameSave.new().clear_run()
		_refresh_continue_entries()
		return
	_pending_leader_id = ""
	_pending_stage_id = ""
	_pending_daily_date = ""
	_pending_resume_snapshot = snap
	var snap_stage := str(snap.get("stage_id", ""))
	if snap_stage != "" and StageService.has_stage(snap_stage):
		StageService.select(snap_stage)
	_enter_run()
	_pending_resume_snapshot = {}


func _home_data() -> Dictionary:
	## 首页数据条 / 顶部胶囊 / CTA 关卡小签的真实值（全部从存档 meta 与池子读，不写死示例数字）。
	var meta: Dictionary = GameSave.new().load_meta()
	var pool_size: int = RunLoop.lean_unit_ids().size()
	var unlocked: Array = meta.get("unlocked_stages", [])
	var stage_total: int = StageService.stage_ids().size()
	return {
		"level": 1 + int(meta.get("runs_cleared", 0)),
		"coins": int(meta.get("coins", 0)),
		"stage_no": clampi(1 + unlocked.size(), 1, maxi(stage_total, 1)),
		"wins": int(meta.get("runs_cleared", 0)),
		"codex_done": pool_size,
		"codex_total": pool_size,
		"deepest": int(meta.get("best_round", 0)),
		"daily_streak":
		DailyChallenge.streak_days(meta.get("daily_best", {}), DailyChallenge.today_date_key()),
	}


func _refresh_home_data() -> void:
	if _title_screen != null:
		_title_screen.refresh_home(_home_data())


func _refresh_continue_entries() -> void:
	## 标题页 / 带队人页的「继续上一局」：有可续玩存档才显示，带回合与血量摘要。
	var snap: Dictionary = GameSave.new().load_run()
	var available := RunSnapshot.can_resume(snap)
	var text := I18n.t("title.continue")
	if available:
		text = I18n.t(
			"title.continue_summary",
			{"round": int(snap.get("round_index", 1)), "hearts": int(snap.get("hearts", 0))}
		)
	var title_btn := _title.find_child("BtnContinueRun", true, false) as Button
	if title_btn != null:
		title_btn.visible = available
		title_btn.text = text
	if _leader != null:
		var leader_btn := _leader.find_child("BtnLeaderContinue", true, false) as Button
		if leader_btn != null:
			leader_btn.visible = available
			leader_btn.text = text
	_refresh_daily_entry()
	_refresh_home_data()


func _refresh_daily_entry() -> void:
	## 标题「今日挑战」：显示今天日期与今日最佳（没有成绩只显示日期）。
	var btn := _title.find_child("BtnDailyChallenge", true, false) as Button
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


func _current_daily_date() -> String:
	## 当前这趟是否是每日挑战（run_demo._daily_date 非空）；主线为空串。
	if _run_demo != null and is_instance_valid(_run_demo):
		return str(_run_demo.get("_daily_date"))
	return ""


func _enter_run() -> void:
	var resuming := not _pending_resume_snapshot.is_empty()
	if _run_demo != null and is_instance_valid(_run_demo):
		## 已预建好（标题页空闲时搭完 UI 树）：新开补带队人 / 续玩恢复快照 → 重画相位 → 显形。
		if resuming:
			if not _run_demo.restore_run(_pending_resume_snapshot):
				GameSave.new().clear_run()
				_pending_resume_snapshot = {}
				_refresh_continue_entries()
				return
		elif _pending_daily_date != "":
			_run_demo.start_daily(_pending_daily_date, _pending_leader_id, _pending_stage_id)
		else:
			if _pending_stage_id != "" and _run_demo._run._stage_id != _pending_stage_id:
				## 预建的 run_demo 默认跑 stage_1：选了别的关就换表并重开一趟（同关不重开，省一次首屏）。
				_run_demo._run.load_stage_tables(_pending_stage_id)
				_run_demo._run.start_run(1)
				_run_demo._run_end_recorded = false
			if _pending_leader_id != "":
				_run_demo._run.apply_leader(_pending_leader_id)
			if _run_demo.has_method("_refresh_phase"):
				_run_demo._refresh_phase()
	else:
		_clear_run()
		_run_demo = RUN_DEMO_SCENE.instantiate()
		_run_demo.name = "RunDemo"
		if resuming:
			_run_demo.pending_resume_snapshot = _pending_resume_snapshot.duplicate(true)
		else:
			_run_demo.pending_daily_date = _pending_daily_date
			if _pending_leader_id != "":
				_run_demo.pending_leader_id = _pending_leader_id
		if _run_demo.has_signal("exit_to_title"):
			_run_demo.exit_to_title.connect(_on_exit_to_title)
		if _run_demo.has_signal("replay_requested"):
			_run_demo.replay_requested.connect(_on_replay_requested)
		_run_host.add_child(_run_demo)
	_pending_resume_snapshot = {}
	_pending_daily_date = ""
	_apply_saved_settings_to_run()
	_title.visible = false
	_settings.visible = false
	_leader.visible = false
	_stage_select.visible = false
	_run_host.visible = true


func _on_open_settings() -> void:
	_title.visible = false
	_settings.visible = true
	_leader.visible = false
	_stage_select.visible = false
	_run_host.visible = false
	## 局内环形菜单 / M 键可能改过开关；打开设置页先回读并回填当前值。
	var bgm := Bgm.shared()
	if bgm != null:
		bgm.reload_settings()
	_settings_screen.refresh()


func _on_settings_back() -> void:
	_show_title()


func _on_open_collection() -> void:
	## 标题页「图鉴」入口：走路由进 collection 页（返回回 main 外壳）。
	GameRouter.to_scene(GameRouter.ROUTE_COLLECTION)


func _on_open_profile() -> void:
	## 标题页「我的」入口：走路由进 profile 数据总览页（返回回 main 外壳）。
	GameRouter.to_scene(GameRouter.ROUTE_PROFILE)


func _on_open_stall() -> void:
	## 标题页/底栏「摊位」入口：走路由进 stall 杂货摊页（返回回 main 外壳）。
	GameRouter.to_scene(GameRouter.ROUTE_STALL)


func _on_exit_to_title() -> void:
	## 回主页（含局内顶部菜单确认）结束本趟：清掉进行中的断点存档
	## （每日挑战不写主线 run 槽，也不能清掉进行中的主线断点）。
	if _current_daily_date() == "":
		GameSave.new().clear_run()
	_pending_resume_snapshot = {}
	_clear_run()
	_pending_leader_id = ""
	_pending_stage_id = ""
	_show_title()


func _on_replay_requested() -> void:
	## 整趟结束「再来一局」：回到带队人选择页；每日挑战保持每日模式（同一日期 seed）。
	var was_daily := _current_daily_date() != ""
	if not was_daily:
		GameSave.new().clear_run()
	_pending_resume_snapshot = {}
	_clear_run()
	_pending_leader_id = ""
	_pending_stage_id = ""
	_pending_daily_date = ""
	_daily_mode = was_daily
	_show_leader()


func _show_title() -> void:
	_dismiss_story()
	_daily_mode = false
	_pending_daily_date = ""
	_title.visible = true
	_settings.visible = false
	_leader.visible = false
	_stage_select.visible = false
	_run_host.visible = false
	_refresh_continue_entries()


func _show_leader() -> void:
	_dismiss_story()
	_leader_screen.clear_selection()
	_title.visible = false
	_settings.visible = false
	_leader.visible = true
	_stage_select.visible = false
	_run_host.visible = false
	_refresh_continue_entries()


func _show_stage_select() -> void:
	_dismiss_story()
	_daily_mode = false
	_stage_select_screen.refresh(GameSave.new().load_meta())
	_title.visible = false
	_settings.visible = false
	_leader.visible = false
	_stage_select.visible = true
	_run_host.visible = false


func _clear_run() -> void:
	_dismiss_story()
	if _run_demo != null and is_instance_valid(_run_demo):
		_run_demo.queue_free()
	_run_demo = null
	for child in _run_host.get_children():
		child.queue_free()
