class_name UnitMotion
extends Node

## 扁平矢量棋子的五态改代码动效（替代 64×64 逐帧精灵表）。
## 挂在 Sprite 子节点（名 "Motion"）：只写 sprite.scale / rotation_degrees / modulate，
## 不动 VBoxContainer/Sprite|Name|Hp|Bar|Status 既有路径，不动任何战斗数值。
##
## 待机 = 呼吸缩放（±2%，2.4s 正弦；绕脚底枢轴 → 脚底不浮空）
## 攻击 = 挤压（宽高互换，与 BattleFx.SQUASH_SCALE 同一组数）+ 前倾；前冲位移仍由 AttackLunge 负责
## 受击 = 压扁回弹；白闪层 + 卡片抖动由 VfxHitFeedback 链负责（同一拍只抖一次，不许双抖）
## 死亡 = 旋转摊平 + 淡出（终值保持）
## 技能 = 上抬 + 前倾（抬手感）
##
## 所有时长/幅度读 data/vfx/flat_motion.json；代码里不写死数字，单位见该文件 note。
## 截屏确定性：SceneTree.paused = true 时 _process 不跑，动效停在初始值（scale 1 / rot 0 / alpha 1）。

const CONFIG_PATH := "res://data/vfx/flat_motion.json"
const NODE_NAME := "Motion"
const STATE_IDLE := &"idle"
const STATE_ATTACK := &"attack"
const STATE_HIT := &"hit"
const STATE_SKILL := &"skill"
const STATE_FAINT := &"faint"
const STATES := [STATE_IDLE, STATE_ATTACK, STATE_HIT, STATE_SKILL, STATE_FAINT]

## 播放倍率：run_demo 的 ×1/×2/×3 同步到这里（_set_speed）。场景暂停（截屏）时 _process 本来就不跑。
static var speed_scale := 1.0
static var _config: Dictionary = {}

var _sprite: TextureRect
var _state: StringName = STATE_IDLE
var _t := 0.0
var _pose_rot := 0.0
var _settled := false
var _suspended := false


## 测试用：丢掉缓存，让下一次 config() 重新经 GameAssets 读表。
static func clear_cache() -> void:
	_config = {}


static func config() -> Dictionary:
	if not _config.is_empty():
		return _config
	var parsed := {}
	if GameAssets.exists(CONFIG_PATH):
		parsed = GameAssets.json(CONFIG_PATH)
	if not parsed.is_empty():
		_config = parsed
	else:
		_config = _fallback()
	return _config


static func _fallback() -> Dictionary:
	## 配置文件丢了也不许把立绘写坏：退回同一组默认值（与 flat_motion.json 同步）。
	return {
		"idle": {"breath_scale": 0.02, "period_sec": 2.4},
		"attack": {"squash": [1.12, 0.82], "sec": 0.32, "lean_deg": 5.0},
		"hit": {"squash": [1.12, 0.82], "sec": 0.25, "lean_deg": 0.0},
		"skill": {"lift_scale": [0.95, 1.08], "lean_deg": -7.0, "sec": 0.34},
		"faint":
		{"rotate_deg": 90.0, "flatten_scale": [1.0, 0.84], "fade_alpha": 0.55, "sec": 0.34},
		"pose": {"belly_up_deg": 0.0},
	}


static func attach(sprite: TextureRect) -> UnitMotion:
	## 给立绘挂驱动（幂等：已有就复用同一个节点，不重建）。
	if sprite == null or not is_instance_valid(sprite):
		return null
	var existing := of(sprite)
	if existing != null:
		return existing
	var motion := UnitMotion.new()
	motion.name = NODE_NAME
	motion._sprite = sprite
	sprite.add_child(motion)
	return motion


static func of(node: Node) -> UnitMotion:
	## 取节点下的动效驱动；没有（像素逐帧 / 空槽 / 名单卡）返回 null。
	if node == null or not is_instance_valid(node):
		return null
	return node.get_node_or_null(NODE_NAME) as UnitMotion


static func release(node: Node) -> void:
	## 立绘重画（回商店 / 清特效）时把动效收干净：回待机、姿态归零、变换与透明度写回原值。
	var motion := of(node)
	if motion != null:
		motion.reset()


func _ready() -> void:
	if _sprite == null:
		_sprite = get_parent() as TextureRect
	_write_neutral()


func reset() -> void:
	_state = STATE_IDLE
	_t = 0.0
	_pose_rot = 0.0
	_settled = false
	_write(Vector2.ONE, 0.0, 1.0)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.pivot_offset = Vector2.ZERO


func state() -> StringName:
	return _state


func is_settled() -> bool:
	return _settled


func elapsed() -> float:
	return _t


func play(next: StringName, force: bool = false) -> bool:
	## 幂等：同一状态重复 play 不重启（BattleFx 每次重画都会再喊一次，重启就永远播不完）。
	if not STATES.has(next):
		return false
	if not force and _state == next and not _settled:
		return false
	_state = next
	_t = 0.0
	_settled = false
	return true


func set_pose(pose: String) -> void:
	## 战斗姿态（feedback_scheduler 的 pose_tag）："belly_up" = 翻肚皮躺平；幅度在 flat_motion.json 的 pose 块
	## （扁平矢量负鼠本身就仰面朝天 → 0°；旧像素立绘才需要转 90°）。其余姿态归零。
	var deg := 0.0
	if pose == "belly_up":
		deg = float((config().get("pose", {}) as Dictionary).get("belly_up_deg", 0.0))
	_pose_rot = deg


func set_suspended(value: bool) -> void:
	## 有分件 rig 接管时挂起旧 UnitMotion：状态机还在（兼容旧测试），但不再写 Sprite 的 scale/rotation/modulate。
	_suspended = value


func _is_suspended_now() -> bool:
	return (
		_suspended
		or (_sprite != null and is_instance_valid(_sprite) and UnitRig.of(_sprite) != null)
	)


func _process(delta: float) -> void:
	if _is_suspended_now():
		return
	advance(delta * maxf(speed_scale, 0.0))


func advance(delta: float) -> void:
	## 推进一帧（单测直接调，不依赖节点 _process）。没有立绘的空槽保持原值不动。
	if _is_suspended_now():
		return
	if not _has_art():
		if _sprite != null and is_instance_valid(_sprite):
			_write_neutral()
		return
	_t += maxf(delta, 0.0)
	_apply_pivot()
	match _state:
		STATE_ATTACK:
			_tick_squash("attack", true)
		STATE_HIT:
			_tick_squash("hit", false)
		STATE_SKILL:
			_tick_skill()
		STATE_FAINT:
			_tick_faint()
		_:
			_tick_idle()


func _has_art() -> bool:
	return _sprite != null and is_instance_valid(_sprite) and _sprite.texture != null


func _apply_pivot() -> void:
	## 缩放/旋转都绕「立绘框底边中点」= 脚底，呼吸与摊平都不会把棋子从草墩上拔起来。
	if _sprite == null or not is_instance_valid(_sprite):
		return
	var pivot := Vector2(_sprite.size.x * 0.5, _sprite.size.y)
	if _sprite.pivot_offset != pivot:
		_sprite.pivot_offset = pivot


func _tick_idle() -> void:
	var idle: Dictionary = config().get("idle", {})
	var amp := float(idle.get("breath_scale", 0.02))
	var period := maxf(float(idle.get("period_sec", 2.4)), 0.1)
	var s := 1.0 + amp * sin(_t * TAU / period)
	_write(Vector2(s, s), _pose_rot, 1.0)


func _tick_squash(kind: String, lean: bool) -> void:
	## 命中那一帧就是峰值，再回弹到 1（与 VfxHitFeedback 的白闪同一条「此刻」曲线）。
	var def: Dictionary = config().get(kind, {})
	var squash := _vec2(def.get("squash", [1.12, 0.82]), Vector2(1.12, 0.82))
	var sec := maxf(float(def.get("sec", 0.25)), 0.01)
	var p := clampf(_t / sec, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - p, 2.0)
	var sc := Vector2(lerpf(squash.x, 1.0, eased), lerpf(squash.y, 1.0, eased))
	## 攻击叠一点前倾；受击不倾斜（歪斜归 VfxHitFeedback 的卡片 rotation，避免同一拍歪两次）
	var deg := 0.0
	if lean:
		deg = float(def.get("lean_deg", 0.0)) * sin(PI * p)
	_write(sc, _pose_rot + deg, 1.0)
	if p >= 1.0:
		_finish_to_idle()


func _tick_skill() -> void:
	var def: Dictionary = config().get("skill", {})
	var lift := _vec2(def.get("lift_scale", [0.95, 1.08]), Vector2(0.95, 1.08))
	var sec := maxf(float(def.get("sec", 0.34)), 0.01)
	var p := clampf(_t / sec, 0.0, 1.0)
	var w := sin(PI * p)
	var sc := Vector2(lerpf(1.0, lift.x, w), lerpf(1.0, lift.y, w))
	var deg := float(def.get("lean_deg", -7.0)) * w
	_write(sc, _pose_rot + deg, 1.0)
	if p >= 1.0:
		_finish_to_idle()


func _tick_faint() -> void:
	## 死亡：旋转摊平 + 淡出，到终值后保持（_settled）；没有「复活」状态，重画时由 reset 收回待机。
	var def: Dictionary = config().get("faint", {})
	var rot_to := float(def.get("rotate_deg", 90.0))
	var flat := _vec2(def.get("flatten_scale", [1.0, 0.84]), Vector2(1.0, 0.84))
	var alpha_to := float(def.get("fade_alpha", 0.55))
	var sec := maxf(float(def.get("sec", 0.34)), 0.01)
	var p := clampf(_t / sec, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - p, 3.0)
	var sc := Vector2(lerpf(1.0, flat.x, eased), lerpf(1.0, flat.y, eased))
	_write(sc, rot_to * eased, lerpf(1.0, alpha_to, eased))
	if p >= 1.0:
		_settled = true


func _finish_to_idle() -> void:
	_state = STATE_IDLE
	_t = 0.0


func _vec2(value: Variant, default: Vector2) -> Vector2:
	if typeof(value) == TYPE_ARRAY and (value as Array).size() >= 2:
		var arr: Array = value
		return Vector2(float(arr[0]), float(arr[1]))
	return default


func _write_neutral() -> void:
	## 空槽 / 无立绘：不缩放不旋转不透明，保证立绘框保持原始矩形（测试与布局都按它算）。
	_sprite.scale = Vector2.ONE
	_sprite.rotation_degrees = 0.0
	_sprite.modulate = Color(1, 1, 1, 1)


func _write(sc: Vector2, deg: float, alpha: float) -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	_sprite.scale = sc
	_sprite.rotation_degrees = deg
	_sprite.modulate = Color(1, 1, 1, alpha)
