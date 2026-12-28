class_name BaseScene
extends Control

## 所有路由页面的统一基类：子类 extends BaseScene，并在自己的 _ready() 顶部调 super._ready()。
## 基类 _ready 统一做三件与 app_shell 一致的事：满铺锚点 / 扁平线性采样 / 应用 UI 主题；
## 然后从 GameRouter 取一次本页路由参数（route_args）并调虚钩子 _on_route_enter(args)。
## 离开场景树时调 _on_route_exit()（子类可在此释放特效 / 停计时器）。

## 本页进入时从 GameRouter 取到的路由参数（取一次即清空；没传就是空字典）。
var route_args: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiArt.use_flat_filter(self)
	UiArt.apply_theme_config(self)
	var rid := route_id()
	if rid != "" and GameRouter.current_route == "":
		## 直接运行场景（F6 / godot res://...tscn）没走路由表：补记当前路由，返回/调试标记才有据可依。
		GameRouter.current_route = rid
	route_args = GameRouter.take_route_args(rid)
	## 进入路由页即按路由切场景 BGM（同曲不重头播；对局曲由 app_shell_run_wiring.enter_run 按关卡设）。
	var bgm := Bgm.shared()
	if bgm != null:
		bgm.set_route_track(rid)
	_on_route_enter(route_args)


func _exit_tree() -> void:
	_on_route_exit()


## 虚钩子：进入页面（基类 _ready 里锚点 / 主题 / 参数就绪后调用）。默认空实现。
func _on_route_enter(_args: Dictionary) -> void:
	pass


## 虚钩子：离开场景树（切路由 / 被 queue_free）时调用。默认空实现。
func _on_route_exit() -> void:
	pass


## 预留暂停钩子：后续全局面包屑 / 弹层暂停时由路由层统一调用，默认空实现。
func on_pause() -> void:
	pass


## 预留恢复钩子：与 on_pause 成对，默认空实现。
func on_resume() -> void:
	pass


## 本页路由 id：优先按 scene_file_path 反查路由表；查不到（脚本直接 new 出来的测试替身）
## 退回 GameRouter.current_route。
func route_id() -> String:
	var by_path := GameRouter.route_for_scene_path(scene_file_path)
	if by_path != "":
		return by_path
	return GameRouter.current_route


## 跳到别的路由（等价 GameRouter.to_scene）。
func goto(route: String, args: Dictionary = {}) -> Error:
	return GameRouter.to_scene(route, args)


## 回上一路由（等价 GameRouter.back）。
func back(args: Dictionary = {}) -> Error:
	return GameRouter.back(args)


## 当前页是否路由表里标记为 debug 的调试页。
func is_debug_page() -> bool:
	return GameRouter.is_debug_route(route_id())
