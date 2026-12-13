class_name VfxHitFeedback
extends Node2D

## 受击反馈链：白闪 → 卡片抖动 → （压扁回弹由特效自己负责）→ 伤害数字入场。
## 全部数字来自配方 impact 块（hitflash_ms / hitflash_alpha / jitter_px / jitter_ms / float_delay_ms），
## 这里不写死任何一个时长或幅度。
##
## 两条硬规矩：
##   1) 只碰表现层属性：受击卡的 position、叠在立绘上的白色加色层、伤害数字的 scale/modulate。
##   2) 收尾一律写回**原值**，不是「接近 0」——上次屏震残留就是因为只把数字清了、没把画布写回去。
##      中途被回收（特效播完 / 被 MAX_LIVE 顶掉 / 场景销毁）也必须复原，所以复原放在 _exit_tree。
##
## 为什么白闪用加色层而不是 modulate：CanvasItem.modulate 是乘法，只能压暗；
## 分量 >1 在本项目渲染器下会被夹回 1（实测），所以想让受击卡变亮只能叠一层白色加色层。
## 加色层复制立绘贴图本身，只有角色像素被点亮——轮廓还在，背景不会变白。

const FLOAT_POP_MS := 160
const FLOAT_POP_SCALE := 1.38
## 数字入场起点就有一半不透明：impact 那一帧就必须能读到伤害数字，不能等淡入
const FLOAT_FADE_FROM := 0.5
## 抖动摆几个来回：2 个来回收在 140ms 内看着像「被打了一下」，再多就是抽搐
const JITTER_CYCLES := 2.0
## 横向抖动大、纵向一半：卡片被横着推一下最像受击
const JITTER_Y_RATIO := 0.35

var hitflash_ms := 0
var hitflash_alpha := 0.0
var jitter_px := 0.0
var jitter_ms := 0
var float_delay_ms := 0

var _age_ms := 0.0
var _target: Control = null
var _sprite: Control = null
var _float_label: Label = null
var _flash: TextureRect = null
var _base_pos := Vector2.ZERO
var _float_base_scale := Vector2.ONE
var _float_base_modulate := Color(1, 1, 1, 1)
var _float_base_pivot := Vector2.ZERO
var _float_started := false
var _float_done := false


## 配方声明了白闪或抖动，这一条通道就归它——旧路径据此让位，别双闪双抖。
static func wants(impact: Dictionary) -> bool:
	return float(impact.get("hitflash_ms", 0)) > 0.0 or float(impact.get("jitter_px", 0.0)) > 0.0


## 白闪曲线：impact 那一帧就是峰值（受击是「此刻」的事，不能等爬坡），然后衰减到 0。
static func flash_alpha(progress: float, peak: float) -> float:
	if peak <= 0.0 or progress < 0.0 or progress >= 1.0:
		return 0.0
	return peak * pow(1.0 - progress, 1.2)


## 抖动曲线：impact 那一帧直接推到最大幅度，衰减着来回摆，收尾精确归零。
static func jitter_offset(progress: float, px: float) -> Vector2:
	if px <= 0.0 or progress < 0.0 or progress >= 1.0:
		return Vector2.ZERO
	var decay := pow(1.0 - progress, 2.0)
	var swing := px * decay * cos(progress * TAU * JITTER_CYCLES)
	var wobble := px * JITTER_Y_RATIO * decay * sin(progress * TAU * JITTER_CYCLES * 1.5)
	return Vector2(swing, wobble)


func start(impact: Dictionary, target: Control) -> void:
	hitflash_ms = int(impact.get("hitflash_ms", 0))
	hitflash_alpha = float(impact.get("hitflash_alpha", 0.0))
	jitter_px = float(impact.get("jitter_px", 0.0))
	jitter_ms = int(impact.get("jitter_ms", 0))
	float_delay_ms = int(impact.get("float_delay_ms", 0))
	_target = target if target != null and is_instance_valid(target) else null
	_age_ms = 0.0
	if _target != null:
		_base_pos = _target.position
		_sprite = _target.get_node_or_null("VBoxContainer/Sprite") as Control
		_float_label = _target.find_child("Float", true, false) as Label
	## impact 那一帧先把峰值状态摆上：白闪立刻亮、抖动立刻偏，不能等下一帧
	advance(0.0)


func advance(delta_ms: float) -> void:
	_age_ms += maxf(delta_ms, 0.0)
	_tick_flash()
	_tick_jitter()
	_tick_float()


## 当前白闪强度（0~1）：给测试和调试用的读数，实际画面看加色层的 alpha。
func flash_strength() -> float:
	if hitflash_ms <= 0 or _age_ms >= float(hitflash_ms):
		return 0.0
	return flash_alpha(_age_ms / float(hitflash_ms), hitflash_alpha)


## 真正可见的白闪层数：同一张卡永远只允许 1 层，多一层就是双闪。
func active_flash_layers() -> int:
	if _flash == null or not is_instance_valid(_flash):
		return 0
	if not _flash.visible or _flash.modulate.a <= 0.001:
		return 0
	return 1


func is_done() -> bool:
	var span := maxi(maxi(hitflash_ms, jitter_ms), float_delay_ms + FLOAT_POP_MS)
	return _age_ms >= float(span)


## 复原所有动过的属性。特效提前收场时也会被 _exit_tree 调到这里。
func release() -> void:
	if _target != null and is_instance_valid(_target):
		_target.position = _base_pos
	_restore_float()
	if _flash != null and is_instance_valid(_flash):
		_flash.visible = false
		_flash.queue_free()
	_flash = null


func _exit_tree() -> void:
	release()


func _tick_flash() -> void:
	var strength := flash_strength()
	if strength <= 0.0:
		if _flash != null and is_instance_valid(_flash):
			_flash.visible = false
			_flash.modulate = Color(1, 1, 1, 0)
		return
	_ensure_flash()
	if _flash == null or not is_instance_valid(_flash):
		return
	## 立绘每帧都在换帧：贴图跟着立绘走，白闪才不会偏出一格
	_flash.texture = _sprite.texture
	_flash.flip_h = _sprite.flip_h
	_flash.flip_v = _sprite.flip_v
	_flash.visible = true
	_flash.modulate = Color(1, 1, 1, strength)


## 白闪层挂在立绘**里面**、伤害数字**下面**：
## 挂里面 → 自动跟随压扁/抖动与换帧，不用每帧去同步矩形；
## 压数字下面 → 白闪再亮，伤害数字也读得出来（盖在上面就只剩一团白）。
func _ensure_flash() -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	if _flash != null and is_instance_valid(_flash):
		return
	_flash = TextureRect.new()
	_flash.name = "HitFlash"
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_flash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flash.material = mat
	_sprite.add_child(_flash)
	var flo := _sprite.get_node_or_null("Float")
	if flo != null:
		_sprite.move_child(_flash, flo.get_index())


## 卡片在容器里：容器重排会把 position 摆回去，所以位移每帧重写一遍（写完立刻生效这帧就偏）。
## 收尾不靠「衰减到差不多」，而是把 _base_pos 原样写回——容器摆回的位置正是这个值。
func _tick_jitter() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if jitter_px <= 0.0 or jitter_ms <= 0:
		return
	var progress := _age_ms / float(jitter_ms)
	## 进度到 1 时 jitter_offset 返回精确 ZERO，_base_pos + ZERO 就是原值
	_target.position = _base_pos + jitter_offset(progress, jitter_px)


func _tick_float() -> void:
	if _float_label == null or not is_instance_valid(_float_label) or _float_done:
		return
	var age := _age_ms - float(float_delay_ms)
	if age < 0.0:
		return
	if not _float_started:
		_float_base_scale = _float_label.scale
		_float_base_modulate = _float_label.modulate
		_float_base_pivot = _float_label.pivot_offset
		_float_label.pivot_offset = _float_label.size * 0.5
		_float_started = true
	var progress := clampf(age / float(FLOAT_POP_MS), 0.0, 1.0)
	if progress >= 1.0:
		_float_done = true
		_restore_float()
		return
	var eased := 1.0 - pow(1.0 - progress, 2.0)
	_float_label.scale = _float_base_scale * lerpf(FLOAT_POP_SCALE, 1.0, eased)
	_float_label.modulate = Color(
		_float_base_modulate.r,
		_float_base_modulate.g,
		_float_base_modulate.b,
		lerpf(FLOAT_FADE_FROM, _float_base_modulate.a, eased)
	)


func _restore_float() -> void:
	if not _float_started or _float_label == null or not is_instance_valid(_float_label):
		return
	_float_label.scale = _float_base_scale
	_float_label.modulate = _float_base_modulate
	_float_label.pivot_offset = _float_base_pivot
	_float_started = false
