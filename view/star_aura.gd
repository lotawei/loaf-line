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
## 弧段数：够圆就够了，再多是白烧（真值在 view/star_aura_draw.gd）
const ARC_SEGMENTS := StarAuraDraw.ARC_SEGMENTS
const MOTE_TWO_PI := StarAuraDraw.MOTE_TWO_PI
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


## 以下绘制块的真实现已迁到 view/star_aura_draw.gd（StarAuraDraw），这里只留同名薄委托，
## 既有调用路径与画面逐字不变。
func _draw_glow(center: Vector2) -> void:
	StarAuraDraw._draw_glow(self, center)


func _draw_single_glow(center: Vector2, color: Color, radius: float, alpha: float) -> void:
	StarAuraDraw._draw_single_glow(self, center, color, radius, alpha)


func _draw_ground(center: Vector2) -> void:
	StarAuraDraw._draw_ground(self, center)


func _draw_base_glow(center: Vector2) -> void:
	StarAuraDraw._draw_base_glow(self, center)


func _draw_halo(center: Vector2) -> void:
	StarAuraDraw._draw_halo(self, center)


func _draw_sparkles(center: Vector2) -> void:
	StarAuraDraw._draw_sparkles(self, center)


func _four_point_star(center: Vector2, radius: float, waist: float) -> PackedVector2Array:
	return StarAuraDraw._four_point_star(center, radius, waist)


func _draw_motes(center: Vector2) -> void:
	StarAuraDraw._draw_motes(self, center)


func _pulse(period_sec: float, depth: float) -> float:
	return StarAuraDraw._pulse(self, period_sec, depth)
