class_name UiMotionAnimator
extends Node

## 通用入场动效驱动（队列 `ui-motion-pass` / `ui-motion-coin`）：只改 transform / opacity，不重画。
## 三种 mode：
##   pop  —— 缩放 `bubble_pop.scale`（0.86→1）+ 透明度淡入，参数读 UiMotion.section("bubble_pop")
##   rise —— 旧页淡出 / 新页上浮 `page_transition.rise_px` + 淡入，参数读 UiMotion.section("page_transition")
##   coin —— 金币图标弹起 `coin_pop.bounce_px` + 旋转 `coin_pop.spin_deg`（position.y + rotation，参数读 coin_pop）
##   rise(index) —— 纸卡交错入场（`card_enter.rise_px/duration_ms/stagger_ms`，attach_card_rise）
## 关键约定：**首帧 _process 才应用起始态**，所以节点初始（稳态 / 暂停截图）就是终态——
## golden 抽帧（SceneTree.paused）下零差异；`UiMotion.enabled=false` 时直接不启动。

var target: Control
var mode: String = "pop"
var _t: float
var _duration: float = 0.25
var _delay: float = 0.0
var _section_key: String = "page_transition"
var _started: bool = false
var _done: bool = false
var _base_position := Vector2.ZERO
var _base_scale := Vector2.ONE
var _base_alpha: float = 1.0
var _base_rotation: float = 0.0


static func attach_pop(node: Control) -> UiMotionAnimator:
	var anim := UiMotionAnimator.new()
	anim.name = "PopAnimator"
	anim.target = node
	anim.mode = "pop"
	var cfg := UiMotion.section("bubble_pop")
	anim._duration = UiMotion.duration_s(cfg, "duration_ms", 250.0)
	node.add_child(anim)
	return anim


static func attach_rise(node: Control) -> UiMotionAnimator:
	var anim := UiMotionAnimator.new()
	anim.name = "RiseAnimator"
	anim.target = node
	anim.mode = "rise"
	var cfg := UiMotion.section("page_transition")
	anim._duration = UiMotion.duration_s(cfg, "page_in_ms", 240.0)
	node.add_child(anim)
	return anim


## 我的页纸卡交错上浮入场（profile-motion）：mode=rise，参数读 `card_enter`，第 index 张延迟 stagger_ms*index。
static func attach_card_rise(node: Control, index: int) -> UiMotionAnimator:
	var anim := UiMotionAnimator.new()
	anim.name = "CardRiseAnimator"
	anim.target = node
	anim.mode = "rise"
	anim._section_key = "card_enter"
	var cfg := UiMotion.section("card_enter")
	anim._duration = UiMotion.duration_s(cfg, "duration_ms", 320.0)
	anim._delay = UiMotion.card_enter_delay_s(index, cfg)
	node.add_child(anim)
	return anim


## 首页金币胶囊图标：弹起 + 旋转（绕自身中心，调用方设 pivot_offset = size / 2）。
static func attach_coin(node: Control) -> UiMotionAnimator:
	var anim := UiMotionAnimator.new()
	anim.name = "CoinAnimator"
	anim.target = node
	anim.mode = "coin"
	var cfg := UiMotion.section("coin_pop")
	anim._duration = UiMotion.duration_s(cfg, "duration_ms", 500.0)
	node.add_child(anim)
	return anim


func _ready() -> void:
	set_process(true)


func is_done() -> bool:
	return _done


## 重新播一遍（点老板娘重弹气泡）：基准态已在首次启动时记录。
func restart() -> void:
	if not UiMotion.enabled:
		return
	_t = 0.0
	_done = false
	set_process(true)


func _capture_base() -> void:
	if _started:
		return
	_started = true
	_base_position = target.position
	_base_scale = target.scale
	_base_alpha = target.modulate.a
	_base_rotation = target.rotation_degrees


func _process(delta: float) -> void:
	if _done:
		return
	if target == null or not is_instance_valid(target):
		_finish()
		return
	if not UiMotion.enabled:
		_finish()
		return
	if _delay > 0.0:
		_delay = maxf(_delay - delta, 0.0)
		return
	_capture_base()
	_t = minf(_t + delta / maxf(_duration, 0.001), 1.0)
	_apply(_t)
	if _t >= 1.0:
		_finish()


func _apply(t: float) -> void:
	if mode == "pop":
		var cfg := UiMotion.section("bubble_pop")
		target.scale = Vector2.ONE * UiMotion.bubble_scale(t, cfg)
		target.modulate.a = UiMotion.bubble_fade(t, cfg)
	elif mode == "coin":
		var cfg := UiMotion.section("coin_pop")
		target.position.y = _base_position.y + UiMotion.coin_lift_px(t, cfg)
		target.rotation_degrees = _base_rotation + UiMotion.coin_spin_deg(t, cfg)
	elif _section_key == "card_enter":
		var cfg := UiMotion.section("card_enter")
		target.position.y = _base_position.y + UiMotion.card_enter_offset(t, cfg)
		target.modulate.a = UiMotion.ease_in_out(t)
	else:
		var cfg := UiMotion.section("page_transition")
		target.position.y = _base_position.y + UiMotion.page_rise_offset(t, cfg)
		target.modulate.a = UiMotion.ease_in_out(t)


func _finish() -> void:
	_done = true
	if target != null and is_instance_valid(target) and _started:
		if mode == "pop":
			target.scale = _base_scale
		else:
			target.position = _base_position
		if mode == "coin":
			target.rotation_degrees = _base_rotation
		target.modulate.a = _base_alpha
	set_process(false)
