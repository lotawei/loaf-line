class_name PieceGestures
extends RefCounted

## 棋子卡手势：短按只触发 tap（选中/落子），长按 ~400ms 只触发详情。一个手势只做一件事。
## 长按触发后松手不得再被当成 tap；与货架冻结手势（ShopFreezeGestures）分开，互不干扰。

const LONG_PRESS_MS := 400
const META_WIRED := "piece_gestures"
const META_LONG_FIRED := "long_fired"


static func wire(btn: Button, on_tap: Callable, on_long_press: Callable) -> void:
	if btn.has_meta(META_WIRED):
		return
	btn.set_meta(META_WIRED, true)
	btn.pressed.connect(
		func() -> void:
			if bool(btn.get_meta(META_LONG_FIRED, false)):
				btn.set_meta(META_LONG_FIRED, false)
				return
			on_tap.call()
	)
	btn.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if mb.button_index != MOUSE_BUTTON_LEFT:
					return
				if mb.pressed:
					_begin(btn, on_long_press)
				else:
					_cancel(btn)
			elif event is InputEventScreenTouch:
				var touch := event as InputEventScreenTouch
				if touch.pressed:
					_begin(btn, on_long_press)
				else:
					_cancel(btn)
	)


static func _begin(btn: Button, on_long_press: Callable) -> void:
	_cancel(btn)
	if not is_instance_valid(btn):
		return
	btn.set_meta(META_LONG_FIRED, false)
	var timer := Timer.new()
	timer.name = "PieceLongPress"
	timer.one_shot = true
	timer.wait_time = float(LONG_PRESS_MS) / 1000.0
	timer.timeout.connect(
		func() -> void:
			if not is_instance_valid(btn):
				return
			btn.set_meta(META_LONG_FIRED, true)
			var was_disabled := btn.disabled
			## 吃掉随后的短按：禁用再恢复，打断 Button 的 pressed（同货架冻结手势）
			btn.disabled = true
			btn.disabled = was_disabled
			on_long_press.call()
			_cancel(btn)
	)
	btn.add_child(timer)
	timer.start()


static func _cancel(btn: Button) -> void:
	var timer: Timer = btn.get_node_or_null("PieceLongPress") as Timer
	if timer != null:
		timer.stop()
		## 先改名：queue_free 到帧末才生效，立刻再按不会撞到已排队删除的旧计时器
		timer.name = "PieceLongPressDone"
		timer.queue_free()
