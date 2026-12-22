class_name UiGradientRect
extends Control

## 圆角纵向渐变色块（首页主 CTA 用）：纯平色逐行插值，无描边，可选柔和投影。
## 只在 _draw 里画一次（配置变更时 queue_redraw），不逐帧重绘；上层内容自己叠子节点。

var top_color: Color = Color("F7B065")
var bottom_color: Color = Color("EE8640")
var corner_radius: int = 40
var shadow_color: Color = Color(0, 0, 0, 0)
var shadow_size: int = 0
var shadow_offset: Vector2 = Vector2.ZERO


func setup(
	top: Color,
	bottom: Color,
	radius: int = 40,
	edge_shadow_color: Color = Color(0, 0, 0, 0),
	edge_shadow_offset: Vector2 = Vector2.ZERO,
	edge_shadow_size: int = 0
) -> void:
	top_color = top
	bottom_color = bottom
	corner_radius = maxi(radius, 1)
	shadow_color = edge_shadow_color
	shadow_offset = edge_shadow_offset
	shadow_size = maxi(edge_shadow_size, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	if shadow_size > 0 and shadow_color.a > 0.001:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_corner_radius_all(corner_radius)
		sb.set_border_width_all(0)
		sb.shadow_color = shadow_color
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_offset
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
	var rows := int(ceil(h))
	var r := float(mini(corner_radius, int(minf(w, h) * 0.5)))
	for i in rows:
		var y := float(i) + 0.5
		var inset := _row_inset(y, h, r)
		var t := clampf(y / h, 0.0, 1.0)
		var col := top_color.lerp(bottom_color, t)
		draw_line(Vector2(inset, y), Vector2(w - inset, y), col, 1.4, true)


static func _row_inset(y: float, h: float, r: float) -> float:
	if r <= 0.0:
		return 0.0
	if y < r:
		var dy := r - y
		return r - sqrt(maxf(r * r - dy * dy, 0.0))
	if y > h - r:
		var dy2 := y - (h - r)
		return r - sqrt(maxf(r * r - dy2 * dy2, 0.0))
	return 0.0
