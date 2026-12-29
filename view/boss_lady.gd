class_name BossLady
extends Control

## 看板娘 · 森系精灵（Blender 程序化建模渲染的三层贴图，替换原「老板娘·阿橘」纯自绘几何件）。
## 美术资产：`art/ui/elf_lady_base.png`（本体）/ `elf_lady_eyes.png`（眼睛+睫毛+眉，眨眼层）/
## `elf_lady_hair.png`（后发，点击摆动层），同画幅 600×880（300×440 设计坐标 2x），透明底、无描边。
## 生成脚本：`/Users/work/loaf-line-artifacts/elf-lady-blender/elf_lady.py`（Blender 5.2 可复现）。
## 设计稿落位 300×440（x:158,y:214），归一化到控件尺寸。
## 动效（参数读 data/ui/motion.json → UiMotion，仍是 transform-only）：
##   待机呼吸 scaleY 1→1.03 循环；4~6s 随机眨眼；点击 squashY 0.94→1.06→1.0 + 后发轻摆。
## `BossEyes` / `BossTail` 子层是 Control 自绘贴图层（非 TextureRect 节点），眨眼看 `BossEyes.scale.y`、
## 摆动看 `BossTail.rotation`；`UiMotion.enabled=false` 时保持静态（golden 稳态）。

signal tapped

const DESIGN_SIZE := Vector2(300.0, 440.0)

const BASE_TEX := preload("res://art/ui/elf_lady_base.png")
const EYES_TEX := preload("res://art/ui/elf_lady_eyes.png")
const HAIR_TEX := preload("res://art/ui/elf_lady_hair.png")

## 眨眼缩放轴（两眼中心，设计坐标）；后发摆动轴（后发上端，设计坐标）。
const EYE_CENTER := Vector2(120.0, 146.0)
const TAIL_PIVOT := Vector2(110.0, 105.0)

var _eyes: Control
var _tail: Control
var _rng := RandomNumberGenerator.new()
var _idle_t := 0.0
var _blink_wait := 0.0
var _blink_t := -1.0
var _tap_t := -1.0
var _tail_t := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = DESIGN_SIZE
	if size == Vector2.ZERO:
		size = DESIGN_SIZE
	_build_layers()
	_sync_pivots()
	_rng.randomize()
	_blink_wait = _next_blink_wait()
	if not resized.is_connected(_sync_pivots):
		resized.connect(_sync_pivots)


func _build_layers() -> void:
	if _tail == null:
		_tail = BossHairLayer.new()
		_tail.name = "BossTail"
		## 后发在本体之后（画在本体下层）：show_behind_parent。
		_tail.show_behind_parent = true
		_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_tail)
	if _eyes == null:
		_eyes = BossEyesLayer.new()
		_eyes.name = "BossEyes"
		_eyes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_eyes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_eyes)


func _sync_pivots() -> void:
	pivot_offset = Vector2(size.x * 0.5, size.y)
	if _eyes != null:
		_eyes.pivot_offset = Vector2(
			EYE_CENTER.x * size.x / DESIGN_SIZE.x, EYE_CENTER.y * size.y / DESIGN_SIZE.y
		)
	if _tail != null:
		_tail.pivot_offset = Vector2(
			TAIL_PIVOT.x * size.x / DESIGN_SIZE.x, TAIL_PIVOT.y * size.y / DESIGN_SIZE.y
		)


func eyes_layer() -> Control:
	return _eyes


func tail_layer() -> Control:
	return _tail


func tap() -> void:
	_tap_t = 0.0
	_tail_t = 0.0
	tapped.emit()


func is_tapping() -> bool:
	return _tap_t >= 0.0


func is_blinking() -> bool:
	return _blink_t >= 0.0


func tail_wag_deg() -> float:
	if _tail == null:
		return 0.0
	return rad_to_deg(_tail.rotation)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			tap()


func _next_blink_wait() -> float:
	var cfg := UiMotion.section("boss_blink")
	var pair := UiMotion._pair(cfg, "random_s", Vector2(4.0, 6.0))
	return _rng.randf_range(minf(pair.x, pair.y), maxf(pair.x, pair.y))


func _process(delta: float) -> void:
	step_animation(delta)


## 推进一帧动效（测试可手动步进，不必依赖引擎帧）。
func step_animation(delta: float) -> void:
	if not UiMotion.enabled:
		return
	_idle_t += delta
	var squash := _advance_tap(delta)
	scale = Vector2(1.0, _breath_scale_y() * squash)
	_advance_blink(delta)
	_advance_tail(delta)


func _breath_scale_y() -> float:
	var idle := UiMotion.section("boss_idle")
	var period := UiMotion.duration_s(idle, "period_ms", 1600.0)
	var phase := fmod(_idle_t, period) / period
	return UiMotion.breath_scale(phase)


func _advance_tap(delta: float) -> float:
	if _tap_t < 0.0:
		return 1.0
	var cfg := UiMotion.section("boss_tap")
	var dur := UiMotion.duration_s(cfg, "duration_ms", 320.0)
	_tap_t += delta / dur
	if _tap_t >= 1.0:
		_tap_t = -1.0
		return 1.0
	return UiMotion.tap_squash(_tap_t)


func _advance_blink(delta: float) -> void:
	if _eyes == null:
		return
	var cfg := UiMotion.section("boss_blink")
	var dur := UiMotion.duration_s(cfg, "duration_ms", 120.0)
	if _blink_t >= 0.0:
		_blink_t += delta / dur
		if _blink_t >= 1.0:
			_blink_t = -1.0
			_blink_wait = _next_blink_wait()
			_eyes.scale.y = 1.0
		else:
			_eyes.scale.y = UiMotion.blink_eye_scale(_blink_t)
		return
	_blink_wait -= delta
	if _blink_wait <= 0.0:
		_blink_t = 0.0


func _advance_tail(delta: float) -> void:
	if _tail == null or _tail_t < 0.0:
		return
	var cfg := UiMotion.section("boss_tap")
	var dur := maxf(UiMotion._num(cfg, "tail_swing_s", 2.4), 0.01)
	_tail_t += delta / dur
	if _tail_t >= 1.0:
		_tail_t = -1.0
		_tail.rotation = 0.0
		return
	_tail.rotation = deg_to_rad(UiMotion.tail_wag_deg(_tail_t))


func _draw() -> void:
	## 本体贴图满铺到控件矩形（设计画幅 300×440 等比）。
	draw_texture_rect(BASE_TEX, Rect2(Vector2.ZERO, size), false)


## 后发分层（节点名沿用 BossTail）：整层贴图，点击时以发根为轴轻摆（transform-only）。
class BossHairLayer:
	extends Control

	func _draw() -> void:
		draw_texture_rect(BossLady.HAIR_TEX, Rect2(Vector2.ZERO, size), false)


## 眼睛分层（节点名沿用 BossEyes）：整层贴图，眨眼只压 `scale.y`（以眼线为轴）不重画。
class BossEyesLayer:
	extends Control

	func _draw() -> void:
		draw_texture_rect(BossLady.EYES_TEX, Rect2(Vector2.ZERO, size), false)
