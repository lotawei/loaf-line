class_name BenchNestArt
extends Control

## 备战席格子的草窝/木筐（纯代码绘制，扁平矢量，无描边）：
## 不规则椭圆窝沿 + 下方窝壁厚度 + 柔和椭圆投影（UiArt.soft_shadow，无点阵）+ 窝沿圆头草芽；
## 三种状态：empty 深色凹窝（空）/ occupied 浅色草垫（有棋子）/ selected 焦糖亮窝（选中）。
## 每格 seed 由槽位索引决定，8 个窝形状各不相同；边界解析抗锯齿、平涂色层，不画闭合描边。

const PALETTE := {
	"empty":
	{
		## 空窝：浅暖纸凹槽（低对比、浅而扁），不再用 6A4338/241811 深坑黑洞。
		"rim_dark": "C4A06A",
		"rim": "E0C79E",
		"wall": "D1B184",
		"wall_dark": "C4A06A",
		"inner": "E0C79E",
		"inner_deep": "D1B184",
		"tuft": "7DAF5A",
	},
	"occupied":
	{
		"rim_dark": "C4A06A",
		"rim": "F7E8CE",
		"wall": "E8B889",
		"wall_dark": "B5784E",
		"inner": "EAD3AE",
		"inner_deep": "FFF6E6",
		"tuft": "7DAF5A",
	},
	"selected":
	{
		"rim_dark": "EE8640",
		"rim": "F7B065",
		"wall": "EE8640",
		"wall_dark": "B4561F",
		"inner": "F6C7B0",
		"inner_deep": "FFF6E6",
		"tuft": "F5D15A",
	},
}

static var _tex_cache: Dictionary = {}

var state := "empty"
var seed_val := 7919
var hovered := false
var pressed := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func set_state(state_name: String) -> void:
	state = state_name if PALETTE.has(state_name) else "empty"
	queue_redraw()


func set_hover(value: bool) -> void:
	if hovered == value:
		return
	hovered = value
	queue_redraw()


func set_pressed(value: bool) -> void:
	if pressed == value:
		return
	pressed = value
	queue_redraw()


func _draw() -> void:
	var is_empty := state == "empty"
	var center := Vector2(size.x * 0.5, size.y * 0.5 + (7.0 if is_empty else 8.0))
	if state != "empty":
		## 有棋子/选中时窝整体上挪 6px：立绘下半身落进窝心，不再踩在后沿上。
		center.y -= 6.0
	if pressed:
		center.y += 2.0
	# 1) 柔和椭圆投影：空窝扁而浅，影子收小调淡（无点阵、无硬边）
	var sh_half := Vector2(30.0, 15.0) if is_empty else Vector2(36.0, 26.0)
	var sh_center := center + Vector2(1.0, 6.0 if is_empty else 12.0)
	draw_texture_rect(
		UiArt.soft_shadow(),
		Rect2(sh_center - sh_half, sh_half * 2.0),
		false,
		Color(1, 1, 1, 0.55 if is_empty else 1.0)
	)
	# 2) 草窝本体（按 状态 + seed + 尺寸 + 悬停 缓存平涂贴图）
	var pack := _nest_tex(center)
	draw_texture(pack["tex"], center + pack["origin"])


func _nest_tex(center: Vector2) -> Dictionary:
	return _nest_tex_cached(state, seed_val, center, hovered)


static func _nest_tex_cached(
	state_name: String, seed_v: int, center: Vector2, hovered_flag: bool
) -> Dictionary:
	var key := (
		"%s|%d|%.1f|%.1f|%d" % [state_name, seed_v, center.x, center.y, 1 if hovered_flag else 0]
	)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var is_empty := state_name == "empty"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var base_y := 14.0 if is_empty else 20.0
	var half := Vector2(29.0 + rng.randf_range(-1.6, 1.6), base_y + rng.randf_range(-1.4, 1.4))
	if not is_empty:
		half.y += 1.0
	var wall_px := 5.0 if is_empty else 11.0
	var tbl := FlatBlob.factor_table(seed_v, 0.12)
	var rim_tbl := FlatBlob.factor_table(seed_v + 7, 0.10)
	var inner_tbl := FlatBlob.factor_table(seed_v + 19, 0.10)
	var depth_tbl := FlatBlob.factor_table(seed_v + 31, 0.08)
	var rim_center := Vector2(0.0, -1.0)
	var rim_half := Vector2(half.x - 2.0, half.y - 2.0)
	var inner_half := Vector2(half.x - 6.0, half.y - 5.0)
	var depth_half := Vector2(inner_half.x - 3.5, inner_half.y - 3.2)
	var ext_x := half.x * 1.22 + 8.0
	var ext_y := half.y * 1.22 + 14.0
	var origin := Vector2(-ext_x, -ext_y)
	var w := int(ceil(ext_x * 2.0))
	var h := int(ceil(ext_y * 2.0 + wall_px))
	var buf := PackedFloat32Array()
	buf.resize(w * h * 4)
	var pal: Dictionary = PALETTE.get(state_name, PALETTE["empty"]) as Dictionary
	var c_rim_dark := Color(str(pal["rim_dark"]))
	var c_rim := Color(str(pal["rim"]))
	var c_wall := Color(str(pal["wall"]))
	var c_wall_dark := Color(str(pal["wall_dark"]))
	var c_inner := Color(str(pal["inner"]))
	var c_deep := Color(str(pal["inner_deep"]))
	var deep_off := Vector2(-1.0, -1.0)
	if is_empty:
		## 空窝的「深」只是窝底一层淡土色内影（浅凹槽感），不再压到近黑。
		c_deep = Color("C4A06A", 0.42)
		deep_off = Vector2(0.0, 2.0)
	_raster_nest(
		buf,
		w,
		h,
		origin,
		half,
		rim_center,
		rim_half,
		inner_half,
		deep_off,
		depth_half,
		wall_px,
		tbl,
		rim_tbl,
		inner_tbl,
		depth_tbl,
		[c_wall_dark, c_wall, c_rim_dark, c_rim, c_inner, c_deep]
	)
	# 窝沿草芽：圆头小叶从窝沿冒出（同草墩语言，无描边）
	var c_tuft := Color(str(pal["tuft"]))
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = seed_v + 97
	for i in 3:
		var ang := -PI * 0.5 + rng2.randf_range(-0.9, 0.9)
		var base := Vector2(cos(ang) * half.x * 0.94, sin(ang) * half.y * 0.94)
		var dir := Vector2(rng2.randf_range(-0.45, 0.45), -1.0).normalized()
		var length := rng2.randf_range(5.0, 8.0)
		_tuft_into(buf, w, h, origin, base + dir * length * 0.5, dir, length * 0.58, 2.1, c_tuft)
	if hovered_flag and state_name != "selected":
		# 悬停只提亮窝沿一档：不换描边、不缩放
		_hover_rim(
			buf, w, h, origin, rim_center, Vector2(rim_half.x - 1.0, rim_half.y - 1.0), rim_tbl
		)
	var img := FlatBlob.to_image(buf, w, h)
	img.generate_mipmaps()
	var out := {"tex": ImageTexture.create_from_image(img), "origin": origin}
	_tex_cache[key] = out
	return out


static func prewarm(state_name: String, slot_index: int, box := Vector2(76.0, 108.0)) -> void:
	## 预合成备战席某格的草窝贴图并放进静态缓存（app_shell 在标题 / 带队人页按帧调用）。
	## 窝心公式与 _draw 一致：按按钮尺寸算出中心（空窝 +7，有棋子/选中 +8 再上挪 6）。
	var center := Vector2(box.x * 0.5, box.y * 0.5 + (7.0 if state_name == "empty" else 8.0))
	if state_name != "empty":
		center.y -= 6.0
	_nest_tex_cached(state_name, 7919 + slot_index * 131, center, false)


static func _max_factor(tbl: PackedFloat32Array) -> float:
	var out := 0.0
	for v in tbl:
		out = maxf(out, float(v))
	return out


static func _raster_nest(
	buf: PackedFloat32Array,
	w: int,
	h: int,
	origin: Vector2,
	half: Vector2,
	rim_center: Vector2,
	rim_half: Vector2,
	inner_half: Vector2,
	deep_off: Vector2,
	depth_half: Vector2,
	wall_px: float,
	tbl: PackedFloat32Array,
	rim_tbl: PackedFloat32Array,
	inner_tbl: PackedFloat32Array,
	depth_tbl: PackedFloat32Array,
	cols: Array
) -> void:
	## 草窝六层平涂逐像素合成（写法同 ArenaPadsDraw._raster_base）：
	## 把 FlatBlob.blob_sd / cov / over 的逐像素调用全部内联，并先按「每层最大扰动椭圆」
	## 逐行取六层外包的并集当列区间：区间外覆盖率恒为 0，不参与计算。数学与原逐层调用等价。
	var hx := half.x
	var hy := half.y
	var aa := FlatBlob.AA_PX
	var f_tbl := _max_factor(tbl)
	var f_rim := _max_factor(rim_tbl)
	var f_in := _max_factor(inner_tbl)
	var f_dp := _max_factor(depth_tbl)
	var m0 := 1.0 + aa / (2.0 * minf(hx, hy))
	var base_x := hx * f_tbl * 1.03 * m0
	var base_y2 := hy * f_tbl * 1.03 * m0
	var m_rim := 1.0 + aa / (2.0 * minf(rim_half.x, rim_half.y))
	var rim_x := rim_half.x * f_rim * m_rim
	var rim_y := rim_half.y * f_rim * m_rim
	var m_in := 1.0 + aa / (2.0 * minf(inner_half.x, inner_half.y))
	var in_x := inner_half.x * f_in * m_in
	var in_y := inner_half.y * f_in * m_in
	var m_dp := 1.0 + aa / (2.0 * minf(depth_half.x, depth_half.y))
	var dp_x := depth_half.x * f_dp * m_dp
	var dp_y := depth_half.y * f_dp * m_dp
	var cxs := [0.0, 0.0, 0.0, rim_center.x, 0.0, deep_off.x]
	var cys := [wall_px, wall_px * 0.55, 0.0, rim_center.y, 0.5, deep_off.y]
	var axs := [base_x, base_x, base_x, rim_x, in_x, dp_x]
	var ays := [base_y2, base_y2, base_y2, rim_y, in_y, dp_y]
	var c_wall_dark: Color = cols[0]
	var c_wall: Color = cols[1]
	var c_rim_dark: Color = cols[2]
	var c_rim: Color = cols[3]
	var c_inner: Color = cols[4]
	var c_deep: Color = cols[5]
	var min_half := minf(hx, hy)
	var min_rim := minf(rim_half.x, rim_half.y)
	var min_in := minf(inner_half.x, inner_half.y)
	var min_dp := minf(depth_half.x, depth_half.y)
	var ox := origin.x
	var oy := origin.y
	var inv := 0.0
	for iy in h:
		var dy := oy + float(iy) + 0.5
		var xlo := 1.0e9
		var xhi := -1.0e9
		for k in 6:
			var nd := (dy - float(cys[k])) / float(ays[k])
			var span := 1.0 - nd * nd
			if span <= 0.0:
				continue
			var xw := float(axs[k]) * sqrt(span)
			var lo := float(cxs[k]) - xw
			var hi := float(cxs[k]) + xw
			if lo < xlo:
				xlo = lo
			if hi > xhi:
				xhi = hi
		if xlo > xhi:
			continue
		var ix0 := maxi(0, int(ceil(xlo - ox - 0.5)))
		var ix1 := mini(w - 1, int(floor(xhi - ox - 0.5)))
		var row := iy * w
		for ix in range(ix0, ix1 + 1):
			var dx := ox + float(ix) + 0.5
			var o4 := (row + ix) * 4
			var r := buf[o4]
			var g := buf[o4 + 1]
			var b := buf[o4 + 2]
			var a := buf[o4 + 3]
			# 1) 窝壁最暗（向下错位最多）
			var nx := dx / hx
			var nx2 := nx * nx
			var ny := (dy - wall_px) / hy
			var f := tbl[int((atan2(ny, nx) + PI) / TAU * 512.0) & 511]
			var cov := 0.5 - (sqrt(nx2 + ny * ny) / (f * 1.02) - 1.0) * min_half / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = c_wall_dark.r * cov + r * inv
				g = c_wall_dark.g * cov + g * inv
				b = c_wall_dark.b * cov + b * inv
				a = cov + a * inv
			# 2) 窝壁
			ny = (dy - wall_px * 0.55) / hy
			f = tbl[int((atan2(ny, nx) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(nx2 + ny * ny) / (f * 1.02) - 1.0) * min_half / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = c_wall.r * cov + r * inv
				g = c_wall.g * cov + g * inv
				b = c_wall.b * cov + b * inv
				a = cov + a * inv
			# 3) 窝沿暗边
			ny = dy / hy
			f = tbl[int((atan2(ny, nx) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(nx2 + ny * ny) / (f * 1.03) - 1.0) * min_half / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = c_rim_dark.r * cov + r * inv
				g = c_rim_dark.g * cov + g * inv
				b = c_rim_dark.b * cov + b * inv
				a = cov + a * inv
			# 4) 窝沿
			var rx_n := (dx - rim_center.x) / rim_half.x
			var ry_n := (dy - rim_center.y) / rim_half.y
			f = rim_tbl[int((atan2(ry_n, rx_n) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(rx_n * rx_n + ry_n * ry_n) / f - 1.0) * min_rim / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = c_rim.r * cov + r * inv
				g = c_rim.g * cov + g * inv
				b = c_rim.b * cov + b * inv
				a = cov + a * inv
			# 5) 窝心
			var ix_n := dx / inner_half.x
			var iy_n := (dy - 0.5) / inner_half.y
			f = inner_tbl[int((atan2(iy_n, ix_n) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(ix_n * ix_n + iy_n * iy_n) / f - 1.0) * min_in / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = c_inner.r * cov + r * inv
				g = c_inner.g * cov + g * inv
				b = c_inner.b * cov + b * inv
				a = cov + a * inv
			# 6) 窝心内影
			var dx_n := (dx - deep_off.x) / depth_half.x
			var dy_n := (dy - deep_off.y) / depth_half.y
			f = depth_tbl[int((atan2(dy_n, dx_n) + PI) / TAU * 512.0) & 511]
			cov = 0.5 - (sqrt(dx_n * dx_n + dy_n * dy_n) / f - 1.0) * min_dp / aa
			if cov > 0.0:
				if cov > 1.0:
					cov = 1.0
				inv = 1.0 - cov
				r = c_deep.r * cov + r * inv
				g = c_deep.g * cov + g * inv
				b = c_deep.b * cov + b * inv
				a = cov + a * inv
			buf[o4] = r
			buf[o4 + 1] = g
			buf[o4 + 2] = b
			buf[o4 + 3] = a


static func _hover_rim(
	buf: PackedFloat32Array,
	w: int,
	h: int,
	origin: Vector2,
	rim_center: Vector2,
	rim_half: Vector2,
	rim_tbl: PackedFloat32Array
) -> void:
	## 悬停提亮：窝沿外扩一档处叠一层浅奶白（覆盖率 × 0.22），只算窝沿外包椭圆内的像素。
	var aa := FlatBlob.AA_PX
	var min_r := minf(rim_half.x, rim_half.y)
	var f_max := _max_factor(rim_tbl)
	var rx := rim_half.x * f_max * (1.0 + aa / (2.0 * min_r)) + absf(rim_center.x)
	var ry := rim_half.y * f_max * (1.0 + aa / (2.0 * min_r))
	var hc := Color("FFF6E6", 0.22)
	var ox := origin.x
	var oy := origin.y
	var inv := 0.0
	for iy in h:
		var dy := oy + float(iy) + 0.5
		var nd := (dy - rim_center.y) / ry
		var span := 1.0 - nd * nd
		if span <= 0.0:
			continue
		var xw := rx * sqrt(span)
		var ix0 := maxi(0, int(ceil(rim_center.x - xw - ox - 0.5)))
		var ix1 := mini(w - 1, int(floor(rim_center.x + xw - ox - 0.5)))
		var row := iy * w
		for ix in range(ix0, ix1 + 1):
			var dx := ox + float(ix) + 0.5
			var rx_n := (dx - rim_center.x) / rim_half.x
			var ry_n := (dy - rim_center.y) / rim_half.y
			var f := rim_tbl[int((atan2(ry_n, rx_n) + PI) / TAU * 512.0) & 511]
			var cov := 0.5 - (sqrt(rx_n * rx_n + ry_n * ry_n) / f - 1.0) * min_r / aa
			if cov <= 0.0:
				continue
			if cov > 1.0:
				cov = 1.0
			cov *= 0.22
			var o4 := (row + ix) * 4
			inv = 1.0 - cov
			buf[o4] = hc.r * cov + buf[o4] * inv
			buf[o4 + 1] = hc.g * cov + buf[o4 + 1] * inv
			buf[o4 + 2] = hc.b * cov + buf[o4 + 2] * inv
			buf[o4 + 3] = cov + buf[o4 + 3] * inv


static func _tuft_into(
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
