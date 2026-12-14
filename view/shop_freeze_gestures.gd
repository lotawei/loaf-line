class_name ShopFreezeGestures
extends RefCounted

## 货架冻结手势：右键 / 长按 /「冻」按钮切换冻结，0 金。不改商店事件门闩。
## 触屏无右键，故提供长按与显式按钮，避免与左键购买冲突。

const LONG_PRESS_MS := 400


static func wire_offer_button(
	btn: Button, run: RunLoop, index: int, on_changed: Callable, frozen: bool
) -> void:
	wire_offer(btn, run, index, on_changed)
	annotate_frozen(btn, frozen)


static func wire_offer(btn: Button, run: RunLoop, index: int, on_changed: Callable) -> void:
	_ensure_freeze_chip(btn, run, index, on_changed)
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
		btn.tooltip_text = "已冻结（冻按钮 / 长按 / 右键取消）· 刷新后仍在"
		if chip != null:
			chip.text = "冻·"
			chip.tooltip_text = "取消冻结"
	else:
		btn.modulate = Color.WHITE
		btn.tooltip_text = "冻按钮 / 长按 / 右键：冻结货架"
		if chip != null:
			chip.text = "冻"
			chip.tooltip_text = "冻结货架（0 金）"


static func _ensure_freeze_chip(
	btn: Button, run: RunLoop, index: int, on_changed: Callable
) -> void:
	if btn.get_node_or_null("FreezeChip") != null:
		return
	var chip := Button.new()
	chip.name = "FreezeChip"
	chip.text = "冻"
	chip.tooltip_text = "冻结货架（0 金）"
	chip.focus_mode = Control.FOCUS_NONE
	chip.custom_minimum_size = Vector2(56, 32)
	UiArt.set_button_icon(chip, "freeze")
	chip.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	chip.add_theme_stylebox_override("normal", UiArt.mini_chip_style(UiArt.COL_CREAM))
	chip.add_theme_stylebox_override("hover", UiArt.mini_chip_style(UiArt.COL_PAPER_HI))
	chip.add_theme_stylebox_override("pressed", UiArt.pixel_style("btn_paper_pressed", 4, 4, 4, 0))
	chip.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in [
		"font_color",
		"font_hover_color",
		"font_pressed_color",
		"font_focus_color",
		"icon_normal_color",
		"icon_hover_color",
		"icon_pressed_color",
		"icon_focus_color",
	]:
		chip.add_theme_color_override(key, UiArt.COL_OUTLINE)
	chip.add_theme_constant_override("h_separation", UiThemeConfig.spacing("xs"))
	chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	chip.anchor_left = 1.0
	chip.anchor_right = 1.0
	chip.anchor_top = 0.0
	chip.anchor_bottom = 0.0
	chip.offset_left = -62.0
	chip.offset_right = -6.0
	chip.offset_top = 4.0
	chip.offset_bottom = 36.0
	chip.pressed.connect(
		func() -> void:
			if run.toggle_freeze_shop_slot(index):
				on_changed.call()
	)
	btn.add_child(chip)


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
