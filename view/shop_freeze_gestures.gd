class_name ShopFreezeGestures
extends RefCounted

## 货架冻结手势：右键 / 长按切换冻结，0 金。不改商店事件门闩。


static func wire_offer(btn: Button, run: RunLoop, index: int, on_changed: Callable) -> void:
	btn.gui_input.connect(
		func(event: InputEvent) -> void:
			if not (event is InputEventMouseButton):
				return
			var mb := event as InputEventMouseButton
			if not mb.pressed:
				return
			## 右键切换冻结；避免与左键购买冲突
			if mb.button_index != MOUSE_BUTTON_RIGHT:
				return
			if run.toggle_freeze_shop_slot(index):
				on_changed.call()
	)


static func annotate_frozen(btn: Button, frozen: bool) -> void:
	if frozen:
		btn.modulate = Color(0.75, 0.88, 1.0, 1.0)
		btn.tooltip_text = "已冻结（右键取消）· 刷新后仍在"
	else:
		btn.modulate = Color.WHITE
		if btn.tooltip_text == "已冻结（右键取消）· 刷新后仍在":
			btn.tooltip_text = "右键冻结货架"
