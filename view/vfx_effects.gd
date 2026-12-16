class_name VfxEffect
extends Node2D

## 程序化占位特效：靠 Node2D + _draw() 现场画，不引任何贴图/粒子资源。
## 只负责把「从哪打到哪」演完并 queue_free()；不读模拟状态、不改战斗数值。
## 坐标用调用方给的本地坐标（VfxPlayer 会先减去自身 global_position）。
## 有 data/vfx/<id>.json 时走配方模式：每层一个 VfxLayer 子节点，各带混合模式；
## 没有配方时退回本文件里老的硬编码画法，画面不会消失。

signal impact_fired(impact: Dictionary)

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

var kind: String = KIND_IMPACT_BURST
var from_pos := Vector2.ZERO
var to_pos := Vector2.ZERO
## 命中圆心（局部坐标）：默认就是 to_pos，有受击卡片时由 VfxPlayer 传卡片中心进来。
## 「光圈画在谁身上」只认这一个点，不认 from_pos。
var hit_pos := Vector2.ZERO
## 非空即配方模式（data/vfx/<id>.json）；空表示老的硬编码画法
var recipe: Dictionary = {}
## 命中方卡片：回弹动画只动它的 scale，播完必还原
var impact_target: Control = null

var _age := 0.0
var _phase := 0.0
var _bits: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()
var _impact_fired := false
## 受击反馈链（白闪 / 抖动 / 伤害数字）：配方声明了 hitflash 才建，随本节点一起回收
var _hit_feedback: VfxHitFeedback = null
var _squash := 1.0
var _squash_age_ms := 0.0
var _squash_back_ms := 0.0


## 构造后立刻 setup；有配方的 id 优先走配方；无配方且不在 LIFE 表里才回退 impact_burst。
## hit_global 是命中圆心（受击卡片中心）：不给就退回 to_global，绝不用出手者。
## star 是出手者星级（0 = 不知道，按 2★ 现状演）：配方本体不按星级改，播放时由 VfxTier
## 套一层乘区（射线数 / 尺寸 / 时长 / 额外冲击层），1★ 轻一下、3★ 重一层。
func setup(
	p_kind: String,
	from_global: Vector2,
	to_global: Vector2,
	hit_global: Vector2 = Vector2.INF,
	star: int = 0
) -> VfxEffect:
	var wanted := p_kind.strip_edges()
	recipe = VfxRecipe.load_recipe(wanted)
	if recipe.is_empty() and not LIFE.has(wanted):
		wanted = KIND_IMPACT_BURST
		recipe = VfxRecipe.load_recipe(wanted)
	kind = wanted
	from_pos = from_global
	to_pos = to_global
	hit_pos = to_global if hit_global == Vector2.INF else hit_global
	_rng.seed = hash("%s|%s" % [Vector2i(from_pos), Vector2i(to_pos)])
	_phase = _rng.randf() * TAU
	_bits.clear()
	for i in HEAL_BITS:
		_bits.append(
			Vector3(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-6.0, 10.0), _rng.randf())
		)
	if not recipe.is_empty():
		recipe = VfxTier.scaled_recipe(recipe, star)
	_apply_impact_offset()
	if not recipe.is_empty():
		_spawn_layers()
	return self


## 配方的 impact.offset_y 要把命中光圈挪离角色脸部；但光束终点必须跟着挪同一个量，
## 否则光圈和刀光又不同心。这里一次挪两边，绝不只挪圆心。
func _apply_impact_offset() -> void:
	var dy := VfxRecipe.impact_offset_y(recipe)
	if is_zero_approx(dy):
		return
	var shift := Vector2(0.0, dy)
	hit_pos += shift
	to_pos += shift


## 配方有几层就造几个层节点；错拍、时长、颜色、混合模式都从 JSON 来。
## 挂点只有两个：start = 出手者，hit = 受击者（hit_pos）。光圈绝不挂到出手者身上。
## link 层额外拿两端点，才能画出手→目标的连线。
func _spawn_layers() -> void:
	var arc := _arc_points()
	var facing := _toward_attacker()
	for entry in recipe.get("layers", []):
		var def: Dictionary = entry
		var layer := VfxLayer.new()
		var anchor := hit_pos if str(def.get("anchor", "start")) == "hit" else from_pos
		layer.setup(def, arc, anchor, facing)
		if str(def.get("kind", "")) == VfxLayer.KIND_LINK:
			layer.set_link_ends(from_pos, hit_pos)
		add_child(layer)


## 受击者朝向出手者的方向：护盾半环就撑在这一侧。两点重合时退到主方向的反面。
func _toward_attacker() -> Vector2:
	var delta := from_pos - hit_pos
	if delta.length_squared() <= EPSILON:
		return -dir_to_target()
	return delta.normalized()


func life_sec() -> float:
	if not recipe.is_empty():
		return float(VfxRecipe.total_ms(recipe)) / 1000.0
	return float(LIFE.get(kind, LIFE[KIND_IMPACT_BURST]))


## 配方模式下真正的层节点；回退路径返回空数组（走 _draw 老画法）。
func layers() -> Array[VfxLayer]:
	var out: Array[VfxLayer] = []
	for child in get_children():
		var layer := child as VfxLayer
		if layer != null:
			out.append(layer)
	return out


## 主方向：出手者指向目标；两点重合（命中点特效）时取右上，保证星芒不是死的。
func dir_to_target() -> Vector2:
	var delta := to_pos - from_pos
	if delta.length_squared() <= EPSILON:
		return Vector2.RIGHT.rotated(-PI * 0.25)
	return delta.normalized()


func _process(delta: float) -> void:
	_age += delta
	if _age >= life_sec():
		_release_impact_target()
		queue_free()
		return
	_tick_recipe(delta)
	queue_redraw()


## 配方模式的驱动：错拍推进每层进度；到 at_ms 触发一次冲击链。
func _tick_recipe(delta: float) -> void:
	if recipe.is_empty():
		return
	var age_ms := _age * 1000.0
	for layer in layers():
		layer.set_progress((age_ms - float(layer.start_ms)) / float(layer.life_ms))
	_tick_impact(age_ms)
	_tick_squash(delta * 1000.0)
	_tick_hit_feedback(delta * 1000.0)


func _tick_impact(age_ms: float) -> void:
	if _impact_fired:
		return
	var impact: Dictionary = recipe.get("impact", {})
	if impact.is_empty() or age_ms < float(impact.get("at_ms", 0)):
		return
	_impact_fired = true
	VfxImpact.hitstop(self, int(impact.get("hitstop_ms", 0)))
	_start_squash(float(impact.get("squash", 1.0)), int(impact.get("squash_back_ms", 120)))
	_start_hit_feedback(impact)
	impact_fired.emit(impact)


## 受击反馈链和星爆在同一个 at_ms 起跑：白闪、抖动、压扁、伤害数字是「同一下」的四个面。
func _start_hit_feedback(impact: Dictionary) -> void:
	if not VfxHitFeedback.wants(impact):
		return
	if impact_target == null or not is_instance_valid(impact_target):
		return
	_hit_feedback = VfxHitFeedback.new()
	_hit_feedback.name = "HitChain"
	add_child(_hit_feedback)
	_hit_feedback.start(impact, impact_target)


## 反馈链播完就回收（回收时会把卡片位置/颜色/数字复位），不留常驻节点。
func _tick_hit_feedback(delta_ms: float) -> void:
	if _hit_feedback == null:
		return
	_hit_feedback.advance(delta_ms)
	if _hit_feedback.is_done():
		_hit_feedback.queue_free()
		_hit_feedback = null


## 反馈链本体（测试要按帧手动推进，所以留一个读口）。
func hit_feedback() -> VfxHitFeedback:
	return _hit_feedback


## 卡片回弹：先压到配方给的 squash，再带一点过冲回到 1.0。
func _start_squash(amount: float, back_ms: int) -> void:
	if amount >= 1.0 or amount <= 0.0:
		return
	_squash = amount
	_squash_back_ms = float(maxi(back_ms, 1))
	_squash_age_ms = 0.0
	if impact_target != null and is_instance_valid(impact_target):
		impact_target.pivot_offset = impact_target.size * 0.5
		impact_target.scale = Vector2.ONE * _squash


func _tick_squash(delta_ms: float) -> void:
	if _squash_back_ms <= 0.0:
		return
	if impact_target == null or not is_instance_valid(impact_target):
		_squash_back_ms = 0.0
		return
	_squash_age_ms += delta_ms
	var p := clampf(_squash_age_ms / _squash_back_ms, 0.0, 1.0)
	## 阻尼回弹：压扁后弹回、过一次 1.0 附近的小幅回摆再定住
	var damped := pow(1.0 - p, 2.0) * cos(p * PI * 2.0)
	impact_target.scale = Vector2.ONE * (1.0 - (1.0 - _squash) * damped)
	if p >= 1.0:
		_release_impact_target()


## 无论什么原因收场（播完 / 中途被回收），卡片必须还原成正常大小。
func _release_impact_target() -> void:
	_squash_back_ms = 0.0
	_squash_age_ms = 0.0
	if impact_target == null or not is_instance_valid(impact_target):
		return
	impact_target.scale = Vector2.ONE
	impact_target.pivot_offset = Vector2.ZERO


## 提前收场：相位切走时立刻停掉并复原受击卡（缩放/轴心/抖动/歪斜/位置基准），
## 不等自然 life 结束——否则它会跨相位继续写卡片属性，收尾时把旧布局位置写回去。
func cancel() -> void:
	set_process(false)
	visible = false
	_release_impact_target()
	if _hit_feedback != null and is_instance_valid(_hit_feedback):
		_hit_feedback.release()
		_hit_feedback.queue_free()
		_hit_feedback = null
	if _impact_fired:
		VfxImpact.release()


func _exit_tree() -> void:
	_release_impact_target()
	## 特效被提前回收 / 场景销毁时，别把顿帧的时间缩放留在场上
	if _impact_fired:
		VfxImpact.release()


func _draw() -> void:
	if not recipe.is_empty():
		return
	var t := clampf(_age / life_sec(), 0.0, 1.0)
	match kind:
		KIND_SLASH_ARC:
			_draw_slash_arc(t)
		KIND_HEAL_RISE:
			_draw_heal_rise(t)
		KIND_SHIELD_PING:
			_draw_shield_ping(t)
		KIND_YAWN_PUFF:
			_draw_yawn_puff(t)
		KIND_BELLY_FLOP:
			_draw_belly_flop(t)
		_:
			_draw_impact_burst(t)


## 一道弧线斩击：沿攻击方向弯出一条弧，刀光从起点扫到终点再淡出。
func _draw_slash_arc(t: float) -> void:
	var pts := _arc_points()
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
	draw_polyline(slice, Color(COL_INK, alpha * 0.8), 10.0, true)
	draw_polyline(slice, Color(COL_SPARK, alpha), 6.5, true)
	draw_polyline(slice, Color(COL_SLASH, alpha * 0.95), 2.5, true)


## 命中点星型冲击 + 扩散环：射线从内圈炸到外圈，环同时撑开。
func _draw_impact_burst(t: float) -> void:
	var origin := to_pos
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	var alpha := 1.0 - t
	for i in BURST_RAYS:
		var angle := TAU * float(i) / float(BURST_RAYS) + _phase
		var axis := Vector2.RIGHT.rotated(angle)
		var reach := lerpf(BURST_INNER, BURST_OUTER, ease_out)
		var inner := origin + axis * (reach * 0.25)
		var outer := origin + axis * reach
		draw_line(inner, outer, Color(COL_INK, alpha * 0.8), 4.0, true)
		draw_line(inner, outer, Color(COL_SPARK, alpha), 2.4, true)
	draw_arc(origin, 6.0 + 34.0 * ease_out, 0.0, TAU, 28, Color(COL_INK, alpha * 0.75), 4.0, true)
	draw_arc(origin, 6.0 + 34.0 * ease_out, 0.0, TAU, 28, Color(COL_SPARK, alpha * 0.95), 2.2, true)
	draw_circle(origin, 2.5 + 6.0 * (1.0 - t), Color(COL_INK, alpha * 0.85))
	draw_circle(origin, 1.0 + 4.5 * (1.0 - t), Color(COL_SPARK, alpha))


## 向上飘的柔光粒子：一圈柔光打底，几颗小光点各自错拍上浮。
func _draw_heal_rise(t: float) -> void:
	var origin := to_pos
	var alpha := 1.0 - t
	for i in _bits.size():
		var bit := _bits[i]
		var own := clampf(t + (bit.z - 0.5) * 0.35, 0.0, 1.0)
		var rise := 36.0 * own
		var pos := origin + Vector2(bit.x, bit.y - rise)
		var local_alpha := alpha * (0.5 + 0.5 * bit.z)
		var radius := 3.4 + 1.8 * sin(own * PI)
		draw_circle(pos, radius + 1.5, Color(COL_INK, local_alpha * 0.7))
		draw_circle(pos, radius, Color(COL_HEAL, local_alpha))
		draw_circle(pos, radius * 0.45, Color(COL_SLASH, local_alpha * 0.9))
	draw_arc(origin, 13.0 + 10.0 * t, 0.0, TAU, 20, Color(COL_INK, alpha * 0.45), 5.0, true)
	draw_arc(origin, 13.0 + 10.0 * t, 0.0, TAU, 20, Color(COL_HEAL, alpha * 0.8), 3.0, true)


## 护盾半环 + 轻微内缩：半圆朝出手方向撑住，半径回收一点点当作「弹回」。
func _draw_shield_ping(t: float) -> void:
	var origin := to_pos
	var facing := (-dir_to_target()).angle()
	var ease_out := 1.0 - pow(1.0 - t, 2.0)
	var alpha := (1.0 - t) * 0.95
	var radius := lerpf(34.0, 26.0, ease_out)
	var half := PI * 0.5
	draw_arc(
		origin, radius, facing - half, facing + half, 24, Color(COL_INK, alpha * 0.8), 7.5, true
	)
	draw_arc(origin, radius, facing - half, facing + half, 24, Color(COL_SHIELD, alpha), 4.5, true)
	draw_arc(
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
func _draw_yawn_puff(t: float) -> void:
	var origin := from_pos
	var toward := dir_to_target()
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
		draw_circle(pos, r + 1.8, Color(COL_INK, a * 0.75))
		draw_circle(pos, r, Color(COL_YAWN, a))
		draw_circle(pos, r * 0.45, Color(COL_SLASH, a * 0.85))


## 翻肚皮装死：自身椭圆软环 + 几颗桃气上浮，强调「状态挂在自己身上」。
func _draw_belly_flop(t: float) -> void:
	var origin := to_pos
	var ease := 1.0 - pow(1.0 - t, 2.0)
	var alpha := (1.0 - t) * 0.95
	var rx := lerpf(10.0, 22.0, ease)
	var ry := lerpf(6.0, 12.0, ease)
	## 软椭圆环（用折线近似）
	var ring := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0 + _phase * 0.1
		ring.append(origin + Vector2(cos(a) * rx, sin(a) * ry))
	ring.append(ring[0])
	draw_polyline(ring, Color(COL_INK, alpha * 0.8), 5.0, true)
	draw_polyline(ring, Color(COL_BELLY, alpha), 3.0, true)
	for i in 4:
		var bit := _bits[i]
		var own := clampf(t + (bit.z - 0.5) * 0.25, 0.0, 1.0)
		var pos := origin + Vector2(bit.x * 0.6, bit.y * 0.4 - 22.0 * own)
		var r := 2.8 + 1.4 * sin(own * PI)
		draw_circle(pos, r + 1.2, Color(COL_INK, alpha * 0.6))
		draw_circle(pos, r, Color(COL_BELLY, alpha * 0.9))


## 二次贝塞尔弯出刀弧，控制点在两点的中垂方向偏移。
func _arc_points() -> PackedVector2Array:
	var gap := from_pos.distance_to(to_pos)
	var mid := (from_pos + to_pos) * 0.5
	var ctrl := mid + dir_to_target().orthogonal() * clampf(gap * 0.32, 16.0, 56.0)
	var pts := PackedVector2Array()
	for i in ARC_SAMPLES + 1:
		var s := float(i) / float(ARC_SAMPLES)
		pts.append(_quad_point(from_pos, ctrl, to_pos, s))
	return pts


static func _quad_point(a: Vector2, b: Vector2, c: Vector2, s: float) -> Vector2:
	var inv := 1.0 - s
	return a * inv * inv + b * 2.0 * inv * s + c * s * s
