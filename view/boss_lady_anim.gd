class_name BossLadyAnim
extends RefCounted

## 看板娘分层动效片段（AnimationPlayer 轨道构建）：
## 只动画四个分层节点的 transform / 透明度：`BossHead`（头，轴在脖子）、
## `BossLyre`（琴，轻微上下浮动+摆动）、`BossHand`（拨弦手，短促上下拨动）、
## `BossNotes`（程序化飘出的音符，淡入上升）。
## 根节点呼吸/点击 squash、`BossEyes` 眨眼、`BossTail` 后发摆动仍由 `BossLady` 代码驱动
## （property 归属单一：AnimationPlayer 不碰 root.scale / BossEyes / BossTail）。
## 片段：`idle`（4s 循环）与 `tap`（0.55s 单次，结束由 BossLady 切回 idle）。
## `UiMotion.enabled = false`（golden / 测试）时 BossLady 不播放并复位静止姿态。

const CLIP_IDLE := "idle"
const CLIP_TAP := "tap"
const IDLE_LEN := 4.0
const TAP_LEN := 0.55

## 各节点静止姿态（复位用）。
const REST_POSE := {
	"BossHead": Vector2.ZERO,
	"BossLyre": Vector2.ZERO,
	"BossHand": Vector2.ZERO,
	"BossNotes": Vector2.ZERO,
}


static func build() -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = "BossAnim"
	player.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	lib.add_animation(CLIP_IDLE, make_idle())
	lib.add_animation(CLIP_TAP, make_tap())
	player.add_animation_library("", lib)
	return player


static func make_idle() -> Animation:
	var anim := Animation.new()
	anim.length = IDLE_LEN
	anim.loop_mode = Animation.LOOP_LINEAR
	# 头：轻点头（绕脖子）
	_add_vec(
		anim,
		"BossHead:rotation",
		[
			[0.0, 0.0],
			[1.0, deg_to_rad(1.4)],
			[2.0, 0.0],
			[3.0, deg_to_rad(-1.4)],
			[4.0, 0.0],
		],
		Animation.INTERPOLATION_CUBIC
	)
	_add_vec(
		anim,
		"BossHead:position",
		[
			[0.0, Vector2.ZERO],
			[2.0, Vector2(0, 1.4)],
			[4.0, Vector2.ZERO],
		]
	)
	# 琴：轻摆 + 浮沉
	_add_vec(
		anim,
		"BossLyre:rotation",
		[
			[0.0, 0.0],
			[1.0, deg_to_rad(0.9)],
			[2.0, 0.0],
			[3.0, deg_to_rad(-0.9)],
			[4.0, 0.0],
		],
		Animation.INTERPOLATION_CUBIC
	)
	_add_vec(
		anim,
		"BossLyre:position",
		[
			[0.0, Vector2.ZERO],
			[1.0, Vector2(0, -1.6)],
			[2.0, Vector2.ZERO],
			[3.0, Vector2(0, -1.6)],
			[4.0, Vector2.ZERO],
		]
	)
	# 拨弦手：每拍短促下拨 4 次
	var hand_keys: Array = []
	for beat in 4:
		var t := float(beat)
		hand_keys.append([t + 0.36, Vector2.ZERO])
		hand_keys.append([t + 0.50, Vector2(0, -4.6)])
		hand_keys.append([t + 0.64, Vector2.ZERO])
	hand_keys.append([4.0, Vector2.ZERO])
	_add_vec(anim, "BossHand:position", hand_keys)
	# 音符：每 2s 飘一波
	_add_vec(
		anim,
		"BossNotes:position",
		[
			[0.0, Vector2.ZERO],
			[0.3, Vector2.ZERO],
			[1.7, Vector2(0, -16)],
			[1.8, Vector2.ZERO],
			[2.3, Vector2.ZERO],
			[3.7, Vector2(0, -16)],
			[3.9, Vector2.ZERO],
			[4.0, Vector2.ZERO],
		]
	)
	_add_vec(
		anim,
		"BossNotes:modulate",
		_note_alpha_keys(
			[
				[0.0, 0.0],
				[0.3, 0.0],
				[0.6, 0.95],
				[1.6, 0.0],
				[2.3, 0.0],
				[2.6, 0.95],
				[3.6, 0.0],
				[4.0, 0.0],
			]
		),
		Animation.INTERPOLATION_LINEAR
	)
	return anim


static func make_tap() -> Animation:
	var anim := Animation.new()
	anim.length = TAP_LEN
	anim.loop_mode = Animation.LOOP_NONE
	_add_vec(
		anim,
		"BossHead:rotation",
		[
			[0.0, 0.0],
			[0.12, deg_to_rad(-1.6)],
			[0.4, 0.0],
		],
		Animation.INTERPOLATION_CUBIC
	)
	_add_vec(
		anim,
		"BossLyre:rotation",
		[
			[0.0, 0.0],
			[0.12, deg_to_rad(-3.5)],
			[0.3, deg_to_rad(2.0)],
			[0.55, 0.0],
		],
		Animation.INTERPOLATION_CUBIC
	)
	_add_vec(
		anim,
		"BossLyre:position",
		[
			[0.0, Vector2.ZERO],
			[0.12, Vector2(0, -3.0)],
			[0.55, Vector2.ZERO],
		]
	)
	_add_vec(
		anim,
		"BossHand:position",
		[
			[0.0, Vector2.ZERO],
			[0.10, Vector2(0, -5.0)],
			[0.22, Vector2.ZERO],
			[0.34, Vector2(0, -5.0)],
			[0.55, Vector2.ZERO],
		]
	)
	_add_vec(
		anim,
		"BossNotes:position",
		[
			[0.0, Vector2.ZERO],
			[0.1, Vector2(0, -4)],
			[0.55, Vector2(0, -18)],
		]
	)
	_add_vec(
		anim,
		"BossNotes:modulate",
		_note_alpha_keys(
			[
				[0.0, 0.0],
				[0.05, 0.0],
				[0.15, 1.0],
				[0.5, 0.0],
				[0.55, 0.0],
			]
		),
		Animation.INTERPOLATION_LINEAR
	)
	return anim


static func _note_alpha_keys(keys: Array) -> Array:
	var out: Array = []
	for k in keys:
		out.append([float(k[0]), Color(1, 1, 1, float(k[1]))])
	return out


static func _add_vec(
	anim: Animation, path: String, keys: Array, interp: int = Animation.INTERPOLATION_LINEAR
) -> void:
	var idx := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(idx, NodePath(path))
	anim.track_set_interpolation_type(idx, interp)
	for k in keys:
		anim.track_insert_key(idx, float(k[0]), k[1])


static func reset_pose(host: Control) -> void:
	## 静止姿态（golden / UiMotion 关闭）：所有动效层回原位、音符隐藏。
	if host == null:
		return
	for node_name in REST_POSE.keys():
		var n := host.get_node_or_null(NodePath(node_name)) as Control
		if n == null:
			continue
		n.position = REST_POSE[node_name]
		n.rotation = 0.0
		if node_name == "BossNotes":
			n.modulate = Color(1, 1, 1, 0)
