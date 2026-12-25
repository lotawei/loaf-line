class_name UiIconPrims
extends RefCounted

## UiIcons 的解析式 SDF 基础图元（圆/环/线段/圆角盒/圆弧/多边形/并/差）+ 线宽真值。
## 纯函数 Vector2→float（负 = 图形内部）；自包含，不引用任何形状库或 glyphs。

## 统一线宽：线段圆头半径（单位坐标，1.0 = 图标半宽）
const STROKE := 0.115
## 线宽（实心细笔画）稍细一档的图标用
const THIN := 0.092


static func _circle(p: Vector2, c: Vector2, r: float) -> float:
	return p.distance_to(c) - r


static func _ring(p: Vector2, c: Vector2, r: float, w: float) -> float:
	return absf(p.distance_to(c) - r) - w


static func _seg(p: Vector2, a: Vector2, b: Vector2, w: float) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * h).length() - w


static func _box(p: Vector2, c: Vector2, half: Vector2, r: float) -> float:
	var q := (p - c).abs() - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


static func _arc(p: Vector2, c: Vector2, r: float, a0: float, a1: float, w: float) -> float:
	## 圆弧笔画：角度落在 [a0,a1] 内取到圆周的距离，否则取到两端点的距离。
	var v := p - c
	var ang := atan2(v.y, v.x)
	var mid := (a0 + a1) * 0.5
	var half := absf(a1 - a0) * 0.5
	if absf(wrapf(ang - mid, -PI, PI)) <= half:
		return absf(v.length() - r) - w
	var e0 := c + Vector2(cos(a0), sin(a0)) * r
	var e1 := c + Vector2(cos(a1), sin(a1)) * r
	return minf(p.distance_to(e0), p.distance_to(e1)) - w


static func _poly(p: Vector2, pts: Array) -> float:
	## 任意简单多边形 SDF（有向距离，负 = 内部；iq 经典写法：边取「当前点 → 前一点」）。
	var d := 1.0e9
	var s := 1.0
	var n := pts.size()
	var j := n - 1
	for i in n:
		var vi: Vector2 = pts[i]
		var vj: Vector2 = pts[j]
		var e := vj - vi
		var w := p - vi
		var h := clampf(w.dot(e) / e.dot(e), 0.0, 1.0)
		var b := w - e * h
		d = minf(d, b.dot(b))
		var c1 := p.y >= vi.y
		var c2 := p.y < vj.y
		var c3 := e.x * w.y > e.y * w.x
		if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
			s = -s
		j = i
	return s * sqrt(d)


static func _union(a: float, b: float) -> float:
	return minf(a, b)


static func _sub(a: float, b: float) -> float:
	return maxf(a, -b)

## —— 图标形状（每个图标 = 一组 SDF 并/差） ——
