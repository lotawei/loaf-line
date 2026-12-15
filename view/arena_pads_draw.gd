class_name ArenaPadsDraw
extends Node2D

## 草墩/土坑代码绘制：站位坐标与配色全部来自 data/ui/arena_layout.json。
## 扁平矢量语言（与 pen.dev 棋子同一套）：不规则椭圆墩身 + 平涂色层（土壁 / 外沿 / 顶面 / 顶面亮斑）
## + 圆头草叶；顶面不再撒硬像素噪点，边界用解析抗锯齿（无阶梯锯齿），投影是柔和椭圆半透明影
## （UiArt.soft_shadow，无点阵/无硬边）。同 seed 永远同一形状；贴图按 side/slot/尺寸静态缓存。

const SIDES := ["enemy", "player"]
const SIDE_SALT := {"enemy": 101, "player": 211}
## 边界外留给草叶的留白（逻辑像素）
const BLADE_MARGIN := 15.0

static var _tex_cache: Dictionary = {}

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


## —— 平涂贴图生成：解析抗锯齿，逐像素按层合成 ——
static func _pad_tex(
	side: String,
	slot: int,
	center: Vector2,
	half: Vector2,
	art: Dictionary,
	colors: Dictionary,
	base_seed: int
) -> Dictionary:
	var key := (
		"%s|%d|%d|%d|%d|%d"
		% [
			side,
			slot,
			int(round(center.x)),
			int(round(center.y)),
			int(round(half.x)),
			int(round(half.y))
		]
	)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var seed_val := base_seed + int(SIDE_SALT.get(side, 0)) + slot * 997
	var amp := float(art.get("noise_amplitude", 0.14))
	var wall_px := float(art.get("wall_px", 13))
	var rim_px := float(art.get("rim_px", 3))
	var blade_px := float(art.get("blade_px", 9))
	var blade_count := int(art.get("blade_count", 14))
	var c_wall_dark := _col(colors, "wall_dark", Color("4A3020"))
	var c_wall := _col(colors, "wall", Color("6B4A32"))
	var c_rim := _col(colors, "rim", Color("7A5237"))
	var c_top := _col(colors, "top", Color("C49A6C"))
	var c_top_hi := _col(colors, "top_hi", Color("E6C092"))
	var c_top_dark := _col(colors, "top_dark", Color("A67B50"))
	var c_blade := _col(colors, "blade", Color("8A9E52"))
	var tbl := FlatBlob.factor_table(seed_val, amp)
	var hi_tbl := FlatBlob.factor_table(seed_val + 17, amp * 0.6)
	# 贴图边界（相对 center 的逻辑像素）
	var ext_x := half.x * 1.24 + BLADE_MARGIN
	var ext_y := half.y * 1.24 + BLADE_MARGIN
	var origin := Vector2(-ext_x, -ext_y)
	var w := int(ceil(ext_x * 2.0))
	var h := int(ceil(ext_y * 2.0 + wall_px))
	var buf := PackedFloat32Array()
	buf.resize(w * h * 4)
	var hi_center := Vector2(-half.x * 0.16, -half.y * 0.20)
	var hi_half := Vector2(half.x * 0.54, half.y * 0.46)
	# 顶面内缩：把坐标放大 1/(1-rim/half)，等价于半轴收缩 rim_px
	var shrink_x := 1.0 / (1.0 - rim_px / half.x)
	var shrink_y := 1.0 / (1.0 - rim_px / half.y)
	for iy in h:
		for ix in w:
			var dx := origin.x + float(ix) + 0.5
			var dy := origin.y + float(iy) + 0.5
			var idx := iy * w + ix
			# 四层：土壁最暗（向下错位最多）→ 土壁 → 外沿 → 顶面（底缘 3px 压一档暗色）→ 亮斑
			FlatBlob.over(
				buf,
				idx,
				c_wall_dark,
				FlatBlob.cov(FlatBlob.blob_sd(dx, dy - wall_px, half, tbl, 1.02))
			)
			FlatBlob.over(
				buf,
				idx,
				c_wall,
				FlatBlob.cov(FlatBlob.blob_sd(dx, dy - wall_px * 0.55, half, tbl, 1.02))
			)
			FlatBlob.over(buf, idx, c_rim, FlatBlob.cov(FlatBlob.blob_sd(dx, dy, half, tbl, 1.03)))
			FlatBlob.over(
				buf,
				idx,
				c_top_dark,
				FlatBlob.cov(FlatBlob.blob_sd(dx * shrink_x, (dy - 3.0) * shrink_y, half, tbl, 1.0))
			)
			FlatBlob.over(
				buf,
				idx,
				c_top,
				FlatBlob.cov(FlatBlob.blob_sd(dx * shrink_x, dy * shrink_y, half, tbl, 1.0))
			)
			FlatBlob.over(
				buf,
				idx,
				Color(c_top_hi, 0.92),
				(
					FlatBlob.cov(
						FlatBlob.blob_sd(dx - hi_center.x, dy - hi_center.y, hi_half, hi_tbl, 1.0)
					)
					* 0.92
				)
			)
	# 草叶：圆头叶片，从墩沿向外冒；烘焙在墩身后方
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 53
	for i in blade_count:
		var ang := TAU * float(i) / float(maxi(blade_count, 1)) + rng.randf_range(-0.12, 0.12)
		var f := FlatBlob.sample_factor(tbl, ang)
		var base := Vector2(cos(ang) * half.x * f * 1.02, sin(ang) * half.y * f * 1.02)
		var dir := Vector2(cos(ang), sin(ang) * 0.8).normalized()
		var length := blade_px * rng.randf_range(0.7, 1.15)
		_blade_into(buf, w, h, origin, base + dir * length * 0.55, dir, length * 0.62, 2.3, c_blade)
	# 少量墩沿草芽压在顶面内侧，让草墩读起来是草垫不是土堆
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = seed_val + 131
	for i in 4:
		var ang2 := rng2.randf() * TAU
		var f2 := FlatBlob.sample_factor(tbl, ang2)
		var base2 := Vector2(
			cos(ang2) * (half.x - rim_px) * f2 * 0.86, sin(ang2) * (half.y - rim_px) * f2 * 0.86
		)
		var dir2 := Vector2(cos(ang2) * 0.35, -1.0).normalized()
		var length2 := blade_px * 0.62
		_blade_into(
			buf, w, h, origin, base2 + dir2 * length2 * 0.55, dir2, length2 * 0.62, 2.0, c_blade
		)
	var img := FlatBlob.to_image(buf, w, h)
	img.generate_mipmaps()
	var out := {"tex": ImageTexture.create_from_image(img), "origin": origin}
	_tex_cache[key] = out
	return out


static func _col(colors: Dictionary, key: String, fallback: Color) -> Color:
	if not colors.has(key):
		return fallback
	return Color(str(colors[key]))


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
	## 圆头叶片：按叶片局部坐标的椭圆距离场合成到像素缓冲。
	var reach := half_len + 3.0
	var x0 := maxi(int(floor(mid.x - reach - origin.x)), 0)
	var x1 := mini(int(ceil(mid.x + reach - origin.x)), w - 1)
	var y0 := maxi(int(floor(mid.y - reach - origin.y)), 0)
	var y1 := mini(int(ceil(mid.y + reach - origin.y)), h - 1)
	var perp := Vector2(-dir.y, dir.x)
	for iy in range(y0, y1 + 1):
		for ix in range(x0, x1 + 1):
			var px := origin.x + float(ix) + 0.5 - mid.x
			var py := origin.y + float(iy) + 0.5 - mid.y
			var u := (px * dir.x + py * dir.y) / half_len
			var v := (px * perp.x + py * perp.y) / across
			var q := sqrt(u * u + v * v)
			var coverage := clampf(
				0.5 - (q - 1.0) * minf(half_len, across) / FlatBlob.AA_PX, 0.0, 1.0
			)
			if coverage > 0.0:
				FlatBlob.over(buf, iy * w + ix, col, coverage)
