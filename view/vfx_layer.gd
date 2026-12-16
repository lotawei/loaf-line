class_name VfxLayer
extends Node2D

## 单层特效：一层一个 CanvasItem，才可能各用各的混合模式（加色层要单独发光）。
## 这一层只认配方给的数：颜色、宽度、透明度、弧长区间、时长都不在这里写死。
## 自己不算时间：父特效每帧把 progress（0~1）推进来，负值表示还没轮到它。

const KIND_BLADE := "blade"
const KIND_FLASH := "flash"
const KIND_RESIDUE := "residue"
## 星芒射线：命中点向外炸开的一圈短线，数量/射程来自配方
const KIND_BURST := "burst"
## 上浮颗粒：几颗错拍飘起来的光点，治疗/增益用
const KIND_MOTE := "mote"
## 弧段：只画一段（不是整圈）的环，护盾半环用
const KIND_RING := "ring"
## 软光池：多层同心填充椭圆，亮度沿半径单调衰减——AOE 告诉用，禁止描边环
const KIND_POOL := "pool"
## 连线：出手→目标的柔光带，链接/邻格告诉用
const KIND_LINK := "link"
## 标记：目标点上一颗小菱形/六角，诅咒/轮回类用
const KIND_MARK := "mark"

var kind: String = KIND_BLADE
var color := Color.WHITE
var core_color := Color.WHITE
var start_ms := 0
var life_ms := 100
var progress := -1.0
## 这一层挂在光束哪一端：start = 出手者，hit = 受击者。只影响圆心，不改画法。
var anchor := "start"
## 受击者朝出手者的方向：护盾半环就撑在这一侧。默认朝右，不被数据带歪也不报错。
var facing := Vector2.RIGHT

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
var _ring_width := 3.0
var _glow_alpha := 0.28
var _core_alpha := 0.9
var _core_scale := 0.3
var _ease := "out_quad"
var _rays := 12
var _inner_ratio := 0.3
var _motes := 6
var _rise_px := 36.0
var _spread_px := 16.0
var _stagger := 0.6
var _span_deg := 180.0
var _arc := PackedVector2Array()
var _origin := Vector2.ZERO
## link 层两端（局部坐标）；未设置时退回 origin→origin+facing*40
var _link_from := Vector2.ZERO
var _link_to := Vector2.ZERO
var _has_link_ends := false
## 每层固定的相位：同一份配方每次演出来都长一样，射线/颗粒位置不做随机漂移
var _phase := 0.0


## def 是 VfxRecipe.normalize() 出来的整数字段；arc 是这条刀弧的采样点（局部坐标）。
## facing 是受击者朝出手者的方向，只有弧段层认它。
func setup(
	def: Dictionary, arc: PackedVector2Array, origin: Vector2, p_facing: Vector2 = Vector2.RIGHT
) -> VfxLayer:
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
	_ring_width = float(def.get("ring_width", 3.0))
	_glow_alpha = float(def.get("glow_alpha", 0.28))
	_core_alpha = float(def.get("core_alpha", 0.9))
	_core_scale = float(def.get("core_scale", 0.3))
	_ease = str(def.get("ease", "out_quad"))
	_rays = int(def.get("rays", 12))
	_inner_ratio = float(def.get("inner_ratio", 0.3))
	_motes = maxi(int(def.get("motes", 6)), 1)
	_rise_px = float(def.get("rise_px", 36.0))
	_spread_px = float(def.get("spread_px", 16.0))
	_stagger = float(def.get("stagger", 0.6))
	_span_deg = float(def.get("span_deg", 180.0))
	facing = p_facing.normalized() if p_facing.length() > 0.001 else Vector2.RIGHT
	_phase = float(start_ms) * 0.017
	_arc = arc
	_origin = origin + Vector2(def.get("offset", Vector2.ZERO))
	name = "Layer_%s_%d" % [kind, start_ms]
	_apply_blend(str(def.get("blend", VfxRecipe.BLEND_ADD)))
	return self


## 连线层专用：两端都定好再画，避免只认一个 anchor 画成短残段。
func set_link_ends(from_local: Vector2, to_local: Vector2) -> void:
	_link_from = from_local
	_link_to = to_local
	_has_link_ends = true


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
		KIND_BURST:
			_draw_burst()
		KIND_MOTE:
			_draw_mote()
		KIND_RING:
			_draw_ring()
		KIND_POOL:
			_draw_pool()
		KIND_LINK:
			_draw_link()
		KIND_MARK:
			_draw_mark()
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
			maxf(_ring_width * (1.0 - t), 0.6),
			true
		)


## 星芒射线：从命中点朝 rays 个方向炸开的短线，射程按配方从内圈撑到外圈。
func _draw_burst() -> void:
	var t := clampf(progress, 0.0, 1.0)
	var alpha := lerpf(_alpha_from, _alpha_to, t)
	if alpha <= 0.01:
		return
	var reach := lerpf(_radius_from, _radius_to, _eased(t))
	var width := lerpf(_width_from, _width_to, t)
	if reach <= 0.5 or width <= 0.05:
		return
	var inner := reach * _inner_ratio
	var glow := Color(color, alpha * _glow_alpha)
	for i in _rays:
		var axis := Vector2.RIGHT.rotated(TAU * float(i) / float(_rays) + _phase)
		var near := _origin + axis * inner
		var far := _origin + axis * reach
		draw_line(near, far, glow, maxf(width * 2.2, 1.0), true)
		draw_line(near, far, Color(core_color, alpha * _core_alpha), width, true)


## 上浮颗粒：motes 颗光点各自错拍往上飘，散开幅度与颗粒大小都来自配方。
func _draw_mote() -> void:
	var t := clampf(progress, 0.0, 1.0)
	var alpha := lerpf(_alpha_from, _alpha_to, t)
	if alpha <= 0.01:
		return
	var radius := lerpf(_radius_from, _radius_to, t)
	for i in _motes:
		var lag := _stagger * float(i) / float(_motes)
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		if own <= 0.0:
			continue
		## 黄金角散布：相位固定，同一份配方每次演出来颗粒位置一致，不抖
		var sway := sin(float(i) * 2.399963 + _phase) * _spread_px
		var pos := _origin + Vector2(sway, -_rise_px * _eased(own))
		var r := radius * (0.55 + 0.45 * sin(own * PI))
		var a := alpha * (1.0 - own * 0.45)
		draw_circle(pos, r + 1.4, Color(color, a * _glow_alpha))
		draw_circle(pos, r, Color(color, a))
		draw_circle(pos, maxf(r * 0.45, 0.8), Color(core_color, a * _core_alpha))


## 弧段（半环）：只画面向出手者的一段圆弧，半径收缩/张开与张角都来自配方。
func _draw_ring() -> void:
	var t := clampf(progress, 0.0, 1.0)
	var alpha := lerpf(_alpha_from, _alpha_to, t)
	if alpha <= 0.01:
		return
	var radius := lerpf(_radius_from, _radius_to, _eased(t))
	var width := lerpf(_width_from, _width_to, t)
	if radius <= 0.5 or width <= 0.05:
		return
	var half := deg_to_rad(_span_deg) * 0.5
	var start := facing.angle() - half
	var end := facing.angle() + half
	draw_arc(_origin, radius, start, end, 26, Color(color, alpha * _glow_alpha), width * 2.0, true)
	draw_arc(_origin, radius, start, end, 26, Color(color, alpha), width, true)
	if _core_alpha <= 0.01:
		return
	draw_arc(
		_origin,
		maxf(radius - width * 1.6, 0.5),
		facing.angle() - half * 0.86,
		facing.angle() + half * 0.86,
		22,
		Color(core_color, alpha * _core_alpha),
		maxf(width * 0.4, 0.8),
		true
	)


## 软光池：≥4 层同心填充椭圆，半径非等距、alpha 逐层递减，最外层极淡——不是描边环。
func _draw_pool() -> void:
	var t := clampf(progress, 0.0, 1.0)
	var alpha := lerpf(_alpha_from, _alpha_to, t)
	if alpha <= 0.01:
		return
	var radius := lerpf(_radius_from, _radius_to, _eased(t))
	if radius <= 0.5:
		return
	## 非等距层距：越外越疏，避免「等距环线」读成描边
	var ratios := [0.22, 0.42, 0.64, 0.82, 1.0]
	var alphas := [0.9, 0.55, 0.32, 0.14, 0.04]
	for i in ratios.size():
		var r := radius * float(ratios[i])
		var a := alpha * _glow_alpha * float(alphas[i])
		if a <= 0.008:
			continue
		draw_circle(_origin, r, Color(color, a))
	var core_r := maxf(radius * _core_scale * 0.55, 1.2)
	draw_circle(_origin, core_r, Color(core_color, alpha * _core_alpha))


## 柔光连线：出手→目标；宽度与透明度随进度收窄淡出。
func _draw_link() -> void:
	var t := clampf(progress, 0.0, 1.0)
	var alpha := lerpf(_alpha_from, _alpha_to, t)
	if alpha <= 0.01:
		return
	var a := _link_from
	var b := _link_to
	if not _has_link_ends:
		a = _origin
		b = _origin + facing * 40.0
	if a.distance_squared_to(b) < 1.0:
		return
	var width := lerpf(_width_from, _width_to, t)
	if width <= 0.05:
		return
	draw_line(a, b, Color(color, alpha * _glow_alpha), width * 2.2, true)
	draw_line(a, b, Color(color, alpha), width, true)
	draw_line(a, b, Color(core_color, alpha * _core_alpha), maxf(width * 0.35, 0.8), true)
	draw_circle(a, maxf(width * 0.7, 1.2), Color(core_color, alpha * _core_alpha))
	draw_circle(b, maxf(width * 0.85, 1.4), Color(core_color, alpha * _core_alpha))


## 诅咒/轮回标记：目标点上方一颗小菱形，靠填充不靠描边。
func _draw_mark() -> void:
	var t := clampf(progress, 0.0, 1.0)
	var alpha := lerpf(_alpha_from, _alpha_to, t)
	if alpha <= 0.01:
		return
	var size := lerpf(_radius_from, _radius_to, _eased(t))
	var lift := Vector2(0.0, -18.0 - 6.0 * (1.0 - t))
	var c := _origin + lift
	var pts := PackedVector2Array(
		[
			c + Vector2(0.0, -size),
			c + Vector2(size * 0.72, 0.0),
			c + Vector2(0.0, size),
			c + Vector2(-size * 0.72, 0.0),
		]
	)
	draw_colored_polygon(pts, Color(color, alpha * _glow_alpha))
	var inner := PackedVector2Array(
		[
			c + Vector2(0.0, -size * 0.55),
			c + Vector2(size * 0.4, 0.0),
			c + Vector2(0.0, size * 0.55),
			c + Vector2(-size * 0.4, 0.0),
		]
	)
	draw_colored_polygon(inner, Color(core_color, alpha * _core_alpha))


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
