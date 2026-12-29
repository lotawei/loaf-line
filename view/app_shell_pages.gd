class_name AppShellPages
extends RefCounted

## 静态页构建/重建块（从 view/app_shell.gd 原样迁出）：标题 / 设置 / 带队人 / 选关四个静态页
## 的搭树、切 locale 后重建（保持当前可见页、局内 run_demo 不重建）、旧页摘除。
## 全 static：host 为 app_shell.gd 外壳实例，动态读写 host._title_screen / _settings_screen /
## _leader_screen / _stage_select_screen / _title / _settings / _leader / _stage_select 并调
## host._home_data() / is_on_title() / is_on_settings() / is_on_leader() / is_on_stage_select() /
## host._dismiss_story() / host._refresh_continue_entries() / 各 hooks 回调与 host.get_node(...)；
## 不写 host: 宿类型也不反向引用 app_shell 的类名（避免 class_name 循环）。
## 行为 / 重建顺序 / 节点名 / 信号接线逐字不变。


static func build_static_pages(host) -> void:
	## 搭标题 / 设置 / 带队人 / 选关四个静态页（全部在 build 时按当前 locale 取文案）。
	host._title_screen = TitleScreen.new()
	(
		host
		. _title_screen
		. build(
			host,
			{
				"on_start": host._on_start_adventure,
				"on_settings": host._on_open_settings,
				"on_continue": host._on_continue_run,
				"on_collection": host._on_open_collection,
				"on_profile": host._on_open_profile,
				"on_stall": host._on_open_stall,
				"on_stage_select": host._show_stage_select,
				"on_daily": host._on_open_daily_challenge,
				"on_home": Callable(),
			},
			host._home_data()
		)
	)
	host._title = host.get_node("TitleScreen") as Control

	host._settings_screen = SettingsScreen.new()
	host._settings_screen.build(
		host, {"on_back": host._on_settings_back, "on_haptics_changed": host._on_haptics_changed}
	)
	host._settings = host.get_node("SettingsScreen") as Control

	host._leader_screen = LeaderScreen.new()
	(
		host
		. _leader_screen
		. build(
			host,
			{
				"on_back": host._on_leader_back,
				"on_depart": host._on_leader_depart,
				"on_continue": host._on_continue_run,
			}
		)
	)
	host._leader = host.get_node("LeaderScreen") as Control

	host._stage_select_screen = StageSelectScreen.new()
	host._stage_select = host._stage_select_screen.build(
		host, {"on_back": host._on_stage_back, "on_depart": host._on_stage_depart}
	)


static func on_locale_changed(host, _payload: Dictionary) -> void:
	## LocalePrefs 切语言后按新 locale 重建静态页（标题 / 设置 / 带队人 / 选关）。
	rebuild_static_pages(host)


static func rebuild_static_pages(host) -> void:
	## 只重建静态页并保持当前可见页；局内 run_demo（_run_host）不重建，
	## 避免丢当前局/战斗中状态——局内文案按开局时语言显示，回标题后即新语言。
	var show_title: bool = host.is_on_title()
	var show_settings: bool = host.is_on_settings()
	var show_leader: bool = host.is_on_leader()
	var show_stage: bool = host.is_on_stage_select()
	host._dismiss_story()
	for node in [host._title, host._settings, host._leader, host._stage_select]:
		detach_control(node as Control)
	host._title = null
	host._title_screen = null
	host._settings = null
	host._leader = null
	host._stage_select = null
	host._settings_screen = null
	host._leader_screen = null
	host._stage_select_screen = null
	build_static_pages(host)
	host._title.visible = show_title
	host._settings.visible = show_settings
	host._leader.visible = show_leader
	host._stage_select.visible = show_stage
	if show_settings:
		host._settings_screen.refresh()
	elif show_stage:
		host._stage_select_screen.refresh(GameSave.new().load_meta())
	host._refresh_continue_entries()


static func detach_control(node: Control) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.queue_free()
