class_name StarAuraDraw
extends RefCounted

## 棋子星级光环的绘制块——从 view/star_aura.gd 原样迁出的纯绘制层。
## 外光 / 底座光晕 / 脚下光池 / 旋转光环 / 四角星花 / 上浮粒子 / 呼吸包络：
## 取点顺序、颜色、alpha、绘制命令顺序逐字不变（同一个 _age / _spec 画出同一组命令）。
## 全 static：host 为 StarAura 实例，动态读它的 _spec / _age / size 并调它的既有 helper
## （host.soft_texture / pool_texture / ring_texture / dot_texture / soft_layers_of / ground_layers_of）
## 与画布方法（host.draw_texture_rect / draw_arc / draw_colored_polygon）；
## 不写 host: StarAura 也不反向引用 StarAura（避免 class_name 循环）。
## 分派入口（_draw）与节点生命周期 / sync / clear / of / apply 留在 star_aura.gd。

## 弧段数：够圆就够了，再多是白烧
const ARC_SEGMENTS := 40
const MOTE_TWO_PI := 6.283185307


## 外光：一层柔光是「一团光」，多层柔光是「更大的一团光」。
## 3★ 用 soft_layers 由内到外叠：半径非线性错开 + alpha 逐层递减，叠出来只有一团化开的光；
## 绝不画沿半径的细弧——那道弧就是用户说的「一圈硬边 / 描边」。
static func _draw_glow(host, center: Vector2) -> void:
	var glow: Dictionary = host._spec.get("glow", {})
	var alpha: float = float(glow.get("alpha", 0.0))
	var layers: Array = host.soft_layers_of(glow)
	if alpha <= 0.001 and layers.is_empty():
		return
	var pulse: float = _pulse(
		host, float(glow.get("pulse_sec", 2.0)), float(glow.get("pulse_depth", 0.3))
	)
	var color: Color = glow.get("color", Color.WHITE)
	if layers.is_empty():
		_draw_single_glow(host, center, color, float(glow.get("radius", 0.0)), alpha * pulse)
	else:
		for layer in layers:
			_draw_single_glow(
				host, center, color, float(layer["radius"]), float(layer["alpha"]) * pulse
			)
	var rim: float = float(glow.get("rim_alpha", 0.0))
	if rim <= 0.001:
		return
	var width: float = maxf(float(glow.get("rim_width", 2.0)), 0.5)
	var radius: float = minf(float(glow.get("radius", 0.0)), StarAuraTable.MAX_RADIUS)
	## 轮廓光前面垫一圈更淡更宽的，边缘就不是一刀切的硬线（3★ 不用，数据里是 0）
	host.draw_arc(
		center, radius, 0.0, TAU, ARC_SEGMENTS, Color(color, rim * pulse * 0.3), width * 2.6, true
	)
	host.draw_arc(
		center, radius, 0.0, TAU, ARC_SEGMENTS, Color(color, rim * pulse * 0.62), width * 1.2, true
	)


## 一层柔光：把剖面贴图按半径铺满，alpha 交给调用方（叠层时逐层递减）。
static func _draw_single_glow(
	host, center: Vector2, color: Color, radius: float, alpha: float
) -> void:
	if radius <= 0.5 or alpha <= 0.001:
		return
	var diameter: float = minf(radius, StarAuraTable.MAX_RADIUS) * 2.0
	## 单层也用 soft_texture：两头都是平滑归零，单层自己就不会留一圈硬边
	host.draw_texture_rect(
		host.soft_texture(),
		Rect2(center - Vector2(diameter, diameter) * 0.5, Vector2(diameter, diameter)),
		false,
		Color(color, alpha)
	)


## 脚下椭圆光池：一片压扁的柔光，不是一圈线。
## 做法与 3★ 外光同源——**多层椭圆填充**：每层是一张「中心亮、边缘切向归零」的径向贴图，
## 半径等比放大、alpha 逐层递减（最外层 ≤0.04）。因为每层自己的边缘都是 0，最外层外面什么都没有，
## 所以整片光从中心到最外缘只有一次单调衰减，压根没有「描边」这个几何：这里一个 draw_polyline 都没有。
static func _draw_ground(host, center: Vector2) -> void:
	var ground: Dictionary = host._spec.get("ground", {})
	var layers: Array = host.ground_layers_of(ground)
	if layers.is_empty():
		return
	var rx: float = float(ground.get("radius_x", 0.0))
	var ry: float = float(ground.get("radius_y", 0.0))
	if rx <= 0.5 or ry <= 0.5:
		return
	var pulse: float = _pulse(host, float(host._spec.get("glow", {}).get("pulse_sec", 2.0)), 0.35)
	var color: Color = ground.get("color", Color.WHITE)
	var origin: Vector2 = center + Vector2(0.0, float(ground.get("offset_y", 0.0)))
	for layer in layers:
		var scale: float = float(layer["scale"])
		var box: Vector2 = Vector2(rx * 2.0 * scale, ry * 2.0 * scale)
		## 同一张正方形径向贴图铺成 (宽×扁) 的矩形 = 椭圆光池；矩形之外 alpha 已经归零，没有硬边
		host.draw_texture_rect(
			host.pool_texture(),
			Rect2(origin - box * 0.5, box),
			false,
			Color(color, float(layer["alpha"]) * pulse)
		)


## 2★ 专属的浅金底座光晕：单层柔光池（径向剖面两头归零、无硬边），随呼吸轻轻起伏。
## 比 3★ 的多层光池 + 旋转光环弱一档，但让 2★ 与 1★ 的素身有明确的地面存在感。
static func _draw_base_glow(host, center: Vector2) -> void:
	var glow: Dictionary = host._spec.get("base_glow", {})
	var alpha: float = float(glow.get("alpha", 0.0))
	if alpha <= 0.001:
		return
	var rx: float = float(glow.get("radius_x", 0.0))
	var ry: float = float(glow.get("radius_y", 0.0))
	if rx <= 0.5 or ry <= 0.5:
		return
	var origin: Vector2 = center + Vector2(0.0, float(glow.get("offset_y", 0.0)))
	var pulse: float = _pulse(
		host, float(glow.get("pulse_sec", 2.4)), float(glow.get("pulse_depth", 0.4))
	)
	var color: Color = glow.get("color", Color.WHITE)
	var box: Vector2 = Vector2(rx * 2.0, ry * 2.0)
	host.draw_texture_rect(
		host.pool_texture(), Rect2(origin - box * 0.5, box), false, Color(color, alpha * pulse)
	)


## 3★ 缓慢旋转光环：先铺一圈径向渐变柔环（不是线，是一条化开的光带），
## 再让 3 颗柔光彗尾沿椭圆缓慢游走——看得出在转，又没有一像素硬边。
## 全部加法混合、画在立绘后面，只在轮廓外与脚下可见。
static func _draw_halo(host, center: Vector2) -> void:
	var halo: Dictionary = host._spec.get("halo", {})
	var alpha: float = float(halo.get("alpha", 0.0))
	if alpha <= 0.001:
		return
	var rx: float = float(halo.get("radius_x", 0.0))
	var ry: float = float(halo.get("radius_y", 0.0))
	if rx <= 0.5 or ry <= 0.5:
		return
	var origin: Vector2 = center + Vector2(0.0, float(halo.get("offset_y", 0.0)))
	var pulse: float = _pulse(
		host, float(halo.get("pulse_sec", 2.0)), float(halo.get("pulse_depth", 0.2))
	)
	var color: Color = halo.get("color", Color.WHITE)
	var ring_alpha: float = float(halo.get("ring_alpha", 0.0))
	if ring_alpha > 0.001:
		var box: Vector2 = Vector2(rx * 2.0, ry * 2.0)
		host.draw_texture_rect(
			host.ring_texture(),
			Rect2(origin - box * 0.5, box),
			false,
			Color(color, ring_alpha * alpha * pulse)
		)
	var lobes: int = clampi(int(halo.get("lobes", 0)), 0, StarAuraTable.MAX_HALO_LOBES)
	var lobe_alpha: float = float(halo.get("lobe_alpha", 0.0))
	if lobes <= 0 or lobe_alpha <= 0.001:
		return
	var rotate_sec: float = clampf(
		float(halo.get("rotate_sec", 8.0)),
		StarAuraTable.HALO_ROTATE_MIN,
		StarAuraTable.HALO_ROTATE_MAX
	)
	var direction: float = -1.0 if float(halo.get("direction", 1.0)) < 0.0 else 1.0
	var lobe_size: float = clampf(float(halo.get("lobe_size", 16.0)), 4.0, 40.0)
	var core: Color = halo.get("core_color", Color.WHITE)
	var age: float = host._age
	var sway: float = age / rotate_sec * TAU * direction
	for i in lobes:
		var angle: float = sway + TAU * float(i) / float(lobes)
		var pos: Vector2 = origin + Vector2(cos(angle) * rx, sin(angle) * ry)
		var blob: float = lobe_size * 2.4
		host.draw_texture_rect(
			host.soft_texture(),
			Rect2(pos - Vector2(blob, blob) * 0.5, Vector2(blob, blob)),
			false,
			Color(color, lobe_alpha * alpha * pulse)
		)
		var core_size: float = lobe_size * 0.55
		host.draw_texture_rect(
			host.dot_texture(),
			Rect2(pos - Vector2(core_size, core_size) * 0.5, Vector2(core_size, core_size)),
			false,
			Color(core, lobe_alpha * alpha * pulse * 0.85)
		)


## 偶尔冒出的四角星花：每颗有独立周期 + duty，只在周期里的一小段时间亮起再消失。
static func _draw_sparkles(host, center: Vector2) -> void:
	var sparkles: Dictionary = host._spec.get("sparkles", {})
	var count: int = clampi(int(sparkles.get("count", 0)), 0, StarAuraTable.MAX_SPARKLES)
	var alpha: float = float(sparkles.get("alpha", 0.0))
	if count <= 0 or alpha <= 0.001:
		return
	var period: float = clampf(
		float(sparkles.get("period_sec", 3.0)),
		StarAuraTable.MIN_PULSE_SEC,
		StarAuraTable.MAX_PULSE_SEC
	)
	var duty: float = clampf(float(sparkles.get("duty", 0.3)), 0.05, 1.0)
	var color: Color = sparkles.get("color", Color.WHITE)
	var core: Color = sparkles.get("core_color", Color.WHITE)
	var size_px: float = clampf(
		float(sparkles.get("size_px", 6.0)), 1.0, StarAuraTable.MAX_SPARKLE_PX
	)
	var side_px: float = float(sparkles.get("side_px", 36.0))
	var rise: float = float(sparkles.get("rise_px", 22.0))
	var drift: float = float(sparkles.get("drift_px", 4.0))
	var stagger: float = float(sparkles.get("stagger", 0.5))
	var base_y: float = float(sparkles.get("offset_y", 0.0))
	var age: float = host._age
	for i in count:
		var phase: float = fmod(age / period + stagger * float(i) / float(count), 1.0)
		if phase >= duty:
			continue
		var local: float = phase / duty
		var fade: float = sin(local * PI)
		if fade <= 0.01:
			continue
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var wobble: float = sin(float(i) * 2.399963 + age * 0.8) * drift
		var pos: Vector2 = center + Vector2(side * (side_px + wobble), base_y - rise * local)
		var s: float = size_px * (0.62 + 0.38 * fade)
		var glow_size: float = s * 3.6
		host.draw_texture_rect(
			host.dot_texture(),
			Rect2(pos - Vector2(glow_size, glow_size) * 0.5, Vector2(glow_size, glow_size)),
			false,
			Color(color, alpha * fade * 0.5)
		)
		host.draw_colored_polygon(_four_point_star(pos, s, 0.22), Color(color, alpha * fade))
		host.draw_colored_polygon(_four_point_star(pos, s * 0.5, 0.22), Color(core, alpha * fade))


## 四角星多边形：radius 是尖角长度，waist 是内凹比例（越小越尖）。
static func _four_point_star(center: Vector2, radius: float, waist: float) -> PackedVector2Array:
	var w: float = radius * waist
	return PackedVector2Array(
		[
			center + Vector2(0.0, -radius),
			center + Vector2(w, -w),
			center + Vector2(radius, 0.0),
			center + Vector2(w, w),
			center + Vector2(0.0, radius),
			center + Vector2(-w, w),
			center + Vector2(-radius, 0.0),
			center + Vector2(-w, -w),
		]
	)


## 上浮粒子：每颗各带一个相位（错拍），**贴着角色两侧**往上飘，越飘越淡。
## 左右交替、横向落在 side_px 之外：那是立绘轮廓之外的空处，所以既不会盖脸，也不会被身体挡住。
static func _draw_motes(host, center: Vector2) -> void:
	var motes: Dictionary = host._spec.get("motes", {})
	var count: int = clampi(int(motes.get("count", 0)), 0, StarAuraTable.MAX_PARTICLES)
	if count <= 0:
		return
	var period: float = clampf(
		float(motes.get("period_sec", 2.0)),
		StarAuraTable.MIN_PULSE_SEC,
		StarAuraTable.MAX_PULSE_SEC
	)
	var color: Color = motes.get("color", Color.WHITE)
	var core: Color = motes.get("core_color", Color.WHITE)
	var radius: float = float(motes.get("radius", 2.4))
	var rise: float = float(motes.get("rise_px", 30.0))
	var side_px: float = float(motes.get("side_px", 50.0))
	var drift: float = float(motes.get("spread_px", 6.0))
	var alpha: float = float(motes.get("alpha", 0.6))
	var stagger: float = clampf(float(motes.get("stagger", 0.5)), 0.0, 0.95)
	var base_y: float = float(
		(host._spec.get("ground", {}) as Dictionary).get("offset_y", host.size.y * 0.34)
	)
	var age: float = host._age
	for i in count:
		var lag: float = stagger * float(i) / float(count)
		var phase: float = fmod(age / period + lag, 1.0)
		var lift: float = ease(phase, 0.6)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var wobble: float = sin(float(i) * 2.399963 + age * 0.9 + lag * MOTE_TWO_PI) * drift
		var pos: Vector2 = center + Vector2(side * (side_px + wobble), base_y - rise * lift)
		var fade: float = sin(phase * PI)
		if fade <= 0.01:
			continue
		## 光点用径向渐变，不画实心小圆：实心圆在近景里就是一颗白像素疙瘩
		var glow_size: float = radius * 3.4
		host.draw_texture_rect(
			host.dot_texture(),
			Rect2(pos - Vector2(glow_size, glow_size) * 0.5, Vector2(glow_size, glow_size)),
			false,
			Color(color, alpha * fade * 0.75)
		)
		var core_size: float = radius * 1.5
		host.draw_texture_rect(
			host.dot_texture(),
			Rect2(pos - Vector2(core_size, core_size) * 0.5, Vector2(core_size, core_size)),
			false,
			Color(core, alpha * fade)
		)


## 0~1 的呼吸包络：周期来自表，深度也只来自表；1 表示最亮。
static func _pulse(host, period_sec: float, depth: float) -> float:
	var period: float = clampf(period_sec, StarAuraTable.MIN_PULSE_SEC, StarAuraTable.MAX_PULSE_SEC)
	var wave: float = 0.5 + 0.5 * sin(float(host._age) / period * TAU)
	return clampf(1.0 - clampf(depth, 0.0, 0.9) * (1.0 - wave), 0.0, 1.0)
