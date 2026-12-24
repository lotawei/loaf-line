class_name GameRouter
extends RefCounted

## 页面路由管理器：所有可切换页面先注册到 ROUTES，再由 GameRouter.to_scene() 进入。
## 对应设计稿里说的 GameRouter.toScene（GDScript 函数命名规范用 snake_case：to_scene）。
## 新增页面只在 ROUTES 加一条（路由 id → 场景路径 + 元信息），调用点不用改。
## 页面继承 BaseScene：进入时用 take_route_args() 取一次参数即清空；back() 回上一路由。
## 详细约定见 docs/design/routing-and-debug-pages.md。

const ROUTE_MAIN := "main"
const ROUTE_STAGE_SELECT := "stage_select"
const ROUTE_COLLECTION := "collection"
const ROUTE_PROFILE := "profile"
const ROUTE_STALL := "stall"
const ROUTE_DEBUG_VFX := "debug_vfx"
const ROUTE_DEBUG_MOTION := "debug_motion"
## 路由表：路由 id → 场景路径 + 元信息（title 给文档/调试看；debug 标记调试页）。
const ROUTES := {
	"main":
	{
		"scene": "res://view/app_shell.tscn",
		"title": "主流程外壳",
		"debug": false,
	},
	"stage_select":
	{
		"scene": "res://view/stage_select.tscn",
		"title": "选关页",
		"debug": false,
	},
	"collection":
	{
		"scene": "res://view/collection.tscn",
		"title": "图鉴",
		"debug": false,
	},
	"profile":
	{
		"scene": "res://view/profile.tscn",
		"title": "我的",
		"debug": false,
	},
	"stall":
	{
		"scene": "res://view/stall.tscn",
		"title": "杂货摊",
		"debug": false,
	},
	"debug_vfx":
	{
		"scene": "res://view/debug/debug_vfx_lab.tscn",
		"title": "技能特效调试台 · 24 只",
		"debug": true,
	},
	"debug_motion":
	{
		"scene": "res://view/debug/debug_motion_lab.tscn",
		"title": "分件动作调试台 · 24 只",
		"debug": true,
	},
}

## 当前路由（最近一次 to_scene / back 成功的目标；空串表示还没走过路由）。
static var current_route: String = ""
## 本次导航带给目标页面的参数（页面用 take_route_args 取一次就清空）。
static var pending_args: Dictionary = {}
## 导航历史栈：back() 从这里弹上一路由。
static var history: Array[String] = []
## 单测 / 无窗口环境可关掉真正切场景，只验证路由状态机（避免拆掉 GUT runner）。
static var scene_switch_enabled: bool = true
## pending_args 属于哪个路由（避免把旧参数错发给另一页）。
static var _pending_route: String = ""
## 本帧是否已经排了一次场景切换（同一帧多次导航只切最终路由，防快速点 tab 串页）。
static var _scene_change_scheduled: bool = false


## 路由表里的全部路由 id（保持注册顺序）。
static func routes() -> Array[String]:
	var out: Array[String] = []
	for route in ROUTES.keys():
		out.append(str(route))
	return out


static func has_route(route: String) -> bool:
	return ROUTES.has(route)


static func scene_path(route: String) -> String:
	if not ROUTES.has(route):
		return ""
	return str((ROUTES[route] as Dictionary).get("scene", ""))


static func route_meta(route: String) -> Dictionary:
	if not ROUTES.has(route):
		return {}
	return (ROUTES[route] as Dictionary).duplicate(true)


static func is_debug_route(route: String) -> bool:
	var meta: Dictionary = ROUTES.get(route, {})
	return bool(meta.get("debug", false))


## 场景路径 → 路由 id（BaseScene.route_id() 靠它反查）；不在路由表里的路径返回空串。
static func route_for_scene_path(path: String) -> String:
	if path == "":
		return ""
	for route in ROUTES.keys():
		if scene_path(str(route)) == path:
			return str(route)
	return ""


## 校验路由：路由存在、场景路径资源存在且能读出 PackedScene。不修改任何路由状态。
static func validate_route(route: String) -> Error:
	if not has_route(route):
		push_error("GameRouter: 未知路由 %s（可用：%s）" % [route, ", ".join(PackedStringArray(routes()))])
		return ERR_DOES_NOT_EXIST
	var path := scene_path(route)
	if path == "" or not ResourceLoader.exists(path):
		push_error("GameRouter: 路由 %s 的场景不存在：%s" % [route, path])
		return ERR_FILE_NOT_FOUND
	if not (load(path) is PackedScene):
		push_error("GameRouter: 路由 %s 的场景不是 PackedScene：%s" % [route, path])
		return ERR_CANT_OPEN
	return OK


## 进入某路由（对应设计稿的 GameRouter.toScene）。未知路由 / 场景缺失时 push_error
## 并返回错误，当前路由、历史与 pending_args 原样不动。
## 在 _ready 期间调用也安全：真正切场景统一 call_deferred 到下一帧。
static func to_scene(route: String, args: Dictionary = {}) -> Error:
	var check := validate_route(route)
	if check != OK:
		return check
	return _navigate(route, args, true, "to_scene")


## 底部/顶部同级 tab 切换（首页↔图鉴↔摊位↔我的）：与 to_scene 同样切页，但**不压历史栈**。
## 历史栈只记录「进入子页」的路径（如 main→collection→stage_select），tab 之间来回不算层级，
## 这样返回键 / 旧 on_back 不会在 tab 页之间弹来弹去；tab 的「首页」等入口也必须直达目标页。
static func switch_tab(route: String, args: Dictionary = {}) -> Error:
	var check := validate_route(route)
	if check != OK:
		return check
	return _navigate(route, args, false, "switch_tab")


## 回上一路由；历史为空（或只剩当前路由）时回 main，不会 main↔debug 来回弹。
static func back(args: Dictionary = {}) -> Error:
	var target := ROUTE_MAIN
	while not history.is_empty():
		var prev: String = history.pop_back()
		if prev != current_route and has_route(prev):
			target = prev
			break
	if not has_route(target):
		target = ROUTE_MAIN
	return _navigate(target, args, false, "back")


## 读目标页面的参数但不消费（route 或 scene_path 都可传，同一页面内多次查询用）。
static func route_args_for(scene_path_or_route: String) -> Dictionary:
	var route := _as_route(scene_path_or_route)
	if route == "" or route != _pending_route:
		return {}
	return pending_args.duplicate(true)


## 页面进入时取一次参数并清空；同一个页面第二次取只会拿到空字典。
static func take_route_args(route: String) -> Dictionary:
	var resolved := _as_route(route)
	if resolved == "":
		resolved = route
	if resolved == "" or resolved != _pending_route:
		return {}
	var out := pending_args.duplicate(true)
	pending_args = {}
	_pending_route = ""
	return out


## take_route_args 的别名（语义更直白：消费参数）。
static func consume_args(route: String) -> Dictionary:
	return take_route_args(route)


## 解析命令行用户参数里的 --route=<id>（或 --route <id>）；没传返回空串。
## argv 可显式传入（单测）；不传时读 OS.get_cmdline_user_args()。
static func cli_route(argv: Variant = null) -> String:
	var args: Array = []
	if argv == null:
		for raw in OS.get_cmdline_user_args():
			args.append(str(raw))
	elif argv is PackedStringArray:
		for raw in argv:
			args.append(str(raw))
	elif argv is Array:
		args = argv
	var i := 0
	while i < args.size():
		var arg := str(args[i]).strip_edges()
		if arg.begins_with("--route="):
			return arg.substr("--route=".length()).strip_edges()
		if arg == "--route" and i + 1 < args.size():
			return str(args[i + 1]).strip_edges()
		i += 1
	return ""


## 清空路由状态（单测 before_each/after_each 用），同时恢复切场景开关。
static func reset_for_tests() -> void:
	current_route = ""
	pending_args = {}
	_pending_route = ""
	history.clear()
	_scene_change_scheduled = false
	scene_switch_enabled = true


static func _navigate(
	route: String, args: Dictionary, record_history: bool, via: String = "to_scene"
) -> Error:
	var previous := current_route
	if record_history and current_route != "" and current_route != route:
		history.append(current_route)
		if history.size() > 32:
			history.remove_at(0)
	current_route = route
	_pending_route = route
	pending_args = args.duplicate(true)
	(
		GameEvents
		. emit(
			&"route_changed",
			{
				"route": route,
				"previous": previous,
				"args": args.duplicate(true),
				"via": via,
			}
		)
	)
	_schedule_scene_change(route)
	return OK


static func _schedule_scene_change(_route: String) -> void:
	if not scene_switch_enabled or _scene_change_scheduled:
		return
	var loop := Engine.get_main_loop()
	if not (loop is SceneTree):
		return
	var tree := loop as SceneTree
	if _is_test_runner(tree):
		## GUT runner 也是 SceneTree：无 current_scene 且 root 下挂着 addons/gut 节点。
		## 这种环境只更新路由状态、不换场景，免得把正在跑的测试 runner 拆掉。
		return
	## 同一帧里连续点多个 tab：只排一次，真正切页时读「当时最新的 current_route」。
	## 否则多次 change_scene_to_packed 排队会让 route 状态与屏幕实际场景对不上。
	_scene_change_scheduled = true
	tree.process_frame.connect(
		func() -> void:
			_scene_change_scheduled = false
			if not is_instance_valid(tree):
				return
			var target := current_route
			if not has_route(target):
				return
			var packed := load(scene_path(target)) as PackedScene
			if packed == null:
				return
			## 统一延后到本帧末尾：在 _ready / 信号回调里直接换场景会拆掉正在跑的节点。
			tree.call_deferred("change_scene_to_packed", packed),
		CONNECT_ONE_SHOT
	)


static func _is_test_runner(tree: SceneTree) -> bool:
	if tree == null or tree.current_scene != null:
		return false
	for child in tree.root.get_children():
		var script := child.get_script() as Script
		if script != null and script.resource_path.begins_with("res://addons/gut/"):
			return true
	return false


static func _as_route(path_or_route: String) -> String:
	if has_route(path_or_route):
		return path_or_route
	return route_for_scene_path(path_or_route)
