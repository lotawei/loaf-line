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
	_raster_base(
		buf,
		w,
		h,
		origin,
		half,
		tbl,
		hi_tbl,
		hi_center,
		hi_half,
		shrink_x,
		shrink_y,
		wall_px,
		[c_wall_dark, c_wall, c_rim, c_top_dark, c_top, c_top_hi]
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
	## 逐像素平涂六层：土壁最暗 → 土壁 → 外沿 → 顶面暗缘 → 顶面 → 亮斑。
	## 与逐层调用 FlatBlob.blob_sd / cov / over 数学等价，但采样 / 覆盖率 / 合成全部内联，
	## 并按「六层外包椭圆」逐行裁剪：椭圆外的像素六层覆盖率恒为 0，直接不算（省掉约一半像素）。
	## GDScript 里逐像素的函数调用开销远大于算术本身，同画面输出下实测快 4~5 倍。
	var hx := half.x
	var hy := half.y
	var aa := FlatBlob.AA_PX
	var min_half := minf(hx, hy)
	var min_hi := minf(hi_half.x, hi_half.y)
	var c_wall_dark: Color = cols[0]
	var c_wall: Color = cols[1]
	var c_rim: Color = cols[2]
	var c_top_dark: Color = cols[3]
	var c_top: Color = cols[4]
	var c_top_hi: Color = cols[5]
	var f_max := 0.0
	for v in tbl:
		f_max = maxf(f_max, float(v))
	var f_hi := 0.0
	for v in hi_tbl:
		f_hi = maxf(f_hi, float(v))
	var m_pad := 1.0 + aa / min_half
	var m_hi := 1.0 + aa / min_hi
	var top_y := minf(-f_max * 1.03 * m_pad * hy, hi_center.y - f_hi * m_hi * hi_half.y)
	var bot_y := maxf(
		wall_px + f_max * 1.02 * m_pad * hy,
		maxf(3.0 + f_max * m_pad * hy, hi_center.y + f_hi * m_hi * hi_half.y)
	)
	## 分层椭圆（不同底向错位）并集外面再套一层椭圆：半轴统一放大 1.05 才装得下所有层。
	var rx_b := maxf(f_max * 1.03 * m_pad * hx, absf(hi_center.x) + f_hi * m_hi * hi_half.x) * 1.05
	var cy_b := 0.5 * (top_y + bot_y)
	var ry_b := maxf(0.5 * (bot_y - top_y), 0.001) * 1.05
	var ox := origin.x
	var oy := origin.y
	var wd_r := c_wall_dark.r
	var wd_g := c_wall_dark.g
	var wd_b := c_wall_dark.b
	var w_r := c_wall.r
	var w_g := c_wall.g
	var w_b := c_wall.b
	var rm_r := c_rim.r
	var rm_g := c_rim.g
	var rm_b := c_rim.b
	var td_r := c_top_dark.r
	var td_g := c_top_dark.g
	var td_b := c_top_dark.b
	var tp_r := c_top.r
	var tp_g := c_top.g
	var tp_b := c_top.b
	var hi_r := c_top_hi.r
	var hi_g := c_top_hi.g
	var hi_b := c_top_hi.b
	var inv := 0.0
	for iy in h:
		var dy := oy + float(iy) + 0.5
		var nb := (dy - cy_b) / ry_b
		var span_t := 1.0 - nb * nb
		if span_t <= 0.0:
			continue
		var xspan := rx_b * sqrt(span_t)
		var ix0 := maxi(0, int(ceil(-xspan - ox - 0.5)))
		var ix1 := mini(w - 1, int(floor(xspan - ox - 0.5)))
		var row := iy * w
		for ix in range(ix0, ix1 + 1):
			var dx := ox + float(ix) + 0.5
			var o4 := (row + ix) * 4
			var r := buf[o4]
			var g := buf[o4 + 1]
			var b := buf[o4 + 2]
			var a := buf[o4 + 3]
			var nx := dx / hx
			var nx2 := nx * nx
			# 1) 土壁最暗（向下错位最多）
			var ny := (dy - wall_px) / hy
			var f := tbl[int((atan2(ny, nx) + PI) / TAU * 512.0) & 511]
			var cov := 0.5 - (sqrt(nx2 + ny * ny) / (f * 1.02) - 1.0) * min_half / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = wd_r * cov + r * inv
				g = wd_g * cov + g * inv
				b = wd_b * cov + b * inv
				a = cov + a * inv
			# 2) 土壁
			ny = (dy - wall_px * 0.55) / hy
			f = tbl[int((atan2(ny, nx) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(nx2 + ny * ny) / (f * 1.02) - 1.0) * min_half / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = w_r * cov + r * inv
				g = w_g * cov + g * inv
				b = w_b * cov + b * inv
				a = cov + a * inv
			# 3) 外沿
			ny = dy / hy
			f = tbl[int((atan2(ny, nx) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(nx2 + ny * ny) / (f * 1.03) - 1.0) * min_half / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = rm_r * cov + r * inv
				g = rm_g * cov + g * inv
				b = rm_b * cov + b * inv
				a = cov + a * inv
			# 4) 顶面暗缘（底缘 3px 压一档暗色）→ 5) 顶面：坐标按 shrink 内缩
			var tx := dx * shrink_x / hx
			var tx2 := tx * tx
			ny = (dy - 3.0) * shrink_y / hy
			f = tbl[int((atan2(ny, tx) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(tx2 + ny * ny) / f - 1.0) * min_half / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = td_r * cov + r * inv
				g = td_g * cov + g * inv
				b = td_b * cov + b * inv
				a = cov + a * inv
			ny = dy * shrink_y / hy
			f = tbl[int((atan2(ny, tx) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(tx2 + ny * ny) / f - 1.0) * min_half / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = tp_r * cov + r * inv
				g = tp_g * cov + g * inv
				b = tp_b * cov + b * inv
				a = cov + a * inv
			# 6) 亮斑：另用一张表 / 一组半轴，覆盖率再乘 0.92
			var hx_n := (dx - hi_center.x) / hi_half.x
			var hy_n := (dy - hi_center.y) / hi_half.y
			f = hi_tbl[int((atan2(hy_n, hx_n) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(hx_n * hx_n + hy_n * hy_n) / f - 1.0) * min_hi / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				cov *= 0.92
				inv = 1.0 - cov
				r = hi_r * cov + r * inv
				g = hi_g * cov + g * inv
				b = hi_b * cov + b * inv
				a = cov + a * inv
			buf[o4] = r
			buf[o4 + 1] = g
			buf[o4 + 2] = b
			buf[o4 + 3] = a


static func prewarm(side: String, slot: int, stage_size: Vector2) -> void:
	## 预合成指定槽位的草墩贴图并放进静态缓存（app_shell 在标题 / 带队人页按帧调用）。
	## 不预热的话，首次进入 run_demo 那一帧才逐张光栅化（实测 10 张曾 ~1.2s，整帧卡住）。
	var art := ArenaLayout.pad_art_for(side)
	var colors: Dictionary = (art.get("colors", {}) as Dictionary).get(side, {})
	for spec in ArenaLayout.pad_specs(side, stage_size):
		if int(spec["slot"]) != slot:
			continue
		_pad_tex(
			side, slot, spec["center"], spec["half"], art, colors, int(art.get("seed", 20261215))
		)
		return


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
