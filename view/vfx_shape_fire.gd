class_name VfxShapeFire
extends RefCounted

## 元素系火 / 烟 / 雾 / 眩晕家族的形状画法（火焰 / 火星 / 烟团 / 毒雾 / 眩晕 / 薄雾）：扁平色块 + 确定性几何。
## 从绘制入口拆出的独立家族块；入参只有 canvas 与配方字典 p，不反向引用宿主与分派层。
## 几何采样走纯函数 VfxShapeGeom（前向依赖，不复制采样表）。

const GOLDEN := VfxShapeGeom.GOLDEN
const SEGS := VfxShapeGeom.SEGS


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


static func _ribbon_points(
	center: Vector2, half_len: float, thickness: float, wave: float, phase: float, segs: int = 8
) -> PackedVector2Array:
	return VfxShapeGeom.ribbon_points(center, half_len, thickness, wave, phase, segs)


static func _puff(canvas, p: Dictionary, c: Vector2, r: float, a: float, ph: float) -> void:
	for draw in VfxShapeGeom.puff_draws(p, c, r, a, ph):
		canvas.draw_colored_polygon(draw[0], draw[1])


static func _tongue_points(b: Vector2, w: float, h: float, lean: float) -> PackedVector2Array:
	return VfxShapeGeom.tongue_points(b, w, h, lean)


static func _blob_points(
	center: Vector2, rx: float, ry: float, wobble: float, phase: float, segs: int = 14
) -> PackedVector2Array:
	return VfxShapeGeom.blob_points(center, rx, ry, wobble, phase, segs)


static func _star_points(c: Vector2, o: float, i: float, n: int, rot: float) -> PackedVector2Array:
	return VfxShapeGeom.star_points(c, o, i, n, rot)


static func _fpos(i: int, salt: float) -> float:
	return VfxShapeGeom.fpos(i, salt)


static func _ease(t: float, mode: String) -> float:
	return VfxShapeGeom.ease(t, mode)
