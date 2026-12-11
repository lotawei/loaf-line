extends Control

## 官方启动外壳：标题 →（预留选带队人）→ 一趟 run_demo → 可回标题。
## 设置只接 Sfx。不另做选关地图。带队人规则这一刀不做。

const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")

var _title: Control
var _settings: Control
var _run_host: Control
var _run_demo: Node


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	_show_title()


func is_on_title() -> bool:
	return _title != null and _title.visible and not is_in_run()


func is_on_settings() -> bool:
	return _settings != null and _settings.visible


func is_in_run() -> bool:
	return _run_demo != null and is_instance_valid(_run_demo) and _run_host.visible


func _on_start_adventure() -> void:
	## 预留：开局前选带队人。这一刀不实现规则，也不展示不能生效的选择。
	_after_leader_pick()


func _after_leader_pick() -> void:
	## 带队人选角以后插在 _on_start_adventure → 这里之间。
	_enter_run()


func _enter_run() -> void:
	_clear_run()
	_run_demo = RUN_DEMO_SCENE.instantiate()
	_run_demo.name = "RunDemo"
	if _run_demo.has_signal("exit_to_title"):
		_run_demo.exit_to_title.connect(_on_exit_to_title)
	_run_host.add_child(_run_demo)
	_title.visible = false
	_settings.visible = false
	_run_host.visible = true


func _on_open_settings() -> void:
	_title.visible = false
	_settings.visible = true
	_run_host.visible = false


func _on_settings_back() -> void:
	_show_title()


func _on_exit_to_title() -> void:
	_clear_run()
	_show_title()


func _show_title() -> void:
	_title.visible = true
	_settings.visible = false
	_run_host.visible = false


func _clear_run() -> void:
	if _run_demo != null and is_instance_valid(_run_demo):
		_run_demo.queue_free()
	_run_demo = null
	for child in _run_host.get_children():
		child.queue_free()
