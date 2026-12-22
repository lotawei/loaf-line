class_name ShopFreezeGestures
extends RefCounted

## 货架冻结手势：长按 / 右键切换冻结，0 金。不改商店事件门闩。
## 货架卡顶只保留「?」一个入口（左上）：不再叠「冻」小按钮，避免卡顶挤成一排；
## 触屏冻结统一走长按（提示行写着「点一张买入 · 长按冻结」）。

const LONG_PRESS_MS := 400


static func wire_offer_button(
	btn: Button, run: RunLoop, index: int, on_changed: Callable, frozen: bool
) -> void:
	wire_offer(btn, run, index, on_changed)
	annotate_frozen(btn, frozen)


static func wire_offer(btn: Button, run: RunLoop, index: int, on_changed: Callable) -> void:
	btn.gui_input.connect(
		func(event: InputEvent) -> void:
			if event is InputEventMouseButton:
				_on_mouse_button(btn, run, index, on_changed, event as InputEventMouseButton)
			elif event is InputEventScreenTouch:
				_on_screen_touch(btn, run, index, on_changed, event as InputEventScreenTouch)
	)


static func annotate_frozen(btn: Button, frozen: bool) -> void:
	var chip: Button = btn.get_node_or_null("FreezeChip") as Button
	if frozen:
		btn.modulate = Color(0.75, 0.88, 1.0, 1.0)
		btn.tooltip_text = I18n.t("shop.freeze_tooltip_on")
		if chip != null:
			chip.text = I18n.t("shop.freeze_chip_on")
			chip.tooltip_text = I18n.t("shop.freeze_cancel_tooltip")
	else:
		btn.modulate = Color.WHITE
		btn.tooltip_text = I18n.t("shop.freeze_tooltip_off")
		if chip != null:
			chip.text = I18n.t("shop.freeze_chip_off")
			chip.tooltip_text = I18n.t("shop.freeze_chip_tooltip_off")


static func _on_mouse_button(
	btn: Button, run: RunLoop, index: int, on_changed: Callable, mb: InputEventMouseButton
) -> void:
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if not mb.pressed:
			return
		if run.toggle_freeze_shop_slot(index):
			on_changed.call()
		btn.accept_event()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_begin_long_press(btn, run, index, on_changed)
	else:
		_cancel_long_press(btn)


static func _on_screen_touch(
	btn: Button, run: RunLoop, index: int, on_changed: Callable, touch: InputEventScreenTouch
) -> void:
	if touch.pressed:
		_begin_long_press(btn, run, index, on_changed)
	else:
		_cancel_long_press(btn)


static func _begin_long_press(btn: Button, run: RunLoop, index: int, on_changed: Callable) -> void:
	_cancel_long_press(btn)
	var timer := Timer.new()
	timer.name = "FreezeLongPress"
	timer.one_shot = true
	timer.wait_time = float(LONG_PRESS_MS) / 1000.0
	timer.timeout.connect(
		func() -> void:
			if run.toggle_freeze_shop_slot(index):
				on_changed.call()
			## 吃掉随后的短按购买：禁用再立刻恢复，打断 Button 的 pressed
			btn.set_meta("freeze_long_fired", true)
			btn.disabled = true
			btn.disabled = false
			btn.set_meta("freeze_long_fired", false)
			_cancel_long_press(btn)
	)
	btn.add_child(timer)
	timer.start()


static func _cancel_long_press(btn: Button) -> void:
	var timer: Timer = btn.get_node_or_null("FreezeLongPress") as Timer
	if timer != null:
		timer.stop()
		## 先改名：queue_free 到帧末才生效，立刻再按不会撞到已排队删除的旧计时器
		timer.name = "FreezeLongPressDone"
		timer.queue_free()
