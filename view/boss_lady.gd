class_name BossLady
extends Control

## 老板娘 · 阿橘：纯平色几何件自绘（无描边、无位图，配色取 UiArt 纸/橙/粉/青板）。
## 设计稿 docs/design/ui-redesign/home.png（300×440 落位 x:158,y:214）。
## 用归一化 300×440 设计坐标 → 按实际控件尺寸缩放；不依赖子节点贴图，方便后续动效单直接对 Control 做 transform。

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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = DESIGN_SIZE
	if size == Vector2.ZERO:
		size = DESIGN_SIZE


func _draw() -> void:
	_draw_tail(_scale())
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


func _draw_tail(k: Vector2) -> void:
	## 尾巴：粗圆头曲线从身体右下绕到右上。
	var pts := PackedVector2Array(
		[
			Vector2(212, 350) * k,
			Vector2(252, 336) * k,
			Vector2(278, 300) * k,
			Vector2(282, 258) * k,
			Vector2(266, 226) * k,
		]
	)
	draw_polyline(pts, COL_FUR, 30.0 * k.x, true)
	for v in [pts[0], pts[pts.size() - 1]]:
		_circle(v, 15.0 * k.x, COL_FUR)
	_circle(Vector2(266, 226) * k, 11.0 * k.x, COL_MUZZLE)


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
	## 耳朵（三角 + 圆角感）→ 头 → 发带 → 眼睛/腮红/鼻/嘴。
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
	## 眼睛 + 高光。
	_ellipse(Vector2(118, 182) * k, Vector2(10, 13) * k, COL_INK)
	_ellipse(Vector2(182, 182) * k, Vector2(10, 13) * k, COL_INK)
	_circle(Vector2(115, 177) * k, 3.6 * k.x, COL_MUZZLE)
	_circle(Vector2(179, 177) * k, 3.6 * k.x, COL_MUZZLE)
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
