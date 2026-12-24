class_name VfxEffectsDraw
extends RefCounted

## VfxEffect 的旧硬编码绘制块——从 view/vfx_effects.gd 原样迁出的纯绘制层。
## 六套特效（slash_arc / impact_burst / heal_rise / shield_ping / yawn_puff / belly_flop）
## 的取点顺序、颜色、alpha、采样数、绘制命令顺序逐字不变（同参数画同一组命令）。
## 全 static：host 为 VfxEffect 实例，动态读它的 kind / from_pos / to_pos / _phase / _bits
## 并调它的既有 helper（host.dir_to_target），绘制走 host 自己的 draw_* 画布方法；
## 不写 host: VfxEffect 也不反向引用 VfxEffect（避免 class_name 循环）。
## 分派入口（_draw）与节点生命周期 / 配方驱动 / 受击反馈链留在 vfx_effects.gd。

const KIND_SLASH_ARC := "slash_arc"
const KIND_IMPACT_BURST := "impact_burst"
const KIND_HEAL_RISE := "heal_rise"
const KIND_SHIELD_PING := "shield_ping"
const KIND_YAWN_PUFF := "yawn_puff"
const KIND_BELLY_FLOP := "belly_flop"

## 每套特效活多久（秒）——最长不到 0.8 秒，不挡玩家看下一拍
const LIFE := {
	KIND_SLASH_ARC: 0.34,
	KIND_IMPACT_BURST: 0.42,
	KIND_HEAL_RISE: 0.78,
	KIND_SHIELD_PING: 0.52,
	KIND_YAWN_PUFF: 0.72,
	KIND_BELLY_FLOP: 0.68,
}
const COL_SLASH := Color("FFF3DC")
const COL_SPARK := Color("EE8640")
const COL_HEAL := Color("9ED98A")
const COL_SHIELD := Color("7EC8C4")
const COL_YAWN := Color("F3D58A")
const COL_BELLY := Color("F0B8A0")
## 暖垫 16 的描边色：纸底上浅色特效必须压一道深底，否则整片糊掉
const COL_INK := Color("3B2A28")

const ARC_SAMPLES := 18
const BURST_RAYS := 12
const BURST_INNER := 3.0
const BURST_OUTER := 26.0
const HEAL_BITS := 8
const EPSILON := 0.0001


## 一道弧线斩击：沿攻击方向弯出一条弧，刀光从起点扫到终点再淡出。
static func _draw_slash_arc(host, t: float) -> void:
	var pts: PackedVector2Array = _arc_points(host)
	if pts.size() < 2:
		return
	var head := clampf(t * 1.7, 0.0, 1.0)
	var tail := clampf(head - 0.55, 0.0, 1.0)
	var first := int(tail * float(pts.size() - 1))
	var last := int(head * float(pts.size() - 1))
	if last <= first:
		return
	var slice := pts.slice(first, last + 1)
	var alpha := 1.0 - t
	## 纸底上先压深底再上暖橙，最后一道白只当刀锋高光
	host.draw_polyline(slice, Color(COL_INK, alpha * 0.8), 10.0, true)
	host.draw_polyline(slice, Color(COL_SPARK, alpha), 6.5, true)
	host.draw_polyline(slice, Color(COL_SLASH, alpha * 0.95), 2.5, true)


## 命中点星型冲击 + 扩散环：射线从内圈炸到外圈，环同时撑开。
static func _draw_impact_burst(host, t: float) -> void:
	var origin: Vector2 = host.to_pos
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	var alpha := 1.0 - t
	for i in BURST_RAYS:
		var angle := TAU * float(i) / float(BURST_RAYS) + float(host._phase)
		var axis := Vector2.RIGHT.rotated(angle)
		var reach := lerpf(BURST_INNER, BURST_OUTER, ease_out)
		var inner := origin + axis * (reach * 0.25)
		var outer := origin + axis * reach
		host.draw_line(inner, outer, Color(COL_INK, alpha * 0.8), 4.0, true)
		host.draw_line(inner, outer, Color(COL_SPARK, alpha), 2.4, true)
	host.draw_arc(
		origin, 6.0 + 34.0 * ease_out, 0.0, TAU, 28, Color(COL_INK, alpha * 0.75), 4.0, true
	)
	host.draw_arc(
		origin, 6.0 + 34.0 * ease_out, 0.0, TAU, 28, Color(COL_SPARK, alpha * 0.95), 2.2, true
	)
	host.draw_circle(origin, 2.5 + 6.0 * (1.0 - t), Color(COL_INK, alpha * 0.85))
	host.draw_circle(origin, 1.0 + 4.5 * (1.0 - t), Color(COL_SPARK, alpha))


## 向上飘的柔光粒子：一圈柔光打底，几颗小光点各自错拍上浮。
static func _draw_heal_rise(host, t: float) -> void:
	var origin: Vector2 = host.to_pos
	var alpha := 1.0 - t
	for i in host._bits.size():
		var bit: Vector3 = host._bits[i]
		var own := clampf(t + (bit.z - 0.5) * 0.35, 0.0, 1.0)
		var rise := 36.0 * own
		var pos := origin + Vector2(bit.x, bit.y - rise)
		var local_alpha := alpha * (0.5 + 0.5 * bit.z)
		var radius := 3.4 + 1.8 * sin(own * PI)
		host.draw_circle(pos, radius + 1.5, Color(COL_INK, local_alpha * 0.7))
		host.draw_circle(pos, radius, Color(COL_HEAL, local_alpha))
		host.draw_circle(pos, radius * 0.45, Color(COL_SLASH, local_alpha * 0.9))
	host.draw_arc(origin, 13.0 + 10.0 * t, 0.0, TAU, 20, Color(COL_INK, alpha * 0.45), 5.0, true)
	host.draw_arc(origin, 13.0 + 10.0 * t, 0.0, TAU, 20, Color(COL_HEAL, alpha * 0.8), 3.0, true)


## 护盾半环 + 轻微内缩：半圆朝出手方向撑住，半径回收一点点当作「弹回」。
static func _draw_shield_ping(host, t: float) -> void:
	var origin: Vector2 = host.to_pos
	var facing: float = (-host.dir_to_target()).angle()
	var ease_out := 1.0 - pow(1.0 - t, 2.0)
	var alpha := (1.0 - t) * 0.95
	var radius := lerpf(34.0, 26.0, ease_out)
	var half := PI * 0.5
	host.draw_arc(
		origin, radius, facing - half, facing + half, 24, Color(COL_INK, alpha * 0.8), 7.5, true
	)
	host.draw_arc(
		origin, radius, facing - half, facing + half, 24, Color(COL_SHIELD, alpha), 4.5, true
	)
	host.draw_arc(
		origin,
		radius - 5.0,
		facing - PI * 0.42,
		facing + PI * 0.42,
		20,
		Color(COL_SLASH, alpha * 0.7),
		1.5,
		true
	)


## 侧旁哈欠气点：沿攻击方向（指向犯困目标）偏出几团黄气，对齐 skill_readable。
static func _draw_yawn_puff(host, t: float) -> void:
	var origin: Vector2 = host.from_pos
	var toward: Vector2 = host.dir_to_target()
	## 气点偏在身侧，而不是正中遮脸
	var side := toward.orthogonal().normalized()
	if side.y > 0.0:
		side = -side
	var alpha := 1.0 - t
	var drift := 10.0 + 28.0 * t
	for i in 3:
		var lag := float(i) * 0.12
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		if own <= 0.0:
			continue
		var along := toward * (8.0 + float(i) * 10.0) * own
		var pos := origin + side * (14.0 + float(i) * 4.0) + along + Vector2(0, -drift * own * 0.35)
		var r := 5.0 + float(i) * 1.6 + 2.0 * sin(own * PI)
		var a := alpha * (1.0 - own * 0.35)
		host.draw_circle(pos, r + 1.8, Color(COL_INK, a * 0.75))
		host.draw_circle(pos, r, Color(COL_YAWN, a))
		host.draw_circle(pos, r * 0.45, Color(COL_SLASH, a * 0.85))


## 翻肚皮装死：自身椭圆软环 + 几颗桃气上浮，强调「状态挂在自己身上」。
static func _draw_belly_flop(host, t: float) -> void:
	var origin: Vector2 = host.to_pos
	var ease := 1.0 - pow(1.0 - t, 2.0)
	var alpha := (1.0 - t) * 0.95
	var rx := lerpf(10.0, 22.0, ease)
	var ry := lerpf(6.0, 12.0, ease)
	## 软椭圆环（用折线近似）
	var ring := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0 + float(host._phase) * 0.1
		ring.append(origin + Vector2(cos(a) * rx, sin(a) * ry))
	ring.append(ring[0])
	host.draw_polyline(ring, Color(COL_INK, alpha * 0.8), 5.0, true)
	host.draw_polyline(ring, Color(COL_BELLY, alpha), 3.0, true)
	for i in 4:
		var bit: Vector3 = host._bits[i]
		var own := clampf(t + (bit.z - 0.5) * 0.25, 0.0, 1.0)
		var pos := origin + Vector2(bit.x * 0.6, bit.y * 0.4 - 22.0 * own)
		var r := 2.8 + 1.4 * sin(own * PI)
		host.draw_circle(pos, r + 1.2, Color(COL_INK, alpha * 0.6))
		host.draw_circle(pos, r, Color(COL_BELLY, alpha * 0.9))


## 二次贝塞尔弯出刀弧，控制点在两点的中垂方向偏移。
static func _arc_points(host) -> PackedVector2Array:
	var from_pos: Vector2 = host.from_pos
	var to_pos: Vector2 = host.to_pos
	var gap := from_pos.distance_to(to_pos)
	var mid := (from_pos + to_pos) * 0.5
	var dir: Vector2 = host.dir_to_target()
	var ctrl := mid + dir.orthogonal() * clampf(gap * 0.32, 16.0, 56.0)
	var pts := PackedVector2Array()
	for i in ARC_SAMPLES + 1:
		var s := float(i) / float(ARC_SAMPLES)
		pts.append(_quad_point(from_pos, ctrl, to_pos, s))
	return pts


static func _quad_point(a: Vector2, b: Vector2, c: Vector2, s: float) -> Vector2:
	var inv := 1.0 - s
	return a * inv * inv + b * 2.0 * inv * s + c * s * s
