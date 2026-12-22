class_name BossLady
extends Control

## 老板娘 · 阿橘：纯平色几何件自绘（无描边、无位图，配色取 UiArt 纸/橙/粉/青板）。
## 设计稿 docs/design/ui-redesign/home.png（300×440 落位 x:158,y:214）。
## 用归一化 300×440 设计坐标 → 按实际控件尺寸缩放；不依赖位图子节点。
## 动效（队列 `ui-motion-pass`，参数读 data/ui/motion.json → UiMotion）：
##   待机呼吸 scaleY 1→1.03 循环；4~6s 随机眨眼；点击 squashY 0.94→1.06→1.0 + 尾巴摆。
## 只做 transform 动画：`BossEyes` / `BossTail` 是自绘分层子节点（非位图），眨眼看 `BossEyes.scale.y`、
## 尾巴摆看 `BossTail.rotation`，本体不逐帧重画；`UiMotion.enabled=false` 时保持静态（golden 稳态）。

signal tapped

const DESIGN_SIZE := Vector2(300.0, 440.0)

const COL_FUR := Color("F7B065")
const COL_FUR_DK := Color("EE8640")
const COL_MUZZLE := Color("FFF6E6")
const COL_EAR_IN := Color("F29AA8")
const COL_BLUSH := Color("F29AA8")
const COL_BAND := Color("7EC8C4")
const COL_INK := Color("3B2A28")
const COL_APRON := Color("FFF6E6")
const COL_POCKET := Color("EAD3AE")
const COL_NOSE := Color("C85A6A")

const EYE_CENTER := Vector2(150.0, 182.0)
const TAIL_PIVOT := Vector2(212.0, 350.0)

var _eyes: Control
var _tail: Control
var _rng := RandomNumberGenerator.new()
var _idle_t := 0.0
var _blink_wait := 0.0
var _blink_t := -1.0
var _tap_t := -1.0
var _tail_t := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = DESIGN_SIZE
	if size == Vector2.ZERO:
		size = DESIGN_SIZE
	_build_layers()
	_sync_pivots()
	_rng.randomize()
	_blink_wait = _next_blink_wait()
	if not resized.is_connected(_sync_pivots):
		resized.connect(_sync_pivots)


func _build_layers() -> void:
	if _tail == null:
		_tail = BossTailLayer.new()
		_tail.name = "BossTail"
		_tail.show_behind_parent = true
		_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_tail)
	if _eyes == null:
		_eyes = BossEyesLayer.new()
		_eyes.name = "BossEyes"
		_eyes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_eyes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_eyes)


func _sync_pivots() -> void:
	pivot_offset = Vector2(size.x * 0.5, size.y)
	if _eyes != null:
		_eyes.pivot_offset = Vector2(
			EYE_CENTER.x * size.x / DESIGN_SIZE.x, EYE_CENTER.y * size.y / DESIGN_SIZE.y
		)
	if _tail != null:
		_tail.pivot_offset = Vector2(
			TAIL_PIVOT.x * size.x / DESIGN_SIZE.x, TAIL_PIVOT.y * size.y / DESIGN_SIZE.y
		)


func eyes_layer() -> Control:
	return _eyes


func tail_layer() -> Control:
	return _tail


func tap() -> void:
	_tap_t = 0.0
	_tail_t = 0.0
	tapped.emit()


func is_tapping() -> bool:
	return _tap_t >= 0.0


func is_blinking() -> bool:
	return _blink_t >= 0.0


func tail_wag_deg() -> float:
	if _tail == null:
		return 0.0
	return rad_to_deg(_tail.rotation)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			tap()


func _next_blink_wait() -> float:
	var cfg := UiMotion.section("boss_blink")
	var pair := UiMotion._pair(cfg, "random_s", Vector2(4.0, 6.0))
	return _rng.randf_range(minf(pair.x, pair.y), maxf(pair.x, pair.y))


func _process(delta: float) -> void:
	step_animation(delta)


## 推进一帧动效（测试可手动步进，不必依赖引擎帧）。
func step_animation(delta: float) -> void:
	if not UiMotion.enabled:
		return
	_idle_t += delta
	var squash := _advance_tap(delta)
	scale = Vector2(1.0, _breath_scale_y() * squash)
	_advance_blink(delta)
	_advance_tail(delta)


func _breath_scale_y() -> float:
	var idle := UiMotion.section("boss_idle")
	var period := UiMotion.duration_s(idle, "period_ms", 1600.0)
	var phase := fmod(_idle_t, period) / period
	return UiMotion.breath_scale(phase)


func _advance_tap(delta: float) -> float:
	if _tap_t < 0.0:
		return 1.0
	var cfg := UiMotion.section("boss_tap")
	var dur := UiMotion.duration_s(cfg, "duration_ms", 320.0)
	_tap_t += delta / dur
	if _tap_t >= 1.0:
		_tap_t = -1.0
		return 1.0
	return UiMotion.tap_squash(_tap_t)


func _advance_blink(delta: float) -> void:
	if _eyes == null:
		return
	var cfg := UiMotion.section("boss_blink")
	var dur := UiMotion.duration_s(cfg, "duration_ms", 120.0)
	if _blink_t >= 0.0:
		_blink_t += delta / dur
		if _blink_t >= 1.0:
			_blink_t = -1.0
			_blink_wait = _next_blink_wait()
			_eyes.scale.y = 1.0
		else:
			_eyes.scale.y = UiMotion.blink_eye_scale(_blink_t)
		return
	_blink_wait -= delta
	if _blink_wait <= 0.0:
		_blink_t = 0.0


func _advance_tail(delta: float) -> void:
	if _tail == null or _tail_t < 0.0:
		return
	var cfg := UiMotion.section("boss_tap")
	var dur := maxf(UiMotion._num(cfg, "tail_swing_s", 2.4), 0.01)
	_tail_t += delta / dur
	if _tail_t >= 1.0:
		_tail_t = -1.0
		_tail.rotation = 0.0
		return
	_tail.rotation = deg_to_rad(UiMotion.tail_wag_deg(_tail_t))


func _draw() -> void:
	_draw_feet(_scale())
	_draw_body(_scale())
	_draw_arms(_scale())
	_draw_head(_scale())
	_draw_apron(_scale())


func _scale() -> Vector2:
	return Vector2(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)


func _ellipse(center: Vector2, radii: Vector2, color: Color, segments := 32) -> void:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)


func _circle(center: Vector2, radius: float, color: Color) -> void:
	_ellipse(center, Vector2(radius, radius), color, 24)


func _round_rect(rect: Rect2, radius: float, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(round(radius)))
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	draw_style_box(sb, rect)


func _poly(pts: Array, color: Color) -> void:
	var out := PackedVector2Array()
	for v in pts:
		out.append(v)
	draw_colored_polygon(out, color)


func _draw_feet(k: Vector2) -> void:
	_ellipse(Vector2(112, 404) * k, Vector2(34, 20) * k, COL_FUR_DK)
	_ellipse(Vector2(188, 404) * k, Vector2(34, 20) * k, COL_FUR_DK)


func _draw_body(k: Vector2) -> void:
	## 身体：橙色椭圆 + 奶白肚皮。
	_ellipse(Vector2(150, 322) * k, Vector2(96, 108) * k, COL_FUR)
	_ellipse(Vector2(150, 338) * k, Vector2(64, 78) * k, COL_MUZZLE)


func _draw_arms(k: Vector2) -> void:
	_ellipse(Vector2(62, 312) * k, Vector2(26, 46) * k, COL_FUR)
	_ellipse(Vector2(238, 312) * k, Vector2(26, 46) * k, COL_FUR)
	_circle(Vector2(62, 352) * k, 20.0 * k.x, COL_MUZZLE)
	_circle(Vector2(238, 352) * k, 20.0 * k.x, COL_MUZZLE)


func _draw_head(k: Vector2) -> void:
	## 耳朵（三角 + 圆角感）→ 头 → 发带 → 腮红/口鼻/鼻/嘴；眼睛在 BossEyes 子层（方便眨眼）。
	_poly([Vector2(70, 128) * k, Vector2(62, 34) * k, Vector2(136, 72) * k], COL_FUR)
	_poly([Vector2(230, 128) * k, Vector2(238, 34) * k, Vector2(164, 72) * k], COL_FUR)
	_poly([Vector2(80, 106) * k, Vector2(76, 56) * k, Vector2(116, 78) * k], COL_EAR_IN)
	_poly([Vector2(220, 106) * k, Vector2(224, 56) * k, Vector2(184, 78) * k], COL_EAR_IN)
	_ellipse(Vector2(150, 178) * k, Vector2(92, 82) * k, COL_FUR)
	## 发带：额前青色圆角横带 + 侧边带结。
	_round_rect(Rect2(Vector2(74, 128) * k, Vector2(152, 26) * k), 13.0 * k.x, COL_BAND)
	_circle(Vector2(232, 140) * k, 15.0 * k.x, COL_BAND)
	## 腮红 + 口鼻。
	_ellipse(Vector2(98, 218) * k, Vector2(16, 10) * k, Color(COL_BLUSH, 0.62))
	_ellipse(Vector2(202, 218) * k, Vector2(16, 10) * k, Color(COL_BLUSH, 0.62))
	_ellipse(Vector2(150, 204) * k, Vector2(46, 34) * k, COL_MUZZLE)
	## 鼻子 + 微笑。
	_poly([Vector2(143, 196) * k, Vector2(157, 196) * k, Vector2(150, 205) * k], COL_NOSE)
	draw_arc(
		Vector2(150, 204) * k,
		16.0 * k.x,
		deg_to_rad(28.0),
		deg_to_rad(152.0),
		14,
		COL_INK,
		3.6 * k.x,
		true
	)


func _draw_apron(k: Vector2) -> void:
	## 围裙：奶白圆角片 + 胸口口袋，盖在肚皮前。
	_round_rect(Rect2(Vector2(96, 270) * k, Vector2(108, 122) * k), 26.0 * k.x, COL_APRON)
	_round_rect(Rect2(Vector2(122, 330) * k, Vector2(56, 40) * k), 14.0 * k.x, COL_POCKET)
	## 围裙挂绳（两条细青带）。
	draw_line(Vector2(108, 274) * k, Vector2(96, 250) * k, COL_BAND, 7.0 * k.x, true)
	draw_line(Vector2(192, 274) * k, Vector2(204, 250) * k, COL_BAND, 7.0 * k.x, true)


## 尾巴分层：自绘尾巴（旋转点=尾巴根部），点击时整层摆动（transform-only）。
class BossTailLayer:
	extends Control

	func _draw() -> void:
		var k := Vector2(size.x / BossLady.DESIGN_SIZE.x, size.y / BossLady.DESIGN_SIZE.y)
		var pts := PackedVector2Array(
			[
				Vector2(212, 350) * k,
				Vector2(252, 336) * k,
				Vector2(278, 300) * k,
				Vector2(282, 258) * k,
				Vector2(266, 226) * k,
			]
		)
		draw_polyline(pts, BossLady.COL_FUR, 30.0 * k.x, true)
		for v in [pts[0], pts[pts.size() - 1]]:
			_disc(v, 15.0 * k.x, BossLady.COL_FUR)
		_disc(Vector2(266, 226) * k, 11.0 * k.x, BossLady.COL_MUZZLE)

	func _disc(center: Vector2, radius: float, color: Color) -> void:
		var out := PackedVector2Array()
		for i in 24:
			var a := TAU * float(i) / 24.0
			out.append(center + Vector2(cos(a) * radius, sin(a) * radius))
		draw_colored_polygon(out, color)


## 眼睛分层：自绘眼睛 + 高光，眨眼只压 `scale.y`（以眼线为轴）不重画。
class BossEyesLayer:
	extends Control

	func _draw() -> void:
		var k := Vector2(size.x / BossLady.DESIGN_SIZE.x, size.y / BossLady.DESIGN_SIZE.y)
		for cx in [118.0, 182.0]:
			_oval(Vector2(cx, 182.0) * k, Vector2(10.0, 13.0) * k, BossLady.COL_INK)
		_disc(Vector2(115, 177) * k, 3.6 * k.x, BossLady.COL_MUZZLE)
		_disc(Vector2(179, 177) * k, 3.6 * k.x, BossLady.COL_MUZZLE)

	func _oval(center: Vector2, radii: Vector2, color: Color) -> void:
		var out := PackedVector2Array()
		for i in 32:
			var a := TAU * float(i) / 32.0
			out.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
		draw_colored_polygon(out, color)

	func _disc(center: Vector2, radius: float, color: Color) -> void:
		_oval(center, Vector2(radius, radius), color)
