class_name Bgm
extends AudioStreamPlayer

## 常驻背景音乐：一条循环 BGM 全流程常驻，切标题 / 设置 / 带队人 / 商店 / 布阵 / 战斗 / 结算
## 都不会重头播。进程内唯一实例由 Bgm.shared() 懒创建并挂到 /root 下（不随场景或 run_demo 释放），
## 所以单独实例化 run_demo 的单测 / 截图脚本也能用。
## 开关与音量走 GameSave 的 settings 槽（bgm_enabled / bgm_volume，0~100），改完即落盘、即时生效；
## 默认音量 60% < 音效 0 dB（母带在 -18 LUFS，再按 60% 线性衰减到约 -4.4 dB，明显比音效轻）。
## 缺音频文件 / 未导入 / headless 单测时静默降级（不报错、不崩）。
## 不用 autoload 全局名：`godot -s scripts/capture_*.gd` 的工具脚本编译早于 autoload 名注册，
## 走 class_name 单例，预加载 app_shell / run_demo 的工具脚本照常编译。

const STREAM_PATH := "res://art/audio/bgm_nap_meadow.ogg"
const DEFAULT_VOLUME := 60
const SILENT_DB := -80.0

static var _shared: Bgm = null

var enabled: bool = true
var volume_percent: int = DEFAULT_VOLUME


static func shared() -> Bgm:
	## 进程内唯一实例；第一次调用时创建并挂到 /root（_ready 里读设置、开始循环播）。
	if _shared != null and is_instance_valid(_shared):
		return _shared
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var node := Bgm.new()
	node.name = "Bgm"
	node.process_mode = Node.PROCESS_MODE_ALWAYS
	node.bus = "Master"
	## 必须 deferred：外壳 app_shell 在根节点的 _ready 里调 shared()，此刻 root 正在「忙设置子节点」，
	## 直接 add_child 会失败（Parent node is busy setting up children）→ 节点不入树 → play 报错 → 全程没音乐。
	tree.root.add_child.call_deferred(node)
	_shared = node
	return _shared


func _ready() -> void:
	reload_settings()


func reload_settings() -> void:
	## 启动 / 打开设置页时从存档回读（旧存档缺字段用默认值）。
	var settings: Dictionary = GameSave.new().load_settings()
	enabled = _as_bool(settings.get("bgm_enabled", true), true)
	volume_percent = clampi(int(settings.get("bgm_volume", DEFAULT_VOLUME)), 0, 100)
	_apply()


func set_enabled(on: bool) -> void:
	enabled = on
	GameSave.new().set_bgm_enabled(on)
	_apply()


func set_volume_percent(percent: int) -> void:
	volume_percent = clampi(percent, 0, 100)
	GameSave.new().set_bgm_volume(volume_percent)
	_apply()


func is_audible() -> bool:
	return enabled and volume_percent > 0


static func percent_to_db(percent: int) -> float:
	## 线性振幅映射：100% = 0 dB，60% ≈ -4.4 dB；0% 直接静音（比音效默认 0 dB 轻）。
	if percent <= 0:
		return SILENT_DB
	return linear_to_db(clampf(float(percent) / 100.0, 0.0, 1.0))


static func load_stream(path: String) -> AudioStream:
	## 只读资源；缺文件 / 没导入 / 不是音频流时返回 null（调用方静默跳过）。ogg 打开循环。
	if path == "" or not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res == null:
		return null
	if res is AudioStreamOggVorbis:
		var ogg := res as AudioStreamOggVorbis
		ogg.loop = true
		return ogg
	if res is AudioStream:
		return res as AudioStream
	return null


func _apply() -> void:
	volume_db = percent_to_db(volume_percent) if enabled else SILENT_DB
	var audible := is_audible()
	if not audible and not playing:
		return
	if stream == null:
		stream = load_stream(STREAM_PATH)
	if stream == null:
		return
	if not is_inside_tree():
		## 已 deferred 入队：等 _ready → reload_settings → _apply 再真正 play。
		return
	if not playing:
		play()
	## 关掉时只暂停（保留播放位置），再打开从原处接着走，不会重头播。
	stream_paused = not audible


static func _as_bool(value: Variant, fallback: bool) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return fallback
