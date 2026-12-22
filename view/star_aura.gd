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

const TABLE_PATH := StarAuraTable.TABLE_PATH
const NODE_NAME := "StarAura"
## 以下常量真值都在 view/star_aura_table.gd；这里只留同名别名（测试与绘制层读法不变）
const MAX_ALPHA := StarAuraTable.MAX_ALPHA
const MIN_PULSE_SEC := StarAuraTable.MIN_PULSE_SEC
const MAX_PULSE_SEC := StarAuraTable.MAX_PULSE_SEC
const MAX_PARTICLES := StarAuraTable.MAX_PARTICLES
const MAX_RADIUS := StarAuraTable.MAX_RADIUS
## 弧段数：够圆就够了，再多是白烧
const ARC_SEGMENTS := 40
const MOTE_TWO_PI := 6.283185307
const MAX_SOFT_LAYERS := StarAuraTable.MAX_SOFT_LAYERS
const MAX_HALO_LOBES := StarAuraTable.MAX_HALO_LOBES
const MAX_SPARKLES := StarAuraTable.MAX_SPARKLES
const MAX_SPARKLE_PX := StarAuraTable.MAX_SPARKLE_PX
const HALO_ROTATE_MIN := StarAuraTable.HALO_ROTATE_MIN
const HALO_ROTATE_MAX := StarAuraTable.HALO_ROTATE_MAX
const SOFT_STOPS := StarAuraTable.SOFT_STOPS
const SOFT_LEVELS := StarAuraTable.SOFT_LEVELS
const PEAK_STEP := StarAuraTable.PEAK_STEP
const MAX_GROUND_LAYERS := StarAuraTable.MAX_GROUND_LAYERS
const MAX_GROUND_OUTER_ALPHA := StarAuraTable.MAX_GROUND_OUTER_ALPHA
const POOL_STOPS := StarAuraTable.POOL_STOPS
const POOL_LEVELS := StarAuraTable.POOL_LEVELS

var star := 1
var _spec: Dictionary = {}
var _age := 0.0


## 表 / 规格 / 贴图：真实现已迁到 view/star_aura_table.gd（StarAuraTable），这里保留同名 static 薄委托，
## 既有测试与绘制层调用路径不变。
static func soft_texture() -> GradientTexture2D:
	return StarAuraTable.soft_texture()


static func soft_level(ratio: float) -> float:
	return StarAuraTable.soft_level(ratio)


static func soft_alpha_at(glow: Dictionary, distance: float) -> float:
	return StarAuraTable.soft_alpha_at(glow, distance)


static func soft_peak_alpha(glow: Dictionary) -> float:
	return StarAuraTable.soft_peak_alpha(glow)


static func pool_texture() -> GradientTexture2D:
	return StarAuraTable.pool_texture()


static func pool_level(ratio: float) -> float:
	return StarAuraTable.pool_level(ratio)


static func ring_texture() -> GradientTexture2D:
	return StarAuraTable.ring_texture()


static func dot_texture() -> GradientTexture2D:
	return StarAuraTable.dot_texture()


static func table() -> Dictionary:
	return StarAuraTable.table()


static func clear_cache() -> void:
	StarAuraTable.clear_cache()


static func is_valid_table(raw: Dictionary) -> bool:
	return StarAuraTable.is_valid_table(raw)


static func is_valid_tier(entry: Dictionary) -> bool:
	return StarAuraTable.is_valid_tier(entry)


static func spec_for(star_value: int) -> Dictionary:
	return StarAuraTable.spec_for(star_value)


static func spec_in(tbl: Dictionary, star_value: int) -> Dictionary:
	return StarAuraTable.spec_in(tbl, star_value)


static func soft_layers_of(glow: Dictionary) -> Array:
	return StarAuraTable.soft_layers_of(glow)


static func ground_layers_of(ground: Dictionary) -> Array:
	return StarAuraTable.ground_layers_of(ground)


static func ground_alpha_at(ground: Dictionary, u: float) -> float:
	return StarAuraTable.ground_alpha_at(ground, u)


static func ground_peak_alpha(ground: Dictionary) -> float:
	return StarAuraTable.ground_peak_alpha(ground)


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
