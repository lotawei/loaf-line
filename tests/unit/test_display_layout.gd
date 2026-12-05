extends GutTest

## 正式对战场视口：720×1560 高竖屏；canvas_items + keep，16:9 留边。


func test_design_resolution_is_720x1560_portrait() -> void:
	assert_eq(DisplayLayout.DESIGN_WIDTH, 720, "设计宽 720")
	assert_eq(DisplayLayout.DESIGN_HEIGHT, 1560, "设计高 1560（约 19.5:9）")
	assert_eq(
		int(ProjectSettings.get_setting("display/window/size/viewport_width")),
		DisplayLayout.DESIGN_WIDTH,
		"工程视口宽须与设计宽一致"
	)
	assert_eq(
		int(ProjectSettings.get_setting("display/window/size/viewport_height")),
		DisplayLayout.DESIGN_HEIGHT,
		"工程视口高须为 1560，不得继续用 1280（16:9）"
	)


func test_stretch_keeps_aspect_for_letterbox_on_16_9() -> void:
	assert_eq(
		str(ProjectSettings.get_setting("display/window/stretch/mode")),
		DisplayLayout.STRETCH_MODE,
		"拉伸模式 canvas_items"
	)
	assert_eq(
		str(ProjectSettings.get_setting("display/window/stretch/aspect")),
		DisplayLayout.STRETCH_ASPECT,
		"aspect=keep：更高屏保布局，16:9 留边"
	)


func test_editor_window_override_matches_half_design() -> void:
	assert_eq(
		int(ProjectSettings.get_setting("display/window/size/window_width_override")),
		DisplayLayout.DESIGN_WIDTH / 2,
		"编辑器预览宽为设计宽一半"
	)
	assert_eq(
		int(ProjectSettings.get_setting("display/window/size/window_height_override")),
		DisplayLayout.DESIGN_HEIGHT / 2,
		"编辑器预览高为设计高一半（780）"
	)


func test_safe_insets_cover_notch_and_home_indicator() -> void:
	assert_true(DisplayLayout.SAFE_TOP >= 64, "顶栏安全区覆盖刘海")
	assert_true(DisplayLayout.SAFE_BOTTOM >= 48, "底栏安全区覆盖 Home Indicator")
	assert_eq(DisplayLayout.SAFE_SIDE, 24, "左右边距")
	assert_true(
		DisplayLayout.SAFE_TOP + DisplayLayout.SAFE_BOTTOM < DisplayLayout.DESIGN_HEIGHT / 4,
		"安全区不得吃掉大半竖屏"
	)
