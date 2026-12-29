extends BaseScene

## 官方启动外壳：标题 → 选带队人 → 一趟 run_demo → 可回标题。
## 设置接 Sfx（音效）与常驻单例 Bgm（背景音乐）；不另做选关地图。
## 继承 BaseScene：满铺锚点 / 扁平过滤 / UI 主题 / 路由参数由基类 _ready 统一处理。

const RUN_DEMO_SCENE := AppShellRunWiring.RUN_DEMO_SCENE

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
	## 我的页每日挑战卡 → main `action=daily`（BaseScene 已消费 route_args）；无 action 安全 no-op。
	AppShellRunWiring.apply_route_action(self, route_args)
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
	## 实现已迁 view/app_shell_pages.gd（AppShellPages.build_static_pages）。
	AppShellPages.build_static_pages(self)


func _on_locale_changed(payload: Dictionary) -> void:
	## 实现已迁 view/app_shell_pages.gd：切 locale 后重建静态页并保持当前可见页。
	AppShellPages.on_locale_changed(self, payload)


func _rebuild_static_pages() -> void:
	## 实现已迁 view/app_shell_pages.gd：只重建静态页，局内 run_demo 不重建。
	AppShellPages.rebuild_static_pages(self)


static func _detach_control(node: Control) -> void:
	AppShellPages.detach_control(node)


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
	UiMotion.enabled = bool(settings.get("motion", true))
	LocalePrefs.apply_saved()
	var bgm := Bgm.shared()
	if bgm != null:
		bgm.reload_settings()


func _apply_saved_settings_to_run() -> void:
	if _run_demo == null or not is_instance_valid(_run_demo):
		return
	var settings: Dictionary = GameSave.new().load_settings()
	Sfx.muted = bool(settings.get("sfx_muted", false))
	UiMotion.enabled = bool(settings.get("motion", true))
	if _run_demo._shell != null:
		_run_demo._shell.haptic_enabled = bool(settings.get("haptics", true))


func _on_haptics_changed(enabled: bool) -> void:
	if _run_demo != null and is_instance_valid(_run_demo) and _run_demo._shell != null:
		_run_demo._shell.haptic_enabled = enabled


func _prewarm_run_assets() -> void:
	## 预热带实现已迁 view/app_shell_prewarm.gd（AppShellPrewarm）；headless/离树/进 run 即停手不变。
	await AppShellPrewarm.prewarm_run_assets(self)


func _prewarm_run_steps(steps: Array[Callable]) -> bool:
	return await AppShellPrewarm.prewarm_run_steps(self, steps)


func _prewarm_alive() -> bool:
	return AppShellPrewarm.prewarm_alive(self)


func _prepare_run_node() -> void:
	## 预建隐藏 run_demo（只建一次，信号接线不变）：实现迁 view/app_shell_prewarm.gd。
	AppShellPrewarm.prepare_run_node(self)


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
	## 返回标题丢掉选关路由页带来的 pending 关（下趟重新选关）。
	_pending_stage_id = ""
	_show_title()


func _on_leader_depart(leader_id: String) -> void:
	## 选完带队人 → 选关页（标题 → 带队人 → 选关 → run）；真正开局在 _on_stage_depart。
	## 选关路由页「出发」带来的关（_pending_stage_id 非空）：跳过二次选关，直接按该关开局。
	_pending_leader_id = leader_id
	_pending_resume_snapshot = {}
	if _daily_mode:
		_start_daily_run()
		return
	if _pending_stage_id != "":
		_on_stage_depart(_pending_stage_id)
		return
	_show_stage_select()


func _on_open_daily_challenge() -> void:
	## 实现已迁 view/app_shell_run_wiring.gd：标题「今日挑战」先选带队人再按日期 seed 开局。
	AppShellRunWiring.on_open_daily_challenge(self)


func _start_daily_run() -> void:
	AppShellRunWiring.start_daily_run(self)


func _on_stage_back() -> void:
	## 选关页返回带队人页：不保留上次选择（与带队人页返回标题同规则）。
	_pending_leader_id = ""
	_pending_stage_id = ""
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
	## 实现已迁 view/app_shell_run_wiring.gd：开场 2 句叙事浮层（缺数据不弹）。
	AppShellRunWiring.play_story_intro(self, leader_id)


func _on_story_intro_finished() -> void:
	## 实现已迁 view/app_shell_run_wiring.gd：清浮层引用。
	AppShellRunWiring.on_story_intro_finished(self)


func _dismiss_story() -> void:
	## 实现已迁 view/app_shell_run_wiring.gd：收起未读完的开场浮层。
	AppShellRunWiring.dismiss_story(self)


static func _leader_accent(leader_id: String) -> Color:
	return AppShellRunWiring.leader_accent(leader_id)


func _on_continue_run() -> void:
	## 实现已迁 view/app_shell_run_wiring.gd：继续上一局（读断点快照）。
	AppShellRunWiring.on_continue_run(self)


func _home_data() -> Dictionary:
	## 实现已迁 view/app_shell_run_wiring.gd：首页真实数据（meta / 池子）。
	return AppShellRunWiring.home_data(self)


func _refresh_home_data() -> void:
	AppShellRunWiring.refresh_home_data(self)


func _refresh_continue_entries() -> void:
	AppShellRunWiring.refresh_continue_entries(self)


func _refresh_daily_entry() -> void:
	AppShellRunWiring.refresh_daily_entry(self)


static func daily_button_text(date_key: String, best: Dictionary) -> String:
	return AppShellRunWiring.daily_button_text(date_key, best)


func _current_daily_date() -> String:
	return AppShellRunWiring.current_daily_date(self)


func _enter_run() -> void:
	## 实现已迁 view/app_shell_run_wiring.gd：进 run（新开 / 续玩 / 每日）。
	AppShellRunWiring.enter_run(self)


func _on_exit_to_title() -> void:
	## 实现已迁 view/app_shell_run_wiring.gd：回标题并清断点。
	AppShellRunWiring.on_exit_to_title(self)


func _on_replay_requested() -> void:
	## 实现已迁 view/app_shell_run_wiring.gd：再来一局回带队人页。
	AppShellRunWiring.on_replay_requested(self)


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
	## 标题页/底栏「图鉴」入口：同级 tab 路由（不压历史栈）。
	GameRouter.switch_tab(GameRouter.ROUTE_COLLECTION)


func _on_open_profile() -> void:
	## 标题页/底栏「我的」入口：同级 tab 路由（不压历史栈）。
	GameRouter.switch_tab(GameRouter.ROUTE_PROFILE)


func _on_open_stall() -> void:
	## 标题页/底栏「摊位」入口：同级 tab 路由（不压历史栈）。
	GameRouter.switch_tab(GameRouter.ROUTE_STALL)


func _sync_title_track() -> void:
	## 标题侧页面（标题 / 带队人 / 选关）切回默认曲「午后草垫」；对局曲由 enter_run 按关卡设。
	var bgm := Bgm.shared()
	if bgm != null:
		bgm.set_route_track(GameRouter.ROUTE_MAIN)


func _show_title() -> void:
	_dismiss_story()
	_daily_mode = false
	_pending_daily_date = ""
	_sync_title_track()
	_title.visible = true
	_settings.visible = false
	_leader.visible = false
	_stage_select.visible = false
	_run_host.visible = false
	_refresh_continue_entries()


func _show_leader() -> void:
	_dismiss_story()
	_leader_screen.clear_selection()
	_sync_title_track()
	_title.visible = false
	_settings.visible = false
	_leader.visible = true
	_stage_select.visible = false
	_run_host.visible = false
	_refresh_continue_entries()


func _show_stage_select() -> void:
	_dismiss_story()
	_daily_mode = false
	_sync_title_track()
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
