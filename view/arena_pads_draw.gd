class_name ArenaPadsDraw
extends Node2D

## 草墩/土坑代码绘制：站位坐标与配色全部来自 data/ui/arena_layout.json。
## 每个草墩 = 不规则椭圆（噪声扰动边界）+ 土壁厚边 + 顶面亮色 + 底部硬投影 + 草叶小刺；
## 边界点量化到整数逻辑像素，平涂色块、无抗锯齿渐变，NEAREST 像素风；同 seed 永远同一形状。

const SIDES := ["enemy", "player"]
const SIDE_SALT := {"enemy": 101, "player": 211}

var stage_size: Vector2 = Vector2(702.0, 806.0)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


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


func _boundary(
	center: Vector2, half: Vector2, seed_val: int, n: int, amp: float, grow: float
) -> PackedVector2Array:
	## 不规则椭圆边界：三个谐波噪声扰动半径，量化到整数逻辑像素（硬边像素阶梯）。
	var phase_a := float(seed_val % 628) * 0.01
	var phase_b := float((seed_val / 7) % 628) * 0.013
	var phase_c := float((seed_val / 31) % 628) * 0.017
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		var nz := (
			0.52 * sin(a * 3.0 + phase_a)
			+ 0.30 * sin(a * 5.0 + phase_b)
			+ 0.18 * sin(a * 8.0 + phase_c)
		)
		var f := maxf(0.55, 1.0 + amp * nz) * grow
		var v := center + Vector2(cos(a) * half.x * f, sin(a) * half.y * f)
		pts.append(Vector2(round(v.x), round(v.y)))
	return pts


func _col(colors: Dictionary, key: String, fallback: Color) -> Color:
	if not colors.has(key):
		return fallback
	return Color(str(colors[key]))


func _draw_pad(spec: Dictionary, art: Dictionary, colors: Dictionary) -> void:
	var side := str(spec["side"])
	var slot := int(spec["slot"])
	var center: Vector2 = spec["center"]
	var half: Vector2 = spec["half"]
	var base_seed := int(art.get("seed", 20261215))
	var seed_val := _spec_seed(side, slot, base_seed)
	var n := maxi(int(art.get("noise_samples", 44)), 12)
	var amp := float(art.get("noise_amplitude", 0.14))
	var wall_px := float(art.get("wall_px", 13))
	var rim_px := float(art.get("rim_px", 3))
	var shadow_off := Vector2(4.0, 7.0)
	var so: Variant = art.get("shadow_offset", null)
	if so is Array and (so as Array).size() >= 2:
		shadow_off = Vector2(float(so[0]), float(so[1]))
	var shadow := _col(colors, "shadow", Color("241811"))
	var wall_dark := _col(colors, "wall_dark", Color("4A3020"))
	var wall := _col(colors, "wall", Color("6B4A32"))
	var rim := _col(colors, "rim", Color("7A5237"))
	var top := _col(colors, "top", Color("C49A6C"))
	var top_hi := _col(colors, "top_hi", Color("E6C092"))
	var top_dark := _col(colors, "top_dark", Color("A67B50"))
	var blade := _col(colors, "blade", Color("8A9E52"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# 1) 底部硬投影：右下偏移，实心暗块
	_draw_poly(_boundary(center + shadow_off, half, seed_val, n, amp, 1.03), Color(shadow, 0.4))
	# 2) 土壁厚边：向下错位的同形轮廓，下缘露出厚度
	_draw_poly(_boundary(center + Vector2(0.0, wall_px), half, seed_val, n, amp, 1.02), wall_dark)
	_draw_poly(_boundary(center + Vector2(0.0, wall_px * 0.55), half, seed_val, n, amp, 1.02), wall)
	# 3) 外沿暗边 + 顶面亮色（向内收 rim_px）
	_draw_poly(_boundary(center, half, seed_val, n, amp, 1.03), rim)
	var top_half := Vector2(
		maxf(half.x - rim_px, half.x * 0.72), maxf(half.y - rim_px, half.y * 0.72)
	)
	# 顶面下缘再压一档暗色（硬边层次，不是渐变）
	_draw_poly(_boundary(center + Vector2(0.0, 3.0), top_half, seed_val, n, amp, 1.0), top_dark)
	_draw_poly(_boundary(center, top_half, seed_val, n, amp, 1.0), top)
	# 4) 顶面高光块：左上偏心的次级不规则亮面（硬边）
	var hi_center := center + Vector2(-half.x * 0.16, -half.y * 0.2)
	var hi_half := Vector2(half.x * 0.54, half.y * 0.46)
	_draw_poly(_boundary(hi_center, hi_half, seed_val + 17, n, amp * 0.6, 1.0), top_hi)
	# 5) 顶面像素斑点与草纹：2~4px 硬方块纹理
	for i in 12:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * 0.66
		var p := center + Vector2(cos(ang) * top_half.x * rad, sin(ang) * top_half.y * rad)
		var sz := float(rng.randi_range(2, 4))
		var col := top_dark if i % 2 == 0 else top_hi
		draw_rect(Rect2(round(p.x), round(p.y), sz, sz), col)
	for i in 5:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * 0.58
		var p := center + Vector2(cos(ang) * top_half.x * rad, sin(ang) * top_half.y * rad)
		draw_rect(Rect2(round(p.x), round(p.y), 2.0, 4.0), top_dark)
		draw_rect(Rect2(round(p.x) + 2.0, round(p.y) + 1.0, 2.0, 3.0), top_hi)
	# 6) 草叶小刺：围在草墩外沿，像从草墩边冒出的草芽（压在顶面边沿之上）
	_draw_blades(center, half, seed_val, n, amp, art, blade, top_dark)
	_draw_top_blades(center, top_half, seed_val, art, blade)


func _draw_blades(
	center: Vector2,
	half: Vector2,
	seed_val: int,
	n: int,
	amp: float,
	art: Dictionary,
	blade: Color,
	dark: Color
) -> void:
	var count := int(art.get("blade_count", 14))
	var blade_px := float(art.get("blade_px", 9))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 53
	var boundary := _boundary(center, half, seed_val, maxi(n, 24), amp, 1.03)
	for i in count:
		var a := TAU * float(i) / float(maxi(count, 1)) + rng.randf_range(-0.12, 0.12)
		var idx := int(round(a / TAU * float(boundary.size()))) % boundary.size()
		var base: Vector2 = boundary[idx]
		var dir := Vector2(cos(a), sin(a) * 0.8).normalized()
		var side_v := Vector2(-dir.y, dir.x) * float(rng.randi_range(2, 3))
		var tip := base + dir * blade_px * rng.randf_range(0.7, 1.15)
		draw_colored_polygon(PackedVector2Array([base - side_v, base + side_v, tip]), blade)
		if i % 4 == 0:
			draw_rect(Rect2(round(tip.x), round(tip.y), 2.0, 2.0), dark)


func _draw_top_blades(
	center: Vector2, top_half: Vector2, seed_val: int, art: Dictionary, blade: Color
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 131
	var tip_h := float(art.get("blade_px", 9)) * 0.6
	for i in 5:
		var ang := rng.randf() * TAU
		var p := center + Vector2(cos(ang) * top_half.x * 0.82, sin(ang) * top_half.y * 0.82)
		var up := Vector2(round(p.x) - 1.0, round(p.y) - tip_h)
		var left := Vector2(round(p.x) - 3.0, round(p.y) + 1.0)
		var right := Vector2(round(p.x) + 3.0, round(p.y) + 1.0)
		draw_colored_polygon(PackedVector2Array([left, right, up]), blade)
		draw_rect(Rect2(up.x, up.y, 2.0, 2.0), blade)


func _draw_poly(pts: PackedVector2Array, col: Color) -> void:
	## draw_colored_polygon 默认无抗锯齿：硬边平涂。
	draw_colored_polygon(pts, col)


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
