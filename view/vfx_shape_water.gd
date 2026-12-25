class_name VfxShapeWater
extends RefCounted

## 元素系水 / 冰家族的形状画法（冰晶 / 霜环 / 涟漪 / 水花 / 气泡）：扁平色块 + 确定性几何，无贴图 / 随机 / 描边。
## 从绘制入口拆出的独立家族块；入参只有 canvas 与配方字典 p，不反向引用宿主与分派层。
## 几何采样走纯函数 VfxShapeGeom（前向依赖，不复制采样表）。

const GOLDEN := VfxShapeGeom.GOLDEN
const SEGS := VfxShapeGeom.SEGS


## 冰晶：多面体碎片（两色切面）从中心飞散、旋转、缩小，带冷白高光。
static func draw_shard(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var count: int = clampi(int(p.get("motes", 6)), 1, 16)
	var stagger: float = float(p.get("stagger", 0.6))
	var spread: float = float(p.get("spread_px", 16.0))
	var rise: float = float(p.get("rise_px", 0.0))
	var phase: float = float(p.get("phase", 0.0))
	var ease_name := str(p.get("ease", "out_quad"))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	var light := color.lerp(core, 0.62)
	var dark := color.darkened(0.2)
	for i in count:
		var lag := stagger * float(i) / float(count)
		if t < lag:
			continue
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		var ang := -PI * 0.5 + TAU * float(i) / float(count)
		ang += (_fpos(i + 2, phase) - 0.5) * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		var dist := spread * (0.22 + 0.78 * _ease(own, ease_name))
		dist *= 0.8 + 0.3 * _fpos(i + 5, phase)
		var pos := origin + dir * dist
		pos += Vector2(0.0, -rise * 0.4 * own + 14.0 * own * own)
		var size := lerpf(float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), own)
		size *= 0.8 + 0.3 * _fpos(i + 7, phase)
		if size <= 0.4:
			continue
		var spin := 2.2 + 1.6 * _fpos(i + 4, phase)
		if i % 2 != 0:
			spin = -spin
		var rot := float(i) * 1.7 + phase + own * spin
		var length := size * 1.55
		var width := size * 0.78
		var axis := Vector2(cos(rot), sin(rot))
		var side := Vector2(-axis.y, axis.x)
		var tip := pos + axis * length
		var base := pos - axis * length * 0.72
		var s1 := pos + side * width + axis * length * 0.12
		var s2 := pos - side * width * (0.75 + 0.25 * _fpos(i, phase))
		s2 += axis * length * 0.05
		var a := alpha * (1.0 - own * 0.45)
		canvas.draw_colored_polygon(PackedVector2Array([tip, s1, base, s2]), Color(dark, a * 0.78))
		canvas.draw_colored_polygon(PackedVector2Array([tip, s2, base]), Color(light, a * 0.9))
		if core_alpha > 0.01:
			var glint := tip.lerp(pos, 0.25).lerp(s1, 0.35)
			var glint_pts := PackedVector2Array([tip, glint, tip.lerp(pos, 0.45)])
			canvas.draw_colored_polygon(glint_pts, Color(core, a * core_alpha * 0.55))


## 霜环：贴地压扁的冷色扩散环 + 环边冰尘小星屑。
static func draw_frost_ring(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var flatten: float = float(p.get("flatten", 0.45))
	var ease_name := str(p.get("ease", "out_quad"))
	var radius: float = lerpf(
		float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), _ease(t, ease_name)
	)
	if radius <= 0.5:
		return
	var width: float = maxf(
		lerpf(float(p.get("width_from", 6.0)), float(p.get("width_to", 1.0)), t), 0.6
	)
	var glow: float = float(p.get("glow_alpha", 0.28))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	var ring := _ellipse_points(origin, radius, radius * flatten, 28)
	ring.append(ring[0])
	canvas.draw_polyline(ring, Color(color, alpha * glow), width * 2.4, true)
	canvas.draw_polyline(ring, Color(color, alpha), width, true)
	if core_alpha > 0.01:
		var inner_r := maxf(radius - width * 1.6, 0.5)
		var inner := _ellipse_points(origin, inner_r, inner_r * flatten, 26)
		inner.append(inner[0])
		canvas.draw_polyline(inner, Color(core, alpha * core_alpha), maxf(width * 0.45, 0.7), true)
	var dust: int = clampi(int(p.get("motes", 6)), 1, 16)
	var rise: float = float(p.get("rise_px", 0.0))
	var phase: float = float(p.get("phase", 0.0))
	for i in dust:
		var ang := TAU * float(i) / float(dust) + phase + _fpos(i, phase) * 0.5
		var rr := radius * (0.82 + 0.38 * _fpos(i + 3, phase))
		var pos := origin + Vector2(cos(ang) * rr, sin(ang) * rr * flatten)
		pos.y -= rise * 0.18 * t * (0.4 + 0.6 * _fpos(i + 6, phase))
		var sz := lerpf(3.2, 1.2, t) * (0.7 + 0.6 * _fpos(i + 8, phase))
		var a := alpha * (1.0 - t * 0.5) * (0.65 + 0.35 * sin(t * 16.0 + float(i) * 2.1))
		if a <= 0.02:
			continue
		canvas.draw_circle(pos, sz * 1.8, Color(color, a * glow))
		var star := _star_points(pos, sz * 1.5, sz * 0.5, 4, float(i) + phase)
		canvas.draw_colored_polygon(star, Color(core, a * maxf(core_alpha, 0.4)))


## 水波纹：多圈同心椭圆环错拍外扩淡出（flatten 压扁成地面透视）。
static func draw_ripple(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var flatten: float = float(p.get("flatten", 0.45))
	var rings: int = clampi(int(p.get("motes", 3)), 1, 6)
	var stagger: float = float(p.get("stagger", 0.6))
	var ease_name := str(p.get("ease", "out_quad"))
	var glow: float = float(p.get("glow_alpha", 0.28))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	for i in rings:
		var lag := stagger * float(i) / float(rings)
		if t < lag:
			continue
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		var radius: float = lerpf(
			float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), _ease(own, ease_name)
		)
		if radius <= 0.5:
			continue
		var a := alpha * (1.0 - own * 0.75)
		var width: float = maxf(
			lerpf(float(p.get("width_from", 6.0)), float(p.get("width_to", 1.0)), own), 0.6
		)
		var ring := _ellipse_points(origin, radius, radius * flatten, 28)
		var disc := _ellipse_points(origin, radius * 0.96, radius * 0.96 * flatten, 28)
		canvas.draw_colored_polygon(disc, Color(color, a * 0.14))
		ring.append(ring[0])
		canvas.draw_polyline(ring, Color(color, a * glow), width * 2.2, true)
		canvas.draw_polyline(ring, Color(color, a), width, true)
		if core_alpha > 0.01:
			var inner := _ellipse_points(
				origin, maxf(radius * 0.82, 0.4), maxf(radius * 0.82, 0.4) * flatten, 24
			)
			inner.append(inner[0])
			canvas.draw_polyline(
				inner, Color(core, a * core_alpha * 0.55), maxf(width * 0.45, 0.7), true
			)


## 水花：小水滴沿抛物弧飞溅，带拖尾与高光。
static func draw_splash(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var count: int = clampi(int(p.get("motes", 6)), 1, 16)
	var stagger: float = float(p.get("stagger", 0.6))
	var spread: float = float(p.get("spread_px", 16.0))
	var apex: float = float(p.get("rise_px", 36.0))
	var phase: float = float(p.get("phase", 0.0))
	var glow: float = float(p.get("glow_alpha", 0.28))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	for i in count:
		var lag := stagger * float(i) / float(count)
		if t < lag:
			continue
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		var u := 0.0
		if count > 1:
			u = float(i) / float(count - 1) * 2.0 - 1.0
		var dirx := u * 0.9 + (_fpos(i + 2, phase) - 0.5) * 0.35
		var height := apex * (0.75 + 0.35 * _fpos(i + 5, phase))
		var pos := _splash_pos(origin, dirx, spread, height, own)
		var prev := _splash_pos(origin, dirx, spread, height, maxf(own - 0.12, 0.0))
		var size := maxf(
			lerpf(float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), own), 0.5
		)
		var a := alpha * (1.0 - own * 0.55)
		canvas.draw_line(prev, pos, Color(color, a * glow), size * 1.1, true)
		canvas.draw_line(prev.lerp(pos, 0.4), pos, Color(color, a * 0.75), size * 0.75, true)
		canvas.draw_circle(pos, size * 1.6, Color(color, a * glow * 0.7))
		## 水滴沿速度方向拉长的泪滴形，而不是小圆点
		var vel := pos - prev
		var dir := vel.normalized() if vel.length() > 0.01 else Vector2.UP
		var side := Vector2(-dir.y, dir.x)
		var tip := pos + dir * size * 1.15
		var back := pos - dir * size * 0.65
		var p1 := pos - dir * size * 0.15 + side * size * 0.82
		var p2 := pos - dir * size * 0.15 - side * size * 0.82
		canvas.draw_colored_polygon(PackedVector2Array([tip, p1, back, p2]), Color(color, a))
		if core_alpha > 0.01:
			var hi := pos - dir * size * 0.18 + Vector2(-size * 0.2, -size * 0.22)
			canvas.draw_circle(hi, maxf(size * 0.32, 0.5), Color(core, a * core_alpha))


## 气泡：上升膨胀，末段炸成圆环 + 四散小点。
static func draw_bubble(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.3))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var count: int = clampi(int(p.get("motes", 5)), 1, 16)
	var stagger: float = float(p.get("stagger", 0.5))
	var spread: float = float(p.get("spread_px", 16.0))
	var rise: float = float(p.get("rise_px", 36.0))
	var phase: float = float(p.get("phase", 0.0))
	var ease_name := str(p.get("ease", "out_quad"))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	var r_from: float = float(p.get("radius_from", 4.0))
	var r_to: float = float(p.get("radius_to", 20.0))
	for i in count:
		var lag := stagger * float(i) / float(count)
		if t < lag:
			continue
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		var h1 := _fpos(i + 4, phase)
		var h2 := _fpos(i + 9, phase)
		var grow := clampf(own / 0.78, 0.0, 1.0)
		var travel := _ease(grow, ease_name)
		var x := origin.x + (h1 - 0.5) * 2.0 * spread
		x += sin(own * TAU * 1.2 + float(i) * 1.7 + phase) * spread * 0.22
		var y := origin.y - rise * travel - h2 * 8.0
		var pos := Vector2(x, y)
		var radius: float = lerpf(r_from, r_to, travel)
		radius *= 0.75 + 0.5 * minf(own / 0.3, 1.0)
		var a := alpha * (1.0 - own * 0.35)
		if own < 0.78:
			## 中空泡泡：更暗的内胆 + 亮色圆环 + 上缘高光边 + 左上高光（mix 混色下也读得出泡泡）
			var dark := color.darkened(0.42)
			canvas.draw_circle(pos, radius, Color(dark, a * 0.44))
			var rim := _ellipse_points(pos, radius, radius, 18)
			rim.append(rim[0])
			canvas.draw_polyline(rim, Color(color, a * 0.9), maxf(radius * 0.18, 1.0), true)
			if core_alpha > 0.01:
				## 上缘高光边：沿左上弧的一道亮边，让泡泡在亮底上也有轮廓
				var edge := PackedVector2Array()
				for k in 9:
					var ea := PI + PI * 0.5 * float(k) / 8.0
					edge.append(pos + Vector2(cos(ea), sin(ea)) * radius * 0.93)
				canvas.draw_polyline(
					edge, Color(core, a * core_alpha * 0.8), maxf(radius * 0.13, 0.8), true
				)
				var hi := pos + Vector2(-radius * 0.34, -radius * 0.34)
				var hi_pts := _ellipse_points(hi, radius * 0.3, radius * 0.2, 10)
				canvas.draw_colored_polygon(hi_pts, Color(core, a * core_alpha * 0.95))
				var dot := pos + Vector2(radius * 0.36, radius * 0.34)
				canvas.draw_circle(dot, maxf(radius * 0.13, 0.6), Color(core, a * core_alpha * 0.6))
		else:
			var pop := clampf((own - 0.78) / 0.22, 0.0, 1.0)
			var pr := radius * (1.0 + 0.85 * pop)
			var ring := _ellipse_points(pos, pr, pr * 0.92, 16)
			ring.append(ring[0])
			var width: float = maxf(
				lerpf(float(p.get("width_from", 3.0)), float(p.get("width_to", 1.0)), pop), 0.6
			)
			canvas.draw_polyline(ring, Color(color, a * (1.0 - pop) * 1.1), width, true)
			if core_alpha <= 0.01:
				continue
			for k in 4:
				var ang := TAU * float(k) / 4.0 + phase + float(i)
				var drop := pos + Vector2(cos(ang), sin(ang)) * pr * (0.85 + 0.25 * pop)
				var da := a * core_alpha * (1.0 - pop)
				canvas.draw_circle(drop, maxf(radius * 0.16 * (1.0 - pop), 0.5), Color(core, da))


static func _splash_pos(o: Vector2, dirx: float, spread: float, apex: float, own: float) -> Vector2:
	return VfxShapeGeom.splash_pos(o, dirx, spread, apex, own)


static func _ellipse_points(c: Vector2, rx: float, ry: float, segs: int = 24) -> PackedVector2Array:
	return VfxShapeGeom.ellipse_points(c, rx, ry, segs)


static func _star_points(c: Vector2, o: float, i: float, n: int, rot: float) -> PackedVector2Array:
	return VfxShapeGeom.star_points(c, o, i, n, rot)


static func _fpos(i: int, salt: float) -> float:
	return VfxShapeGeom.fpos(i, salt)


static func _ease(t: float, mode: String) -> float:
	return VfxShapeGeom.ease(t, mode)
