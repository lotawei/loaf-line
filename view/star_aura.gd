class_name StarAura
extends Control

## 棋子星级光环（纯表现，不含任何规则）：`data/vfx/star_aura.json` 决定每一档画什么。
##   1★ 素身：不画、不跑 _process（省性能）
##   2★ 立绘后一层柔光 + 2 颗错拍漂浮光点
##   3★ 立绘后 6 层同心、alpha 逐层递减的柔和衰减（最外层 ≤0.04）+ 脚下椭圆光池 + 4~6 颗错拍上浮粒子
## 三条硬规矩：
##   1) 整层 `show_behind_parent = true`，只画在立绘**后面**——发光只在角色轮廓外看得见，
##      脸永远在立绘自己那一层，不可能被盖住。也绝不改立绘的 modulate（立绘必须完全不透明）。
##   2) 没有任何描边 / 边框，只有光与粒子。光的做法是「多层低 alpha 同心叠 + 径向剖面平滑归零」：
##      单圈高 alpha 会在身体边缘形成一个亮度峰，远看就是一圈描边。半径受 max_radius 约束，不越出卡片内框。
##      脚下同理——**一个像素都不许描边**：椭圆是「多层椭圆填充」的光池（每层中心亮、边缘切向归零、
##      半径等比放大而 alpha 递减），不是 draw_polyline 画出来的椭圆线。
##   3) 同一张卡只允许有一个 StarAura 节点：重画卡片时复用同一个节点改参数，
##      升星 / 降星 / 换卡都不重建卡片，也不叠第二套光效。

const TABLE_PATH := "res://data/vfx/star_aura.json"
const NODE_NAME := "StarAura"
## 单卡亮度 / 粒子 / 半径的安全上限：数据写错也不许糊白、不许噪点、不许越界
const MAX_ALPHA := 0.4
const MIN_PULSE_SEC := 1.0
const MAX_PULSE_SEC := 4.0
const MAX_PARTICLES := 6
const MAX_RADIUS := 76.0
## 弧段数：够圆就够了，再多是白烧
const ARC_SEGMENTS := 40
const MOTE_TWO_PI := 6.283185307
## 叠层上限：再多是白烧，也更容易叠出可见的同心轮廓
const MAX_SOFT_LAYERS := 8
## 旋转光环 / 偶发星花的安全上限：再多就成噪点，也不许可越出卡片
const MAX_HALO_LOBES := 6
const MAX_SPARKLES := 4
const MAX_SPARKLE_PX := 12.0
const HALO_ROTATE_MIN := 1.0
const HALO_ROTATE_MAX := 30.0
## 单层光的径向剖面：与 soft_texture() 的渐变色标一一对应（都是线性插值）。
## 中心 0 → 0.52 处最亮 → 1.0 处归零，两头都是平滑的，没有一刀切的边。
const SOFT_STOPS := [0.0, 0.28, 0.52, 0.74, 0.9, 1.0]
const SOFT_LEVELS := [0.0, 0.42, 1.0, 0.52, 0.15, 0.0]
const PEAK_STEP := 0.5
## 脚下光池的叠层上限 / 最外层 alpha 上限：最外层只要 >0.04，外缘就是一圈看得见的硬边。
const MAX_GROUND_LAYERS := 8
const MAX_GROUND_OUTER_ALPHA := 0.04
## 单层光池的径向剖面 = (1-r³)^1.2 的 11 点采样：中心 1.0、到 0.5 半径都还留着 0.85（= 一片光池，
## 不是一小坨亮心），然后平滑降到边缘 0，且边缘斜率趋 0（切向收口）。
## 所以单层自己就没边、叠层后也不可能冒出第二个亮峰。
const POOL_STOPS := [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
const POOL_LEVELS := [1.0, 0.999, 0.990, 0.968, 0.924, 0.852, 0.747, 0.616, 0.446, 0.209, 0.0]

static var _cache: Dictionary = {}
static var _cache_loaded := false
static var _dot_tex: GradientTexture2D = null
static var _soft_tex: GradientTexture2D = null
static var _pool_tex: GradientTexture2D = null
static var _ring_tex: GradientTexture2D = null

var star := 1
var _spec: Dictionary = {}
var _age := 0.0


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


## 叠层后在某个半径处的整体 alpha：沿半径采样就能看出「有没有第二个亮峰」。
static func soft_alpha_at(glow: Dictionary, distance: float) -> float:
	var layers := soft_layers_of(glow)
	if layers.is_empty():
		return clampf(float(glow.get("alpha", 0.0)), 0.0, MAX_ALPHA)
	var total := 0.0
	for layer in layers:
		var radius := float(layer["radius"])
		if radius <= 0.0:
			continue
		total += float(layer["alpha"]) * soft_level(distance / radius)
	return total


## 叠层后的整体 alpha 峰值：测试用它守住「不许变暗、也不许糊白」。
static func soft_peak_alpha(glow: Dictionary) -> float:
	var layers := soft_layers_of(glow)
	if layers.is_empty():
		return clampf(float(glow.get("alpha", 0.0)), 0.0, MAX_ALPHA)
	var reach := 0.0
	for layer in layers:
		reach = maxf(reach, float(layer["radius"]))
	var peak := 0.0
	var distance := 0.0
	while distance <= reach:
		peak = maxf(peak, soft_alpha_at(glow, distance))
		distance += PEAK_STEP
	return peak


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


## 读 data/vfx/star_aura.json；缺失 / 坏 JSON / 结构不合法 → 空表（= 全部素身，不崩）。
static func table() -> Dictionary:
	if _cache_loaded:
		return _cache
	_cache_loaded = true
	_cache = {}
	if not FileAccess.file_exists(TABLE_PATH):
		return _cache
	var text := FileAccess.get_file_as_string(TABLE_PATH)
	if text.strip_edges() == "":
		return _cache
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _cache
	if not is_valid_table(parsed):
		push_warning("star_aura 表结构不合法，1★~3★ 一律素身")
		return _cache
	_cache = parsed
	return _cache


static func clear_cache() -> void:
	_cache = {}
	_cache_loaded = false


## 结构校验：三档都在；每档的 alpha / 周期 / 粒子数 / 半径都在安全区间。
static func is_valid_table(raw: Dictionary) -> bool:
	var tiers: Variant = raw.get("tiers", {})
	if typeof(tiers) != TYPE_DICTIONARY:
		return false
	var dict: Dictionary = tiers
	for key in ["1", "2", "3"]:
		if not dict.has(key):
			return false
		var entry: Variant = dict[key]
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		if not is_valid_tier(entry):
			return false
	return true


static func is_valid_tier(entry: Dictionary) -> bool:
	var glow: Dictionary = _dict_of(entry.get("glow", {}))
	if not glow.is_empty():
		if float(glow.get("alpha", 1.0)) > MAX_ALPHA:
			return false
		if float(glow.get("rim_alpha", 0.0)) > MAX_ALPHA:
			return false
		if float(glow.get("radius", 0.0)) > MAX_RADIUS:
			return false
		if not _pulse_ok(glow):
			return false
		if not _layers_ok(glow.get("soft_layers", [])):
			return false
	var motes: Dictionary = _dict_of(entry.get("motes", {}))
	if not motes.is_empty():
		if int(motes.get("count", 0)) > MAX_PARTICLES:
			return false
		if not _pulse_ok({"pulse_sec": motes.get("period_sec", 1.0)}):
			return false
	var ground: Dictionary = _dict_of(entry.get("ground_ring", {}))
	if not ground.is_empty():
		if float(ground.get("alpha", 0.0)) > MAX_ALPHA:
			return false
	var base_glow: Dictionary = _dict_of(entry.get("base_glow", {}))
	if not base_glow.is_empty():
		if float(base_glow.get("alpha", 0.0)) > MAX_ALPHA:
			return false
		if float(base_glow.get("radius_x", 0.0)) > MAX_RADIUS:
			return false
		if float(base_glow.get("radius_y", 0.0)) > MAX_RADIUS * 0.5:
			return false
		if not _pulse_ok({"pulse_sec": base_glow.get("pulse_sec", 1.0)}):
			return false
	var halo: Dictionary = _dict_of(entry.get("halo", {}))
	if not halo.is_empty():
		if float(halo.get("radius_x", 0.0)) > MAX_RADIUS:
			return false
		if float(halo.get("radius_y", 0.0)) > MAX_RADIUS:
			return false
		if int(halo.get("lobes", 0)) > MAX_HALO_LOBES:
			return false
		var rotate_sec := float(halo.get("rotate_sec", 1.0))
		if rotate_sec < HALO_ROTATE_MIN or rotate_sec > HALO_ROTATE_MAX:
			return false
		if float(halo.get("alpha", 0.0)) > 1.0 or float(halo.get("ring_alpha", 0.0)) > 1.0:
			return false
		if not _pulse_ok({"pulse_sec": halo.get("pulse_sec", 1.0)}):
			return false
	var sparkles: Dictionary = _dict_of(entry.get("sparkles", {}))
	if not sparkles.is_empty():
		if int(sparkles.get("count", 0)) > MAX_SPARKLES:
			return false
		if float(sparkles.get("size_px", 0.0)) > MAX_SPARKLE_PX:
			return false
		if not _pulse_ok({"pulse_sec": sparkles.get("period_sec", 1.0)}):
			return false
	return true


## 星级 → 这一档要画的参数；1★ / 未知星级 → 空字典（素身）。
static func spec_for(star_value: int) -> Dictionary:
	return spec_in(table(), star_value)


static func spec_in(tbl: Dictionary, star_value: int) -> Dictionary:
	var key := str(clampi(star_value, 1, 3))
	var tiers: Variant = tbl.get("tiers", {})
	if typeof(tiers) != TYPE_DICTIONARY:
		return {}
	var entry: Variant = (tiers as Dictionary).get(key, null)
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	var glow: Dictionary = _dict_of((entry as Dictionary).get("glow", {}))
	var motes: Dictionary = _dict_of((entry as Dictionary).get("motes", {}))
	var ground: Dictionary = _dict_of((entry as Dictionary).get("ground_ring", {}))
	var base_glow: Dictionary = _dict_of((entry as Dictionary).get("base_glow", {}))
	var halo: Dictionary = _dict_of((entry as Dictionary).get("halo", {}))
	var sparkles: Dictionary = _dict_of((entry as Dictionary).get("sparkles", {}))
	if (
		float(glow.get("alpha", 0.0)) <= 0.0
		and int(motes.get("count", 0)) <= 0
		and float(ground.get("alpha", 0.0)) <= 0.0
		and float(base_glow.get("alpha", 0.0)) <= 0.0
		and float(halo.get("alpha", 0.0)) <= 0.0
		and int(sparkles.get("count", 0)) <= 0
	):
		return {}
	return {
		"star": star_value,
		"glow": _normalize_glow(glow),
		"motes": _normalize_motes(motes),
		"ground": _normalize_ground(ground),
		"base_glow": _normalize_base_glow(base_glow),
		"halo": _normalize_halo(halo),
		"sparkles": _normalize_sparkles(sparkles),
	}


## 现有刷新路径的挂点：卡片重画时调用，复用同一个节点改参数，不重建卡片。
## unit_id 为空表示这一格是空位，直接收掉光效。
static func sync(panel: Control, star_value: int, unit_id: String = "") -> StarAura:
	if panel == null or not is_instance_valid(panel):
		return null
	var sprite := panel.get_node_or_null("VBoxContainer/Sprite") as Control
	if sprite == null:
		return null
	var node := _reuse_or_create(sprite)
	var spec := {} if unit_id == "" else spec_for(star_value)
	apply(node, star_value, spec)
	return node


static func clear(panel: Control) -> void:
	sync(panel, 1, "")


static func of(panel: Control) -> StarAura:
	if panel == null or not is_instance_valid(panel):
		return null
	var sprite := panel.get_node_or_null("VBoxContainer/Sprite")
	if sprite == null:
		return null
	return sprite.get_node_or_null(NODE_NAME) as StarAura


## 把一档参数落到节点上：空 spec → 收起（1★ 素身），有 spec → 打开并从头呼吸。
static func apply(node: StarAura, star_value: int, spec: Dictionary) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.star = clampi(star_value, 1, 3)
	node._spec = spec
	node._age = 0.0
	node.visible = not spec.is_empty()
	node.set_process(node.visible)
	node.queue_redraw()


## 同一张卡只留一个光环节点：老节点（含意外多出来的）先收掉，再返回唯一那个。
static func _reuse_or_create(sprite: Control) -> StarAura:
	var keep: StarAura = null
	for child in sprite.get_children():
		var aura := child as StarAura
		if aura == null:
			continue
		if keep == null:
			keep = aura
			continue
		aura.queue_free()
	if keep != null:
		return keep
	var node := StarAura.new()
	node.name = NODE_NAME
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## 光池是把 128px 的径向贴图压成几十 px 的椭圆，父节点（立绘）是 NEAREST 像素风；
	## 跟着 NEAREST 压会把渐变切成台阶，台阶就是一环环可见的轮廓 → 这一层自己用线性采样。
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	## 画在立绘后面：发光只出现在轮廓外，脸不可能被盖住
	node.show_behind_parent = true
	node.clip_contents = false
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	node.material = mat
	sprite.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.visible = false
	node.set_process(false)
	return node


func is_active() -> bool:
	return not _spec.is_empty()


func glow_alpha() -> float:
	return float((_spec.get("glow", {}) as Dictionary).get("alpha", 0.0))


func ground_alpha() -> float:
	return float((_spec.get("ground", {}) as Dictionary).get("alpha", 0.0))


func mote_count() -> int:
	return int((_spec.get("motes", {}) as Dictionary).get("count", 0))


## 3★ 的柔光层数 / 最外层 alpha / 叠层后的整体峰值：测试直接读这几个数。
func soft_layer_count() -> int:
	return soft_layers_of(_spec.get("glow", {})).size()


func soft_outer_alpha() -> float:
	var layers := soft_layers_of(_spec.get("glow", {}))
	if layers.is_empty():
		return 0.0
	return float((layers.back() as Dictionary)["alpha"])


func glow_peak_alpha() -> float:
	return soft_peak_alpha(_spec.get("glow", {}))


## 脚下光池：层数 / 最外层 alpha / 中心亮度，测试直接读这几个数。
func ground_layer_count() -> int:
	return ground_layers_of(_spec.get("ground", {})).size()


func ground_outer_alpha() -> float:
	var layers := ground_layers_of(_spec.get("ground", {}))
	if layers.is_empty():
		return 0.0
	return float((layers.back() as Dictionary)["alpha"])


func ground_peak() -> float:
	return ground_peak_alpha(_spec.get("ground", {}))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(_on_resized)
	_on_resized()
	set_process(not _spec.is_empty())


func _on_resized() -> void:
	pivot_offset = size * 0.5
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	if _spec.is_empty():
		return
	var center := size * 0.5
	_draw_glow(center)
	_draw_base_glow(center)
	_draw_ground(center)
	_draw_halo(center)
	_draw_motes(center)
	_draw_sparkles(center)


## 外光：一层柔光是「一团光」，多层柔光是「更大的一团光」。
## 3★ 用 soft_layers 由内到外叠：半径非线性错开 + alpha 逐层递减，叠出来只有一团化开的光；
## 绝不画沿半径的细弧——那道弧就是用户说的「一圈硬边 / 描边」。
func _draw_glow(center: Vector2) -> void:
	var glow: Dictionary = _spec.get("glow", {})
	var alpha := float(glow.get("alpha", 0.0))
	var layers := soft_layers_of(glow)
	if alpha <= 0.001 and layers.is_empty():
		return
	var pulse := _pulse(float(glow.get("pulse_sec", 2.0)), float(glow.get("pulse_depth", 0.3)))
	var color: Color = glow.get("color", Color.WHITE)
	if layers.is_empty():
		_draw_single_glow(center, color, float(glow.get("radius", 0.0)), alpha * pulse)
	else:
		for layer in layers:
			_draw_single_glow(center, color, float(layer["radius"]), float(layer["alpha"]) * pulse)
	var rim := float(glow.get("rim_alpha", 0.0))
	if rim <= 0.001:
		return
	var width := maxf(float(glow.get("rim_width", 2.0)), 0.5)
	var radius := minf(float(glow.get("radius", 0.0)), MAX_RADIUS)
	## 轮廓光前面垫一圈更淡更宽的，边缘就不是一刀切的硬线（3★ 不用，数据里是 0）
	draw_arc(
		center, radius, 0.0, TAU, ARC_SEGMENTS, Color(color, rim * pulse * 0.3), width * 2.6, true
	)
	draw_arc(
		center, radius, 0.0, TAU, ARC_SEGMENTS, Color(color, rim * pulse * 0.62), width * 1.2, true
	)


## 一层柔光：把剖面贴图按半径铺满，alpha 交给调用方（叠层时逐层递减）。
func _draw_single_glow(center: Vector2, color: Color, radius: float, alpha: float) -> void:
	if radius <= 0.5 or alpha <= 0.001:
		return
	var diameter := minf(radius, MAX_RADIUS) * 2.0
	## 单层也用 soft_texture：两头都是平滑归零，单层自己就不会留一圈硬边
	draw_texture_rect(
		soft_texture(),
		Rect2(center - Vector2(diameter, diameter) * 0.5, Vector2(diameter, diameter)),
		false,
		Color(color, alpha)
	)


## 脚下椭圆光池：一片压扁的柔光，不是一圈线。
## 做法与 3★ 外光同源——**多层椭圆填充**：每层是一张「中心亮、边缘切向归零」的径向贴图，
## 半径等比放大、alpha 逐层递减（最外层 ≤0.04）。因为每层自己的边缘都是 0，最外层外面什么都没有，
## 所以整片光从中心到最外缘只有一次单调衰减，压根没有「描边」这个几何：这里一个 draw_polyline 都没有。
func _draw_ground(center: Vector2) -> void:
	var ground: Dictionary = _spec.get("ground", {})
	var layers := ground_layers_of(ground)
	if layers.is_empty():
		return
	var rx := float(ground.get("radius_x", 0.0))
	var ry := float(ground.get("radius_y", 0.0))
	if rx <= 0.5 or ry <= 0.5:
		return
	var pulse := _pulse(float(_spec.get("glow", {}).get("pulse_sec", 2.0)), 0.35)
	var color: Color = ground.get("color", Color.WHITE)
	var origin := center + Vector2(0.0, float(ground.get("offset_y", 0.0)))
	for layer in layers:
		var scale := float(layer["scale"])
		var box := Vector2(rx * 2.0 * scale, ry * 2.0 * scale)
		## 同一张正方形径向贴图铺成 (宽×扁) 的矩形 = 椭圆光池；矩形之外 alpha 已经归零，没有硬边
		draw_texture_rect(
			pool_texture(),
			Rect2(origin - box * 0.5, box),
			false,
			Color(color, float(layer["alpha"]) * pulse)
		)


## 2★ 专属的浅金底座光晕：单层柔光池（径向剖面两头归零、无硬边），随呼吸轻轻起伏。
## 比 3★ 的多层光池 + 旋转光环弱一档，但让 2★ 与 1★ 的素身有明确的地面存在感。
func _draw_base_glow(center: Vector2) -> void:
	var glow: Dictionary = _spec.get("base_glow", {})
	var alpha := float(glow.get("alpha", 0.0))
	if alpha <= 0.001:
		return
	var rx := float(glow.get("radius_x", 0.0))
	var ry := float(glow.get("radius_y", 0.0))
	if rx <= 0.5 or ry <= 0.5:
		return
	var origin := center + Vector2(0.0, float(glow.get("offset_y", 0.0)))
	var pulse := _pulse(float(glow.get("pulse_sec", 2.4)), float(glow.get("pulse_depth", 0.4)))
	var color: Color = glow.get("color", Color.WHITE)
	var box := Vector2(rx * 2.0, ry * 2.0)
	draw_texture_rect(
		pool_texture(), Rect2(origin - box * 0.5, box), false, Color(color, alpha * pulse)
	)


## 3★ 缓慢旋转光环：先铺一圈径向渐变柔环（不是线，是一条化开的光带），
## 再让 3 颗柔光彗尾沿椭圆缓慢游走——看得出在转，又没有一像素硬边。
## 全部加法混合、画在立绘后面，只在轮廓外与脚下可见。
func _draw_halo(center: Vector2) -> void:
	var halo: Dictionary = _spec.get("halo", {})
	var alpha := float(halo.get("alpha", 0.0))
	if alpha <= 0.001:
		return
	var rx := float(halo.get("radius_x", 0.0))
	var ry := float(halo.get("radius_y", 0.0))
	if rx <= 0.5 or ry <= 0.5:
		return
	var origin := center + Vector2(0.0, float(halo.get("offset_y", 0.0)))
	var pulse := _pulse(float(halo.get("pulse_sec", 2.0)), float(halo.get("pulse_depth", 0.2)))
	var color: Color = halo.get("color", Color.WHITE)
	var ring_alpha := float(halo.get("ring_alpha", 0.0))
	if ring_alpha > 0.001:
		var box := Vector2(rx * 2.0, ry * 2.0)
		draw_texture_rect(
			ring_texture(),
			Rect2(origin - box * 0.5, box),
			false,
			Color(color, ring_alpha * alpha * pulse)
		)
	var lobes := clampi(int(halo.get("lobes", 0)), 0, MAX_HALO_LOBES)
	var lobe_alpha := float(halo.get("lobe_alpha", 0.0))
	if lobes <= 0 or lobe_alpha <= 0.001:
		return
	var rotate_sec := clampf(float(halo.get("rotate_sec", 8.0)), HALO_ROTATE_MIN, HALO_ROTATE_MAX)
	var direction := -1.0 if float(halo.get("direction", 1.0)) < 0.0 else 1.0
	var lobe_size := clampf(float(halo.get("lobe_size", 16.0)), 4.0, 40.0)
	var core: Color = halo.get("core_color", Color.WHITE)
	var sway := _age / rotate_sec * TAU * direction
	for i in lobes:
		var angle := sway + TAU * float(i) / float(lobes)
		var pos := origin + Vector2(cos(angle) * rx, sin(angle) * ry)
		var blob := lobe_size * 2.4
		draw_texture_rect(
			soft_texture(),
			Rect2(pos - Vector2(blob, blob) * 0.5, Vector2(blob, blob)),
			false,
			Color(color, lobe_alpha * alpha * pulse)
		)
		var core_size := lobe_size * 0.55
		draw_texture_rect(
			dot_texture(),
			Rect2(pos - Vector2(core_size, core_size) * 0.5, Vector2(core_size, core_size)),
			false,
			Color(core, lobe_alpha * alpha * pulse * 0.85)
		)


## 偶尔冒出的四角星花：每颗有独立周期 + duty，只在周期里的一小段时间亮起再消失。
func _draw_sparkles(center: Vector2) -> void:
	var sparkles: Dictionary = _spec.get("sparkles", {})
	var count := clampi(int(sparkles.get("count", 0)), 0, MAX_SPARKLES)
	var alpha := float(sparkles.get("alpha", 0.0))
	if count <= 0 or alpha <= 0.001:
		return
	var period := clampf(float(sparkles.get("period_sec", 3.0)), MIN_PULSE_SEC, MAX_PULSE_SEC)
	var duty := clampf(float(sparkles.get("duty", 0.3)), 0.05, 1.0)
	var color: Color = sparkles.get("color", Color.WHITE)
	var core: Color = sparkles.get("core_color", Color.WHITE)
	var size_px := clampf(float(sparkles.get("size_px", 6.0)), 1.0, MAX_SPARKLE_PX)
	var side_px := float(sparkles.get("side_px", 36.0))
	var rise := float(sparkles.get("rise_px", 22.0))
	var drift := float(sparkles.get("drift_px", 4.0))
	var stagger := float(sparkles.get("stagger", 0.5))
	var base_y := float(sparkles.get("offset_y", 0.0))
	for i in count:
		var phase := fmod(_age / period + stagger * float(i) / float(count), 1.0)
		if phase >= duty:
			continue
		var local := phase / duty
		var fade := sin(local * PI)
		if fade <= 0.01:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var wobble := sin(float(i) * 2.399963 + _age * 0.8) * drift
		var pos := center + Vector2(side * (side_px + wobble), base_y - rise * local)
		var s := size_px * (0.62 + 0.38 * fade)
		var glow_size := s * 3.6
		draw_texture_rect(
			dot_texture(),
			Rect2(pos - Vector2(glow_size, glow_size) * 0.5, Vector2(glow_size, glow_size)),
			false,
			Color(color, alpha * fade * 0.5)
		)
		draw_colored_polygon(_four_point_star(pos, s, 0.22), Color(color, alpha * fade))
		draw_colored_polygon(_four_point_star(pos, s * 0.5, 0.22), Color(core, alpha * fade))


## 四角星多边形：radius 是尖角长度，waist 是内凹比例（越小越尖）。
func _four_point_star(center: Vector2, radius: float, waist: float) -> PackedVector2Array:
	var w := radius * waist
	return PackedVector2Array(
		[
			center + Vector2(0.0, -radius),
			center + Vector2(w, -w),
			center + Vector2(radius, 0.0),
			center + Vector2(w, w),
			center + Vector2(0.0, radius),
			center + Vector2(-w, w),
			center + Vector2(-radius, 0.0),
			center + Vector2(-w, -w),
		]
	)


## 上浮粒子：每颗各带一个相位（错拍），**贴着角色两侧**往上飘，越飘越淡。
## 左右交替、横向落在 side_px 之外：那是立绘轮廓之外的空处，所以既不会盖脸，也不会被身体挡住。
func _draw_motes(center: Vector2) -> void:
	var motes: Dictionary = _spec.get("motes", {})
	var count := clampi(int(motes.get("count", 0)), 0, MAX_PARTICLES)
	if count <= 0:
		return
	var period := clampf(float(motes.get("period_sec", 2.0)), MIN_PULSE_SEC, MAX_PULSE_SEC)
	var color: Color = motes.get("color", Color.WHITE)
	var core: Color = motes.get("core_color", Color.WHITE)
	var radius := float(motes.get("radius", 2.4))
	var rise := float(motes.get("rise_px", 30.0))
	var side_px := float(motes.get("side_px", 50.0))
	var drift := float(motes.get("spread_px", 6.0))
	var alpha := float(motes.get("alpha", 0.6))
	var stagger := clampf(float(motes.get("stagger", 0.5)), 0.0, 0.95)
	var base_y := float((_spec.get("ground", {}) as Dictionary).get("offset_y", size.y * 0.34))
	for i in count:
		var lag := stagger * float(i) / float(count)
		var phase := fmod(_age / period + lag, 1.0)
		var lift := ease(phase, 0.6)
		var side := -1.0 if i % 2 == 0 else 1.0
		var wobble := sin(float(i) * 2.399963 + _age * 0.9 + lag * MOTE_TWO_PI) * drift
		var pos := center + Vector2(side * (side_px + wobble), base_y - rise * lift)
		var fade := sin(phase * PI)
		if fade <= 0.01:
			continue
		## 光点用径向渐变，不画实心小圆：实心圆在近景里就是一颗白像素疙瘩
		var glow_size := radius * 3.4
		draw_texture_rect(
			dot_texture(),
			Rect2(pos - Vector2(glow_size, glow_size) * 0.5, Vector2(glow_size, glow_size)),
			false,
			Color(color, alpha * fade * 0.75)
		)
		var core_size := radius * 1.5
		draw_texture_rect(
			dot_texture(),
			Rect2(pos - Vector2(core_size, core_size) * 0.5, Vector2(core_size, core_size)),
			false,
			Color(core, alpha * fade)
		)


## 0~1 的呼吸包络：周期来自表，深度也只来自表；1 表示最亮。
func _pulse(period_sec: float, depth: float) -> float:
	var period := clampf(period_sec, MIN_PULSE_SEC, MAX_PULSE_SEC)
	var wave := 0.5 + 0.5 * sin(_age / period * TAU)
	return clampf(1.0 - clampf(depth, 0.0, 0.9) * (1.0 - wave), 0.0, 1.0)


static func _dict_of(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return value


## 3★ 的柔光叠层：[{radius, alpha}, ...]，由内到外。坏字段逐条丢掉，不整体报废。
static func soft_layers_of(glow: Dictionary) -> Array:
	var out: Array = []
	var raw: Variant = glow.get("soft_layers", [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var layer: Dictionary = item
		var radius := clampf(float(layer.get("radius", 0.0)), 0.0, MAX_RADIUS)
		var layer_alpha := clampf(float(layer.get("alpha", 0.0)), 0.0, MAX_ALPHA)
		if radius <= 0.5 or layer_alpha <= 0.0:
			continue
		if out.size() >= MAX_SOFT_LAYERS:
			break
		out.append({"radius": radius, "alpha": layer_alpha})
	return out


## 脚下光池的叠层：[{scale, alpha}, ...]，由内到外。
## 坏字段逐条丢掉、不整体报废；最外层 alpha 强行压到 ≤0.04，数据写错也画不出一圈硬边。
static func ground_layers_of(ground: Dictionary) -> Array:
	var out: Array = []
	var raw: Variant = ground.get("layers", [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var layer: Dictionary = item
		var scale := clampf(float(layer.get("scale", 0.0)), 0.0, 1.0)
		var layer_alpha := clampf(float(layer.get("alpha", 0.0)), 0.0, MAX_ALPHA)
		if scale <= 0.01 or layer_alpha <= 0.0:
			continue
		if out.size() >= MAX_GROUND_LAYERS:
			break
		out.append({"scale": scale, "alpha": layer_alpha})
	if not out.is_empty():
		var last: Dictionary = out[out.size() - 1]
		last["alpha"] = minf(float(last["alpha"]), MAX_GROUND_OUTER_ALPHA)
	return out


## 叠层后在「归一化椭圆半径」u 处的整体 alpha：u=0 是椭圆中心，u=1 是最外缘。
## 每层剖面都单调递减，所以这个和必然单调不回升——沿长轴逐像素采样就只有一次衰减。
static func ground_alpha_at(ground: Dictionary, u: float) -> float:
	var layers := ground_layers_of(ground)
	if layers.is_empty():
		return 0.0
	var total := 0.0
	for layer in layers:
		total += float(layer["alpha"]) * pool_level(u / float(layer["scale"]))
	return total


## 光池中心的整体 alpha：替换掉旧的椭圆描边后，这里不许比原来那圈线更暗。
static func ground_peak_alpha(ground: Dictionary) -> float:
	return ground_alpha_at(ground, 0.0)


static func _layers_ok(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return true
	var raw: Array = value
	if raw.size() > MAX_SOFT_LAYERS:
		return false
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			return false
		var layer: Dictionary = item
		if float(layer.get("radius", 0.0)) > MAX_RADIUS:
			return false
		if float(layer.get("alpha", 0.0)) > MAX_ALPHA:
			return false
	return true


static func _pulse_ok(entry: Dictionary) -> bool:
	var period := float(entry.get("pulse_sec", 1.0))
	return period >= MIN_PULSE_SEC and period <= MAX_PULSE_SEC


static func _normalize_glow(glow: Dictionary) -> Dictionary:
	return {
		"color": _color_of(glow.get("color", "#FFE1A8")),
		"alpha": clampf(float(glow.get("alpha", 0.0)), 0.0, MAX_ALPHA),
		"radius": clampf(float(glow.get("radius", 0.0)), 0.0, MAX_RADIUS),
		"pulse_sec": clampf(float(glow.get("pulse_sec", 2.4)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"pulse_depth": clampf(float(glow.get("pulse_depth", 0.3)), 0.0, 0.9),
		"rim_alpha": clampf(float(glow.get("rim_alpha", 0.0)), 0.0, MAX_ALPHA),
		"rim_width": clampf(float(glow.get("rim_width", 2.0)), 0.0, 6.0),
		"soft_layers": soft_layers_of(glow),
	}


static func _normalize_motes(motes: Dictionary) -> Dictionary:
	return {
		"count": clampi(int(motes.get("count", 0)), 0, MAX_PARTICLES),
		"color": _color_of(motes.get("color", "#FFF4DA")),
		"core_color": _color_of(motes.get("core_color", "#FFFFFF")),
		"radius": clampf(float(motes.get("radius", 2.4)), 0.5, 6.0),
		"rise_px": clampf(float(motes.get("rise_px", 30.0)), 0.0, 90.0),
		"side_px": clampf(float(motes.get("side_px", 50.0)), 0.0, MAX_RADIUS),
		"spread_px": clampf(float(motes.get("spread_px", 6.0)), 0.0, 20.0),
		"period_sec": clampf(float(motes.get("period_sec", 2.4)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"stagger": clampf(float(motes.get("stagger", 0.5)), 0.0, 0.95),
		"alpha": clampf(float(motes.get("alpha", 0.0)), 0.0, 1.0),
	}


static func _normalize_ground(ground: Dictionary) -> Dictionary:
	return {
		"color": _color_of(ground.get("color", "#FFD489")),
		"alpha": clampf(float(ground.get("alpha", 0.0)), 0.0, MAX_ALPHA),
		"radius_x": clampf(float(ground.get("radius_x", 0.0)), 0.0, MAX_RADIUS),
		"radius_y": clampf(float(ground.get("radius_y", 0.0)), 0.0, MAX_RADIUS * 0.5),
		"offset_y": clampf(float(ground.get("offset_y", 0.0)), -MAX_RADIUS, MAX_RADIUS),
		"layers": ground_layers_of(ground),
	}


static func _normalize_base_glow(glow: Dictionary) -> Dictionary:
	return {
		"color": _color_of(glow.get("color", "#FFE3A6")),
		"alpha": clampf(float(glow.get("alpha", 0.0)), 0.0, MAX_ALPHA),
		"radius_x": clampf(float(glow.get("radius_x", 0.0)), 0.0, MAX_RADIUS),
		"radius_y": clampf(float(glow.get("radius_y", 0.0)), 0.0, MAX_RADIUS * 0.5),
		"offset_y": clampf(float(glow.get("offset_y", 0.0)), -MAX_RADIUS, MAX_RADIUS),
		"pulse_sec": clampf(float(glow.get("pulse_sec", 2.4)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"pulse_depth": clampf(float(glow.get("pulse_depth", 0.4)), 0.0, 0.9),
	}


static func _normalize_halo(halo: Dictionary) -> Dictionary:
	return {
		"color": _color_of(halo.get("color", "#FFDD7A")),
		"core_color": _color_of(halo.get("core_color", "#FFF8D8")),
		"alpha": clampf(float(halo.get("alpha", 0.0)), 0.0, 1.0),
		"ring_alpha": clampf(float(halo.get("ring_alpha", 0.0)), 0.0, 1.0),
		"radius_x": clampf(float(halo.get("radius_x", 0.0)), 0.0, MAX_RADIUS),
		"radius_y": clampf(float(halo.get("radius_y", 0.0)), 0.0, MAX_RADIUS),
		"offset_y": clampf(float(halo.get("offset_y", 0.0)), -MAX_RADIUS, MAX_RADIUS),
		"rotate_sec": clampf(float(halo.get("rotate_sec", 9.0)), HALO_ROTATE_MIN, HALO_ROTATE_MAX),
		"direction": -1.0 if float(halo.get("direction", 1.0)) < 0.0 else 1.0,
		"lobes": clampi(int(halo.get("lobes", 0)), 0, MAX_HALO_LOBES),
		"lobe_size": clampf(float(halo.get("lobe_size", 16.0)), 4.0, 40.0),
		"lobe_alpha": clampf(float(halo.get("lobe_alpha", 0.0)), 0.0, 1.0),
		"pulse_sec": clampf(float(halo.get("pulse_sec", 2.0)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"pulse_depth": clampf(float(halo.get("pulse_depth", 0.2)), 0.0, 0.9),
	}


static func _normalize_sparkles(sparkles: Dictionary) -> Dictionary:
	return {
		"count": clampi(int(sparkles.get("count", 0)), 0, MAX_SPARKLES),
		"color": _color_of(sparkles.get("color", "#FFE9A8")),
		"core_color": _color_of(sparkles.get("core_color", "#FFFFFF")),
		"size_px": clampf(float(sparkles.get("size_px", 6.0)), 1.0, MAX_SPARKLE_PX),
		"alpha": clampf(float(sparkles.get("alpha", 0.0)), 0.0, 1.0),
		"period_sec": clampf(float(sparkles.get("period_sec", 3.2)), MIN_PULSE_SEC, MAX_PULSE_SEC),
		"duty": clampf(float(sparkles.get("duty", 0.3)), 0.05, 1.0),
		"stagger": clampf(float(sparkles.get("stagger", 0.5)), 0.0, 0.95),
		"side_px": clampf(float(sparkles.get("side_px", 36.0)), 0.0, MAX_RADIUS),
		"rise_px": clampf(float(sparkles.get("rise_px", 22.0)), 0.0, 60.0),
		"offset_y": clampf(float(sparkles.get("offset_y", 0.0)), -MAX_RADIUS, MAX_RADIUS),
		"drift_px": clampf(float(sparkles.get("drift_px", 4.0)), 0.0, 12.0),
	}


static func _color_of(value: Variant) -> Color:
	if value is Color:
		return value
	var text := str(value).strip_edges()
	if text == "" or not Color.html_is_valid(text):
		return Color.WHITE
	return Color.from_string(text, Color.WHITE)
