class_name ArenaPadsDraw
extends Node2D

## 草墩/土坑代码绘制：站位坐标与配色全部来自 data/ui/arena_layout.json。
## 扁平矢量语言（与 pen.dev 棋子同一套）：不规则椭圆墩身 + 平涂色层（土壁 / 外沿 / 顶面 / 顶面亮斑）
## + 圆头草叶；顶面不再撒硬像素噪点，边界用解析抗锯齿（无阶梯锯齿），投影是柔和椭圆半透明影
## （UiArt.soft_shadow，无点阵/无硬边）。同 seed 永远同一形状；贴图按 side/slot/尺寸静态缓存。
## 纯像素栅格化（贴图缓存 / _pad_tex / _raster_base / prewarm / _col / _blade_into）在 ArenaPadsRaster，
## 这里只留节点绘制（_ready / pad_specs / pad_count / _spec_seed / _draw / _draw_pad）与同名薄委托。

const SIDES := ["enemy", "player"]
const SIDE_SALT := ArenaPadsRaster.SIDE_SALT
## 边界外留给草叶的留白（逻辑像素）
const BLADE_MARGIN := ArenaPadsRaster.BLADE_MARGIN

var stage_size: Vector2 = Vector2(702.0, 806.0)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func pad_specs(side: String = "") -> Array:
	## 草墩规格（逻辑像素）。side 为空返回双方全部（敌我复用同一生成器）。
	var out: Array = []
	for s in SIDES:
		if side != "" and s != side:
			continue
		for spec in ArenaLayout.pad_specs(s, stage_size):
			out.append(spec)
	return out


func pad_count(side: String = "") -> int:
	return pad_specs(side).size()


func _spec_seed(side: String, slot: int, base_seed: int) -> int:
	return base_seed + int(SIDE_SALT.get(side, 0)) + slot * 997


func _draw() -> void:
	var specs: Array = []
	for side in SIDES:
		var art := ArenaLayout.pad_art_for(side)
		var colors: Dictionary = (art.get("colors", {}) as Dictionary).get(side, {})
		for spec in ArenaLayout.pad_specs(side, stage_size):
			# 记下本墩配色与 side 参数，按中心 y 从远到近画：前排压住后排，叠压关系清楚
			var item: Dictionary = (spec as Dictionary).duplicate()
			item["_colors"] = colors
			item["_art"] = art
			specs.append(item)
	specs.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return (a["center"] as Vector2).y < (b["center"] as Vector2).y
	)
	for spec in specs:
		_draw_pad(spec, spec["_art"], spec["_colors"])


func _draw_pad(spec: Dictionary, art: Dictionary, colors: Dictionary) -> void:
	var side := str(spec["side"])
	var slot := int(spec["slot"])
	var center: Vector2 = spec["center"]
	var half: Vector2 = spec["half"]
	var pack := _pad_tex(side, slot, center, half, art, colors, int(art.get("seed", 20261215)))
	# 1) 柔和椭圆投影：中心浓、边缘平滑衰减到 0（无点阵、无硬边）
	var so: Variant = art.get("shadow_offset", [4, 7])
	var sh_off := Vector2(2.0, 7.0)
	if so is Array and (so as Array).size() >= 2:
		sh_off = Vector2(float(so[0]), float(so[1]))
	var wall_px := float(art.get("wall_px", 13))
	var sh_center := center + Vector2(sh_off.x * 0.5, wall_px * 0.55)
	var sh_half := Vector2(half.x * 1.28, half.y * 1.32)
	draw_texture_rect(
		UiArt.soft_shadow(), Rect2(sh_center - sh_half, sh_half * 2.0), false, Color(1, 1, 1, 0.75)
	)
	# 紧贴墩底的接触影：整体下移一格、略放大，让草墩"落"在草皮上而不是浮着
	var ct_center := center + Vector2(0.0, wall_px)
	var ct_half := Vector2(half.x * 1.10, half.y * 1.12)
	draw_texture_rect(
		UiArt.soft_shadow(), Rect2(ct_center - ct_half, ct_half * 2.0), false, Color(1, 1, 1, 0.95)
	)
	# 2) 墩身（含草叶）平涂贴图
	draw_texture(pack["tex"], center + pack["origin"])


static func _pad_tex(
	side: String,
	slot: int,
	center: Vector2,
	half: Vector2,
	art: Dictionary,
	colors: Dictionary,
	base_seed: int
) -> Dictionary:
	return ArenaPadsRaster._pad_tex(side, slot, center, half, art, colors, base_seed)


static func _raster_base(
	buf: PackedFloat32Array,
	w: int,
	h: int,
	origin: Vector2,
	half: Vector2,
	tbl: PackedFloat32Array,
	hi_tbl: PackedFloat32Array,
	hi_center: Vector2,
	hi_half: Vector2,
	shrink_x: float,
	shrink_y: float,
	wall_px: float,
	cols: Array
) -> void:
	ArenaPadsRaster._raster_base(
		buf, w, h, origin, half, tbl, hi_tbl, hi_center, hi_half, shrink_x, shrink_y, wall_px, cols
	)


static func prewarm(side: String, slot: int, stage_size: Vector2) -> void:
	ArenaPadsRaster.prewarm(side, slot, stage_size)


static func _col(colors: Dictionary, key: String, fallback: Color) -> Color:
	return ArenaPadsRaster._col(colors, key, fallback)


static func _blade_into(
	buf: PackedFloat32Array,
	w: int,
	h: int,
	origin: Vector2,
	mid: Vector2,
	dir: Vector2,
	half_len: float,
	across: float,
	col: Color
) -> void:
	ArenaPadsRaster._blade_into(buf, w, h, origin, mid, dir, half_len, across, col)
