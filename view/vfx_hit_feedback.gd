class_name VfxHitFeedback
extends Node2D

## 受击反馈链：白闪 → 卡片抖动（位移 + 歪斜）→ （压扁回弹由特效自己负责）→ 伤害数字入场。
## 全部数字来自配方 impact 块（hitflash_ms / hitflash_alpha / jitter_px / jitter_deg / jitter_ms /
## float_delay_ms），这里不写死任何一个时长或幅度。
##
## 两条硬规矩：
##   1) 只碰表现层属性：受击卡的 position/rotation、叠在立绘上的白色加色层、伤害数字的 scale/modulate。
##   2) 收尾一律写回**原值**，不是「接近 0」——上次屏震残留就是因为只把数字清了、没把画布写回去。
##      中途被回收（特效播完 / 被 MAX_LIVE 顶掉 / 场景销毁）也必须复原，所以复原放在 _exit_tree。
##
## 为什么歪斜用卡片自己的 rotation：Control.rotation 只改绘制变换，不进容器布局计算（position/size 不动），
## 所以卡片在格子里歪一下不会把邻居挤走。反过来，立绘的 rotation 被 BattleFx.apply_sprite_fx 每帧写死，
## 挂在立绘上会被覆盖。
## 旋转轴心不归这里管：压扁回弹在 impact 那一刻把 pivot_offset 设成卡片中心（size*0.5）并在收尾清回，
## 两条通道抢同一个属性会互相打回原形，所以这边只写 rotation、从不碰 pivot。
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
## 歪斜比位移晚半个身位：先被推、再被撞歪，回弹时才一起收——同一相位会读成「整体平移」
const JITTER_TILT_LAG := 0.55
## 卡片基准（布局位 / 角度）记在卡片自己的 metadata 上，并按「同时有几条链在驱动」引用计数：
## 同一张卡一拍里常被两只敌方单位打中，两条链几乎同时起跑。如果第二条把第一条的中间态
## 当成自己的基准（position 偏移 5px、rotation 2.4°），各自再「写回原值」，卡片就永久歪着。
## 数字缩放同理：基准若是 1.38，就会一路 1.38^k 越乘越大 —— 玩家侧挨打最多，数字就最夸张。
const BASE_META := "hitchain_base"

var hitflash_ms := 0
var hitflash_alpha := 0.0
var jitter_px := 0.0
var jitter_deg := 0.0
var jitter_ms := 0
var float_delay_ms := 0

var _age_ms := 0.0
var _target: Control = null
var _sprite: Control = null
var _float_label: Label = null
var _flash: TextureRect = null
var _base_pos := Vector2.ZERO
var _base_rot := 0.0
var _float_started := false
var _float_done := false
## 本链是否正在驱动卡片的基准（见 _begin_drive / _end_drive）
var _driving := false


## 配方声明了白闪或抖动，这一条通道就归它——旧路径据此让位，别双闪双抖。
static func wants(impact: Dictionary) -> bool:
	return (
		float(impact.get("hitflash_ms", 0)) > 0.0
		or float(impact.get("jitter_px", 0.0)) > 0.0
		or float(impact.get("jitter_deg", 0.0)) > 0.0
	)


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


## 歪斜曲线：与位移同一个平方衰减包络、同一组来回次数，只是相位晚半拍（JITTER_TILT_LAG）。
## 收尾同样返回精确 0.0，而不是「接近零的小角度」——残留 1° 的卡片看着就是排版坏了。
static func jitter_angle(progress: float, deg: float) -> float:
	if deg <= 0.0 or progress < 0.0 or progress >= 1.0:
		return 0.0
	var decay := pow(1.0 - progress, 2.0)
	var tilt := deg_to_rad(deg) * decay * cos(progress * TAU * JITTER_CYCLES + JITTER_TILT_LAG)
	## 抵消 -0.0：float 比较上等价，但读数/日志里出现 -0 会让人以为没归零
	return 0.0 if tilt == 0.0 else tilt


func start(impact: Dictionary, target: Control) -> void:
	hitflash_ms = int(impact.get("hitflash_ms", 0))
	hitflash_alpha = float(impact.get("hitflash_alpha", 0.0))
	jitter_px = float(impact.get("jitter_px", 0.0))
	jitter_deg = float(impact.get("jitter_deg", 0.0))
	jitter_ms = int(impact.get("jitter_ms", 0))
	float_delay_ms = int(impact.get("float_delay_ms", 0))
	_target = target if target != null and is_instance_valid(target) else null
	_age_ms = 0.0
	if _target != null:
		_sprite = _target.get_node_or_null("VBoxContainer/Sprite") as Control
		_float_label = _target.find_child("Float", true, false) as Label
		_begin_drive()
	## impact 那一帧先把峰值状态摆上：白闪立刻亮、抖动立刻偏，不能等下一帧
	advance(0.0)


## 领一份卡片基准：第一辆车记下布局位/角度，后面的车只加引用数，绝不复读中间态。
func _begin_drive() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_driving = true
	var share: Dictionary = {}
	if _target.has_meta(BASE_META):
		share = _target.get_meta(BASE_META)
	share["n"] = int(share.get("n", 0)) + 1
	if not share.has("pos"):
		share["pos"] = _target.position
		share["rot"] = _target.rotation
	_target.set_meta(BASE_META, share)
	_base_pos = share["pos"]
	_base_rot = float(share["rot"])


## 交还基准：只有最后一条链收尾时才把布局位/角度写回去。
## 提前收回 / 被打断的链只是把自己的引用数还掉，不许覆盖别人还在演的动画。
func _end_drive() -> void:
	if not _driving:
		return
	_driving = false
	if _target == null or not is_instance_valid(_target):
		return
	if not _target.has_meta(BASE_META):
		_target.position = _base_pos
		_target.rotation = _base_rot
		return
	var share: Dictionary = _target.get_meta(BASE_META)
	var left := int(share.get("n", 1)) - 1
	if left > 0:
		share["n"] = left
		_target.set_meta(BASE_META, share)
		return
	_target.remove_meta(BASE_META)
	_target.position = _base_pos
	_target.rotation = _base_rot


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
	_end_drive()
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
	## 立绘每帧都在换帧：贴图跟着立绘走，白闪才不会偏出一格；过滤方式跟立绘一致（矢量→线性，像素→NEAREST）
	_flash.texture = _sprite.texture
	_flash.texture_filter = _sprite.texture_filter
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
## 歪斜同理：每帧写回 position + rotation，两条曲线同一个包络，进度满时都返回精确 0。
func _tick_jitter() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if jitter_ms <= 0:
		return
	if jitter_px <= 0.0 and jitter_deg <= 0.0:
		return
	var progress := _age_ms / float(jitter_ms)
	## 进度到 1 时 jitter_offset / jitter_angle 都返回精确零，写回的就是原值
	_target.position = _base_pos + jitter_offset(progress, jitter_px)
	_target.rotation = _base_rot + jitter_angle(progress, jitter_deg)


func _tick_float() -> void:
	if _float_label == null or not is_instance_valid(_float_label) or _float_done:
		return
	var age := _age_ms - float(float_delay_ms)
	if age < 0.0:
		return
	if not _float_started:
		_float_label.pivot_offset = _float_label.size * 0.5
		_float_started = true
	var progress := clampf(age / float(FLOAT_POP_MS), 0.0, 1.0)
	if progress >= 1.0:
		_float_done = true
		_restore_float()
		return
	var eased := 1.0 - pow(1.0 - progress, 2.0)
	## 只写绝对值：基准永远是 1.0（不是「上一次留下的 1.38」）。
	## 两条链叠在同一张卡上时，这样最坏也只是互相盖一下，不会按倍数累加。
	_float_label.scale = Vector2.ONE * lerpf(FLOAT_POP_SCALE, 1.0, eased)
	_float_label.modulate = Color(1, 1, 1, lerpf(FLOAT_FADE_FROM, 1.0, eased))


func _restore_float() -> void:
	if not _float_started or _float_label == null or not is_instance_valid(_float_label):
		return
	_float_label.scale = Vector2.ONE
	_float_label.modulate = Color(1, 1, 1, 1)
	_float_label.pivot_offset = Vector2.ZERO
	_float_started = false
