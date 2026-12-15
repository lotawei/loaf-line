extends Control

## 官方启动外壳：标题 → 选带队人 → 一趟 run_demo → 可回标题。
## 设置只接 Sfx。不另做选关地图。

const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")

## 空闲预热是否已跑完（探针 / 调试用；headless 直接为 true）。
var prewarm_done: bool = false
var _title: Control
var _settings: Control
var _leader: Control
var _leader_screen: LeaderScreen
var _run_host: Control
var _run_demo: Node
var _pending_leader_id: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiArt.use_flat_filter(self)
	UiArt.apply_theme_config(self)
	_run_host = Control.new()
	_run_host.name = "RunHost"
	_run_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_run_host.visible = false
	add_child(_run_host)

	TitleScreen.new().build(
		self, {"on_start": _on_start_adventure, "on_settings": _on_open_settings}
	)
	_title = get_node("TitleScreen") as Control

	SettingsScreen.new().build(self, {"on_back": _on_settings_back})
	_settings = get_node("SettingsScreen") as Control

	_leader_screen = LeaderScreen.new()
	_leader_screen.build(self, {"on_back": _on_leader_back, "on_depart": _on_leader_depart})
	_leader = get_node("LeaderScreen") as Control
	_show_title()
	_prewarm_run_assets()


func _prewarm_run_assets() -> void:
	## 标题 / 带队人页空闲时，把首次进 run_demo 才会现场算的重资产逐帧预热（每帧一件）。
	## 不预热的话这些全压在点「出发」那一帧：实测同步 0.24s + 首帧 1.6s
	## （草墩 10 张 1.2s、草窝 8 张 0.36s，另有按钮图标的 SDF 光栅化 ~0.1s；探针 scripts/probe_start_hitch.gd）。
	## 顺序按「首屏先用到 → 后面相位才用到」排；进了 run 就停手（剩下的照旧按需现算，不影响正确性）；
	## headless 无绘制，单测不预热。
	if DisplayServer.get_name() == "headless":
		prewarm_done = true
		return
	await get_tree().process_frame
	var steps: Array[Callable] = []
	steps.append(Sfx.prewarm)
	steps.append(ArenaBoard.arena_texture)
	steps.append(ArenaBoard.feather_material)
	for unit_id in UnitSprites.LEAN_IDS:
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
	for step in steps:
		if is_in_run():
			prewarm_done = true
			return
		step.call()
		await get_tree().process_frame
	if not is_in_run():
		_prepare_run_node()
	prewarm_done = true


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
	return _title != null and _title.visible and not is_in_run() and not is_on_leader()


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
	_pending_leader_id = leader_id
	_after_leader_pick()


func _enter_run() -> void:
	if _run_demo != null and is_instance_valid(_run_demo):
		## 已预建好（标题页空闲时搭完 UI 树）：补带队人 → 重画一次相位 → 显形，点「出发」不再现搭。
		if _pending_leader_id != "":
			_run_demo._run.apply_leader(_pending_leader_id)
		if _run_demo.has_method("_refresh_phase"):
			_run_demo._refresh_phase()
	else:
		_clear_run()
		_run_demo = RUN_DEMO_SCENE.instantiate()
		_run_demo.name = "RunDemo"
		if _pending_leader_id != "":
			_run_demo.pending_leader_id = _pending_leader_id
		if _run_demo.has_signal("exit_to_title"):
			_run_demo.exit_to_title.connect(_on_exit_to_title)
		if _run_demo.has_signal("replay_requested"):
			_run_demo.replay_requested.connect(_on_replay_requested)
		_run_host.add_child(_run_demo)
	_title.visible = false
	_settings.visible = false
	_leader.visible = false
	_run_host.visible = true


func _on_open_settings() -> void:
	_title.visible = false
	_settings.visible = true
	_leader.visible = false
	_run_host.visible = false


func _on_settings_back() -> void:
	_show_title()


func _on_exit_to_title() -> void:
	_clear_run()
	_pending_leader_id = ""
	_show_title()


func _on_replay_requested() -> void:
	## 整趟结束「再来一局」：回到带队人选择页。
	_clear_run()
	_pending_leader_id = ""
	_show_leader()


func _show_title() -> void:
	_title.visible = true
	_settings.visible = false
	_leader.visible = false
	_run_host.visible = false


func _show_leader() -> void:
	_leader_screen.clear_selection()
	_title.visible = false
	_settings.visible = false
	_leader.visible = true
	_run_host.visible = false


func _clear_run() -> void:
	if _run_demo != null and is_instance_valid(_run_demo):
		_run_demo.queue_free()
	_run_demo = null
	for child in _run_host.get_children():
		child.queue_free()
