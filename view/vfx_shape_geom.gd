class_name VfxShapeGeom
extends RefCounted

## 元素系语义粒子的纯几何 / 采样 helper——从 VfxShapeDraw 原样迁出。
## 全 static、纯函数式：入参只有数值 / 字典，不碰 canvas、不读宿主、不反向引用 VfxShapeDraw，
## 返回值只是点集 / 颜色 / 位置（画布绘制留在 VfxShapeDraw）。
## 同一组参数每次算出同一组结果（无随机数状态），边界（点数 <2 / 退化尺寸）不崩。

const GOLDEN := 2.399963
const SEGS := 24


## 横向梭形丝带：两端收尖、中间厚、带轻微起伏——薄雾的层流条带（不是圆团）。
static func ribbon_points(
	center: Vector2, half_len: float, thickness: float, wave: float, phase: float, segs: int = 8
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if segs < 1:
		return pts
	for i in segs + 1:
		var u := float(i) / float(segs)
		var env := sin(u * PI)
		var x := center.x - half_len + 2.0 * half_len * u
		var w := sin(u * PI * 2.0 + phase + wave * 0.15) * thickness * 0.28
		pts.append(Vector2(x, center.y - thickness * env * 0.5 + w))
	for i in range(segs, -1, -1):
		var u2 := float(i) / float(segs)
		var env2 := sin(u2 * PI)
		var x2 := center.x - half_len + 2.0 * half_len * u2
		var w2 := sin(u2 * PI * 2.0 + phase + wave * 0.15) * thickness * 0.28
		pts.append(Vector2(x2, center.y + thickness * env2 * 0.5 + w2))
	return pts


## 一团烟的命令表：先中心大瓣（底部暗两档底团），再围一圈不规则小瓣，叠浅色高光。
## 返回 [点集, 颜色] 列表，顺序与迁出前 _puff 的绘制命令逐条一致；退化参数返回空表。
static func puff_draws(
	p: Dictionary, center: Vector2, radius: float, a: float, phase: float
) -> Array:
	if radius <= 0.3 or a <= 0.01:
		return []
	var color: Color = p.get("color", Color.WHITE)
	var core: Color = p.get("core_color", Color.WHITE)
	var lobes: int = clampi(int(p.get("lobes", 4)), 1, 8)
	var core_alpha: float = float(p.get("core_alpha", 0.9))
	## 底部暗两档的底团：给烟团体积感（上亮下暗拉大对比），不靠描边
	var shade := color.darkened(0.26)
	var out: Array = []
	var under := blob_points(
		center + Vector2(0.0, radius * 0.2), radius * 0.84, radius * 0.84 * 0.85, 0.1, phase + 1.3
	)
	out.append([under, Color(shade, a * 0.46)])
	for k in lobes:
		var hk := fpos(k + 1, phase)
		var hk2 := fpos(k + 5, phase)
		var c := center
		var r := radius * 0.82
		if k > 0:
			var ang := TAU * float(k - 1) / float(maxi(lobes - 1, 1)) + phase * 0.7 + hk * 0.4
			var off := radius * (0.42 + 0.22 * hk2)
			c += Vector2(cos(ang) * off, sin(ang) * off * 0.86 - radius * 0.1)
			r = radius * (0.5 + 0.24 * hk)
		var wob := 0.08 + 0.05 * hk
		var pts := blob_points(c, r, r * (0.82 + 0.24 * hk2), wob, phase + float(k) * 1.13)
		var blob_a := a * 0.58 if k == 0 else a * 0.46
		out.append([pts, Color(color, blob_a)])
		if core_alpha > 0.01 and k < 4:
			var hi := blob_points(
				c + Vector2(-r * 0.16, -r * 0.22), r * 0.54, r * 0.48, 0.07, phase + float(k)
			)
			out.append([hi, Color(core.lerp(color, 0.06), a * core_alpha * 0.68)])
	return out


## 抛物线上一帧的位置：起点附近起飞、中点到顶、末端回落到地面略偏外。
static func splash_pos(
	origin: Vector2, dirx: float, spread: float, apex: float, own: float
) -> Vector2:
	var x := origin.x + dirx * spread * (0.25 + 0.75 * own)
	var y := origin.y + 4.0 - apex * 4.0 * own * (1.0 - own) + 10.0 * own * own
	return Vector2(x, y)


## 叶形火舌：宽底、收尖、可偏斜（lean 为顶端横向比例）。
static func tongue_points(
	base: Vector2, half_w: float, height: float, lean: float
) -> PackedVector2Array:
	var tip := base + Vector2(lean * height, -height)
	return PackedVector2Array(
		[
			base + Vector2(-half_w, 0.0),
			base + Vector2(-half_w * 0.92, -height * 0.32),
			base + Vector2(-half_w * 0.52, -height * 0.68),
			tip,
			base + Vector2(half_w * 0.52, -height * 0.68),
			base + Vector2(half_w * 0.92, -height * 0.32),
			base + Vector2(half_w, 0.0),
			base + Vector2(0.0, half_w * 0.35),
		]
	)


## 椭圆采样点（默认不闭合；环要闭合就再 append 第一个点）。
static func ellipse_points(
	center: Vector2, rx: float, ry: float, segs: int = SEGS
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if segs < 1:
		return pts
	for i in segs:
		var a := TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## 不规则软团轮廓：半径受 3 次 / 5 次谐波扰动，读成「气团」而不是规整圆。
static func blob_points(
	center: Vector2, rx: float, ry: float, wobble: float, phase: float, segs: int = 14
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if segs < 1:
		return pts
	for i in segs:
		var a := TAU * float(i) / float(segs)
		var m := 1.0 + wobble * (sin(a * 3.0 + phase) * 0.6 + sin(a * 5.0 - phase * 1.3) * 0.4)
		pts.append(center + Vector2(cos(a) * rx * m, sin(a) * ry * m))
	return pts


## 五角星 / 十字星通用：outer 外半径、inner 内半径、count 角数。
static func star_points(
	center: Vector2, outer: float, inner: float, count: int, rot: float
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var total := maxi(count, 2) * 2
	for i in total:
		var a := rot - PI * 0.5 + TAU * float(i) / float(total)
		var r := outer if i % 2 == 0 else inner
		pts.append(center + Vector2(cos(a) * r, sin(a) * r))
	return pts


## 固定相位散布：同一层每次重画哈希值一致（不存随机数状态）。
static func fpos(i: int, salt: float) -> float:
	return fposmod(float(i) * GOLDEN + salt * 0.137, 1.0)


static func ease(t: float, mode: String) -> float:
	match mode:
		"linear":
			return t
		"out_cubic":
			return 1.0 - pow(1.0 - t, 3.0)
		"in_out_quad":
			return t * t * (3.0 - 2.0 * t)
		_:
			return 1.0 - pow(1.0 - t, 2.0)
