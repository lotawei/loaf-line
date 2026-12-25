class_name VfxShapeDraw
extends RefCounted

## 元素系语义粒子的程序化画法（冰 / 水 / 火 / 烟 / 雾 / 毒 / 眩晕）：扁平色块 + 确定性几何，无贴图 / 随机 / 描边。
## 参数来自 VfxLayer 的配方字典 p；canvas 需实现 draw_circle / draw_colored_polygon / draw_polyline / draw_line。
## 实现在 VfxShapeWater（水 / 冰）/ VfxShapeFire（火 / 烟 / 雾 / 眩晕）；本文件只留 11 个同名薄委托 + 几何 helper 薄委托。

const GOLDEN := VfxShapeGeom.GOLDEN
const SEGS := VfxShapeGeom.SEGS


static func draw_flame(canvas, p: Dictionary) -> void:
	VfxShapeFire.draw_flame(canvas, p)


static func draw_ember(canvas, p: Dictionary) -> void:
	VfxShapeFire.draw_ember(canvas, p)


static func draw_shard(canvas, p: Dictionary) -> void:
	VfxShapeWater.draw_shard(canvas, p)


static func draw_frost_ring(canvas, p: Dictionary) -> void:
	VfxShapeWater.draw_frost_ring(canvas, p)


static func draw_ripple(canvas, p: Dictionary) -> void:
	VfxShapeWater.draw_ripple(canvas, p)


static func draw_splash(canvas, p: Dictionary) -> void:
	VfxShapeWater.draw_splash(canvas, p)


static func draw_smoke(canvas, p: Dictionary) -> void:
	VfxShapeFire.draw_smoke(canvas, p)


static func draw_miasma(canvas, p: Dictionary) -> void:
	VfxShapeFire.draw_miasma(canvas, p)


static func draw_bubble(canvas, p: Dictionary) -> void:
	VfxShapeWater.draw_bubble(canvas, p)


static func draw_dizzy(canvas, p: Dictionary) -> void:
	VfxShapeFire.draw_dizzy(canvas, p)


static func draw_mist(canvas, p: Dictionary) -> void:
	VfxShapeFire.draw_mist(canvas, p)


static func _ribbon_points(
	center: Vector2, half_len: float, thickness: float, wave: float, phase: float, segs: int = 8
) -> PackedVector2Array:
	return VfxShapeGeom.ribbon_points(center, half_len, thickness, wave, phase, segs)


static func _puff(canvas, p: Dictionary, c: Vector2, r: float, a: float, ph: float) -> void:
	for draw in VfxShapeGeom.puff_draws(p, c, r, a, ph):
		canvas.draw_colored_polygon(draw[0], draw[1])


static func _splash_pos(o: Vector2, dirx: float, spread: float, apex: float, own: float) -> Vector2:
	return VfxShapeGeom.splash_pos(o, dirx, spread, apex, own)


static func _tongue_points(b: Vector2, w: float, h: float, lean: float) -> PackedVector2Array:
	return VfxShapeGeom.tongue_points(b, w, h, lean)


static func _ellipse_points(c: Vector2, rx: float, ry: float, segs: int = 24) -> PackedVector2Array:
	return VfxShapeGeom.ellipse_points(c, rx, ry, segs)


static func _blob_points(
	center: Vector2, rx: float, ry: float, wobble: float, phase: float, segs: int = 14
) -> PackedVector2Array:
	return VfxShapeGeom.blob_points(center, rx, ry, wobble, phase, segs)


static func _star_points(c: Vector2, o: float, i: float, n: int, rot: float) -> PackedVector2Array:
	return VfxShapeGeom.star_points(c, o, i, n, rot)


static func _fpos(i: int, salt: float) -> float:
	return VfxShapeGeom.fpos(i, salt)


static func _ease(t: float, mode: String) -> float:
	return VfxShapeGeom.ease(t, mode)
