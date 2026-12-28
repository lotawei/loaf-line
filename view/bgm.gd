class_name Bgm
extends AudioStreamPlayer

## 常驻背景音乐：一条进程内唯一实例由 Bgm.shared() 懒创建并挂到 /root 下（不随场景或 run_demo 释放），
## 切标题 / 设置 / 带队人 / 商店 / 布阵 / 战斗 / 结算都不会重头播，也不会随切页重建。
## 分场景曲目（三首自合成、无版权风险，均 -18 LUFS / 约 32~36s 无缝循环）：
##   标题侧（标题 / 设置 / 带队人 / 选关 / 图鉴 / 我的 / 摊位）与第一关 → bgm_nap_meadow（午后草垫）
##   第二关及其对局 → bgm_puddle_pluck（水洼拨弦）；困难关 stage_1_hard → bgm_forest_sway（林间摇椅）
## 同一首不重头播；换曲走短淡出 → 换流 → 短淡入（FADE_OUT_SEC / FADE_IN_SEC），音量段保持同一套
## GameSave settings（bgm_enabled / bgm_volume 0~100）。缺文件回退默认曲「午后草垫」，默认曲也缺则静默不崩。
## 场景来源：① BaseScene._ready（每次进入路由页按 route 设）；② app_shell_run_wiring.enter_run 按关卡设；
## ③ app_shell 回到标题侧页面时切回默认曲。设置开关 / 音量对任意曲目即时生效并落盘。
## 不用 autoload 全局名：`godot -s scripts/capture_*.gd` 的工具脚本编译早于 autoload 名注册，
## 走 class_name 单例，预加载 app_shell / run_demo 的工具脚本照常编译。

const DEFAULT_TRACK := "res://art/audio/bgm_nap_meadow.ogg"
## 兼容旧名：默认曲（标题侧 / 第一关）。
const STREAM_PATH := DEFAULT_TRACK
const TRACK_MEADOW := DEFAULT_TRACK
const TRACK_PUDDLE := "res://art/audio/bgm_puddle_pluck.ogg"
const TRACK_FOREST := "res://art/audio/bgm_forest_sway.ogg"

## 路由 → 曲目：标题侧页面全用「午后草垫」（对局中不切路由，关卡曲由 enter_run 设）。
const ROUTE_TRACKS := {
	"main": TRACK_MEADOW,
	"stage_select": TRACK_MEADOW,
	"collection": TRACK_MEADOW,
	"profile": TRACK_MEADOW,
	"stall": TRACK_MEADOW,
}
## 关卡 → 曲目：第一关午后草垫 / 第二关水洼拨弦 / 困难关林间摇椅。
const STAGE_TRACKS := {
	"stage_1": TRACK_MEADOW,
	"stage_2": TRACK_PUDDLE,
	"stage_1_hard": TRACK_FOREST,
}
const DEFAULT_VOLUME := 60
const SILENT_DB := -80.0
const FADE_OUT_SEC := 0.12
const FADE_IN_SEC := 0.2

static var _shared: Bgm = null

var enabled: bool = true
var volume_percent: int = DEFAULT_VOLUME
## 当前曲目的资源路径（淡变中仍指向正在播的旧曲，落定后指向新曲；纯映射见 track_for_route / track_for_stage）。
var track_path: String = DEFAULT_TRACK

## 淡变状态：0 无 / 1 淡出 / 2 淡入。
var _fade_phase: int = 0
var _fade_t: float = 0.0
var _pending_path: String = ""
var _fade_from_db: float = SILENT_DB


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


## 路由 → 曲目（纯函数；未知 / 调试页回落默认曲）。
static func track_for_route(route: String) -> String:
	return str(ROUTE_TRACKS.get(route, DEFAULT_TRACK))


## 关卡 → 曲目（纯函数；stage_2 水洼拨弦、*_hard 林间摇椅、其余回落默认曲）。
static func track_for_stage(stage_id: String) -> String:
	if STAGE_TRACKS.has(stage_id):
		return str(STAGE_TRACKS[stage_id])
	if stage_id.ends_with("_hard"):
		return TRACK_FOREST
	if stage_id.begins_with("stage_2"):
		return TRACK_PUDDLE
	return DEFAULT_TRACK


## 缺文件 / 空路径 → 回退默认曲；默认曲也缺才返回空串（调用方静默）。
static func resolve_track(path: String) -> String:
	if path != "" and ResourceLoader.exists(path):
		return path
	if ResourceLoader.exists(DEFAULT_TRACK):
		return DEFAULT_TRACK
	return ""


func _ready() -> void:
	set_process(false)
	reload_settings()
	if GameRouter.current_route != "":
		set_route_track(GameRouter.current_route)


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


func is_switching() -> bool:
	## 是否正处于换曲淡变中途（淡出 / 淡入）。
	return _fade_phase != 0


func set_route_track(route: String) -> bool:
	return set_track(track_for_route(route))


func set_stage_track(stage_id: String) -> bool:
	return set_track(track_for_stage(stage_id))


func set_track(path: String, fade: bool = true) -> bool:
	## 切到目标曲：与当前曲相同直接返回 false（不重头播）；缺文件回退默认曲；
	## 正在播且有声时走淡出→换流→淡入，否则即时落定。返回是否发生了切换。
	var target := resolve_track(path)
	if target == "":
		return false
	if target == track_path and stream != null and _pending_path == "":
		return false
	if not fade or not _can_fade():
		return _commit_track(target)
	_pending_path = target
	_fade_phase = 1
	_fade_t = 0.0
	_fade_from_db = volume_db
	set_process(true)
	return true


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


func _process(delta: float) -> void:
	tick_fade(delta)


func tick_fade(delta: float) -> void:
	## 淡变推进（_process 每帧调；单测可直接喂大 delta 确定性地走完）。
	if _fade_phase == 0:
		set_process(false)
		return
	_fade_t += maxf(delta, 0.0)
	if _fade_phase == 1:
		var k := clampf(_fade_t / maxf(FADE_OUT_SEC, 0.001), 0.0, 1.0)
		volume_db = lerpf(_fade_from_db, SILENT_DB, k)
		if k >= 1.0:
			var pending := _pending_path
			_pending_path = ""
			_fade_phase = 2
			_fade_t = 0.0
			_swap_stream(pending)
			if _can_play():
				play()
		return
	var k_in := clampf(_fade_t / maxf(FADE_IN_SEC, 0.001), 0.0, 1.0)
	volume_db = lerpf(SILENT_DB, _target_db(), k_in)
	if k_in >= 1.0:
		volume_db = _target_db()
		_fade_phase = 0
		set_process(false)


func _can_fade() -> bool:
	return is_inside_tree() and playing and stream != null and is_audible()


func _can_play() -> bool:
	return is_inside_tree() and is_audible()


func _target_db() -> float:
	if not enabled:
		return SILENT_DB
	return percent_to_db(volume_percent)


func _swap_stream(path: String) -> bool:
	var resolved := resolve_track(path)
	var res := load_stream(resolved)
	if res == null:
		return false
	track_path = resolved
	stream = res
	return true


func _commit_track(path: String) -> bool:
	_fade_phase = 0
	_fade_t = 0.0
	_pending_path = ""
	set_process(false)
	if not _swap_stream(path):
		return false
	volume_db = _target_db()
	if _can_play():
		play()
		stream_paused = false
	return true


func _apply() -> void:
	## 开关 / 音量即时生效；若正处于换曲淡变中途，先把待切曲落定再套新音量。
	if _fade_phase != 0 and _pending_path != "":
		var pending := _pending_path
		_pending_path = ""
		_fade_phase = 0
		set_process(false)
		_swap_stream(pending)
	volume_db = _target_db()
	var audible := is_audible()
	if not audible and not playing:
		return
	if stream == null:
		_swap_stream(track_path)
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
