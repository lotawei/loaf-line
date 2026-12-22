class_name UiIcons
extends RefCounted

## 平滑矢量图标：用解析式有向距离场（SDF）在 64×64 上光栅化，边缘按 1px 解析抗锯齿，
## 生成白色蒙版贴图（alpha 平滑，非 0/255 硬像素），交给 Button 的 icon_color / color 参数着色。
## 全部图标同一套圆头线条（STROKE 半径）与圆角，不依赖字体图标/外部图片；名字固定，缺图不画方框。

const SIZE := 64
## 统一线宽：线段圆头半径（单位坐标，1.0 = 图标半宽）
const STROKE := 0.115
## 线宽（实心细笔画）稍细一档的图标用
const THIN := 0.092

static var _cache: Dictionary = {}


static func names() -> Array:
	return [
		"refresh",
		"deploy",
		"sell",
		"go",
		"exit",
		"freeze",
		"pause",
		"speed",
		"log",
		"back",
		"fight",
		"accept",
		"skip",
		"home",
		"coin",
		"interest",
		"menu",
		"settings",
		"plus",
		"power",
		"book_open",
		"store",
		"user_round",
		"swords",
		"rotate_ccw",
		"flame",
		"search",
		"filter",
		"cat",
		"chevron_left",
		"chevron_right",
	]


static func has_icon(name: String) -> bool:
	return names().has(name)


static func texture(name: String, color: Color = Color.WHITE) -> Texture2D:
	## 命中缓存返回同一张贴图；名字不存在返回 null（按钮退化为纯文字，不画方框）。
	if not has_icon(name):
		push_warning("UiIcons: 未知图标 %s" % name)
		return null
	var key := "%s|%s" % [name, color.to_html(true)]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var step := 2.0 / float(SIZE)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2((float(x) + 0.5) * step - 1.0, (float(y) + 0.5) * step - 1.0)
			var d := _shape(name, p)
			var cov := clampf(0.5 - d / step, 0.0, 1.0)
			img.set_pixel(x, y, Color(color.r, color.g, color.b, color.a * cov))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## —— SDF 基础图元（单位坐标，负值 = 图形内部） ——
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
static func _shape(name: String, p: Vector2) -> float:
	match name:
		"coin":
			return _coin(p)
		"interest":
			return _interest(p)
		"refresh":
			return _refresh(p)
		"deploy":
			return _deploy(p)
		"sell":
			return _sell(p)
		"go":
			return _go(p)
		"back":
			return _back(p)
		"exit":
			return _exit(p)
		"freeze":
			return _freeze(p)
		"pause":
			return _pause(p)
		"speed":
			return _speed(p)
		"log":
			return _log(p)
		"fight":
			return _fight(p)
		"accept":
			return _accept(p)
		"skip":
			return _skip(p)
		"home":
			return _home(p)
		"menu":
			return _menu(p)
		"settings":
			return _settings(p)
		"plus":
			return _plus(p)
		"power":
			return _power(p)
		"book_open":
			return _book_open(p)
		"store":
			return _store(p)
		"user_round":
			return _user_round(p)
		"swords":
			return _swords(p)
		"rotate_ccw":
			return _rotate_ccw(p)
		"flame":
			return _flame(p)
		"search":
			return _search(p)
		"filter":
			return _filter(p)
		"cat":
			return _cat(p)
		"chevron_left":
			return _chevron_left(p)
		"chevron_right":
			return _chevron_right(p)
	return 1.0e9


static func _coin(p: Vector2) -> float:
	## 圆币 + 中间方孔（古钱造型）。
	var body := _circle(p, Vector2.ZERO, 0.68)
	var hole := _box(p, Vector2.ZERO, Vector2(0.19, 0.19), 0.05)
	return _sub(body, hole)


static func _interest(p: Vector2) -> float:
	## 币环 + 加号：利息 / 收益。
	var ring := _ring(p, Vector2.ZERO, 0.62, THIN)
	var h := _seg(p, Vector2(-0.26, 0.0), Vector2(0.26, 0.0), STROKE * 0.82)
	var v := _seg(p, Vector2(0.0, -0.26), Vector2(0.0, 0.26), STROKE * 0.82)
	return _union(ring, _union(h, v))


static func _refresh(p: Vector2) -> float:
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


static func _deploy(p: Vector2) -> float:
	## 上箭头 + 底座横条：一键上阵。
	var shaft := _seg(p, Vector2(0.0, 0.34), Vector2(0.0, -0.20), STROKE)
	var head := _poly(p, [Vector2(0.0, -0.70), Vector2(0.40, -0.16), Vector2(-0.40, -0.16)]) - 0.04
	var base := _seg(p, Vector2(-0.62, 0.56), Vector2(0.62, 0.56), STROKE)
	return _union(_union(shaft, head), base)


static func _sell(p: Vector2) -> float:
	## 购物袋：袋身圆角方 + 提手半圆环。
	var body := _box(p, Vector2(0.0, 0.20), Vector2(0.50, 0.46), 0.14)
	var handle := _arc(p, Vector2(0.0, -0.18), 0.26, PI, TAU, THIN)
	return _union(body, handle)


static func _go(p: Vector2) -> float:
	## 右箭头。
	var shaft := _seg(p, Vector2(-0.62, 0.0), Vector2(0.10, 0.0), STROKE * 1.15)
	var head := _poly(p, [Vector2(0.62, 0.0), Vector2(-0.02, -0.46), Vector2(-0.02, 0.46)]) - 0.05
	return _union(shaft, head)


static func _back(p: Vector2) -> float:
	## 左箭头。
	var shaft := _seg(p, Vector2(0.62, 0.0), Vector2(-0.10, 0.0), STROKE * 1.15)
	var head := _poly(p, [Vector2(-0.62, 0.0), Vector2(0.02, -0.46), Vector2(0.02, 0.46)]) - 0.05
	return _union(shaft, head)


static func _exit(p: Vector2) -> float:
	## 圆头叉号（退出 / 关闭）。
	var a := _seg(p, Vector2(-0.50, -0.50), Vector2(0.50, 0.50), STROKE * 1.15)
	var b := _seg(p, Vector2(-0.50, 0.50), Vector2(0.50, -0.50), STROKE * 1.15)
	return _union(a, b)


static func _freeze(p: Vector2) -> float:
	## 六出雪花（三根圆头细长线）。
	var d := 1.0e9
	for i in 3:
		var ang := PI * float(i) / 3.0
		var dir := Vector2(cos(ang), sin(ang)) * 0.66
		d = minf(d, _seg(p, -dir, dir, STROKE * 0.86))
	return d


static func _pause(p: Vector2) -> float:
	## 两根圆角竖条。
	var l := _box(p, Vector2(-0.28, 0.0), Vector2(0.15, 0.56), 0.11)
	var r := _box(p, Vector2(0.28, 0.0), Vector2(0.15, 0.56), 0.11)
	return _union(l, r)


static func _speed(p: Vector2) -> float:
	## 双右尖括号（快进）。
	var a1 := _seg(p, Vector2(-0.60, -0.46), Vector2(-0.10, 0.0), STROKE)
	var a2 := _seg(p, Vector2(-0.10, 0.0), Vector2(-0.60, 0.46), STROKE)
	var b1 := _seg(p, Vector2(0.06, -0.46), Vector2(0.56, 0.0), STROKE)
	var b2 := _seg(p, Vector2(0.56, 0.0), Vector2(0.06, 0.46), STROKE)
	return _union(_union(a1, a2), _union(b1, b2))


static func _log(p: Vector2) -> float:
	## 三根圆头横线（日志列表）。
	var d := 1.0e9
	for y in [-0.42, 0.0, 0.42]:
		d = minf(d, _seg(p, Vector2(-0.56, y), Vector2(0.56, y), STROKE * 0.92))
	return d


static func _fight(p: Vector2) -> float:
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


static func _accept(p: Vector2) -> float:
	## 圆头对勾。
	var a := _seg(p, Vector2(-0.52, 0.04), Vector2(-0.16, 0.42), STROKE * 1.1)
	var b := _seg(p, Vector2(-0.16, 0.42), Vector2(0.56, -0.42), STROKE * 1.1)
	return _union(a, b)


static func _skip(p: Vector2) -> float:
	## 跳过：圆角右三角 + 竖条。
	var tri := _poly(p, [Vector2(-0.44, -0.52), Vector2(-0.44, 0.52), Vector2(0.14, 0.0)]) - 0.06
	var bar := _seg(p, Vector2(0.44, -0.48), Vector2(0.44, 0.48), STROKE)
	return _union(tri, bar)


static func _menu(p: Vector2) -> float:
	## 三个圆点「⋯」（顶部环形功能菜单主按钮）。
	var d := _circle(p, Vector2(-0.52, 0.0), 0.18)
	d = _union(d, _circle(p, Vector2(0.0, 0.0), 0.18))
	d = _union(d, _circle(p, Vector2(0.52, 0.0), 0.18))
	return d


static func _settings(p: Vector2) -> float:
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


static func _power(p: Vector2) -> float:
	## 电源：顶部开口的圆环 + 顶部竖线（退出游戏）。
	var ring := _arc(p, Vector2.ZERO, 0.56, deg_to_rad(-55.0), deg_to_rad(235.0), STROKE)
	var bar := _seg(p, Vector2(0.0, -0.74), Vector2(0.0, 0.02), STROKE)
	return _union(ring, bar)


static func _plus(p: Vector2) -> float:
	## 圆头加号（预留 / 添加）。
	var h := _seg(p, Vector2(-0.52, 0.0), Vector2(0.52, 0.0), STROKE * 1.1)
	var v := _seg(p, Vector2(0.0, -0.52), Vector2(0.0, 0.52), STROKE * 1.1)
	return _union(h, v)


static func _home(p: Vector2) -> float:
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


static func _book_open(p: Vector2) -> float:
	## 打开的书：左右两页空心圆角页 + 中缝。
	var left := absf(_box(p, Vector2(-0.31, 0.02), Vector2(0.27, 0.46), 0.08)) - THIN
	var right := absf(_box(p, Vector2(0.31, 0.02), Vector2(0.27, 0.46), 0.08)) - THIN
	var spine := _seg(p, Vector2(0.0, -0.42), Vector2(0.0, 0.46), THIN)
	return _union(_union(left, right), spine)


static func _store(p: Vector2) -> float:
	## 摊位：遮阳棚 + 屋身，挖一扇圆角门。
	var awning := _box(p, Vector2(0.0, -0.46), Vector2(0.66, 0.20), 0.08)
	var body := _box(p, Vector2(0.0, 0.18), Vector2(0.54, 0.44), 0.10)
	var door := _box(p, Vector2(0.0, 0.36), Vector2(0.16, 0.26), 0.05)
	return _sub(_union(awning, body), door)


static func _user_round(p: Vector2) -> float:
	## 人物：圆头空心 + 肩部上拱弧线。
	var head := _ring(p, Vector2(0.0, -0.30), 0.30, THIN)
	var shoulders := _arc(p, Vector2(0.0, 0.64), 0.50, PI * 1.06, PI * 1.94, THIN)
	return _union(head, shoulders)


static func _swords(p: Vector2) -> float:
	## 交叉双剑：两条斜刃 + 靠近柄端的短护手。
	var blade_a := _seg(p, Vector2(-0.58, -0.58), Vector2(0.42, 0.42), STROKE * 0.9)
	var blade_b := _seg(p, Vector2(0.58, -0.58), Vector2(-0.42, 0.42), STROKE * 0.9)
	var guard_a := _seg(p, Vector2(0.10, 0.54), Vector2(0.54, 0.10), THIN * 1.1)
	var guard_b := _seg(p, Vector2(-0.10, 0.54), Vector2(-0.54, 0.10), THIN * 1.1)
	return _union(_union(blade_a, blade_b), _union(guard_a, guard_b))


static func _rotate_ccw(p: Vector2) -> float:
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


static func _flame(p: Vector2) -> float:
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


static func _chevron_left(p: Vector2) -> float:
	## 左尖括号：两段圆头斜线。
	var top := _seg(p, Vector2(0.16, -0.46), Vector2(-0.30, 0.0), STROKE)
	var bottom := _seg(p, Vector2(-0.30, 0.0), Vector2(0.16, 0.46), STROKE)
	return _union(top, bottom)


static func _chevron_right(p: Vector2) -> float:
	var top := _seg(p, Vector2(-0.16, -0.46), Vector2(0.30, 0.0), STROKE)
	var bottom := _seg(p, Vector2(0.30, 0.0), Vector2(-0.16, 0.46), STROKE)
	return _union(top, bottom)


static func _search(p: Vector2) -> float:
	## 放大镜：镜圈 + 斜柄。
	var lens := _ring(p, Vector2(-0.10, -0.10), 0.40, STROKE)
	var handle := _seg(p, Vector2(0.20, 0.20), Vector2(0.58, 0.58), STROKE * 1.05)
	return _union(lens, handle)


static func _filter(p: Vector2) -> float:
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


static func _cat(p: Vector2) -> float:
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
