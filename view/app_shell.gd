extends Control

## 官方启动外壳：标题 → 选带队人 → 一趟 run_demo → 可回标题。
## 设置只接 Sfx。不另做选关地图。

const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")

var _title: Control
var _settings: Control
var _leader: Control
var _leader_screen: LeaderScreen
var _run_host: Control
var _run_demo: Node
var _pending_leader_id: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiArt.use_pixel_filter(self)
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
