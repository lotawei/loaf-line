class_name VfxLegacyDraw
extends RefCounted

## 旧 kind 的绘制块（blade / flash / residue / burst / mote / ring / pool / link / mark /
## note / cloud / droplet / plus / bolt / dome / wedge）——从 vfx_layer.gd 原样迁出的纯绘制层。
## 全部是扁平色块 + 确定性几何：没有贴图、没有随机数状态、没有描边；同一个 progress
## 每次都画出同一组命令（暂停冻结 / 截图可复现）。
## 全 static：host 为 vfx_layer 的宿主节点，动态读它的配方字段（progress / _origin / _alpha_from …）
## 并调它的既有 helper（host._eased）；不反向引用宿主类（避免 class_name 循环），
## 分派入口（_draw）与 KIND_* 常量 + 节点生命周期留在 vfx_layer.gd。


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


## 柔光连线：出手→目标；宽度与透明度随进度收窄淡出。
static func draw_link(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var origin: Vector2 = host._origin
	var facing: Vector2 = host.facing
	var a: Vector2 = host._link_from
	var b: Vector2 = host._link_to
	if not bool(host._has_link_ends):
		a = origin
		b = origin + facing * 40.0
	if a.distance_squared_to(b) < 1.0:
		return
	var width: float = lerpf(host._width_from, host._width_to, t)
	if width <= 0.05:
		return
	var color: Color = host.color
	var core_color: Color = host.core_color
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	host.draw_line(a, b, Color(color, alpha * glow_alpha), width * 2.2, true)
	host.draw_line(a, b, Color(color, alpha), width, true)
	host.draw_line(a, b, Color(core_color, alpha * core_alpha), maxf(width * 0.35, 0.8), true)
	host.draw_circle(a, maxf(width * 0.7, 1.2), Color(core_color, alpha * core_alpha))
	host.draw_circle(b, maxf(width * 0.85, 1.4), Color(core_color, alpha * core_alpha))


## 诅咒/轮回标记：目标点上方一颗小菱形，靠填充不靠描边。
static func draw_mark(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var size: float = lerpf(host._radius_from, host._radius_to, float(host._eased(t)))
	var lift := Vector2(0.0, -18.0 - 6.0 * (1.0 - t))
	var c: Vector2 = host._origin + lift
	var color: Color = host.color
	var core_color: Color = host.core_color
	var pts := PackedVector2Array(
		[
			c + Vector2(0.0, -size),
			c + Vector2(size * 0.72, 0.0),
			c + Vector2(0.0, size),
			c + Vector2(-size * 0.72, 0.0),
		]
	)
	host.draw_colored_polygon(pts, Color(color, alpha * float(host._glow_alpha)))
	var inner := PackedVector2Array(
		[
			c + Vector2(0.0, -size * 0.55),
			c + Vector2(size * 0.4, 0.0),
			c + Vector2(0.0, size * 0.55),
			c + Vector2(-size * 0.4, 0.0),
		]
	)
	host.draw_colored_polygon(inner, Color(core_color, alpha * float(host._core_alpha)))


## 音符：茎 + 符头椭圆 + 小旗，错拍上浮——合唱类专用，绝不用星芒射线冒充。
static func draw_note(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var size: float = lerpf(host._radius_from, host._radius_to, t)
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var motes: int = host._motes
	var stagger: float = host._stagger
	var phase: float = host._phase
	var spread_px: float = host._spread_px
	var rise_px: float = host._rise_px
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	for i in motes:
		var lag: float = stagger * float(i) / float(motes)
		var own: float = clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		if own <= 0.0:
			continue
		var sway: float = sin(float(i) * 2.399963 + phase) * spread_px
		var pos: Vector2 = origin + Vector2(sway, -rise_px * float(host._eased(own)))
		var a: float = alpha * (1.0 - own * 0.4)
		var head_r: float = size * (0.7 + 0.3 * sin(own * PI))
		var stem_h: float = size * 2.4
		var stem_w: float = maxf(size * 0.22, 1.0)
		host.draw_circle(pos, head_r * 1.15, Color(color, a * glow_alpha))
		host.draw_circle(pos, head_r, Color(color, a))
		host.draw_circle(
			pos + Vector2(-head_r * 0.15, 0.0), head_r * 0.55, Color(core_color, a * core_alpha)
		)
		var stem_top := pos + Vector2(head_r * 0.55, -stem_h)
		host.draw_line(
			pos + Vector2(head_r * 0.55, -head_r * 0.2), stem_top, Color(color, a), stem_w, true
		)
		var flag := PackedVector2Array(
			[
				stem_top,
				stem_top + Vector2(size * 1.1, size * 0.35),
				stem_top + Vector2(size * 0.15, size * 0.95),
			]
		)
		host.draw_colored_polygon(flag, Color(core_color, a * core_alpha))


## 云团：3~5 个错位软椭圆叠成一团——哈欠/迷雾/埋沙，读成「气」而不是光点。
static func draw_cloud(host) -> void:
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
	var phase: float = host._phase
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	var lift := Vector2(0.0, -8.0 - 10.0 * float(host._eased(t)))
	var blobs := [
		Vector2(0.0, 0.0),
		Vector2(-radius * 0.55, radius * 0.08),
		Vector2(radius * 0.5, radius * 0.1),
		Vector2(-radius * 0.15, -radius * 0.35),
		Vector2(radius * 0.2, -radius * 0.28),
	]
	var scales := [1.0, 0.72, 0.68, 0.55, 0.5]
	var n := mini(int(host._motes), blobs.size())
	n = maxi(n, 3)
	for i in n:
		var pos: Vector2 = origin + lift + blobs[i] * (0.85 + 0.15 * sin(phase + float(i)))
		var r: float = radius * float(scales[i])
		var a: float = alpha * (0.55 - 0.06 * float(i))
		host.draw_circle(pos, r, Color(color, a * glow_alpha))
		host.draw_circle(pos, r * 0.72, Color(color, a * 0.85))
		host.draw_circle(pos, r * 0.35, Color(core_color, a * core_alpha * 0.6))


## 水滴：尖头朝下的泪滴，溅开时略外甩——湿毛巾/水花。
static func draw_droplet(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var size: float = lerpf(host._radius_from, host._radius_to, t)
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var motes: int = host._motes
	var stagger: float = host._stagger
	var spread_px: float = host._spread_px
	var rise_px: float = host._rise_px
	for i in motes:
		var lag: float = stagger * float(i) / float(motes)
		var own: float = clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		if own <= 0.0:
			continue
		var ang: float = -0.55 + 1.1 * float(i) / float(maxi(motes - 1, 1))
		var dist: float = spread_px * (0.35 + 0.65 * float(host._eased(own)))
		var pos: Vector2 = origin + Vector2(sin(ang), cos(ang) * 0.35).normalized() * dist
		pos.y += rise_px * 0.15 * own
		var a: float = alpha * (1.0 - own * 0.5)
		var s: float = size * (0.7 + 0.3 * (1.0 - own))
		var tip := pos + Vector2(0.0, s * 1.15)
		var left := pos + Vector2(-s * 0.7, -s * 0.15)
		var right := pos + Vector2(s * 0.7, -s * 0.15)
		var top := pos + Vector2(0.0, -s * 0.55)
		var pts := PackedVector2Array([tip, right, top, left])
		host.draw_colored_polygon(pts, Color(color, a * float(host._glow_alpha)))
		(
			host
			. draw_colored_polygon(
				PackedVector2Array(
					[
						pos + Vector2(0.0, s * 0.55),
						pos + Vector2(s * 0.35, 0.0),
						pos + Vector2(0.0, -s * 0.25),
						pos + Vector2(-s * 0.35, 0.0),
					]
				),
				Color(core_color, a * float(host._core_alpha))
			)
		)


## 十字：治疗上浮的 + 号，竖横两笔——绝不用圆光点冒充回血。
static func draw_plus(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var size: float = lerpf(host._radius_from, host._radius_to, t)
	var thick: float = maxf(size * 0.35, 1.4)
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var motes: int = host._motes
	var stagger: float = host._stagger
	var phase: float = host._phase
	var spread_px: float = host._spread_px
	var rise_px: float = host._rise_px
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	for i in motes:
		var lag: float = stagger * float(i) / float(motes)
		var own: float = clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		if own <= 0.0:
			continue
		var sway: float = sin(float(i) * 2.399963 + phase) * spread_px
		var pos: Vector2 = origin + Vector2(sway, -rise_px * float(host._eased(own)))
		var a: float = alpha * (1.0 - own * 0.4)
		var arm: float = size * (0.85 + 0.15 * sin(own * PI))
		host.draw_line(
			pos + Vector2(0.0, -arm),
			pos + Vector2(0.0, arm),
			Color(color, a * glow_alpha),
			thick * 1.8,
			true
		)
		host.draw_line(
			pos + Vector2(-arm, 0.0),
			pos + Vector2(arm, 0.0),
			Color(color, a * glow_alpha),
			thick * 1.8,
			true
		)
		host.draw_line(
			pos + Vector2(0.0, -arm), pos + Vector2(0.0, arm), Color(color, a), thick, true
		)
		host.draw_line(
			pos + Vector2(-arm, 0.0), pos + Vector2(arm, 0.0), Color(color, a), thick, true
		)
		host.draw_circle(pos, thick * 0.55, Color(core_color, a * core_alpha))


## 折线闪电：诅咒/讨债——短锯齿折线，不是星芒射线。
static func draw_bolt(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var reach: float = lerpf(host._radius_from, host._radius_to, float(host._eased(t)))
	var width: float = lerpf(host._width_from, host._width_to, t)
	if reach <= 1.0 or width <= 0.05:
		return
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var phase: float = host._phase
	var rays: int = host._rays
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	for i in maxi(rays, 1):
		var base_ang: float = TAU * float(i) / float(maxi(rays, 1)) + phase
		var dir := Vector2.RIGHT.rotated(base_ang)
		var perp := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array()
		var steps := 5
		for s in steps:
			var u := float(s) / float(steps - 1)
			var zig := 1.0 if s % 2 == 0 else -1.0
			pts.append(origin + dir * reach * u + perp * zig * reach * 0.18 * (1.0 - u * 0.3))
		if pts.size() < 2:
			continue
		host.draw_polyline(pts, Color(color, alpha * glow_alpha), width * 2.2, true)
		host.draw_polyline(pts, Color(core_color, alpha * core_alpha), width, true)


## 穹顶护盾：填充半椭圆泡，读成「罩住」而不是细线半环。
static func draw_dome(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var rx: float = lerpf(host._radius_from, host._radius_to, float(host._eased(t)))
	var ry: float = rx * 0.72
	if rx <= 0.5:
		return
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var pts := PackedVector2Array()
	var samples := 18
	for i in samples + 1:
		var ang := PI + PI * float(i) / float(samples)
		pts.append(origin + Vector2(cos(ang) * rx, sin(ang) * ry))
	pts.append(origin + Vector2(0.0, ry * 0.15))
	host.draw_colored_polygon(pts, Color(color, alpha * float(host._glow_alpha) * 0.85))
	var rim := PackedVector2Array()
	for i in samples + 1:
		var ang2 := PI + PI * float(i) / float(samples)
		rim.append(origin + Vector2(cos(ang2) * rx, sin(ang2) * ry))
	host.draw_polyline(
		rim,
		Color(core_color, alpha * float(host._core_alpha)),
		maxf(float(host._width_from) * 0.5, 1.5),
		true
	)


## 厚楔重击：粗扇形块从中心炸开——受击「砸一下」，区别于细星芒射线。
static func draw_wedge(host) -> void:
	var t: float = clampf(host.progress, 0.0, 1.0)
	var alpha: float = lerpf(host._alpha_from, host._alpha_to, t)
	if alpha <= 0.01:
		return
	var reach: float = lerpf(host._radius_from, host._radius_to, float(host._eased(t)))
	if reach <= 0.5:
		return
	var origin: Vector2 = host._origin
	var color: Color = host.color
	var core_color: Color = host.core_color
	var phase: float = host._phase
	var glow_alpha: float = host._glow_alpha
	var core_alpha: float = host._core_alpha
	var count := maxi(int(host._rays), 4)
	var half: float = TAU / float(count) * 0.32
	for i in count:
		var mid: float = TAU * float(i) / float(count) + phase
		var pts := PackedVector2Array(
			[
				origin,
				origin + Vector2.RIGHT.rotated(mid - half) * reach,
				origin + Vector2.RIGHT.rotated(mid + half) * reach,
			]
		)
		host.draw_colored_polygon(pts, Color(color, alpha * glow_alpha))
		(
			host
			. draw_colored_polygon(
				PackedVector2Array(
					[
						origin,
						origin + Vector2.RIGHT.rotated(mid - half * 0.45) * reach * 0.55,
						origin + Vector2.RIGHT.rotated(mid + half * 0.45) * reach * 0.55,
					]
				),
				Color(core_color, alpha * core_alpha)
			)
		)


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
