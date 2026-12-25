class_name StarAuraTextures
extends RefCounted

## 星级光环的径向贴图块：柔光 / 光池 / 柔环 / 光点四张贴图的径向剖面与缓存。
## 从 view/star_aura_table.gd 的贴图块原样迁出（表/校验/规格归一化留在 StarAuraTable）；
## 全部 static 纯函数、入参只有数值/字符串/字典、不碰节点树、不反向引用 StarAuraTable（避免 class_name 循环）；
## StarAuraTable 保留同名 static 薄委托与 const 别名，调用路径不变。

## 单层光的径向剖面：与 soft_texture() 的渐变色标一一对应（都是线性插值）。
## 中心 0 → 0.52 处最亮 → 1.0 处归零，两头都是平滑的，没有一刀切的边。
const SOFT_STOPS := [0.0, 0.28, 0.52, 0.74, 0.9, 1.0]
const SOFT_LEVELS := [0.0, 0.42, 1.0, 0.52, 0.15, 0.0]
## 单层光池的径向剖面 = (1-r³)^1.2 的 11 点采样：中心 1.0、到 0.5 半径都还留着 0.85（= 一片光池，
## 不是一小坨亮心），然后平滑降到边缘 0，且边缘斜率趋 0（切向收口）。
## 所以单层自己就没边、叠层后也不可能冒出第二个亮峰。
const POOL_STOPS := [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
const POOL_LEVELS := [1.0, 0.999, 0.990, 0.968, 0.924, 0.852, 0.747, 0.616, 0.446, 0.209, 0.0]

static var _dot_tex: GradientTexture2D = null
static var _soft_tex: GradientTexture2D = null
static var _pool_tex: GradientTexture2D = null
static var _ring_tex: GradientTexture2D = null


## 单层柔光的径向渐变：色标就是 SOFT_STOPS / SOFT_LEVELS，两头平滑收口。
## 3★ 就是把这张贴图按「半径递增 + alpha 递减」叠 4~6 层：叠出来是一团化开的光，
## 不是一圈线（单圈高 alpha 会在身体边缘形成一个亮度峰，肉眼就是描边）。
static func soft_texture() -> GradientTexture2D:
	if _soft_tex == null:
		var stops := Gradient.new()
		stops.offsets = PackedFloat32Array(SOFT_STOPS)
		var colors := PackedColorArray()
		for level in SOFT_LEVELS:
			colors.append(Color(1, 1, 1, float(level)))
		stops.colors = colors
		_soft_tex = _radial(stops, 128)
	return _soft_tex


## 单层剖面：给定 d / radius 的归一化距离，返回该处的亮度系数（与贴图色标一致）。
static func soft_level(ratio: float) -> float:
	if ratio <= 0.0:
		return 0.0
	if ratio >= 1.0:
		return 0.0
	for i in SOFT_STOPS.size() - 1:
		var left := float(SOFT_STOPS[i])
		var right := float(SOFT_STOPS[i + 1])
		if ratio <= right:
			var t := (ratio - left) / (right - left)
			return lerpf(float(SOFT_LEVELS[i]), float(SOFT_LEVELS[i + 1]), t)
	return 0.0


## 单层脚下光池的径向渐变：色标就是 POOL_STOPS / POOL_LEVELS。
## 画的时候把它按 (2rx×2ry) 铺开，同一个贴图就被压成椭圆——不需要任何椭圆描边。
static func pool_texture() -> GradientTexture2D:
	if _pool_tex == null:
		var stops := Gradient.new()
		stops.offsets = PackedFloat32Array(POOL_STOPS)
		var colors := PackedColorArray()
		for level in POOL_LEVELS:
			colors.append(Color(1, 1, 1, float(level)))
		stops.colors = colors
		_pool_tex = _radial(stops, 128)
	return _pool_tex


## 单层光池的剖面：归一化半径 → 亮度系数。中心最亮，一路上扬到边缘刚好归零（切向收口）。
static func pool_level(ratio: float) -> float:
	if ratio <= 0.0:
		return 1.0
	if ratio >= 1.0:
		return 0.0
	for i in POOL_STOPS.size() - 2:
		var left := float(POOL_STOPS[i])
		var right := float(POOL_STOPS[i + 1])
		if ratio <= right:
			var t := (ratio - left) / (right - left)
			return lerpf(float(POOL_LEVELS[i]), float(POOL_LEVELS[i + 1]), t)
	return 0.0


## 3★ 旋转光环用的柔环贴图：纯径向渐变，中间亮（0.72 半径处）、两边平滑归零。
## 它不是一条描边线，而是一圈化开的光；再叠上沿线旋转的柔光彗尾，才有「缓慢转动」的读感。
static func ring_texture() -> GradientTexture2D:
	if _ring_tex == null:
		var stops := Gradient.new()
		stops.offsets = PackedFloat32Array([0.0, 0.42, 0.56, 0.72, 0.86, 1.0])
		stops.colors = PackedColorArray(
			[
				Color(1, 1, 1, 0),
				Color(1, 1, 1, 0),
				Color(1, 1, 1, 0.12),
				Color(1, 1, 1, 0.86),
				Color(1, 1, 1, 0.16),
				Color(1, 1, 1, 0),
			]
		)
		_ring_tex = _radial(stops, 128)
	return _ring_tex


## 光点用的径向渐变：中心最亮、边缘化开。
static func dot_texture() -> GradientTexture2D:
	if _dot_tex == null:
		var stops := Gradient.new()
		stops.offsets = PackedFloat32Array([0.0, 1.0])
		stops.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_dot_tex = _radial(stops, 48)
	return _dot_tex


static func _radial(stops: Gradient, pixels: int) -> GradientTexture2D:
	var tex := GradientTexture2D.new()
	tex.gradient = stops
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = pixels
	tex.height = pixels
	return tex
