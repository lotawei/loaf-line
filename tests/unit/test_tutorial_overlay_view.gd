extends GutTest

## view/tutorial_overlay_view.gd（TutorialOverlayView：UI 构建 / 绘制 / 显隐块）直测
## + TutorialOverlay 薄委托 / 常量别名 / 源码契约。
## 从 view/tutorial_overlay.gd 原样迁出：行为/节点名/样式/绘制不变，不新增 public 入口。

const VIEW_SCRIPT := preload("res://view/tutorial_overlay_view.gd")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _has_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func _new_overlay() -> TutorialOverlay:
	var overlay := TutorialOverlay.new()
	overlay._load_data()
	add_child_autofree(overlay)
	return overlay


func test_build_ui_nodes_styles_and_skip_button_baseline() -> void:
	var overlay := _new_overlay()
	await get_tree().process_frame
	var catcher: Control = overlay._catcher
	assert_not_null(catcher, "TutorialCatcher 已建")
	assert_eq(catcher.name, "TutorialCatcher", "遮罩节点名")
	assert_eq(catcher.mouse_filter, Control.MOUSE_FILTER_STOP, "第 4 步点击捕获层吃点击")
	assert_false(catcher.visible, "初始隐藏")
	assert_true(catcher.size.x > 0.0 and catcher.size.y > 0.0, "遮罩满铺画布")

	var bubble: PanelContainer = overlay._bubble
	assert_not_null(bubble, "TutorialBubble 已建")
	assert_eq(bubble.name, "TutorialBubble", "气泡节点名")
	assert_eq(bubble.mouse_filter, Control.MOUSE_FILTER_IGNORE, "气泡不吃点击")
	assert_false(bubble.visible, "初始隐藏")
	var sb := bubble.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "气泡纸卡 StyleBoxFlat")
	assert_true(sb.bg_color.a >= 0.98, "纸卡不透明度")
	assert_eq(sb.border_width_left, 0, "无描边")
	assert_eq(sb.border_width_top, 0, "无描边")
	assert_eq(
		sb.corner_radius_top_left,
		UiArt.paper_style(18, 0.98).corner_radius_top_left,
		"圆角取 UiArt.paper_style(18, 0.98)"
	)
	var col := bubble.get_child(0) as VBoxContainer
	assert_not_null(col, "气泡列 VBoxContainer")
	assert_eq(col.mouse_filter, Control.MOUSE_FILTER_IGNORE, "列不吃点击")
	assert_eq(col.get_theme_constant("separation"), UiThemeConfig.spacing("xs"), "列间距")

	assert_eq(overlay._kicker_label.name, "TutorialKicker", "kicker 节点名")
	assert_eq(overlay._kicker_label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "kicker 不吃点击")
	assert_eq(
		overlay._kicker_label.get_theme_font_size("font_size"),
		UiThemeConfig.font_size("caption"),
		"kicker 字号 caption"
	)
	assert_eq(overlay._kicker_label.get_theme_color("font_color"), UiArt.COL_ACCENT_DK, "kicker 色")
	assert_eq(overlay._text_label.name, "TutorialText", "正文节点名")
	assert_eq(
		overlay._text_label.get_theme_font_size("font_size"),
		UiThemeConfig.font_size("h2"),
		"正文字号 h2"
	)
	assert_eq(overlay._text_label.get_theme_color("font_color"), UiArt.COL_INK, "正文色")
	assert_eq(overlay._hint_label.name, "TutorialHint", "提示节点名")
	assert_eq(
		overlay._hint_label.get_theme_font_size("font_size"),
		UiThemeConfig.font_size("caption"),
		"提示字号 caption"
	)
	assert_eq(overlay._hint_label.get_theme_color("font_color"), UiArt.COL_WOOD_DK, "提示色")

	var skip_btn: Button = overlay._skip_btn
	assert_not_null(skip_btn, "BtnTutorialSkip 已建")
	assert_eq(skip_btn.name, "BtnTutorialSkip", "跳过按钮节点名")
	assert_eq(skip_btn.text, I18n.t("tutorial.skip"), "跳过按钮文案走 i18n")
	assert_eq(skip_btn.tooltip_text, I18n.t("tutorial.skip_tooltip"), "跳过 tooltip")
	assert_eq(skip_btn.position, TutorialOverlayView.SKIP_RECT.position, "跳过按钮位置")
	assert_eq(skip_btn.size.x, TutorialOverlayView.SKIP_RECT.size.x, "跳过按钮宽度")
	assert_true(
		skip_btn.size.y >= TutorialOverlayView.SKIP_RECT.size.y, "跳过按钮不矮于 SKIP_RECT（最小尺寸撑高）"
	)
	assert_eq(skip_btn.focus_mode, Control.FOCUS_NONE, "不吃焦点")
	assert_false(skip_btn.visible, "初始隐藏")

	assert_not_null(overlay._ring_box, "光圈 StyleBoxFlat")
	assert_not_null(overlay._glow_box, "外发光 StyleBoxFlat")
	assert_false(overlay._ring_box.draw_center, "光圈只画边")
	assert_eq(overlay._ring_box.corner_radius_top_left, TutorialOverlayView.RING_RADIUS, "光圈圆角")


func test_set_visible_state_and_refresh_bubble_copy_and_position() -> void:
	var overlay := _new_overlay()
	overlay._step_id = "explain"
	overlay._set_visible_state(true)
	assert_true(overlay._bubble.visible, "显示气泡")
	assert_true(overlay._skip_btn.visible, "显示跳过")
	assert_true(overlay._catcher.visible, "explain 步显示点击捕获层")
	overlay._step_id = "buy"
	overlay._set_visible_state(true)
	assert_true(overlay._bubble.visible, "buy 步显示气泡")
	assert_false(overlay._catcher.visible, "非 explain 步隐藏点击捕获层")
	overlay._set_visible_state(false)
	assert_false(overlay._bubble.visible, "收起隐藏气泡")
	assert_false(overlay._skip_btn.visible, "收起隐藏跳过")
	assert_false(overlay._catcher.visible, "收起隐藏捕获层")

	overlay._kicker = "第 1 步 / 共 4 步"
	overlay._text = "买一只"
	overlay._hint = "提示一句"
	overlay._has_target = false
	overlay._bubble_y = -1.0
	overlay._placement = "above"
	overlay._refresh_bubble()
	assert_eq(overlay._kicker_label.text, "第 1 步 / 共 4 步", "kicker 文案写入")
	assert_true(overlay._kicker_label.visible, "非空 kicker 显示")
	assert_eq(overlay._text_label.text, "买一只", "正文写入")
	assert_eq(overlay._hint_label.text, "提示一句", "提示写入")
	assert_true(overlay._hint_label.visible, "非空提示显示")
	assert_true(overlay._bubble_rect.size.x >= 420.0, "气泡宽 ≥ bubble_min_width")
	assert_eq(overlay._bubble.position, overlay._bubble_rect.position, "气泡位置同步")
	assert_eq(overlay._bubble.size, overlay._bubble_rect.size, "气泡尺寸同步")
	assert_almost_eq(
		overlay._bubble_rect.position.x,
		(720.0 - overlay._bubble_rect.size.x) * 0.5,
		0.01,
		"无目标时水平居中"
	)

	overlay._kicker = ""
	overlay._hint = ""
	overlay._refresh_bubble()
	assert_false(overlay._kicker_label.visible, "空 kicker 隐藏")
	assert_false(overlay._hint_label.visible, "空提示隐藏")

	overlay._has_target = true
	overlay._target_rect = Rect2(300.0, 700.0, 120.0, 80.0)
	overlay._placement = "above"
	overlay._bubble_y = -1.0
	overlay._refresh_bubble()
	assert_almost_eq(
		overlay._bubble_rect.end.y + TutorialOverlayView.BUBBLE_GAP,
		700.0,
		0.01,
		"above：气泡底贴目标上方留 BUBBLE_GAP"
	)
	overlay._placement = "below"
	overlay._refresh_bubble()
	assert_almost_eq(
		overlay._bubble_rect.position.y,
		780.0 + TutorialOverlayView.BUBBLE_GAP,
		0.01,
		"below：气泡顶贴目标下方留 BUBBLE_GAP"
	)
	overlay._bubble_y = 200.0
	overlay._refresh_bubble()
	assert_almost_eq(overlay._bubble_rect.position.y, 200.0, 0.01, "显式 bubble_y 优先")


func test_hole_rect_and_place_bubble_rect_geometry() -> void:
	var overlay := TutorialOverlay.new()
	overlay._has_target = true
	overlay._target_rect = Rect2(100.0, 200.0, 80.0, 60.0)
	assert_eq(overlay._hole_rect(), Rect2(90.0, 190.0, 100.0, 80.0), "挖洞 = 目标外扩 HOLE_PAD(10)")
	overlay._target_rect = Rect2(0.0, 0.0, 10.0, 10.0)
	assert_eq(overlay._hole_rect(), Rect2(2.0, 2.0, 18.0, 18.0), "左上越界夹到 2")
	overlay._target_rect = Rect2(700.0, 1540.0, 30.0, 30.0)
	assert_eq(overlay._hole_rect(), Rect2(690.0, 1530.0, 28.0, 28.0), "右下越界夹到画布 - 2")

	overlay._has_target = false
	overlay._bubble_y = -1.0
	assert_eq(overlay._place_bubble_rect(400.0, 200.0), Rect2(160.0, 680.0, 400.0, 200.0), "无目标居中")
	overlay._bubble_y = 200.0
	assert_eq(
		overlay._place_bubble_rect(400.0, 200.0), Rect2(160.0, 200.0, 400.0, 200.0), "bubble_y 优先"
	)
	overlay._has_target = true
	overlay._target_rect = Rect2(100.0, 200.0, 80.0, 60.0)
	overlay._bubble_y = -1.0
	overlay._placement = "above"
	assert_eq(
		overlay._place_bubble_rect(400.0, 200.0),
		Rect2(16.0, 104.0, 400.0, 200.0),
		"above：x 夹到 16 / y 夹到 104"
	)
	overlay._placement = "below"
	assert_eq(
		overlay._place_bubble_rect(400.0, 200.0),
		Rect2(16.0, 278.0, 400.0, 200.0),
		"below：贴目标下沿 + GAP"
	)
	overlay._target_rect = Rect2(650.0, 900.0, 60.0, 40.0)
	overlay._placement = "below"
	assert_eq(
		overlay._place_bubble_rect(400.0, 200.0),
		Rect2(304.0, 958.0, 400.0, 200.0),
		"右侧越界夹到 CANVAS_W - 16 - w"
	)
	overlay.free()


func test_paint_dispatch_and_pulse_border_state() -> void:
	var overlay := _new_overlay()
	overlay._active = true
	overlay._has_target = true
	overlay._target_rect = Rect2(300.0, 700.0, 120.0, 80.0)
	overlay._bubble_rect = Rect2(160.0, 600.0, 400.0, 90.0)
	overlay._time = PI * 0.5 / 5.0
	overlay._glow_box.set_border_width_all(0)
	overlay._ring_box.set_border_width_all(0)
	overlay.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(overlay._glow_box.get_border_width(SIDE_LEFT), 18, "pulse=1 → 外发光宽 12+6")
	assert_eq(overlay._ring_box.get_border_width(SIDE_LEFT), 6, "pulse=1 → 光圈宽 4+2")
	assert_almost_eq(overlay._glow_box.border_color.a, 0.30, 0.001, "外发光 alpha 0.16+0.14")
	assert_almost_eq(overlay._ring_box.border_color.a, 1.0, 0.001, "光圈 alpha 0.72+0.28")

	overlay._time = PI * 1.5 / 5.0
	overlay._glow_box.set_border_width_all(0)
	overlay._ring_box.set_border_width_all(0)
	overlay.queue_redraw()
	await get_tree().process_frame
	assert_eq(overlay._glow_box.get_border_width(SIDE_LEFT), 12, "pulse=0 → 外发光宽 12")
	assert_eq(overlay._ring_box.get_border_width(SIDE_LEFT), 4, "pulse=0 → 光圈宽 4")

	overlay._active = false
	overlay._glow_box.set_border_width_all(0)
	overlay._ring_box.set_border_width_all(0)
	overlay.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(overlay._glow_box.get_border_width(SIDE_LEFT), 0, "未激活不绘制（无脉冲）")
	assert_eq(overlay._ring_box.get_border_width(SIDE_LEFT), 0, "未激活不绘制（无脉冲）")

	## 有目标/无目标两条绘制路径都走通、不改状态（tail 只读）
	overlay._active = true
	overlay._has_target = false
	overlay._bubble_rect = Rect2()
	overlay.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(overlay._ring_box.get_border_width(SIDE_LEFT), 0, "无目标不画脉冲光圈")
	assert_eq(overlay._bubble_rect, Rect2(), "无气泡矩形不改状态")


func test_thin_delegates_constant_aliases_and_source_contract() -> void:
	var overlay := TutorialOverlay.new()
	for name_kept in [
		"_build_ui",
		"_make_ring_box",
		"_set_visible_state",
		"_refresh_bubble",
		"_place_bubble_rect",
		"_draw",
		"_hole_rect",
		"_draw_pulse",
		"_draw_tail",
	]:
		assert_true(overlay.has_method(name_kept), "TutorialOverlay.%s 保留薄委托" % name_kept)
	var a: StyleBoxFlat = overlay._make_ring_box(12)
	var b: StyleBoxFlat = TutorialOverlayView.make_ring_box(12)
	assert_eq(
		a.get_corner_radius(CORNER_TOP_LEFT),
		b.get_corner_radius(CORNER_TOP_LEFT),
		"_make_ring_box 薄委托同源"
	)
	assert_eq(a.bg_color, b.bg_color, "ring box 底色一致")
	assert_eq(a.draw_center, b.draw_center, "ring box 只画边")
	overlay.free()
	for method_name in [
		"build_ui",
		"make_ring_box",
		"set_visible_state",
		"refresh_bubble",
		"place_bubble_rect",
		"paint",
		"hole_rect",
		"draw_pulse",
		"draw_tail",
	]:
		assert_true(
			_has_method(VIEW_SCRIPT, method_name), "TutorialOverlayView.%s 迁出实现" % method_name
		)
	assert_eq(TutorialOverlay.DATA_PATH, TutorialCopyData.DATA_PATH, "DATA_PATH 别名同源")
	assert_eq(TutorialOverlay.CANVAS_W, TutorialOverlayView.CANVAS_W, "CANVAS_W 别名同源")
	assert_eq(TutorialOverlay.CANVAS_H, TutorialOverlayView.CANVAS_H, "CANVAS_H 别名同源")
	assert_eq(TutorialOverlay.HOLE_PAD, TutorialOverlayView.HOLE_PAD, "HOLE_PAD 别名同源")
	assert_eq(TutorialOverlay.BUBBLE_GAP, TutorialOverlayView.BUBBLE_GAP, "BUBBLE_GAP 别名同源")
	assert_eq(TutorialOverlay.RING_RADIUS, TutorialOverlayView.RING_RADIUS, "RING_RADIUS 别名同源")
	assert_eq(TutorialOverlay.SKIP_RECT, TutorialOverlayView.SKIP_RECT, "SKIP_RECT 别名同源")

	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_overlay.gd")
	)
	assert_ne(src, "", "读到 view/tutorial_overlay.gd 源码")
	var line_count: int = src.split("\n").size()
	assert_true(line_count <= 500, "tutorial_overlay.gd 应 ≤500 行（现 %d）" % line_count)
	for gone in [
		"TutorialCatcher",
		"TutorialBubble",
		"BtnTutorialSkip",
		"draw_colored_polygon",
		"draw_style_box",
		"reset_size()",
		"HOLE_PAD, 2.0",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 tutorial_overlay.gd：%s" % gone)
	for delegate in [
		"TutorialOverlayView.build_ui(self)",
		"TutorialOverlayView.set_visible_state(self, on)",
		"TutorialOverlayView.refresh_bubble(self)",
		"TutorialOverlayView.place_bubble_rect(self, w, h)",
		"TutorialOverlayView.paint(self)",
		"TutorialOverlayView.hole_rect(self)",
		"TutorialOverlayView.draw_pulse(self, hole)",
		"TutorialOverlayView.draw_tail(self)",
		"_build_ui()",
	]:
		assert_true(src.contains(delegate), "tutorial_overlay.gd 应委托：%s" % delegate)
	var view_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/tutorial_overlay_view.gd")
	)
	assert_false(
		view_src.contains("TutorialOverlay."), "tutorial_overlay_view.gd 不反向引用 TutorialOverlay"
	)
