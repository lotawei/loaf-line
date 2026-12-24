class_name BenchNestArt
extends Control

## 备战席格子的草窝/木筐（纯代码绘制，扁平矢量，无描边）：
## 不规则椭圆窝沿 + 下方窝壁厚度 + 柔和椭圆投影（UiArt.soft_shadow，无点阵）+ 窝沿圆头草芽；
## 三种状态：empty 深色凹窝（空）/ occupied 浅色草垫（有棋子）/ selected 焦糖亮窝（选中）。
## 每格 seed 由槽位索引决定，8 个窝形状各不相同；边界解析抗锯齿、平涂色层，不画闭合描边。
## 纯像素栅格化（调色板 / 静态贴图缓存 / prewarm / 逐像素合成）在 BenchNestRaster，
## 这里只留节点生命周期、三态 setter、_draw 与同名薄委托（外部直调路径不变）。

const PALETTE := BenchNestRaster.PALETTE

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
	return BenchNestRaster._nest_tex_cached(state_name, seed_v, center, hovered_flag)


static func prewarm(state_name: String, slot_index: int, box := Vector2(76.0, 108.0)) -> void:
	BenchNestRaster.prewarm(state_name, slot_index, box)


static func _max_factor(tbl: PackedFloat32Array) -> float:
	return BenchNestRaster._max_factor(tbl)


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
	BenchNestRaster._raster_nest(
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
		cols
	)


static func _hover_rim(
	buf: PackedFloat32Array,
	w: int,
	h: int,
	origin: Vector2,
	rim_center: Vector2,
	rim_half: Vector2,
	rim_tbl: PackedFloat32Array
) -> void:
	BenchNestRaster._hover_rim(buf, w, h, origin, rim_center, rim_half, rim_tbl)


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
	BenchNestRaster._tuft_into(buf, w, h, origin, mid, dir, half_len, across, col)
