class_name VfxLegacyFx
extends RefCounted

## 旧 kind 绘制的「命中块」：blade / residue / flash / burst / mote / ring / pool + _slice
## ——从 vfx_legacy_draw.gd 原样迁出的纯绘制层（按 命中块 / 符号块 拆两半的前一半）。
## 全部是扁平色块 + 确定性几何：没有贴图、没有随机数状态、没有描边；同一个 progress
## 每次都画出同一组命令（暂停冻结 / 截图可复现）。
## 全 static：host 为 vfx_layer 的宿主节点，动态读它的配方字段（progress / _origin / _alpha_from …）
## 并调它的既有 helper（host._eased）；不反向引用调用方（避免 class_name 循环）。


## 刀身：从 len_from 扫到 len_to，尾部留 trail 那么长的一条；加色三层叠出「芯亮边软」。
static func draw_sweep(host, is_residue: bool) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var head: float = lerpf(float(host._len_from), float(host._len_to), float(host._eased(t)))
	var tail: float = clampf(head - float(host._trail), 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	var width: float = lerpf(host._width_from, host._width_to, t)
	if alpha <= 0.01 or width <= 0.05:
		return
	var slice: PackedVector2Array = _slice(host, tail, head)
	if slice.size() < 2:
		return
	var color: Color = host.color
	var core_color: Color = host.core_color
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	## 外层柔光 + 主笔 + 亮芯：加色模式下自然叠成带光晕的刀光
	host.draw_polyline(slice, Color(color, alpha * glow_alpha), width * 1.9, true)
	host.draw_polyline(slice, Color(color, alpha), width, true)
	if is_residue:
		return
	host.draw_polyline(slice, Color(core_color, alpha * core_alpha), maxf(width * 0.34, 0.8), true)
	var tip: Vector2 = slice[slice.size() - 1]
	host.draw_circle(tip, maxf(width * 0.7, 1.0), Color(core_color, alpha * core_alpha))


## 命中闪光：圆心亮斑 + 更亮的内核 + 可选的扩散环，尺寸/透明度全来自配方。
static func draw_flash(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var eased: float = host._eased(t)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var glow_alpha: float = host._glow_alpha
	var radius: float = lerpf(host._radius_from, host._radius_to, eased)
	host.draw_circle(origin, radius, Color(color, alpha * glow_alpha))
	host.draw_circle(origin, radius * 0.62, Color(color, alpha * minf(glow_alpha * 1.7, 1.0)))
	host.draw_circle(
		origin,
		maxf(radius * float(host._core_scale), 1.0),
		Color(core_color, alpha * float(host._core_alpha))
	)
	var ring_alpha: float = host._ring_alpha
	if ring_alpha > 0.01:
		var ring := maxf(radius * 1.5, 2.0)
		host.draw_arc(
			origin,
			ring,
			0.0,
			TAU,
			28,
			Color(color, alpha * ring_alpha),
			maxf(float(host._ring_width) * (1.0 - t), 0.6),
			true
		)


## 星芒射线：从命中点朝 rays 个方向炸开的短线，射程按配方从内圈撑到外圈。
static func draw_burst(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var reach: float = lerpf(host._radius_from, host._radius_to, float(host._eased(t)))
	var width: float = lerpf(host._width_from, host._width_to, t)
	if reach <= 0.5 or width <= 0.05:
		return
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var phase: float = host._phase
	var rays: int = host._rays
	var inner: float = reach * float(host._inner_ratio)
	var glow := Color(color, alpha * float(host._glow_alpha))
	var core_alpha: float = host._core_alpha
	for i in rays:
		var axis := Vector2.RIGHT.rotated(TAU * float(i) / float(rays) + phase)
		var near := origin + axis * inner
		var far := origin + axis * reach
		host.draw_line(near, far, glow, maxf(width * 2.2, 1.0), true)
		host.draw_line(near, far, Color(core_color, alpha * core_alpha), width, true)


## 上浮颗粒：motes 颗光点各自错拍往上飘，散开幅度与颗粒大小都来自配方。
static func draw_mote(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var phase: float = host._phase
	var motes: int = host._motes
	var stagger: float = host._stagger
	var spread_px: float = host._spread_px
	var rise_px: float = host._rise_px
	var radius: float = lerpf(host._radius_from, host._radius_to, t)
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	for i in motes:
		var lag: float = stagger * float(i) / float(motes)
		var own: float = clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		if own <= 0.0:
			continue
		## 黄金角散布：相位固定，同一份配方每次演出来颗粒位置一致，不抖
		var sway: float = sin(float(i) * 2.399963 + phase) * spread_px
		var pos: Vector2 = origin + Vector2(sway, -rise_px * float(host._eased(own)))
		var r: float = radius * (0.55 + 0.45 * sin(own * PI))
		var a: float = alpha * (1.0 - own * 0.45)
		host.draw_circle(pos, r + 1.4, Color(color, a * glow_alpha))
		host.draw_circle(pos, r, Color(color, a))
		host.draw_circle(pos, maxf(r * 0.45, 0.8), Color(core_color, a * core_alpha))


## 弧段（半环）：只画面向出手者的一段圆弧，半径收缩/张开与张角都来自配方。
static func draw_ring(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var radius: float = lerpf(host._radius_from, host._radius_to, float(host._eased(t)))
	var width: float = lerpf(host._width_from, host._width_to, t)
	if radius <= 0.5 or width <= 0.05:
		return
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var facing: Vector2 = host.facing
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	var half: float = deg_to_rad(float(host._span_deg)) * 0.5
	var start := facing.angle() - half
	var end := facing.angle() + half
	host.draw_arc(
		origin, radius, start, end, 26, Color(color, alpha * glow_alpha), width * 2.0, true
	)
	host.draw_arc(origin, radius, start, end, 26, Color(color, alpha), width, true)
	if core_alpha <= 0.01:
		return
	host.draw_arc(
		origin,
		maxf(radius - width * 1.6, 0.5),
		facing.angle() - half * 0.86,
		facing.angle() + half * 0.86,
		22,
		Color(core_color, alpha * core_alpha),
		maxf(width * 0.4, 0.8),
		true
	)


## 软光池：≥4 层同心填充椭圆，半径非等距、alpha 逐层递减，最外层极淡——不是描边环。
static func draw_pool(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var radius: float = lerpf(host._radius_from, host._radius_to, float(host._eased(t)))
	if radius <= 0.5:
		return
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var glow_alpha: float = host._glow_alpha
	## 非等距层距：越外越疏，避免「等距环线」读成描边
	var ratios := [0.22, 0.42, 0.64, 0.82, 1.0]
	var alphas := [0.9, 0.55, 0.32, 0.14, 0.04]
	for i in ratios.size():
		var r: float = radius * float(ratios[i])
		var a: float = alpha * glow_alpha * float(alphas[i])
		if a <= 0.008:
			continue
		host.draw_circle(origin, r, Color(color, a))
	var core_r: float = maxf(radius * float(host._core_scale) * 0.55, 1.2)
	host.draw_circle(origin, core_r, Color(core_color, alpha * float(host._core_alpha)))


## 弧上 [from, to] 这一段；to 越界时夹到最后一个点，避免 slice 空掉。
static func _slice(host, from: float, to: float) -> PackedVector2Array:
	var arc: PackedVector2Array = host._arc
	if arc.size() < 2:
		return PackedVector2Array()
	var last := float(arc.size() - 1)
	var a: int = clampi(int(round(from * last)), 0, arc.size() - 1)
	var b: int = clampi(int(round(to * last)), 0, arc.size() - 1)
	if b <= a:
		return PackedVector2Array()
	return arc.slice(a, b + 1)
