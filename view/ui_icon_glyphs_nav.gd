class_name UiIconGlyphsNav
extends RefCounted

## UiIcons 的导航/商店/战斗图标形状（25 个：coin/interest/refresh/deploy/sell/go/back/exit/freeze/pause/speed/
## log/fight/accept/skip/home/menu/settings/plus/power/book_open/store/user_round/swords/rotate_ccw）。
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


static func coin(p: Vector2) -> float:
	## 圆币 + 中间方孔（古钱造型）。
	var body := _circle(p, Vector2.ZERO, 0.68)
	var hole := _box(p, Vector2.ZERO, Vector2(0.19, 0.19), 0.05)
	return _sub(body, hole)


static func interest(p: Vector2) -> float:
	## 币环 + 加号：利息 / 收益。
	var ring := _ring(p, Vector2.ZERO, 0.62, THIN)
	var h := _seg(p, Vector2(-0.26, 0.0), Vector2(0.26, 0.0), STROKE * 0.82)
	var v := _seg(p, Vector2(0.0, -0.26), Vector2(0.0, 0.26), STROKE * 0.82)
	return _union(ring, _union(h, v))


static func refresh(p: Vector2) -> float:
	## 顺时针圆弧 + 圆头箭头。
	var a0 := -PI * 0.38
	var a1 := PI * 1.12
	var arc := _arc(p, Vector2.ZERO, 0.56, a0, a1, STROKE)
	var e := Vector2(cos(a1), sin(a1)) * 0.56
	var tangent := Vector2(-sin(a1), cos(a1))
	var radial := Vector2(cos(a1), sin(a1))
	var tip := e + tangent * 0.40
	var b1 := e + radial * 0.30 - tangent * 0.10
	var b2 := e - radial * 0.30 - tangent * 0.10
	var head := _poly(p, [tip, b1, b2]) - 0.04
	return _union(arc, head)


static func deploy(p: Vector2) -> float:
	## 上箭头 + 底座横条：一键上阵。
	var shaft := _seg(p, Vector2(0.0, 0.34), Vector2(0.0, -0.20), STROKE)
	var head := _poly(p, [Vector2(0.0, -0.70), Vector2(0.40, -0.16), Vector2(-0.40, -0.16)]) - 0.04
	var base := _seg(p, Vector2(-0.62, 0.56), Vector2(0.62, 0.56), STROKE)
	return _union(_union(shaft, head), base)


static func sell(p: Vector2) -> float:
	## 购物袋：袋身圆角方 + 提手半圆环。
	var body := _box(p, Vector2(0.0, 0.20), Vector2(0.50, 0.46), 0.14)
	var handle := _arc(p, Vector2(0.0, -0.18), 0.26, PI, TAU, THIN)
	return _union(body, handle)


static func go(p: Vector2) -> float:
	## 右箭头。
	var shaft := _seg(p, Vector2(-0.62, 0.0), Vector2(0.10, 0.0), STROKE * 1.15)
	var head := _poly(p, [Vector2(0.62, 0.0), Vector2(-0.02, -0.46), Vector2(-0.02, 0.46)]) - 0.05
	return _union(shaft, head)


static func back(p: Vector2) -> float:
	## 左箭头。
	var shaft := _seg(p, Vector2(0.62, 0.0), Vector2(-0.10, 0.0), STROKE * 1.15)
	var head := _poly(p, [Vector2(-0.62, 0.0), Vector2(0.02, -0.46), Vector2(0.02, 0.46)]) - 0.05
	return _union(shaft, head)


static func exit(p: Vector2) -> float:
	## 圆头叉号（退出 / 关闭）。
	var a := _seg(p, Vector2(-0.50, -0.50), Vector2(0.50, 0.50), STROKE * 1.15)
	var b := _seg(p, Vector2(-0.50, 0.50), Vector2(0.50, -0.50), STROKE * 1.15)
	return _union(a, b)


static func freeze(p: Vector2) -> float:
	## 六出雪花（三根圆头细长线）。
	var d := 1.0e9
	for i in 3:
		var ang := PI * float(i) / 3.0
		var dir := Vector2(cos(ang), sin(ang)) * 0.66
		d = minf(d, _seg(p, -dir, dir, STROKE * 0.86))
	return d


static func pause(p: Vector2) -> float:
	## 两根圆角竖条。
	var l := _box(p, Vector2(-0.28, 0.0), Vector2(0.15, 0.56), 0.11)
	var r := _box(p, Vector2(0.28, 0.0), Vector2(0.15, 0.56), 0.11)
	return _union(l, r)


static func speed(p: Vector2) -> float:
	## 双右尖括号（快进）。
	var a1 := _seg(p, Vector2(-0.60, -0.46), Vector2(-0.10, 0.0), STROKE)
	var a2 := _seg(p, Vector2(-0.10, 0.0), Vector2(-0.60, 0.46), STROKE)
	var b1 := _seg(p, Vector2(0.06, -0.46), Vector2(0.56, 0.0), STROKE)
	var b2 := _seg(p, Vector2(0.56, 0.0), Vector2(0.06, 0.46), STROKE)
	return _union(_union(a1, a2), _union(b1, b2))


static func log(p: Vector2) -> float:
	## 三根圆头横线（日志列表）。
	var d := 1.0e9
	for y in [-0.42, 0.0, 0.42]:
		d = minf(d, _seg(p, Vector2(-0.56, y), Vector2(0.56, y), STROKE * 0.92))
	return d


static func fight(p: Vector2) -> float:
	## 圆角闪电（开战）。
	var pts := [
		Vector2(0.14, -0.78),
		Vector2(-0.46, 0.08),
		Vector2(-0.02, 0.08),
		Vector2(-0.16, 0.78),
		Vector2(0.46, -0.10),
		Vector2(0.02, -0.10),
	]
	return _poly(p, pts) - 0.05


static func accept(p: Vector2) -> float:
	## 圆头对勾。
	var a := _seg(p, Vector2(-0.52, 0.04), Vector2(-0.16, 0.42), STROKE * 1.1)
	var b := _seg(p, Vector2(-0.16, 0.42), Vector2(0.56, -0.42), STROKE * 1.1)
	return _union(a, b)


static func skip(p: Vector2) -> float:
	## 跳过：圆角右三角 + 竖条。
	var tri := _poly(p, [Vector2(-0.44, -0.52), Vector2(-0.44, 0.52), Vector2(0.14, 0.0)]) - 0.06
	var bar := _seg(p, Vector2(0.44, -0.48), Vector2(0.44, 0.48), STROKE)
	return _union(tri, bar)


static func home(p: Vector2) -> float:
	## 小屋：屋顶 + 屋身，挖一扇圆角门。
	var house := (
		_poly(
			p,
			[
				Vector2(0.0, -0.68),
				Vector2(0.72, -0.02),
				Vector2(0.72, 0.64),
				Vector2(-0.72, 0.64),
				Vector2(-0.72, -0.02),
			]
		)
		- 0.06
	)
	var door := _box(p, Vector2(0.0, 0.34), Vector2(0.20, 0.36), 0.08)
	return _sub(house, door)


static func menu(p: Vector2) -> float:
	## 三个圆点「⋯」（顶部环形功能菜单主按钮）。
	var d := _circle(p, Vector2(-0.52, 0.0), 0.18)
	d = _union(d, _circle(p, Vector2(0.0, 0.0), 0.18))
	d = _union(d, _circle(p, Vector2(0.52, 0.0), 0.18))
	return d


static func settings(p: Vector2) -> float:
	## 齿轮：圆环 + 八枚圆角齿（把点旋转到最近齿向后再画一个齿，八份共用同一形状）。
	var body := _circle(p, Vector2.ZERO, 0.46)
	var hole := _circle(p, Vector2.ZERO, 0.21)
	var d := _sub(body, hole)
	var sector := TAU / 8.0
	var a := roundf(atan2(p.y, p.x) / sector) * sector
	var ca := cos(a)
	var sa := sin(a)
	var local := Vector2(ca * p.x + sa * p.y, -sa * p.x + ca * p.y)
	var tooth := _box(local, Vector2(0.56, 0.0), Vector2(0.14, 0.15), 0.08)
	return _union(d, tooth)


static func plus(p: Vector2) -> float:
	## 圆头加号（预留 / 添加）。
	var h := _seg(p, Vector2(-0.52, 0.0), Vector2(0.52, 0.0), STROKE * 1.1)
	var v := _seg(p, Vector2(0.0, -0.52), Vector2(0.0, 0.52), STROKE * 1.1)
	return _union(h, v)


static func power(p: Vector2) -> float:
	## 电源：顶部开口的圆环 + 顶部竖线（退出游戏）。
	var ring := _arc(p, Vector2.ZERO, 0.56, deg_to_rad(-55.0), deg_to_rad(235.0), STROKE)
	var bar := _seg(p, Vector2(0.0, -0.74), Vector2(0.0, 0.02), STROKE)
	return _union(ring, bar)


static func book_open(p: Vector2) -> float:
	## 打开的书：左右两页空心圆角页 + 中缝。
	var left := absf(_box(p, Vector2(-0.31, 0.02), Vector2(0.27, 0.46), 0.08)) - THIN
	var right := absf(_box(p, Vector2(0.31, 0.02), Vector2(0.27, 0.46), 0.08)) - THIN
	var spine := _seg(p, Vector2(0.0, -0.42), Vector2(0.0, 0.46), THIN)
	return _union(_union(left, right), spine)


static func store(p: Vector2) -> float:
	## 摊位：遮阳棚 + 屋身，挖一扇圆角门。
	var awning := _box(p, Vector2(0.0, -0.46), Vector2(0.66, 0.20), 0.08)
	var body := _box(p, Vector2(0.0, 0.18), Vector2(0.54, 0.44), 0.10)
	var door := _box(p, Vector2(0.0, 0.36), Vector2(0.16, 0.26), 0.05)
	return _sub(_union(awning, body), door)


static func user_round(p: Vector2) -> float:
	## 人物：圆头空心 + 肩部上拱弧线。
	var head := _ring(p, Vector2(0.0, -0.30), 0.30, THIN)
	var shoulders := _arc(p, Vector2(0.0, 0.64), 0.50, PI * 1.06, PI * 1.94, THIN)
	return _union(head, shoulders)


static func swords(p: Vector2) -> float:
	## 交叉双剑：两条斜刃 + 靠近柄端的短护手。
	var blade_a := _seg(p, Vector2(-0.58, -0.58), Vector2(0.42, 0.42), STROKE * 0.9)
	var blade_b := _seg(p, Vector2(0.58, -0.58), Vector2(-0.42, 0.42), STROKE * 0.9)
	var guard_a := _seg(p, Vector2(0.10, 0.54), Vector2(0.54, 0.10), THIN * 1.1)
	var guard_b := _seg(p, Vector2(-0.10, 0.54), Vector2(-0.54, 0.10), THIN * 1.1)
	return _union(_union(blade_a, blade_b), _union(guard_a, guard_b))


static func rotate_ccw(p: Vector2) -> float:
	## 逆时针回转箭头：大圆弧 + 左端箭头。
	var a0 := -PI * 0.62
	var a1 := PI * 0.78
	var arc := _arc(p, Vector2.ZERO, 0.56, a0, a1, STROKE)
	var e := Vector2(cos(a0), sin(a0)) * 0.56
	var tangent := Vector2(-sin(a0), cos(a0))
	var radial := Vector2(cos(a0), sin(a0))
	var tip := e + tangent * 0.42
	var b1 := e + radial * 0.30 - tangent * 0.12
	var b2 := e - radial * 0.30 - tangent * 0.12
	var head := _poly(p, [tip, b1, b2]) - 0.04
	return _union(arc, head)
