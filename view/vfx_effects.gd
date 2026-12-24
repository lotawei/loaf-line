class_name VfxEffect
extends Node2D

## 程序化占位特效：靠 Node2D + _draw() 现场画，不引任何贴图/粒子资源。
## 只负责把「从哪打到哪」演完并 queue_free()；不读模拟状态、不改战斗数值。
## 坐标用调用方给的本地坐标（VfxPlayer 会先减去自身 global_position）。
## 有 data/vfx/<id>.json 时走配方模式：每层一个 VfxLayer 子节点，各带混合模式；
## 没有配方时退回老的硬编码画法——绘制块已迁到 view/vfx_effects_draw.gd（VfxEffectsDraw），
## 这里只留 _draw 分派 + 同名薄委托，画面不会消失。

signal impact_fired(impact: Dictionary)

## 以下常量真值都在 view/vfx_effects_draw.gd；这里只留同名别名（既有读法不变）
const KIND_SLASH_ARC := VfxEffectsDraw.KIND_SLASH_ARC
const KIND_IMPACT_BURST := VfxEffectsDraw.KIND_IMPACT_BURST
const KIND_HEAL_RISE := VfxEffectsDraw.KIND_HEAL_RISE
const KIND_SHIELD_PING := VfxEffectsDraw.KIND_SHIELD_PING
const KIND_YAWN_PUFF := VfxEffectsDraw.KIND_YAWN_PUFF
const KIND_BELLY_FLOP := VfxEffectsDraw.KIND_BELLY_FLOP
const LIFE := VfxEffectsDraw.LIFE
const COL_SLASH := VfxEffectsDraw.COL_SLASH
const COL_SPARK := VfxEffectsDraw.COL_SPARK
const COL_HEAL := VfxEffectsDraw.COL_HEAL
const COL_SHIELD := VfxEffectsDraw.COL_SHIELD
const COL_YAWN := VfxEffectsDraw.COL_YAWN
const COL_BELLY := VfxEffectsDraw.COL_BELLY
const COL_INK := VfxEffectsDraw.COL_INK
const ARC_SAMPLES := VfxEffectsDraw.ARC_SAMPLES
const BURST_RAYS := VfxEffectsDraw.BURST_RAYS
const BURST_INNER := VfxEffectsDraw.BURST_INNER
const BURST_OUTER := VfxEffectsDraw.BURST_OUTER
const HEAL_BITS := VfxEffectsDraw.HEAL_BITS
const EPSILON := VfxEffectsDraw.EPSILON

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


## 以下 8 个同名薄委托：绘制块真实现已迁到 view/vfx_effects_draw.gd（VfxEffectsDraw），
## 既有调用路径（_draw / _spawn_layers / 测试直调）不变。
func _draw_slash_arc(t: float) -> void:
	VfxEffectsDraw._draw_slash_arc(self, t)


func _draw_impact_burst(t: float) -> void:
	VfxEffectsDraw._draw_impact_burst(self, t)


func _draw_heal_rise(t: float) -> void:
	VfxEffectsDraw._draw_heal_rise(self, t)


func _draw_shield_ping(t: float) -> void:
	VfxEffectsDraw._draw_shield_ping(self, t)


func _draw_yawn_puff(t: float) -> void:
	VfxEffectsDraw._draw_yawn_puff(self, t)


func _draw_belly_flop(t: float) -> void:
	VfxEffectsDraw._draw_belly_flop(self, t)


func _arc_points() -> PackedVector2Array:
	return VfxEffectsDraw._arc_points(self)


static func _quad_point(a: Vector2, b: Vector2, c: Vector2, s: float) -> Vector2:
	return VfxEffectsDraw._quad_point(a, b, c, s)
