extends GutTest

## 商店事件条：文案单行可横滑；接受/跳过矮按钮，按下不撑抖整行高度。

const RUN_DEMO := preload("res://view/run_demo.tscn")


func _demo_with_pending_event() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	var run: RunLoop = demo._run
	## 尽量落到有 pending 事件的商店相位；没有则 force 一条。
	if str(run.shop_event().get("state", "")) != "pending":
		run.debug("force_shop_event", {"id": "box_delivery"})
	demo._refresh_phase()
	return demo


func test_event_label_is_single_line_inside_horizontal_scroll() -> void:
	var demo := _demo_with_pending_event()
	await get_tree().process_frame
	var scroll: ScrollContainer = demo._shop_sheet.event_scroll
	var label: Label = demo._event_label
	assert_not_null(scroll, "事件文案应包在 ScrollContainer 里")
	assert_eq(label.get_parent(), scroll, "EventLabel 是横滑容器的子节点")
	assert_eq(label.autowrap_mode, TextServer.AUTOWRAP_OFF, "事件文案不折行")
	assert_eq(scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED, "禁止纵向滚动")
	assert_eq(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_AUTO, "文案过长可横滑")
	assert_lte(scroll.size.y, float(UiThemeConfig.font_size("caption") + 14), "滚动区最多约一行高")
	label.text = "事件 · 很长很长的说明文字用来验证水平滑动不会折成两行撑高事件条：" + "测".repeat(40)
	demo._shop_sheet.refresh_event_label_scroll()
	await get_tree().process_frame
	assert_gt(label.custom_minimum_size.x, scroll.size.x, "长文案字宽应超过可视区以便滑动")
	assert_lte(label.size.y, float(UiThemeConfig.font_size("caption") + 12), "长文案仍保持单行高度")


func test_event_action_buttons_are_short_and_stable_on_press() -> void:
	var demo := _demo_with_pending_event()
	await get_tree().process_frame
	var accept: Button = demo._btn_accept_event
	var skip: Button = demo._btn_skip_event
	assert_lte(accept.custom_minimum_size.y, 30.0, "接受按钮应压矮")
	assert_lte(skip.custom_minimum_size.y, 30.0, "跳过按钮应压矮")
	assert_eq(accept.custom_minimum_size.y, skip.custom_minimum_size.y, "两按钮同高")
	var band_before: float = demo._event_card.size.y
	var normal_sb: StyleBoxFlat = accept.get_theme_stylebox("normal") as StyleBoxFlat
	var pressed_sb: StyleBoxFlat = accept.get_theme_stylebox("pressed") as StyleBoxFlat
	assert_not_null(normal_sb)
	assert_not_null(pressed_sb)
	assert_eq(
		normal_sb.content_margin_top + normal_sb.content_margin_bottom,
		pressed_sb.content_margin_top + pressed_sb.content_margin_bottom,
		"按下总边距不变"
	)
	assert_eq(normal_sb.content_margin_top, pressed_sb.content_margin_top, "按下不上下挪边距，避免布局抖")
	accept.button_pressed = true
	await get_tree().process_frame
	assert_almost_eq(demo._event_card.size.y, band_before, 0.5, "按下后事件条高度不变")
