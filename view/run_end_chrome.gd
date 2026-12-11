class_name RunEndChrome
extends RefCounted

## 整趟结束表现：保留「再来一局」，增加「回标题」；给本趟收获留空位。
## 不改模拟层 settle_actions；中途结算不出现回标题与收获空位。


static func build(settle_panel: VBoxContainer, on_back_title: Callable) -> void:
	if settle_panel.get_node_or_null("RunHarvestSlot") != null:
		return
	## 插在主按钮行之前：标题/备注 → 收获空位 → 再来一局 → 回标题
	var insert_at := maxi(settle_panel.get_child_count() - 1, 0)

	var harvest := PanelContainer.new()
	harvest.name = "RunHarvestSlot"
	harvest.visible = false
	harvest.custom_minimum_size = Vector2(0, 88)
	harvest.add_theme_stylebox_override("panel", UiArt.wood_frame_style(12, 0.96))
	## 空位：不要写「后置」，不要编奖励文案。
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size = Vector2(0, 64)
	harvest.add_child(spacer)
	settle_panel.add_child(harvest)
	settle_panel.move_child(harvest, insert_at)

	var back := Button.new()
	back.name = "BtnBackToTitle"
	back.text = "回标题"
	back.visible = false
	back.custom_minimum_size = Vector2(260, 48)
	back.add_theme_font_size_override("font_size", 15)
	UiArt.style_button(back, "paper")
	back.pressed.connect(on_back_title)
	var wrap := CenterContainer.new()
	wrap.name = "BackToTitleRow"
	wrap.visible = false
	## 隐藏时也保留高度，避免整趟结束再显示时被压成 0。
	wrap.custom_minimum_size = Vector2(0, 52)
	wrap.add_child(back)
	settle_panel.add_child(wrap)


static func apply(settle_panel: VBoxContainer, phase: int) -> void:
	var run_end := phase == RunLoop.Phase.RUN_CLEAR or phase == RunLoop.Phase.RUN_OVER
	var harvest := settle_panel.get_node_or_null("RunHarvestSlot") as Control
	var back_row := settle_panel.get_node_or_null("BackToTitleRow") as Control
	var back := settle_panel.get_node_or_null("BtnBackToTitle") as Button
	if harvest != null:
		harvest.visible = run_end
	if back_row != null:
		back_row.visible = run_end
	if back != null:
		back.visible = run_end
