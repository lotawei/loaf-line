class_name FlatBlob
extends RefCounted

## 扁平矢量「不规则圆墩」光栅化公共件（草墩 ArenaPadsDraw / 备战席草窝 BenchNestArt 共用）：
## 三谐波噪声扰动椭圆半径 → 角度查找表；归一化径向坐标 → 近似像素距离；解析抗锯齿覆盖率。
## 所有颜色层据此逐像素平涂合成，边缘平滑无阶梯（不用整数像素量化，也不打点阵）。

const ANGLE_SAMPLES := 512
const ANGLE_MASK := 511
## 抗锯齿过渡宽（逻辑像素）
const AA_PX := 1.25


static func factor_table(seed_val: int, amp: float) -> PackedFloat32Array:
	## 不规则椭圆边界：三个谐波噪声扰动半径，按角度采样成查找表。
	var tbl := PackedFloat32Array()
	tbl.resize(ANGLE_SAMPLES)
	var phase_a := float(seed_val % 628) * 0.01
	var phase_b := float((seed_val / 7) % 628) * 0.013
	var phase_c := float((seed_val / 31) % 628) * 0.017
	for i in ANGLE_SAMPLES:
		var a := TAU * float(i) / float(ANGLE_SAMPLES)
		var nz := (
			0.52 * sin(a * 3.0 + phase_a)
			+ 0.30 * sin(a * 5.0 + phase_b)
			+ 0.18 * sin(a * 8.0 + phase_c)
		)
		tbl[i] = maxf(0.55, 1.0 + amp * nz)
	return tbl


static func sample_factor(tbl: PackedFloat32Array, ang: float) -> float:
	return tbl[int((ang + PI) / TAU * float(ANGLE_SAMPLES)) & ANGLE_MASK]


static func blob_sd(
	dx: float, dy: float, half: Vector2, tbl: PackedFloat32Array, grow: float
) -> float:
	## 归一化径向坐标转成近似像素距离（正 = 在形外，负 = 在形内）。
	var nx := dx / half.x
	var ny := dy / half.y
	var f := sample_factor(tbl, atan2(ny, nx))
	var q := sqrt(nx * nx + ny * ny) / (f * grow)
	return (q - 1.0) * minf(half.x, half.y)


static func cov(sd: float) -> float:
	## 解析抗锯齿：sd 在 ±AA_PX/2 之间线性过渡。
	return clampf(0.5 - sd / AA_PX, 0.0, 1.0)


static func over(acc: PackedFloat32Array, idx: int, col: Color, coverage: float) -> void:
	## 预乘 alpha 的 over 合成：acc = [r, g, b, a] 四连槽（按像素 index*4 偏移）。
	if coverage <= 0.0:
		return
	var inv := 1.0 - coverage
	var o := idx * 4
	acc[o] = col.r * coverage + acc[o] * inv
	acc[o + 1] = col.g * coverage + acc[o + 1] * inv
	acc[o + 2] = col.b * coverage + acc[o + 2] * inv
	acc[o + 3] = coverage + acc[o + 3] * inv


static func to_image(acc: PackedFloat32Array, w: int, h: int) -> Image:
	## 预乘缓冲 → RGBA8（无 alpha 处透明；边界像素反预乘回直通 alpha）。
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for iy in h:
		for ix in w:
			var o := (iy * w + ix) * 4
			var pa := acc[o + 3]
			if pa <= 0.003:
				img.set_pixel(ix, iy, Color(0, 0, 0, 0))
			else:
				img.set_pixel(ix, iy, Color(acc[o] / pa, acc[o + 1] / pa, acc[o + 2] / pa, pa))
	return img
