class_name VfxShapes
extends RefCounted

## 元素系语义粒子的程序化画法（冰 / 水 / 火 / 烟 / 雾 / 毒 / 眩晕）。
## 全部是扁平色块 + 确定性几何：没有贴图、没有随机数状态、没有描边；
## 同一个 progress 每次都画出同一组命令（暂停冻结 / 截图可复现）。
## 参数全部来自 VfxLayer 打包的配方字典 p（颜色 / 尺寸 / 数量 / 时长都在 JSON）。
## canvas 只要求实现 draw_circle / draw_colored_polygon / draw_polyline / draw_line，
## 测试可以塞一个记录调用的假画布进来验形状与 NaN。

const GOLDEN := 2.399963
const SEGS := 24
const ELEMENT_KINDS := [
	"flame",
	"ember",
	"shard",
	"frost_ring",
	"ripple",
	"splash",
	"smoke",
	"miasma",
	"bubble",
	"dizzy",
	"mist",
]


static func is_element_kind(kind: String) -> bool:
	return ELEMENT_KINDS.has(kind)


static func draw_kind(kind: String, canvas, p: Dictionary) -> void:
	match kind:
		"flame":
			draw_flame(canvas, p)
		"ember":
			draw_ember(canvas, p)
		"shard":
			draw_shard(canvas, p)
		"frost_ring":
			draw_frost_ring(canvas, p)
		"ripple":
			draw_ripple(canvas, p)
		"splash":
			draw_splash(canvas, p)
		"smoke":
			draw_smoke(canvas, p)
		"miasma":
			draw_miasma(canvas, p)
		"bubble":
			draw_bubble(canvas, p)
		"dizzy":
			draw_dizzy(canvas, p)
		"mist":
			draw_mist(canvas, p)


## 火舌：外橙红 → 中橙 → 芯亮黄白三层叶形火舌，逐帧轻摆 / 缩短 / 倾斜。
static func draw_flame(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var mid: Color = color.lerp(core, 0.5)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var eased := _ease(t, str(p.get("ease", "out_quad")))
	var width: float = lerpf(
		float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), eased
	)
	var height: float = float(p.get("rise_px", 36.0)) * (0.35 + 0.65 * eased)
	var count: int = clampi(int(p.get("lobes", 3)), 1, 6)
	var spread: float = float(p.get("spread_px", 16.0))
	var phase: float = float(p.get("phase", 0.0))
	if width <= 0.2 or height <= 0.5:
		return
	var layers := [
		{"color": color, "h": 1.0, "w": 1.0, "a": 0.82},
		{"color": mid, "h": 0.72, "w": 0.64, "a": 0.9},
		{"color": core, "h": 0.44, "w": 0.36, "a": 0.95},
	]
	var base_y := origin.y + height * 0.12
	for i in count:
		var u := 0.0
		if count > 1:
			u = float(i) / float(count - 1) * 2.0 - 1.0
		var seed := phase + float(i) * 1.37
		var sway := sin(t * 9.0 + seed) * spread * 0.55
		var flick := 1.0 + 0.1 * sin(t * 21.0 + seed * 2.0) - 0.15 * t
		var skew := sin(t * 13.0 + seed * 0.7) * 0.16 + u * 0.1
		var cx := origin.x + u * width * 0.78 + sway * 0.5
		var h_i := height * (0.72 + 0.28 * _fpos(i + 3, phase)) * flick
		var w_i := width * (0.5 - 0.1 * absf(u)) * (0.85 + 0.15 * sin(t * 17.0 + seed))
		for layer in layers:
			var lh: float = h_i * float(layer.h)
			var lw: float = w_i * float(layer.w)
			if lh <= 0.5 or lw <= 0.3:
				continue
			var base := Vector2(cx, base_y - (1.0 - float(layer.h)) * height * 0.05)
			var pts := _tongue_points(base, lw, lh, skew)
			canvas.draw_colored_polygon(pts, Color(layer.color, alpha * float(layer.a)))


## 火星 / 星屑：小亮点错拍上飘、左右摇摆、闪烁，大颗带十字星芒。
static func draw_ember(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var count: int = maxi(int(p.get("motes", 6)), 1)
	var stagger: float = float(p.get("stagger", 0.6))
	var spread: float = float(p.get("spread_px", 16.0))
	var rise: float = float(p.get("rise_px", 36.0))
	var phase: float = float(p.get("phase", 0.0))
	var ease_name := str(p.get("ease", "out_quad"))
	var glow: float = float(p.get("glow_alpha", 0.28))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	for i in count:
		var lag := stagger * float(i) / float(count)
		if t < lag:
			continue
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		var h1 := _fpos(i + 1, phase)
		var h2 := _fpos(i + 9, phase)
		var x0 := (h1 - 0.5) * 2.0 * spread
		var sway := sin(own * TAU * 1.3 + float(i) * 1.9 + phase) * spread * 0.35
		var lift := rise * _ease(own, ease_name) * (0.7 + 0.5 * h2)
		var pos := origin + Vector2(x0 + sway, -lift)
		var size := maxf(
			lerpf(float(p.get("radius_from", 4.0)), float(p.get("radius_to", 2.0)), own), 0.4
		)
		var twinkle := 0.55 + 0.45 * sin(own * PI * 3.0 + float(i) * 2.3 + phase)
		var a := alpha * (1.0 - own * 0.65) * maxf(twinkle, 0.25)
		canvas.draw_circle(pos, size * 2.2, Color(color, a * glow))
		canvas.draw_circle(pos, size, Color(color, a))
		if core_alpha <= 0.01:
			continue
		canvas.draw_circle(pos, maxf(size * 0.42, 0.6), Color(core, a * core_alpha))
		if size >= 2.2:
			var arm := size * 2.4
			var w := maxf(size * 0.32, 0.8)
			var glint := Color(core, a * core_alpha * 0.7)
			canvas.draw_line(pos + Vector2(-arm, 0.0), pos + Vector2(arm, 0.0), glint, w, true)
			canvas.draw_line(pos + Vector2(0.0, -arm), pos + Vector2(0.0, arm), glint, w, true)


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


## 烟团：多团错拍、每团多瓣不规则软块上升 + 扩散 + 渐淡。
static func draw_smoke(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var count: int = clampi(int(p.get("motes", 3)), 1, 16)
	var stagger: float = float(p.get("stagger", 0.6))
	var spread: float = float(p.get("spread_px", 16.0))
	var rise: float = float(p.get("rise_px", 36.0))
	var drift: float = float(p.get("drift_x", 0.0))
	var phase: float = float(p.get("phase", 0.0))
	var ease_name := str(p.get("ease", "out_quad"))
	for i in count:
		var lag := stagger * float(i) / float(count)
		if t < lag:
			continue
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		var travel := _ease(own, ease_name)
		var h1 := _fpos(i + 3, phase)
		var h2 := _fpos(i + 7, phase)
		var lateral := (h1 - 0.5) * 2.0 * spread + sin(own * PI + float(i)) * 4.0
		var center := origin + Vector2(drift * travel + lateral, -rise * travel - h2 * 6.0)
		var radius: float = lerpf(
			float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), travel
		)
		radius *= 0.82 + 0.28 * h2
		var a := alpha * (1.0 - own * 0.72)
		if i > 0:
			a *= 0.75
		_puff(canvas, p, center, radius, a, phase + float(i) * 2.1 + own * 0.5)


## 毒雾：贴地压扁的不规则暗雾团向四周漫开（黄绿 / 紫绿由配方配）。
static func draw_miasma(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var count: int = clampi(int(p.get("motes", 3)), 1, 16)
	var lobes: int = clampi(int(p.get("lobes", 4)), 1, 8)
	var stagger: float = float(p.get("stagger", 0.6))
	var spread: float = float(p.get("spread_px", 16.0))
	var rise: float = float(p.get("rise_px", 36.0))
	var drift: float = float(p.get("drift_x", 0.0))
	var flatten: float = float(p.get("flatten", 0.45))
	var phase: float = float(p.get("phase", 0.0))
	var ease_name := str(p.get("ease", "out_quad"))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	for i in count:
		var lag := stagger * float(i) / float(count)
		if t < lag:
			continue
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		var travel := _ease(own, ease_name)
		var base_ang := TAU * float(i) / float(count) + phase
		var out := spread * travel * 0.72
		var center := origin
		center += Vector2(cos(base_ang) * out + drift * travel, sin(base_ang) * out * flatten)
		center.y -= rise * travel
		var radius: float = lerpf(
			float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), travel
		)
		radius *= 0.75 + 0.35 * _fpos(i + 2, phase)
		var a := alpha * (1.0 - own * 0.7)
		for k in lobes:
			var hk := _fpos(k + i * 3 + 1, phase)
			var ang := TAU * float(k) / float(lobes) + phase + float(i) + travel * 0.4
			var off := radius * (0.42 + 0.25 * hk)
			var c := center + Vector2(cos(ang) * off, sin(ang) * off * flatten * 1.3)
			var r := radius * (0.5 + 0.25 * hk)
			if k == 0:
				r += radius * 0.35
			var pts := _blob_points(
				c, r, r * flatten * 1.15, 0.1 + 0.04 * hk, phase + float(k) * 1.7 + float(i)
			)
			var blob_a := a * 0.65 if k == 0 else a * 0.5
			canvas.draw_colored_polygon(pts, Color(color, blob_a))
			if core_alpha > 0.01 and k < 2:
				var hi := _blob_points(
					c + Vector2(0.0, -r * 0.12),
					r * 0.55,
					r * flatten * 0.62,
					0.08,
					phase + float(k)
				)
				canvas.draw_colored_polygon(hi, Color(core, a * core_alpha * 0.4))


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


## 眩晕：多颗五角星绕头顶椭圆轨道转 turns 圈，带渐隐轨道拖尾。
static func draw_dizzy(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var count: int = clampi(int(p.get("motes", 4)), 1, 8)
	var orbit_rx: float = float(p.get("spread_px", 16.0))
	var orbit_ry: float = maxf(float(p.get("rise_px", 36.0)), 1.0)
	var turns: float = float(p.get("turns", 1.5))
	var phase: float = float(p.get("phase", 0.0))
	var glow: float = float(p.get("glow_alpha", 0.28))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	var size: float = lerpf(float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), t)
	if size <= 0.3:
		return
	for i in count:
		var base_ang := TAU * float(i) / float(count) + phase
		var ang := base_ang + t * turns * TAU
		var pos := origin + Vector2(cos(ang) * orbit_rx, sin(ang) * orbit_ry)
		var a := alpha * (1.0 - 0.25 * t)
		var dir_sign := 1.0 if turns >= 0.0 else -1.0
		for k in range(1, 4):
			var tang := ang - float(k) * 0.14 * dir_sign
			var tpos := origin + Vector2(cos(tang) * orbit_rx, sin(tang) * orbit_ry)
			var ta := a * (0.28 / float(k))
			canvas.draw_circle(tpos, maxf(size * 0.26, 0.6), Color(color, ta * 0.85))
			if glow > 0.01:
				var halo_r := maxf(size * (0.44 - float(k) * 0.07), 0.8)
				canvas.draw_circle(tpos, halo_r, Color(color, ta * glow))
		canvas.draw_circle(pos, size * 1.7, Color(color, a * glow * 0.7))
		## 深金边 + 金黄星面 + 琥珀芯：靠明度层次读星形，不靠过曝白芯
		var rim_star := _star_points(pos, size * 1.18, size * 0.5, 5, ang + t * 2.0)
		canvas.draw_colored_polygon(rim_star, Color(color.darkened(0.34), a * 0.92))
		var star := _star_points(pos, size, size * 0.45, 5, ang + t * 2.0)
		canvas.draw_colored_polygon(star, Color(color, a))
		if core_alpha > 0.01:
			var inner := _star_points(pos, size * 0.56, size * 0.24, 5, ang + t * 2.0)
			canvas.draw_colored_polygon(inner, Color(core, a * core_alpha))
			var g := size * 1.35
			var glint := Color(core, a * core_alpha * 0.3)
			canvas.draw_line(pos + Vector2(-g, 0.0), pos + Vector2(g, 0.0), glint, 1.0, true)
			canvas.draw_line(pos + Vector2(0.0, -g), pos + Vector2(0.0, g), glint, 1.0, true)


## 薄雾：横向飘移的扁平半透明软团（比烟更宽、更淡、更慢）。
static func draw_mist(canvas, p: Dictionary) -> void:
	var t: float = float(p.get("t", 0.0))
	var alpha: float = float(p.get("alpha", 0.0))
	if alpha <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var origin: Vector2 = p.get("origin", Vector2.ZERO)
	var count: int = clampi(int(p.get("motes", 3)), 1, 8)
	var lobes: int = clampi(int(p.get("lobes", 4)), 1, 8)
	var stagger: float = float(p.get("stagger", 0.3))
	var spread: float = float(p.get("spread_px", 16.0))
	var rise: float = float(p.get("rise_px", 36.0))
	var drift: float = float(p.get("drift_x", 0.0))
	var flatten: float = float(p.get("flatten", 0.45))
	var phase: float = float(p.get("phase", 0.0))
	var ease_name := str(p.get("ease", "out_quad"))
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	for i in count:
		var lag := stagger * float(i) / float(count)
		if t < lag:
			continue
		var own := clampf((t - lag) / maxf(1.0 - lag, 0.001), 0.0, 1.0)
		var travel := _ease(own, ease_name)
		var h1 := _fpos(i + 2, phase)
		var h2 := _fpos(i + 6, phase)
		var base := origin
		base += Vector2(
			drift * travel + (h1 - 0.5) * 2.0 * spread, -rise * travel + (h2 - 0.5) * 6.0
		)
		var span: float = lerpf(
			float(p.get("radius_from", 4.0)), float(p.get("radius_to", 20.0)), travel
		)
		span *= 0.85 + 0.25 * h2
		var a := alpha * (1.0 - own * 0.55)
		for k in lobes:
			var hk := _fpos(k + i * 5 + 1, phase)
			var ang := TAU * float(k) / float(lobes) + phase * 0.3
			var cx := base.x + cos(ang) * span * (0.35 + 0.35 * hk)
			var cy := base.y + sin(ang) * span * flatten * 0.55
			var rx := span * (0.55 + 0.25 * hk)
			var ry := rx * flatten * (0.9 + 0.25 * hk)
			var pts := _blob_points(
				Vector2(cx, cy), rx, ry, 0.09, phase + float(k) * 1.9 + float(i) * 0.7
			)
			var blob_a := a * 0.52 if k == 0 else a * 0.42
			canvas.draw_colored_polygon(pts, Color(color, blob_a))
			if core_alpha > 0.01 and k % 2 == 0:
				var hi := _blob_points(
					Vector2(cx, cy - ry * 0.18), rx * 0.55, ry * 0.55, 0.07, phase + float(k)
				)
				canvas.draw_colored_polygon(hi, Color(core, a * core_alpha * 0.5))
		## 横向丝带：长条梭形亮芯，和烟团的圆瓣剪影区分开（层流薄雾而不是翻滚烟）
		var hk2 := _fpos(i + 4, phase)
		for r_i in 2:
			var ry2 := base.y + (float(r_i) - 0.5) * span * flatten * 0.95
			var half_len := span * (0.95 - 0.18 * float(r_i)) * (0.85 + 0.2 * hk2)
			var thick := maxf(span * flatten * (0.24 - 0.05 * float(r_i)), 1.5)
			var ribbon := _ribbon_points(
				Vector2(base.x, ry2), half_len, thick, 4.0 * float(r_i + 1), phase + float(i) * 0.7
			)
			canvas.draw_colored_polygon(ribbon, Color(core, a * core_alpha * 0.5))


## 横向梭形丝带：两端收尖、中间厚、带轻微起伏——薄雾的层流条带（不是圆团）。
static func _ribbon_points(
	center: Vector2, half_len: float, thickness: float, wave: float, phase: float, segs: int = 8
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segs + 1:
		var u := float(i) / float(segs)
		var env := sin(u * PI)
		var x := center.x - half_len + 2.0 * half_len * u
		var w := sin(u * PI * 2.0 + phase + wave * 0.15) * thickness * 0.28
		pts.append(Vector2(x, center.y - thickness * env * 0.5 + w))
	for i in range(segs, -1, -1):
		var u2 := float(i) / float(segs)
		var env2 := sin(u2 * PI)
		var x2 := center.x - half_len + 2.0 * half_len * u2
		var w2 := sin(u2 * PI * 2.0 + phase + wave * 0.15) * thickness * 0.28
		pts.append(Vector2(x2, center.y + thickness * env2 * 0.5 + w2))
	return pts


## 一团烟：先画中心大瓣，再围一圈不规则小瓣（wobble 让圆不规整），叠浅色高光。
static func _puff(
	canvas, p: Dictionary, center: Vector2, radius: float, a: float, phase: float
) -> void:
	if radius <= 0.3 or a <= 0.01:
		return
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var lobes: int = clampi(int(p.get("lobes", 4)), 1, 8)
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	## 底部暗两档的底团：给烟团体积感（上亮下暗拉大对比），不靠描边
	var shade := color.darkened(0.26)
	var under := _blob_points(
		center + Vector2(0.0, radius * 0.2), radius * 0.84, radius * 0.84 * 0.85, 0.1, phase + 1.3
	)
	canvas.draw_colored_polygon(under, Color(shade, a * 0.46))
	for k in lobes:
		var hk := _fpos(k + 1, phase)
		var hk2 := _fpos(k + 5, phase)
		var c := center
		var r := radius * 0.82
		if k > 0:
			var ang := TAU * float(k - 1) / float(maxi(lobes - 1, 1)) + phase * 0.7 + hk * 0.4
			var off := radius * (0.42 + 0.22 * hk2)
			c += Vector2(cos(ang) * off, sin(ang) * off * 0.86 - radius * 0.1)
			r = radius * (0.5 + 0.24 * hk)
		var wob := 0.08 + 0.05 * hk
		var pts := _blob_points(c, r, r * (0.82 + 0.24 * hk2), wob, phase + float(k) * 1.13)
		var blob_a := a * 0.58 if k == 0 else a * 0.46
		canvas.draw_colored_polygon(pts, Color(color, blob_a))
		if core_alpha > 0.01 and k < 4:
			var hi := _blob_points(
				c + Vector2(-r * 0.16, -r * 0.22), r * 0.54, r * 0.48, 0.07, phase + float(k)
			)
			canvas.draw_colored_polygon(hi, Color(core.lerp(color, 0.06), a * core_alpha * 0.68))


## 抛物线上一帧的位置：起点附近起飞、中点到顶、末端回落到地面略偏外。
static func _splash_pos(
	origin: Vector2, dirx: float, spread: float, apex: float, own: float
) -> Vector2:
	var x := origin.x + dirx * spread * (0.25 + 0.75 * own)
	var y := origin.y + 4.0 - apex * 4.0 * own * (1.0 - own) + 10.0 * own * own
	return Vector2(x, y)


## 叶形火舌：宽底、收尖、可偏斜（lean 为顶端横向比例）。
static func _tongue_points(
	base: Vector2, half_w: float, height: float, lean: float
) -> PackedVector2Array:
	var tip := base + Vector2(lean * height, -height)
	return PackedVector2Array(
		[
			base + Vector2(-half_w, 0.0),
			base + Vector2(-half_w * 0.92, -height * 0.32),
			base + Vector2(-half_w * 0.52, -height * 0.68),
			tip,
			base + Vector2(half_w * 0.52, -height * 0.68),
			base + Vector2(half_w * 0.92, -height * 0.32),
			base + Vector2(half_w, 0.0),
			base + Vector2(0.0, half_w * 0.35),
		]
	)


## 椭圆采样点（默认不闭合；环要闭合就再 append 第一个点）。
static func _ellipse_points(
	center: Vector2, rx: float, ry: float, segs: int = SEGS
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segs:
		var a := TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## 不规则软团轮廓：半径受 3 次 / 5 次谐波扰动，读成「气团」而不是规整圆。
static func _blob_points(
	center: Vector2, rx: float, ry: float, wobble: float, phase: float, segs: int = 14
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segs:
		var a := TAU * float(i) / float(segs)
		var m := 1.0 + wobble * (sin(a * 3.0 + phase) * 0.6 + sin(a * 5.0 - phase * 1.3) * 0.4)
		pts.append(center + Vector2(cos(a) * rx * m, sin(a) * ry * m))
	return pts


## 五角星 / 十字星通用：outer 外半径、inner 内半径、count 角数。
static func _star_points(
	center: Vector2, outer: float, inner: float, count: int, rot: float
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var total := maxi(count, 2) * 2
	for i in total:
		var a := rot - PI * 0.5 + TAU * float(i) / float(total)
		var r := outer if i % 2 == 0 else inner
		pts.append(center + Vector2(cos(a) * r, sin(a) * r))
	return pts


## 固定相位散布：同一层每次重画哈希值一致（不存随机数状态）。
static func _fpos(i: int, salt: float) -> float:
	return fposmod(float(i) * GOLDEN + salt * 0.137, 1.0)


static func _ease(t: float, mode: String) -> float:
	match mode:
		"linear":
			return t
		"out_cubic":
			return 1.0 - pow(1.0 - t, 3.0)
		"in_out_quad":
			return t * t * (3.0 - 2.0 * t)
		_:
			return 1.0 - pow(1.0 - t, 2.0)
