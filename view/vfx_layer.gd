class_name VfxLayer
extends Node2D

## 单层特效：一层一个 CanvasItem，才可能各用各的混合模式（加色层要单独发光）。
## 这一层只认配方给的数：颜色、宽度、透明度、弧长区间、时长都不在这里写死。
## 自己不算时间：父特效每帧把 progress（0~1）推进来，负值表示还没轮到它。

const KIND_BLADE := "blade"
const KIND_FLASH := "flash"
const KIND_RESIDUE := "residue"

var kind: String = KIND_BLADE
var color := Color.WHITE
var core_color := Color.WHITE
var start_ms := 0
var life_ms := 100
var progress := -1.0
## 这一层挂在光束哪一端：start = 出手者，hit = 受击者。只影响圆心，不改画法。
var anchor := "start"

var _alpha_from := 1.0
var _alpha_to := 0.0
var _width_from := 6.0
var _width_to := 1.0
var _len_from := 0.0
var _len_to := 1.0
var _trail := 0.55
var _radius_from := 4.0
var _radius_to := 20.0
var _ring_alpha := 0.0
var _glow_alpha := 0.28
var _core_alpha := 0.9
var _core_scale := 0.3
var _ease := "out_quad"
var _arc := PackedVector2Array()
var _origin := Vector2.ZERO


## def 是 VfxRecipe.normalize() 出来的整数字段；arc 是这条刀弧的采样点（局部坐标）。
func setup(def: Dictionary, arc: PackedVector2Array, origin: Vector2) -> VfxLayer:
	kind = str(def.get("kind", KIND_BLADE))
	anchor = str(def.get("anchor", "start"))
	color = def.get("color", Color.WHITE)
	core_color = def.get("core_color", Color.WHITE)
	start_ms = int(def.get("start_ms", 0))
	life_ms = maxi(int(def.get("life_ms", 100)), 1)
	_alpha_from = float(def.get("alpha_from", 1.0))
	_alpha_to = float(def.get("alpha_to", 0.0))
	_width_from = float(def.get("width_from", 6.0))
	_width_to = float(def.get("width_to", 1.0))
	_len_from = float(def.get("len_from", 0.0))
	_len_to = float(def.get("len_to", 1.0))
	_trail = float(def.get("trail", 0.55))
	_radius_from = float(def.get("radius_from", 4.0))
	_radius_to = float(def.get("radius_to", 20.0))
	_ring_alpha = float(def.get("ring_alpha", 0.0))
	_glow_alpha = float(def.get("glow_alpha", 0.28))
	_core_alpha = float(def.get("core_alpha", 0.9))
	_core_scale = float(def.get("core_scale", 0.3))
	_ease = str(def.get("ease", "out_quad"))
	_arc = arc
	_origin = origin + Vector2(def.get("offset", Vector2.ZERO))
	name = "Layer_%s_%d" % [kind, start_ms]
	_apply_blend(str(def.get("blend", VfxRecipe.BLEND_ADD)))
	return self


## 加色混合让重叠处叠亮：纸底上才看得出「打到」的那一下发光，而不是一层糊色。
func _apply_blend(blend: String) -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = (
		CanvasItemMaterial.BLEND_MODE_ADD
		if blend == VfxRecipe.BLEND_ADD
		else CanvasItemMaterial.BLEND_MODE_MIX
	)
	material = mat


## 父特效每帧推进时间；窗口外（还没轮到 / 已经演完）就不画。
func set_progress(p: float) -> void:
	progress = p
	visible = p >= 0.0 and p <= 1.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if progress < 0.0 or progress > 1.0:
		return
	match kind:
		KIND_FLASH:
			_draw_flash()
		KIND_RESIDUE:
			_draw_sweep(true)
		_:
			_draw_sweep(false)


## 刀身：从 len_from 扫到 len_to，尾部留 trail 那么长的一条；加色三层叠出「芯亮边软」。
func _draw_sweep(is_residue: bool) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var head := lerpf(_len_from, _len_to, _eased(t))
	var tail := clampf(head - _trail, 0.0, 1.0)
	var alpha := lerpf(_alpha_from, _alpha_to, t)
	var width := lerpf(_width_from, _width_to, t)
	if alpha <= 0.01 or width <= 0.05:
		return
	var slice := _slice(tail, head)
	if slice.size() < 2:
		return
	## 外层柔光 + 主笔 + 亮芯：加色模式下自然叠成带光晕的刀光
	draw_polyline(slice, Color(color, alpha * _glow_alpha), width * 1.9, true)
	draw_polyline(slice, Color(color, alpha), width, true)
	if is_residue:
		return
	draw_polyline(slice, Color(core_color, alpha * _core_alpha), maxf(width * 0.34, 0.8), true)
	var tip := slice[slice.size() - 1]
	draw_circle(tip, maxf(width * 0.7, 1.0), Color(core_color, alpha * _core_alpha))


## 命中闪光：圆心亮斑 + 更亮的内核 + 可选的扩散环，尺寸/透明度全来自配方。
func _draw_flash() -> void:
	var t := clampf(progress, 0.0, 1.0)
	var eased := _eased(t)
	var alpha := lerpf(_alpha_from, _alpha_to, t)
	if alpha <= 0.01:
		return
	var radius := lerpf(_radius_from, _radius_to, eased)
	draw_circle(_origin, radius, Color(color, alpha * _glow_alpha))
	draw_circle(_origin, radius * 0.62, Color(color, alpha * minf(_glow_alpha * 1.7, 1.0)))
	draw_circle(_origin, maxf(radius * _core_scale, 1.0), Color(core_color, alpha * _core_alpha))
	if _ring_alpha > 0.01:
		var ring := maxf(radius * 1.5, 2.0)
		draw_arc(
			_origin,
			ring,
			0.0,
			TAU,
			28,
			Color(color, alpha * _ring_alpha),
			maxf(3.0 * (1.0 - t), 0.6),
			true
		)


## 弧上 [from, to] 这一段；to 越界时夹到最后一个点，避免 slice 空掉。
func _slice(from: float, to: float) -> PackedVector2Array:
	if _arc.size() < 2:
		return PackedVector2Array()
	var last := float(_arc.size() - 1)
	var a := clampi(int(round(from * last)), 0, _arc.size() - 1)
	var b := clampi(int(round(to * last)), 0, _arc.size() - 1)
	if b <= a:
		return PackedVector2Array()
	return _arc.slice(a, b + 1)


## 这一层最亮能画到多少（配方 alpha 乘完后的最大通道值）：峰值亮度上限测试用。
## 加色叠在浅色纸底上很容易糊成纯白，配方参数要受这个数约束。
func peak_alpha() -> float:
	var peak := _alpha_from
	peak = maxf(peak, _alpha_from * minf(_glow_alpha * 1.7, 1.0))
	peak = maxf(peak, _alpha_from * _core_alpha)
	peak = maxf(peak, _alpha_from * _ring_alpha)
	return peak


func _eased(t: float) -> float:
	match _ease:
		"linear":
			return t
		"out_cubic":
			return 1.0 - pow(1.0 - t, 3.0)
		"in_out_quad":
			return t * t * (3.0 - 2.0 * t)
		_:
			return 1.0 - pow(1.0 - t, 2.0)
