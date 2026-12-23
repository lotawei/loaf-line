class_name VfxShapes
extends RefCounted

## 元素系语义粒子的分派层：11 种元素形状的绘制与几何 helper 已原样迁到
## VfxShapeDraw（view/vfx_shape_draw.gd）；这里只留 kind 名单 / draw_kind 分派 /
## 常量别名与同名 static 薄委托，外部调用路径不变（VfxLayer 与测试只走
## is_element_kind / draw_kind）。确定性画法：没有随机数状态、没有描边。

const GOLDEN := VfxShapeDraw.GOLDEN
const SEGS := VfxShapeDraw.SEGS
const ELEMENT_KINDS := [
	"flame",
	"ember",
	"shard",
	"frost_ring",
	"ripple",
	"splash",
	"smoke",
	"miasma",
	"bubble",
	"dizzy",
	"mist",
]


static func is_element_kind(kind: String) -> bool:
	return ELEMENT_KINDS.has(kind)


static func draw_kind(kind: String, canvas, p: Dictionary) -> void:
	match kind:
		"flame":
			draw_flame(canvas, p)
		"ember":
			draw_ember(canvas, p)
		"shard":
			draw_shard(canvas, p)
		"frost_ring":
			draw_frost_ring(canvas, p)
		"ripple":
			draw_ripple(canvas, p)
		"splash":
			draw_splash(canvas, p)
		"smoke":
			draw_smoke(canvas, p)
		"miasma":
			draw_miasma(canvas, p)
		"bubble":
			draw_bubble(canvas, p)
		"dizzy":
			draw_dizzy(canvas, p)
		"mist":
			draw_mist(canvas, p)


static func draw_flame(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_flame(canvas, p)


static func draw_ember(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_ember(canvas, p)


static func draw_shard(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_shard(canvas, p)


static func draw_frost_ring(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_frost_ring(canvas, p)


static func draw_ripple(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_ripple(canvas, p)


static func draw_splash(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_splash(canvas, p)


static func draw_smoke(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_smoke(canvas, p)


static func draw_miasma(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_miasma(canvas, p)


static func draw_bubble(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_bubble(canvas, p)


static func draw_dizzy(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_dizzy(canvas, p)


static func draw_mist(canvas, p: Dictionary) -> void:
	VfxShapeDraw.draw_mist(canvas, p)


static func _ribbon_points(
	center: Vector2, half_len: float, thickness: float, wave: float, phase: float, segs: int = 8
) -> PackedVector2Array:
	return VfxShapeDraw._ribbon_points(center, half_len, thickness, wave, phase, segs)


static func _puff(
	canvas, p: Dictionary, center: Vector2, radius: float, a: float, phase: float
) -> void:
	VfxShapeDraw._puff(canvas, p, center, radius, a, phase)


static func _splash_pos(
	origin: Vector2, dirx: float, spread: float, apex: float, own: float
) -> Vector2:
	return VfxShapeDraw._splash_pos(origin, dirx, spread, apex, own)


static func _tongue_points(
	base: Vector2, half_w: float, height: float, lean: float
) -> PackedVector2Array:
	return VfxShapeDraw._tongue_points(base, half_w, height, lean)


static func _ellipse_points(
	center: Vector2, rx: float, ry: float, segs: int = SEGS
) -> PackedVector2Array:
	return VfxShapeDraw._ellipse_points(center, rx, ry, segs)


static func _blob_points(
	center: Vector2, rx: float, ry: float, wobble: float, phase: float, segs: int = 14
) -> PackedVector2Array:
	return VfxShapeDraw._blob_points(center, rx, ry, wobble, phase, segs)


static func _star_points(
	center: Vector2, outer: float, inner: float, count: int, rot: float
) -> PackedVector2Array:
	return VfxShapeDraw._star_points(center, outer, inner, count, rot)


static func _fpos(i: int, salt: float) -> float:
	return VfxShapeDraw._fpos(i, salt)


static func _ease(t: float, mode: String) -> float:
	return VfxShapeDraw._ease(t, mode)
