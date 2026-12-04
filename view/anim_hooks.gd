class_name AnimHooks
extends RefCounted

## 表现层挂钩契约：模拟层发出事件，表现层按动画表播放。
## 不做单角色规则补丁。

signal tick(slot: int, beat: int)
signal hit(slot: int, amount: int)
signal cancel(slot: int, reason: StringName)


func bind_tick(slot: int, beat: int) -> void:
	tick.emit(slot, beat)


func bind_hit(slot: int, amount: int) -> void:
	hit.emit(slot, amount)


func bind_cancel(slot: int, reason: StringName) -> void:
	cancel.emit(slot, reason)
