class_name UiIconGlyphsMisc
extends RefCounted

## UiIcons 的其他图标形状（10 个：flame/search/filter/cat/chevron_left/chevron_right/crown/lock/trophy/flag）。
## 全 static 纯函数 Vector2→float，函数体逐字节原样迁自 UiIconShapes；图元走 UiIconPrims 前向依赖
## （本文件保留 8 个同名私有薄包装），不反向引用 UiIconShapes/UiIcons。

const STROKE := UiIconPrims.STROKE
const THIN := UiIconPrims.THIN


static func _circle(p: Vector2, c: Vector2, r: float) -> float:
	return UiIconPrims._circle(p, c, r)


static func _ring(p: Vector2, c: Vector2, r: float, w: float) -> float:
	return UiIconPrims._ring(p, c, r, w)


static func _seg(p: Vector2, a: Vector2, b: Vector2, w: float) -> float:
	return UiIconPrims._seg(p, a, b, w)


static func _box(p: Vector2, c: Vector2, half: Vector2, r: float) -> float:
	return UiIconPrims._box(p, c, half, r)


static func _arc(p: Vector2, c: Vector2, r: float, a0: float, a1: float, w: float) -> float:
	return UiIconPrims._arc(p, c, r, a0, a1, w)


static func _poly(p: Vector2, pts: Array) -> float:
	return UiIconPrims._poly(p, pts)


static func _union(a: float, b: float) -> float:
	return UiIconPrims._union(a, b)


static func _sub(a: float, b: float) -> float:
	return UiIconPrims._sub(a, b)


static func flame(p: Vector2) -> float:
	## 火苗：外焰水滴形，挖一枚内焰。
	var outer := [
		Vector2(0.0, -0.78),
		Vector2(0.30, -0.26),
		Vector2(0.50, 0.12),
		Vector2(0.40, 0.50),
		Vector2(0.0, 0.74),
		Vector2(-0.40, 0.50),
		Vector2(-0.50, 0.12),
		Vector2(-0.30, -0.26),
	]
	var inner := [
		Vector2(0.0, 0.02),
		Vector2(0.18, 0.30),
		Vector2(0.10, 0.52),
		Vector2(0.0, 0.58),
		Vector2(-0.10, 0.52),
		Vector2(-0.18, 0.30),
	]
	return _sub(_poly(p, outer) - 0.05, _poly(p, inner) - 0.04)


static func search(p: Vector2) -> float:
	## 放大镜：镜圈 + 斜柄。
	var lens := _ring(p, Vector2(-0.10, -0.10), 0.40, STROKE)
	var handle := _seg(p, Vector2(0.20, 0.20), Vector2(0.58, 0.58), STROKE * 1.05)
	return _union(lens, handle)


static func filter(p: Vector2) -> float:
	## 漏斗：上宽下窄的实心漏斗 + 短尾管。
	var pts := [
		Vector2(-0.58, -0.50),
		Vector2(0.58, -0.50),
		Vector2(0.16, 0.02),
		Vector2(0.16, 0.50),
		Vector2(-0.16, 0.30),
		Vector2(-0.16, 0.02),
	]
	return _poly(p, pts) - 0.04


static func cat(p: Vector2) -> float:
	## 猫头：圆脸 + 两枚三角耳，挖两只圆眼。
	var face := _circle(p, Vector2(0.0, 0.10), 0.52)
	var ear_l := (
		_poly(p, [Vector2(-0.50, -0.10), Vector2(-0.42, -0.76), Vector2(-0.04, -0.38)]) - 0.03
	)
	var ear_r := _poly(p, [Vector2(0.50, -0.10), Vector2(0.42, -0.76), Vector2(0.04, -0.38)]) - 0.03
	var head := _union(_union(face, ear_l), ear_r)
	var eye_l := _circle(p, Vector2(-0.20, 0.10), 0.075)
	var eye_r := _circle(p, Vector2(0.20, 0.10), 0.075)
	return _sub(head, _union(eye_l, eye_r))


static func chevron_left(p: Vector2) -> float:
	## 左尖括号：两段圆头斜线。
	var top := _seg(p, Vector2(0.16, -0.46), Vector2(-0.30, 0.0), STROKE)
	var bottom := _seg(p, Vector2(-0.30, 0.0), Vector2(0.16, 0.46), STROKE)
	return _union(top, bottom)


static func chevron_right(p: Vector2) -> float:
	var top := _seg(p, Vector2(-0.16, -0.46), Vector2(0.30, 0.0), STROKE)
	var bottom := _seg(p, Vector2(0.30, 0.0), Vector2(-0.16, 0.46), STROKE)
	return _union(top, bottom)


static func crown(p: Vector2) -> float:
	## 三尖皇冠：锯齿冠身 + 圆角冠带（我的页称号）。
	var pts := [
		Vector2(-0.58, 0.18),
		Vector2(-0.66, -0.36),
		Vector2(-0.30, -0.04),
		Vector2(0.0, -0.58),
		Vector2(0.30, -0.04),
		Vector2(0.66, -0.36),
		Vector2(0.58, 0.18),
	]
	var body := _poly(p, pts) - 0.03
	var band := _box(p, Vector2(0.0, 0.44), Vector2(0.56, 0.14), 0.08)
	return _union(body, band)


static func lock(p: Vector2) -> float:
	## 挂锁：圆角锁身 + 半圆锁梁 + 挖一个锁孔。
	var body := _box(p, Vector2(0.0, 0.30), Vector2(0.44, 0.36), 0.12)
	var shackle := _arc(p, Vector2(0.0, -0.06), 0.26, PI, TAU, STROKE)
	var keyhole := _circle(p, Vector2(0.0, 0.26), 0.075)
	return _sub(_union(body, shackle), keyhole)


static func trophy(p: Vector2) -> float:
	## 奖杯（首页胜场统计）：杯身 + 双耳 + 杯茎 + 底座。
	var cup := (
		_poly(
			p,
			[
				Vector2(-0.44, -0.54),
				Vector2(0.44, -0.54),
				Vector2(0.40, -0.10),
				Vector2(0.22, 0.20),
				Vector2(-0.22, 0.20),
				Vector2(-0.40, -0.10),
			]
		)
		- 0.02
	)
	var handle_l := _arc(p, Vector2(-0.40, -0.30), 0.18, PI * 0.5, PI * 1.5, STROKE * 0.9)
	var handle_r := _arc(p, Vector2(0.40, -0.30), 0.18, -PI * 0.5, PI * 0.5, STROKE * 0.9)
	var stem := _box(p, Vector2(0.0, 0.38), Vector2(0.09, 0.14), 0.04)
	var base := _box(p, Vector2(0.0, 0.60), Vector2(0.30, 0.10), 0.06)
	return _union(_union(cup, _union(handle_l, handle_r)), _union(stem, base))


static func flag(p: Vector2) -> float:
	## 小旗（首页最深回合统计）：旗杆 + 三角旗面。
	var pole := _seg(p, Vector2(-0.40, -0.64), Vector2(-0.40, 0.64), STROKE)
	var pennant := (
		_poly(p, [Vector2(-0.32, -0.58), Vector2(0.58, -0.28), Vector2(-0.32, 0.04)]) - 0.02
	)
	return _union(pole, pennant)
