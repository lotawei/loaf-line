class_name VfxLayer
extends Node2D

## 单层特效：一层一个 CanvasItem，才可能各用各的混合模式（加色层要单独发光）。
## 这一层只认配方给的数：颜色、宽度、透明度、弧长区间、时长都不在这里写死。
## 自己不算时间：父特效每帧把 progress（0~1）推进来，负值表示还没轮到它。
## 16 种旧 kind 的绘制块已原样迁到 VfxLegacyDraw（view/vfx_legacy_draw.gd）；
## 这里保留 _draw 分派 / KIND_* 常量 / 节点生命周期 / _eased / peak_alpha 与同名薄委托。

const KIND_BLADE := "blade"
const KIND_FLASH := "flash"
const KIND_RESIDUE := "residue"
## 星芒射线：命中点向外炸开的一圈短线，数量/射程来自配方
const KIND_BURST := "burst"
## 上浮颗粒：几颗错拍飘起来的光点，治疗/增益用
const KIND_MOTE := "mote"
## 弧段：只画一段（不是整圈）的环，护盾半环用
const KIND_RING := "ring"
## 软光池：多层同心填充椭圆，亮度沿半径单调衰减——AOE 告诉用，禁止描边环
const KIND_POOL := "pool"
## 连线：出手→目标的柔光带，链接/邻格告诉用
const KIND_LINK := "link"
## 标记：目标点上一颗小菱形/六角，诅咒/轮回类用
const KIND_MARK := "mark"
## —— 语义图元（战斗大类一眼可辨，禁止再全员共用射线/光点）——
## 音符：合唱/干扰
const KIND_NOTE := "note"
## 云团：哈欠/迷雾/叹气/埋沙
const KIND_CLOUD := "cloud"
## 水滴：湿毛巾溅射
const KIND_DROPLET := "droplet"
## 十字：治疗/增益上浮
const KIND_PLUS := "plus"
## 折线：诅咒/讨债
const KIND_BOLT := "bolt"
## 穹顶：护盾泡（填充半椭圆，区别于细半环）
const KIND_DOME := "dome"
## 厚楔：受击重击（粗扇形，区别于细星芒射线）
const KIND_WEDGE := "wedge"
## —— 元素系语义图元（画法在 view/vfx_shapes.gd，参数仍全部来自配方）——
## 火舌：向上升腾的多层叶形火焰
const KIND_FLAME := "flame"
## 火星 / 星屑：错拍上飘的闪烁亮点
const KIND_EMBER := "ember"
## 冰晶：两色切面的多面体碎片飞散
const KIND_SHARD := "shard"
## 霜环：贴地压扁的冷色扩散环 + 冰尘
const KIND_FROST_RING := "frost_ring"
## 水波纹：多圈同心椭圆环错拍外扩
const KIND_RIPPLE := "ripple"
## 水花：沿抛物弧飞溅的小水滴
const KIND_SPLASH := "splash"
## 烟团：多瓣不规则软团上升扩散
const KIND_SMOKE := "smoke"
## 毒雾：贴地漫开的不规则暗雾
const KIND_MIASMA := "miasma"
## 气泡：上升膨胀后炸成圆环
const KIND_BUBBLE := "bubble"
## 眩晕：绕头顶椭圆轨道转的五角星
const KIND_DIZZY := "dizzy"
## 薄雾：横向飘移的扁平半透明软团
const KIND_MIST := "mist"

var kind: String = KIND_BLADE
var color := Color.WHITE
var core_color := Color.WHITE
var start_ms := 0
var life_ms := 100
var progress := -1.0
## 这一层挂在光束哪一端：start = 出手者，hit = 受击者。只影响圆心，不改画法。
var anchor := "start"
## 受击者朝出手者的方向：护盾半环就撑在这一侧。默认朝右，不被数据带歪也不报错。
var facing := Vector2.RIGHT

var _alpha_from := 1.0
var _alpha_to := 0.0
var _width_from := 6.0
var _width_to := 1.0
var _len_from := 0.0
var _len_to := 1.0
var _trail := 0.55
var _radius_from := 4.0
var _radius_to := 20.0
var _ring_alpha := 0.0
var _ring_width := 3.0
var _glow_alpha := 0.28
var _core_alpha := 0.9
var _core_scale := 0.3
var _ease := "out_quad"
var _rays := 12
var _inner_ratio := 0.3
var _motes := 6
var _rise_px := 36.0
var _spread_px := 16.0
var _stagger := 0.6
var _span_deg := 180.0
## 元素系新增参数字段（旧配方缺省时走与 VfxRecipe 相同的默认值）
var _lobes := 3
var _flatten := 0.45
var _turns := 1.5
var _drift_x := 0.0
var _arc := PackedVector2Array()
var _origin := Vector2.ZERO
## link 层两端（局部坐标）；未设置时退回 origin→origin+facing*40
var _link_from := Vector2.ZERO
var _link_to := Vector2.ZERO
var _has_link_ends := false
## 每层固定的相位：同一份配方每次演出来都长一样，射线/颗粒位置不做随机漂移
var _phase := 0.0


## def 是 VfxRecipe.normalize() 出来的整数字段；arc 是这条刀弧的采样点（局部坐标）。
## facing 是受击者朝出手者的方向，只有弧段层认它。
func setup(
	def: Dictionary, arc: PackedVector2Array, origin: Vector2, p_facing: Vector2 = Vector2.RIGHT
) -> VfxLayer:
	kind = str(def.get("kind", KIND_BLADE))
	anchor = str(def.get("anchor", "start"))
	color = def.get("color", Color.WHITE)
	core_color = def.get("core_color", Color.WHITE)
	start_ms = int(def.get("start_ms", 0))
	life_ms = maxi(int(def.get("life_ms", 100)), 1)
	_alpha_from = float(def.get("alpha_from", 1.0))
	_alpha_to = float(def.get("alpha_to", 0.0))
	_width_from = float(def.get("width_from", 6.0))
	_width_to = float(def.get("width_to", 1.0))
	_len_from = float(def.get("len_from", 0.0))
	_len_to = float(def.get("len_to", 1.0))
	_trail = float(def.get("trail", 0.55))
	_radius_from = float(def.get("radius_from", 4.0))
	_radius_to = float(def.get("radius_to", 20.0))
	_ring_alpha = float(def.get("ring_alpha", 0.0))
	_ring_width = float(def.get("ring_width", 3.0))
	_glow_alpha = float(def.get("glow_alpha", 0.28))
	_core_alpha = float(def.get("core_alpha", 0.9))
	_core_scale = float(def.get("core_scale", 0.3))
	_ease = str(def.get("ease", "out_quad"))
	_rays = int(def.get("rays", 12))
	_inner_ratio = float(def.get("inner_ratio", 0.3))
	_motes = maxi(int(def.get("motes", 6)), 1)
	_rise_px = float(def.get("rise_px", 36.0))
	_spread_px = float(def.get("spread_px", 16.0))
	_stagger = float(def.get("stagger", 0.6))
	_span_deg = float(def.get("span_deg", 180.0))
	_lobes = clampi(int(def.get("lobes", 3)), VfxRecipe.LOBES_MIN, VfxRecipe.LOBES_MAX)
	_flatten = clampf(float(def.get("flatten", 0.45)), VfxRecipe.FLATTEN_MIN, VfxRecipe.FLATTEN_MAX)
	_turns = clampf(float(def.get("turns", 1.5)), VfxRecipe.TURNS_MIN, VfxRecipe.TURNS_MAX)
	_drift_x = clampf(float(def.get("drift_x", 0.0)), -VfxRecipe.DRIFT_X_MAX, VfxRecipe.DRIFT_X_MAX)
	facing = p_facing.normalized() if p_facing.length() > 0.001 else Vector2.RIGHT
	_phase = float(start_ms) * 0.017
	_arc = arc
	_origin = origin + Vector2(def.get("offset", Vector2.ZERO))
	name = "Layer_%s_%d" % [kind, start_ms]
	_apply_blend(str(def.get("blend", VfxRecipe.BLEND_ADD)))
	return self


## 连线层专用：两端都定好再画，避免只认一个 anchor 画成短残段。
func set_link_ends(from_local: Vector2, to_local: Vector2) -> void:
	_link_from = from_local
	_link_to = to_local
	_has_link_ends = true


## 加色混合让重叠处叠亮：纸底上才看得出「打到」的那一下发光，而不是一层糊色。
func _apply_blend(blend: String) -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = (
		CanvasItemMaterial.BLEND_MODE_ADD
		if blend == VfxRecipe.BLEND_ADD
		else CanvasItemMaterial.BLEND_MODE_MIX
	)
	material = mat


## 父特效每帧推进时间；窗口外（还没轮到 / 已经演完）就不画。
func set_progress(p: float) -> void:
	progress = p
	visible = p >= 0.0 and p <= 1.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if progress < 0.0 or progress > 1.0:
		return
	match kind:
		KIND_FLASH:
			_draw_flash()
		KIND_BURST:
			_draw_burst()
		KIND_MOTE:
			_draw_mote()
		KIND_RING:
			_draw_ring()
		KIND_POOL:
			_draw_pool()
		KIND_LINK:
			_draw_link()
		KIND_MARK:
			_draw_mark()
		KIND_NOTE:
			_draw_note()
		KIND_CLOUD:
			_draw_cloud()
		KIND_DROPLET:
			_draw_droplet()
		KIND_PLUS:
			_draw_plus()
		KIND_BOLT:
			_draw_bolt()
		KIND_DOME:
			_draw_dome()
		KIND_WEDGE:
			_draw_wedge()
		KIND_RESIDUE:
			_draw_sweep(true)
		_:
			if VfxShapes.is_element_kind(kind):
				VfxShapes.draw_kind(kind, self, _shape_params())
			else:
				_draw_sweep(false)


## 把这一层的配方参数打包给 VfxShapes：形状函数只认字典，不碰节点状态。
func _shape_params() -> Dictionary:
	var t := clampf(progress, 0.0, 1.0)
	return {
		"t": t,
		"alpha": lerpf(_alpha_from, _alpha_to, t),
		"origin": _origin,
		"color": color,
		"core_color": core_color,
		"radius_from": _radius_from,
		"radius_to": _radius_to,
		"rise_px": _rise_px,
		"spread_px": _spread_px,
		"width_from": _width_from,
		"width_to": _width_to,
		"stagger": _stagger,
		"motes": _motes,
		"rays": _rays,
		"lobes": _lobes,
		"flatten": _flatten,
		"turns": _turns,
		"drift_x": _drift_x,
		"glow_alpha": _glow_alpha,
		"core_alpha": _core_alpha,
		"core_scale": _core_scale,
		"ring_alpha": _ring_alpha,
		"ease": _ease,
		"phase": _phase,
	}


## 刀身：从 len_from 扫到 len_to，尾部留 trail 那么长的一条；加色三层叠出「芯亮边软」。
func _draw_sweep(is_residue: bool) -> void:
	VfxLegacyDraw.draw_sweep(self, is_residue)


## 命中闪光：圆心亮斑 + 更亮的内核 + 可选的扩散环，尺寸/透明度全来自配方。
func _draw_flash() -> void:
	VfxLegacyDraw.draw_flash(self)


## 星芒射线：从命中点朝 rays 个方向炸开的短线，射程按配方从内圈撑到外圈。
func _draw_burst() -> void:
	VfxLegacyDraw.draw_burst(self)


## 上浮颗粒：motes 颗光点各自错拍往上飘，散开幅度与颗粒大小都来自配方。
func _draw_mote() -> void:
	VfxLegacyDraw.draw_mote(self)


## 弧段（半环）：只画面向出手者的一段圆弧，半径收缩/张开与张角都来自配方。
func _draw_ring() -> void:
	VfxLegacyDraw.draw_ring(self)


## 软光池：多层同心填充椭圆，半径非等距、alpha 逐层递减——不是描边环。
func _draw_pool() -> void:
	VfxLegacyDraw.draw_pool(self)


## 柔光连线：出手→目标；宽度与透明度随进度收窄淡出。
func _draw_link() -> void:
	VfxLegacyDraw.draw_link(self)


## 诅咒/轮回标记：目标点上方一颗小菱形，靠填充不靠描边。
func _draw_mark() -> void:
	VfxLegacyDraw.draw_mark(self)


## 音符：茎 + 符头椭圆 + 小旗，错拍上浮——合唱类专用。
func _draw_note() -> void:
	VfxLegacyDraw.draw_note(self)


## 云团：3~5 个错位软椭圆叠成一团——哈欠/迷雾/埋沙。
func _draw_cloud() -> void:
	VfxLegacyDraw.draw_cloud(self)


## 水滴：尖头朝下的泪滴，溅开时略外甩——湿毛巾/水花。
func _draw_droplet() -> void:
	VfxLegacyDraw.draw_droplet(self)


## 十字：治疗上浮的 + 号，竖横两笔。
func _draw_plus() -> void:
	VfxLegacyDraw.draw_plus(self)


## 折线闪电：诅咒/讨债——短锯齿折线，不是星芒射线。
func _draw_bolt() -> void:
	VfxLegacyDraw.draw_bolt(self)


## 穹顶护盾：填充半椭圆泡，读成「罩住」而不是细线半环。
func _draw_dome() -> void:
	VfxLegacyDraw.draw_dome(self)


## 厚楔重击：粗扇形块从中心炸开——受击「砸一下」。
func _draw_wedge() -> void:
	VfxLegacyDraw.draw_wedge(self)


## 弧上 [from, to] 这一段；to 越界时夹到最后一个点，避免 slice 空掉。
func _slice(from: float, to: float) -> PackedVector2Array:
	return VfxLegacyDraw._slice(self, from, to)


## 这一层最亮能画到多少（配方 alpha 乘完后的最大通道值）：峰值亮度上限测试用。
## 加色叠在浅色纸底上很容易糊成纯白，配方参数要受这个数约束。
func peak_alpha() -> float:
	var peak := _alpha_from
	peak = maxf(peak, _alpha_from * minf(_glow_alpha * 1.7, 1.0))
	peak = maxf(peak, _alpha_from * _core_alpha)
	peak = maxf(peak, _alpha_from * _ring_alpha)
	return peak


func _eased(t: float) -> float:
	match _ease:
		"linear":
			return t
		"out_cubic":
			return 1.0 - pow(1.0 - t, 3.0)
		"in_out_quad":
			return t * t * (3.0 - 2.0 * t)
		_:
			return 1.0 - pow(1.0 - t, 2.0)
