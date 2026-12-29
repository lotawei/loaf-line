class_name HomeBubbleRotator
extends Node

## 首页老板娘气泡 3 句轮流（队列 `home-bubble-rotate`，设计稿 home-codex-redesign.md §4「气泡：3 句轮流 6s」）：
## 每 `bubble_rotate.period_ms`（data/ui/motion.json，6000ms）切下一句并复用 UiMotionAnimator pop 重弹，
## 句序 0→1→2→0 循环；只改 Label 文本（不重画、不引位图）。
## 关键约定：首帧 _process 之前不切句（暂停截图 / golden 就是第 1 句稳态）；
## `UiMotion.enabled = false` 直接早退（不轮换不重弹，保持当前句）。

const KEYS: Array[String] = ["home.bubble", "home.bubble_2", "home.bubble_3"]

var target: Label
var animator: UiMotionAnimator
var keys: Array[String] = KEYS
var index: int = 0
var _elapsed: float = 0.0
var _period: float = 6.0


## 挂到气泡 Label 上：pop 传同一个 UiMotionAnimator，切句时 restart 重弹。
## `keys` 缺省用首页 3 句；传自定义句表（如摊位 stall.bubble*）即复用同一轮换器，空表回落 KEYS。
static func attach(
	label: Label, pop: UiMotionAnimator, keys: Array[String] = KEYS
) -> HomeBubbleRotator:
	var rot := HomeBubbleRotator.new()
	rot.name = "BubbleRotator"
	rot.target = label
	rot.animator = pop
	rot.keys = keys.duplicate() if not keys.is_empty() else KEYS.duplicate()
	rot._period = UiMotion.bubble_rotate_period_s()
	label.add_child(rot)
	return rot


func period_s() -> float:
	return _period


func current_key() -> String:
	return keys[index % keys.size()]


## 切下一句并重弹（_process 满周期时调；测试可直接调）。
func advance() -> void:
	if not UiMotion.enabled:
		return
	index = (index + 1) % keys.size()
	if target != null and is_instance_valid(target):
		target.text = I18n.t(current_key())
	if animator != null and is_instance_valid(animator):
		animator.restart()


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	if not UiMotion.enabled:
		return
	_elapsed += delta
	if _elapsed < _period:
		return
	_elapsed = 0.0
	advance()
