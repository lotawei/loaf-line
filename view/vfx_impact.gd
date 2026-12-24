class_name VfxImpact
extends RefCounted

## 冲击链：顿帧 / 屏震衰减。只碰表现层：时间缩放和位移，不改任何战斗数值。
## 顿帧收尾有两条保险：
##   1) `create_timer(ms, true, false, true)` —— 计时器不吃 time_scale，缩放压到 0.05 也照样到点；
##   2) 静态看门狗（按真实毫秒算）—— 计时器万一没机会触发，下一帧也把 time_scale 拉回 1.0。
## 绝不允许把游戏留在 0.05 倍速。

const MAX_HITSTOP_MS := 80
const HITSTOP_SCALE := 0.05
const SHAKE_CYCLES := 3.0
const WATCHDOG_GRACE_MS := 120

static var _hitstop_depth := 0
static var _restore_at_msec := 0


static func clamp_hitstop(ms: int) -> int:
	return clampi(ms, 0, MAX_HITSTOP_MS)


## 屏震位移：幅度按 (1-p)^2 衰减、方向来回摆动，收尾必然归零。
## 固定 1~2px 的常量跳看起来像画面错位；衰减曲线才像「被打了一下」。
static func shake_offset(progress: float, amplitude_px: float) -> Vector2:
	var p := clampf(progress, 0.0, 1.0)
	if amplitude_px <= 0.0:
		return Vector2.ZERO
	var decay := pow(1.0 - p, 2.0)
	var swing := sin(p * TAU * SHAKE_CYCLES)
	return Vector2(amplitude_px * decay * swing, amplitude_px * decay * swing * -0.45)


## 顿帧：压住全局时间 ms 毫秒再恢复。stage 只用来拿 SceneTree。
static func hitstop(stage: Node, ms: int) -> void:
	var hold := clamp_hitstop(ms)
	if hold <= 0 or not is_instance_valid(stage) or not stage.is_inside_tree():
		return
	var tree := stage.get_tree()
	if tree == null:
		return
	_hitstop_depth += 1
	Engine.time_scale = HITSTOP_SCALE
	_restore_at_msec = Time.get_ticks_msec() + hold
	## 第 4 个参数 ignore_time_scale = true：这条计时器不受自己压出来的 0.05 影响
	await tree.create_timer(float(hold) / 1000.0, true, false, true).timeout
	_hitstop_depth = maxi(_hitstop_depth - 1, 0)
	if _hitstop_depth == 0 and Engine.time_scale < 1.0:
		Engine.time_scale = 1.0


## 看门狗：每帧由播放器调用。按真实毫秒判定，卡住的缩放一定被拉回来。
static func tick() -> void:
	if _hitstop_depth <= 0:
		return
	if Time.get_ticks_msec() > _restore_at_msec + WATCHDOG_GRACE_MS:
		release()


## 场景销毁 / 退出时无条件恢复，别把 0.05 带进商店或下一场。
static func release() -> void:
	_hitstop_depth = 0
	_restore_at_msec = 0
	if Engine.time_scale < 1.0:
		Engine.time_scale = 1.0
