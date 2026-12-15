class_name BenchNestArt
extends Control

## 备战席格子的草窝/木筐（纯代码 _draw，无描边）：
## 不规则椭圆窝沿 + 下方厚壁（草绳厚度）+ 右下硬投影 + 前缘编织纹 + 草叶芽；
## 三种状态：empty 深色凹窝（空）/ occupied 浅色草垫（有棋子）/ selected 焦糖亮窝（选中）。
## 每格 seed 由槽位索引决定，8 个窝形状各不相同；全部整数像素硬边，不画闭合描边。

const PALETTE := {
	"empty":
	{
		"rim_dark": "C4A06A",
		"rim": "E8B889",
		"wall": "B5784E",
		"wall_dark": "6A4338",
		"inner": "6A4338",
		"inner_deep": "241811",
		"weave": "E8B889",
		"weave_dark": "6A4338",
		"tuft": "7DAF5A",
	},
	"occupied":
	{
		"rim_dark": "C4A06A",
		"rim": "F7E8CE",
		"wall": "E8B889",
		"wall_dark": "B5784E",
		"inner": "EAD3AE",
		"inner_deep": "FFF6E6",
		"weave": "C4A06A",
		"weave_dark": "6A4338",
		"tuft": "7DAF5A",
	},
	"selected":
	{
		"rim_dark": "EE8640",
		"rim": "F7B065",
		"wall": "EE8640",
		"wall_dark": "B4561F",
		"inner": "F6C7B0",
		"inner_deep": "FFF6E6",
		"weave": "FFF6E6",
		"weave_dark": "B4561F",
		"tuft": "F5D15A",
	},
}

var state := "empty"
var seed_val := 7919
var hovered := false
var pressed := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_state(state_name: String) -> void:
	state = state_name if PALETTE.has(state_name) else "empty"
	queue_redraw()


func set_hover(value: bool) -> void:
	if hovered == value:
		return
	hovered = value
	queue_redraw()


func set_pressed(value: bool) -> void:
	if pressed == value:
		return
	pressed = value
	queue_redraw()


func _palette() -> Dictionary:
	return PALETTE.get(state, PALETTE["empty"]) as Dictionary


func _col(key: String) -> Color:
	var pal := _palette()
	return Color(str(pal.get(key, "6A4338")))


func _boundary(
	center: Vector2, half: Vector2, n: int, amp: float, grow: float, salt: int
) -> PackedVector2Array:
	## 不规则窝沿：三个谐波噪声扰动半径，量化整数逻辑像素（硬边像素阶梯）。
	var s := seed_val + salt
	var phase_a := float(s % 628) * 0.01
	var phase_b := float((s / 7) % 628) * 0.013
	var phase_c := float((s / 31) % 628) * 0.017
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		var nz := (
			0.52 * sin(a * 3.0 + phase_a)
			+ 0.30 * sin(a * 5.0 + phase_b)
			+ 0.18 * sin(a * 8.0 + phase_c)
		)
		var f := maxf(0.62, 1.0 + amp * nz) * grow
		var v := center + Vector2(cos(a) * half.x * f, sin(a) * half.y * f)
		pts.append(Vector2(round(v.x), round(v.y)))
	return pts


func _poly(pts: PackedVector2Array, col: Color) -> void:
	## draw_colored_polygon 默认无抗锯齿：硬边平涂，不画描边。
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var center := Vector2(size.x * 0.5, size.y * 0.5 + 8.0)
	if state != "empty":
		## 有棋子/选中时窝整体上挪 6px：立绘下半身落进窝心，不再踩在后沿上。
		center.y -= 6.0
	if pressed:
		center.y += 2.0
	var half := Vector2(29.0 + rng.randf_range(-1.6, 1.6), 20.0 + rng.randf_range(-1.4, 1.4))
	if state != "empty":
		half.y += 1.0
	var wall_px := 11.0
	var n := 26
	# 1) 右下硬投影
	_poly(_boundary(center + Vector2(4, 5), half, n, 0.12, 1.02, 0), Color("241811", 0.5))
	# 2) 窝壁厚度：向下错位的同形轮廓，下缘露出草绳/木片厚度
	_poly(_boundary(center + Vector2(0, wall_px), half, n, 0.12, 1.02, 0), _col("wall_dark"))
	_poly(_boundary(center + Vector2(0, wall_px * 0.55), half, n, 0.12, 1.02, 0), _col("wall"))
	# 3) 外沿暗面 + 顶面亮面（向内收 2px）
	_poly(_boundary(center, half, n, 0.12, 1.03, 0), _col("rim_dark"))
	var rim_half := Vector2(half.x - 2.0, half.y - 2.0)
	var rim_center := center + Vector2(0, -1)
	_poly(_boundary(rim_center, rim_half, n, 0.10, 1.0, 7), _col("rim"))
	# 4) 窝心：空窝是深凹，有棋子是浅草垫；再压一档内高光/深影
	var inner_half := Vector2(half.x - 6.0, half.y - 5.0)
	_poly(_boundary(center + Vector2(0, 0.5), inner_half, 24, 0.10, 1.0, 19), _col("inner"))
	var depth_half := Vector2(inner_half.x - 3.5, inner_half.y - 3.2)
	if state == "empty":
		_poly(
			_boundary(center + Vector2(0, 2.0), depth_half, 20, 0.08, 1.0, 31), Color("241811", 0.5)
		)
	else:
		_poly(
			_boundary(center + Vector2(-1.0, -1.0), depth_half, 20, 0.08, 1.0, 31),
			_col("inner_deep")
		)
	# 5) 前缘编织纹：沿下半圈窝沿点几组 2~4px 硬像素草绳/木片纹
	var rim_pts := _boundary(rim_center, rim_half, n, 0.10, 1.0, 7)
	for i in 9:
		var a := PI * (0.10 + 0.80 * float(i) / 8.0)
		var idx := int(round(a / TAU * float(rim_pts.size()))) % rim_pts.size()
		var p: Vector2 = rim_pts[idx]
		var inward := (rim_center - p).normalized() * 4.0
		var q := p + inward
		if i % 2 == 0:
			draw_rect(Rect2(round(q.x) - 2.0, round(q.y) - 1.0, 4.0, 2.0), _col("weave"))
		else:
			draw_rect(Rect2(round(q.x) - 1.0, round(q.y) - 1.0, 2.0, 2.0), _col("weave_dark"))
	# 6) 窝沿草芽：从外沿冒出的短草叶（同草墩语言，无描边）
	for i in 3:
		var ang := -PI * 0.5 + rng.randf_range(-0.9, 0.9)
		var base := center + Vector2(cos(ang) * half.x * 0.94, sin(ang) * half.y * 0.94)
		var tip := base + Vector2(rng.randf_range(-2.0, 2.0), -rng.randf_range(5.0, 8.0))
		var left := base + Vector2(-2.0, 1.0)
		var right := base + Vector2(2.0, 1.0)
		draw_colored_polygon(PackedVector2Array([left, right, tip]), _col("tuft"))
		draw_rect(Rect2(round(tip.x), round(tip.y), 2.0, 2.0), _col("tuft"))
	if hovered and state != "selected":
		# 悬停只提亮窝沿一档：不换描边、不缩放
		_poly(
			_boundary(rim_center, Vector2(rim_half.x - 1.0, rim_half.y - 1.0), n, 0.10, 1.0, 7),
			Color("FFF6E6", 0.22)
		)
