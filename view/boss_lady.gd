class_name BossLady
extends Control

## 看板娘 · 森系精灵（Blender 程序化建模渲染的分层贴图 + AnimationPlayer 动效）。
## 美术资产（同画幅 600×880 = 300×440 设计坐标 2x，透明底、无描边）：
##   `art/ui/elf_lady_base.png`（本体）/ `elf_lady_hair.png`（后发）/ `elf_lady_head.png`（头+前发+耳+脸）/
##   `elf_lady_eyes.png`（眼睛+睫毛+眉）/ `elf_lady_lyre.png`（里拉琴）/ `elf_lady_hand.png`（拨弦手）。
## 生成脚本：`/Users/work/loaf-line-artifacts/elf-lady-blender/elf_lady.py`（Blender 5.2 可复现）。
## 设计稿落位 300×440（x:158,y:214），归一化到控件尺寸。
## 动效分工（一个 property 只有一个归属）：
##   - 代码（UiMotion，参数 data/ui/motion.json）：根节点呼吸 scaleY、点击 squash、`BossEyes` 眨眼（scale.y）、
##     `BossTail` 后发点击摆动（rotation）。
##   - AnimationPlayer（`view/boss_lady_anim.gd` 建轨）：`idle` 4s 循环（`BossHead` 点头 / `BossLyre` 轻摆浮沉 /
##     `BossHand` 拨弦 / `BossNotes` 音符飘出淡出）+ `tap` 0.55s 单次（拨弦+音符爆发，播完自动回 idle）。
## `UiMotion.enabled=false`（golden / 静帧测试）时不播放并复位各层静止姿态；暂停树（golden 抽帧）也不自动播。

signal tapped

const DESIGN_SIZE := Vector2(300.0, 440.0)

const BASE_TEX := preload("res://art/ui/elf_lady_base.png")
const HAIR_TEX := preload("res://art/ui/elf_lady_hair.png")
const HEAD_TEX := preload("res://art/ui/elf_lady_head.png")
const EYES_TEX := preload("res://art/ui/elf_lady_eyes.png")
const LYRE_TEX := preload("res://art/ui/elf_lady_lyre.png")
const HAND_TEX := preload("res://art/ui/elf_lady_hand.png")

## 设计坐标轴点：眨眼（两眼中心）/ 后发摆动轴 / 头（脖子根）/ 琴 / 拨弦手。
const EYE_CENTER := Vector2(120.0, 146.0)
const TAIL_PIVOT := Vector2(110.0, 105.0)
const HEAD_PIVOT := Vector2(120.0, 178.0)
const LYRE_PIVOT := Vector2(166.0, 226.0)
const HAND_PIVOT := Vector2(180.0, 208.0)

var _eyes: Control
var _tail: Control
var _head: Control
var _lyre: Control
var _hand: Control
var _notes: Control
var _anim: AnimationPlayer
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
	_start_idle_or_settle()


func _build_layers() -> void:
	if _tail == null:
		_tail = BossHairLayer.new()
		_tail.name = "BossTail"
		## 后发在本体之后（画在本体下层）：show_behind_parent。
		_tail.show_behind_parent = true
		_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_tail)
	if _lyre == null:
		_lyre = BossLyreLayer.new()
		_lyre.name = "BossLyre"
		_lyre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lyre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_lyre)
	if _head == null:
		_head = BossHeadLayer.new()
		_head.name = "BossHead"
		_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_head)
	if _eyes == null:
		_eyes = BossEyesLayer.new()
		_eyes.name = "BossEyes"
		_eyes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_eyes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_head.add_child(_eyes)
	if _hand == null:
		_hand = BossHandLayer.new()
		_hand.name = "BossHand"
		_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_hand)
	if _notes == null:
		_notes = BossNotesLayer.new()
		_notes.name = "BossNotes"
		_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_notes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_notes.modulate = Color(1, 1, 1, 0)
		add_child(_notes)
	if _anim == null:
		_anim = BossLadyAnim.build()
		add_child(_anim)
		_anim.animation_finished.connect(_on_anim_finished)


func _start_idle_or_settle() -> void:
	if UiMotion.enabled and is_inside_tree() and not get_tree().paused:
		_anim.play(BossLadyAnim.CLIP_IDLE)
	else:
		BossLadyAnim.reset_pose(self)


func _sync_pivots() -> void:
	var k := Vector2(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	pivot_offset = Vector2(size.x * 0.5, size.y)
	if _eyes != null:
		_eyes.pivot_offset = EYE_CENTER * k
	if _tail != null:
		_tail.pivot_offset = TAIL_PIVOT * k
	if _head != null:
		_head.pivot_offset = HEAD_PIVOT * k
	if _lyre != null:
		_lyre.pivot_offset = LYRE_PIVOT * k
	if _hand != null:
		_hand.pivot_offset = HAND_PIVOT * k


func eyes_layer() -> Control:
	return _eyes


func tail_layer() -> Control:
	return _tail


func animation_player() -> AnimationPlayer:
	return _anim


func tap() -> void:
	_tap_t = 0.0
	_tail_t = 0.0
	if UiMotion.enabled and _anim != null:
		_anim.stop()
		_anim.play(BossLadyAnim.CLIP_TAP)
	tapped.emit()


func _on_anim_finished(anim_name: StringName) -> void:
	if anim_name == BossLadyAnim.CLIP_TAP and UiMotion.enabled and _anim != null:
		_anim.play(BossLadyAnim.CLIP_IDLE)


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
		if _anim != null and _anim.is_playing():
			_anim.stop()
		BossLadyAnim.reset_pose(self)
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


## 后发层（节点名沿用 BossTail）：整层贴图，点击时以发根为轴轻摆（transform-only）。
class BossHairLayer:
	extends Control

	func _draw() -> void:
		draw_texture_rect(BossLady.HAIR_TEX, Rect2(Vector2.ZERO, size), false)


## 头部层（头+前发+耳+脸）：AnimationPlayer 轻点头；子节点 BossEyes 跟随。
class BossHeadLayer:
	extends Control

	func _draw() -> void:
		draw_texture_rect(BossLady.HEAD_TEX, Rect2(Vector2.ZERO, size), false)


## 眼睛层（节点名沿用 BossEyes）：眨眼只压 `scale.y`（以眼线为轴）不重画。
class BossEyesLayer:
	extends Control

	func _draw() -> void:
		draw_texture_rect(BossLady.EYES_TEX, Rect2(Vector2.ZERO, size), false)


## 里拉琴层：AnimationPlayer 轻摆浮沉。
class BossLyreLayer:
	extends Control

	func _draw() -> void:
		draw_texture_rect(BossLady.LYRE_TEX, Rect2(Vector2.ZERO, size), false)


## 拨弦手层：AnimationPlayer 短促上下拨弦。
class BossHandLayer:
	extends Control

	func _draw() -> void:
		draw_texture_rect(BossLady.HAND_TEX, Rect2(Vector2.ZERO, size), false)


## 飘出的音符层（程序化绘制、无位图）：AnimationPlayer 管 position.y 上升与 modulate 淡入淡出。
class BossNotesLayer:
	extends Control

	const NOTE_COLOR := Color("F2C96B")

	func _draw() -> void:
		var k := Vector2(size.x / BossLady.DESIGN_SIZE.x, size.y / BossLady.DESIGN_SIZE.y)
		_note(Vector2(206, 176) * k, 1.0 * k.x)
		_note(Vector2(226, 158) * k, 0.82 * k.x)

	func _note(center: Vector2, s: float) -> void:
		draw_colored_polygon(_oval_pts(center, Vector2(4.4 * s, 3.4 * s)), NOTE_COLOR)
		var stem_top := center + Vector2(3.9 * s, -15.0 * s)
		draw_line(
			center + Vector2(3.9 * s, -0.4 * s), stem_top, NOTE_COLOR, maxf(1.7 * s, 1.0), true
		)
		draw_line(
			stem_top, stem_top + Vector2(5.0 * s, 4.6 * s), NOTE_COLOR, maxf(1.7 * s, 1.0), true
		)

	func _oval_pts(center: Vector2, radii: Vector2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 20:
			var a := TAU * float(i) / 20.0
			pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
		return pts
