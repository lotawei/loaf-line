extends GutTest

## view/story_overlay_view.gd（StoryOverlayView：UI 构建 / 绘制块）直测
## + StoryOverlay 薄委托 / 源码契约。
## 从 view/story_overlay.gd 原样迁出：行为 / 节点名 / 文案 key / 配色 / 字号 / 布局 / 信号接线不变。

const VIEW_SCRIPT := preload("res://view/story_overlay_view.gd")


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


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(720, 1560)
	add_child_autofree(host)
	return host


func _overlay(parent: Control) -> StoryOverlay:
	var overlay := StoryOverlay.new()
	overlay.free_on_finish = false
	parent.add_child(overlay)
	return overlay


func _box_style(ctrl: Control) -> StyleBoxFlat:
	var sb := ctrl.get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		return sb as StyleBoxFlat
	return null


func _rect_offsets(ctrl: Control) -> Array:
	return [
		ctrl.offset_left,
		ctrl.offset_top,
		ctrl.offset_right,
		ctrl.offset_bottom,
	]


func test_build_nodes_names_styles_and_layout_baselines() -> void:
	var host := _host()
	var overlay := _overlay(host)
	assert_true(
		overlay.open({"speaker": "浴场救生员", "lines": ["一", "二"], "art_unit_id": "otter_towel"})
	)
	await get_tree().process_frame
	await get_tree().process_frame

	assert_not_null(overlay.find_child("StoryCanvas", true, false), "逻辑画布")
	var dim := overlay.find_child("StoryDim", true, false) as ColorRect
	assert_not_null(dim, "全屏遮罩")
	assert_eq(dim.color, Color(UiArt.COL_SHADOW, 0.62), "遮罩压暗 0.62")
	assert_eq(dim.mouse_filter, Control.MOUSE_FILTER_IGNORE, "遮罩不吃输入（靠浮层本体）")

	var bar := overlay.find_child("StoryTopBar", true, false) as HBoxContainer
	assert_not_null(bar, "右上跳过条")
	assert_eq(bar.alignment, BoxContainer.ALIGNMENT_END)
	assert_eq(
		_rect_offsets(bar),
		[
			float(UiThemeConfig.spacing("xl")),
			float(UiThemeConfig.spacing("sm")),
			float(-UiThemeConfig.spacing("sm")),
			float(UiThemeConfig.spacing("sm") + 80),
		],
		"顶条贴满宽度 + 高 80（对齐顶栏圆钮槽）"
	)
	var skip_btn := overlay.find_child("StoryOverlaySkip", true, false) as Button
	assert_not_null(skip_btn)
	assert_eq(skip_btn.text, I18n.t("story_overlay.skip"), "跳过按钮文案走 key")
	assert_eq(skip_btn.custom_minimum_size, Vector2(112, 80), "跳过按钮 112×80 压住底层圆钮")
	assert_eq(skip_btn.focus_mode, Control.FOCUS_NONE)
	var skip_style := skip_btn.get_theme_stylebox("normal") as StyleBoxFlat
	var paper_style := UiArt.button_styles("paper")["normal"] as StyleBoxFlat
	assert_not_null(skip_style)
	assert_eq(skip_style.bg_color, paper_style.bg_color, "跳过按钮走亮纸胶囊样式")
	assert_eq(skip_style.border_width_left, 0, "亮纸胶囊无描边")
	assert_eq(skip_btn.get_theme_color("font_color"), UiArt.COL_OUTLINE, "胶囊字色")

	assert_not_null(overlay.find_child("StoryCenter", true, false), "居中容器")
	var card := overlay.find_child("StoryOverlayCard", true, false) as PanelContainer
	assert_not_null(card)
	assert_eq(card.custom_minimum_size, Vector2(600, 0), "纸卡固定最小宽 600")
	var card_style := _box_style(card)
	assert_not_null(card_style, "纸卡是代码生成 StyleBoxFlat")
	assert_eq(card_style.corner_radius_top_left, UiThemeConfig.radius("xl"), "圆角纸卡")
	assert_eq(
		(
			card_style.border_width_left
			+ card_style.border_width_top
			+ card_style.border_width_right
			+ card_style.border_width_bottom
		),
		0,
		"纸卡无描边"
	)
	assert_gte(card_style.shadow_size, 1, "柔和投影")
	assert_eq(str(card_style.get_meta("flat", "")), "panel_modal", "复用亮卡模态样式族")
	assert_true(is_equal_approx(card_style.bg_color.a, 0.98), "纸卡不透明度 0.98")

	var col := overlay.find_child("StoryOverlayColumn", true, false) as VBoxContainer
	assert_not_null(col, "卡片纵列")
	assert_eq(col.get_theme_constant("separation"), UiThemeConfig.spacing("lg"), "纵列间距 lg")

	var art := overlay.find_child("StoryOverlayArt", true, false) as Panel
	assert_not_null(art, "氛围小景窗")
	assert_eq(art.custom_minimum_size, Vector2(0, 244), "立绘窗高 244")
	assert_true(art.clip_contents, "小景裁剪在圆角窗内")
	var art_style := _box_style(art)
	assert_not_null(art_style)
	assert_eq(str(art_style.get_meta("flat", "")), "soft_panel", "小景底色走 soft_panel")
	assert_eq(art_style.corner_radius_top_left, UiThemeConfig.radius("xl"), "小景圆角 xl")

	var sun := overlay.find_child("StoryOverlaySun", true, false) as Panel
	assert_not_null(sun, "太阳")
	assert_eq(_rect_offsets(sun), [-140.0, 30.0, -72.0, 98.0], "太阳 68×68 贴右上")
	var sun_style := _box_style(sun)
	assert_not_null(sun_style)
	assert_eq(sun_style.bg_color, Color(UiArt.COL_YELLOW, 0.88), "太阳暖黄")
	assert_eq(sun_style.corner_radius_top_left, UiThemeConfig.radius("pill"), "太阳正圆")

	var cloud := overlay.find_child("StoryOverlayCloud", true, false) as Panel
	assert_not_null(cloud, "云")
	assert_eq(_rect_offsets(cloud), [44.0, 46.0, 168.0, 76.0])
	assert_eq(_box_style(cloud).bg_color, Color(UiArt.COL_PAPER_HI, 0.92))
	var puff := overlay.find_child("StoryOverlayCloudPuff", true, false) as Panel
	assert_not_null(puff, "云团")
	assert_eq(_rect_offsets(puff), [72.0, 30.0, 134.0, 56.0])

	var hill_back := overlay.find_child("StoryOverlayHillBack", true, false) as Panel
	assert_not_null(hill_back, "后草坡")
	assert_eq(_rect_offsets(hill_back), [0.0, -104.0, 0.0, 0.0], "后草坡高 104 贴底")
	assert_eq(_box_style(hill_back).bg_color, Color(UiArt.COL_LEAF, 0.32))
	var hill_front := overlay.find_child("StoryOverlayHillFront", true, false) as Panel
	assert_not_null(hill_front, "前草坡")
	assert_eq(_rect_offsets(hill_front), [220.0, -66.0, -56.0, 0.0], "前草坡左 220 右留 56")
	assert_eq(_box_style(hill_front).bg_color, Color(UiArt.COL_LEAF, 0.52))

	var shadow := overlay.find_child("StoryOverlayShadow", true, false) as TextureRect
	assert_not_null(shadow, "脚下投影")
	assert_not_null(shadow.texture, "投影贴图走 UiArt.soft_shadow")
	assert_eq(shadow.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	assert_eq(_rect_offsets(shadow), [-72.0, 82.0, 72.0, 112.0])

	var sprite := overlay.find_child("StoryOverlaySprite", true, false) as TextureRect
	assert_not_null(sprite, "立绘")
	assert_eq(sprite.expand_mode, TextureRect.EXPAND_IGNORE_SIZE)
	assert_eq(sprite.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	assert_eq(_rect_offsets(sprite), [-94.0, -102.0, 94.0, 98.0], "立绘 188×200 居中")
	assert_not_null(sprite.texture, "有图单位应载入立绘")

	var header := overlay.find_child("StoryOverlayHeader", true, false) as HBoxContainer
	assert_not_null(header, "说话人行")
	assert_eq(header.get_theme_constant("separation"), UiThemeConfig.spacing("sm"))
	assert_true(header.visible, "有说话人时显示")
	var dot := overlay.find_child("StoryOverlaySpeakerDot", true, false) as Panel
	assert_not_null(dot, "说话人色点")
	assert_eq(dot.custom_minimum_size, Vector2(14, 14))
	var speaker := overlay.find_child("StoryOverlaySpeaker", true, false) as Label
	assert_not_null(speaker, "说话人名")
	assert_eq(speaker.get_theme_font_size("font_size"), UiThemeConfig.font_size("h2"))
	assert_eq(speaker.get_theme_color("font_color"), UiArt.COL_WOOD_DK)

	var line_label := overlay.find_child("StoryOverlayLine", true, false) as Label
	assert_not_null(line_label, "台词正文")
	assert_eq(line_label.custom_minimum_size, Vector2(0, 116), "固定两行高不抖动")
	assert_eq(line_label.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)
	assert_eq(line_label.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_eq(line_label.get_theme_font_size("font_size"), UiThemeConfig.font_size("h1"))
	assert_eq(line_label.get_theme_color("font_color"), UiArt.COL_INK)
	assert_eq(line_label.get_theme_constant("line_spacing"), UiThemeConfig.spacing("sm"))

	var foot := overlay.find_child("StoryOverlayFooter", true, false) as HBoxContainer
	assert_not_null(foot, "底行")
	assert_eq(foot.get_theme_constant("separation"), UiThemeConfig.spacing("md"))
	var dots := overlay.find_child("StoryOverlayDots", true, false) as HBoxContainer
	assert_not_null(dots, "进度点行")
	assert_eq(dots.get_theme_constant("separation"), UiThemeConfig.spacing("xs"))
	var spacer := overlay.find_child("StoryOverlaySpacer", true, false) as Control
	assert_not_null(spacer, "底行弹簧")
	assert_eq(spacer.size_flags_horizontal, Control.SIZE_EXPAND_FILL)

	var cta := overlay.find_child("StoryOverlayCta", true, false) as Button
	assert_not_null(cta, "继续按钮")
	assert_eq(cta.custom_minimum_size, Vector2(156, 54))
	assert_not_null(cta.icon, "主 CTA 带 go 图标")
	assert_eq(cta.focus_mode, Control.FOCUS_NONE)
	var cta_style := cta.get_theme_stylebox("normal") as StyleBoxFlat
	var primary_style := UiArt.button_styles("primary")["normal"] as StyleBoxFlat
	assert_eq(cta_style.bg_color, primary_style.bg_color, "主 CTA 走 primary 样式")

	var hint := overlay.find_child("StoryOverlayHint", true, false) as Label
	assert_not_null(hint, "底部提示")
	assert_eq(hint.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(hint.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"))
	assert_eq(hint.get_theme_color("font_color"), Color(UiArt.COL_WOOD_DK, 0.82))

	## 720×1560 实摆：跳过钮贴右不出屏、纸卡 600 宽居中不出屏、立绘窗在卡内。
	var skip_rect := skip_btn.get_global_rect()
	assert_true(skip_rect.position.x >= 0.0 and skip_rect.end.x <= 720.0 + 1.0, "跳过钮不出右缘")
	assert_true(skip_rect.position.y >= 0.0 and skip_rect.end.y <= 1560.0, "跳过钮不出上下缘")
	var card_rect := card.get_global_rect()
	assert_true(card_rect.position.x >= -1.0 and card_rect.end.x <= 720.0 + 1.0, "纸卡不出屏宽")
	assert_true(card_rect.position.y >= -1.0 and card_rect.end.y <= 1560.0 + 1.0, "纸卡不出屏高")
	assert_true(card_rect.size.x >= 600.0 - 1.0, "纸卡不窄于 600")
	assert_true(card_rect.position.x - 0.0 <= 61.0, "纸卡水平居中（左留 60）")
	var art_rect := art.get_global_rect()
	assert_true(art_rect.position.x >= card_rect.position.x - 1.0, "立绘窗在纸卡内")
	assert_true(art_rect.end.x <= card_rect.end.x + 1.0)


func test_ensure_built_is_idempotent() -> void:
	var host := _host()
	var overlay := _overlay(host)
	await get_tree().process_frame
	var children_before := overlay.get_child_count()
	var canvases_before := overlay.find_children("StoryCanvas", "", true, false).size()
	assert_eq(canvases_before, 1, "_ready 建好唯一画布")
	assert_eq(overlay.get_child_count(), children_before)
	overlay._ensure_built()
	overlay._ensure_built()
	await get_tree().process_frame
	assert_eq(overlay.find_children("StoryCanvas", "", true, false).size(), 1, "重复 ensure 不重复建")
	assert_eq(overlay.get_child_count(), children_before, "浮层子节点数不变")
	assert_eq(overlay.find_children("StoryOverlayCard", "", true, false).size(), 1)
	assert_eq(overlay.find_children("StoryTopBar", "", true, false).size(), 1)
	assert_true(overlay._built)


func test_apply_art_with_art_no_art_and_unknown_unit() -> void:
	var host := _host()
	var overlay := _overlay(host)
	var accent := Color("C85A6A")
	assert_true(
		overlay.open(
			{"speaker": "浴场救生员", "lines": ["一"], "art_unit_id": "otter_towel", "accent": accent}
		)
	)
	var art_style := _box_style(overlay._art_window)
	assert_eq(
		art_style.bg_color, UiArt.COL_PAPER_HI.lerp(accent, 0.24), "天光底色 = 纸白 向 accent 混 0.24"
	)
	var dot_style := _box_style(overlay._speaker_dot)
	assert_eq(dot_style.bg_color, accent, "说话人色点 = accent")
	var tex := overlay._art_sprite.texture
	assert_not_null(tex, "有图单位载入立绘")
	assert_true(overlay._art_sprite.visible, "有图可见")
	assert_eq(overlay._art_sprite.texture_filter, UnitArtFlat.filter_for(tex), "立绘过滤按贴图类型同步")

	## 无图单位：贴图清空、立绘隐藏，但小景其余元素仍在（新浮层 → accent 缺省值）。
	var host2 := _host()
	var overlay2 := _overlay(host2)
	assert_true(overlay2.open({"speaker": "旁白", "lines": ["一"], "art_unit_id": ""}))
	assert_null(overlay2._art_sprite.texture, "无 art_unit_id 不载立绘")
	assert_false(overlay2._art_sprite.visible, "无立绘隐藏")
	assert_eq(
		_box_style(overlay2._art_window).bg_color,
		UiArt.COL_PAPER_HI.lerp(UiArt.COL_ACCENT_LT, 0.24),
		"未传 accent 回落 COL_ACCENT_LT"
	)
	assert_eq(_box_style(overlay2._speaker_dot).bg_color, UiArt.COL_ACCENT_LT)

	## 未知 unit：不崩、不显示假立绘。
	assert_true(overlay2.open({"speaker": "旁白", "lines": ["一"], "art_unit_id": "no_such_unit"}))
	assert_null(overlay2._art_sprite.texture, "未知单位不载立绘")
	assert_false(overlay2._art_sprite.visible)
	assert_not_null(overlay2.find_child("StoryOverlaySun", true, false), "小景元素不受影响")


func test_render_speaker_lines_dots_and_cta() -> void:
	var host := _host()
	var overlay := _overlay(host)
	assert_true(
		(
			overlay
			. open(
				{
					"speaker": "老板娘",
					"lines": ["第一句", "第二句", "第三句"],
					"cta": "出发吧",
					"accent": Color("3A7A8C"),
				}
			)
		)
	)
	var accent := Color("3A7A8C")
	assert_eq(overlay._speaker_label.text, "老板娘")
	assert_true(overlay._speaker_row.visible)
	assert_eq(overlay._line_label.text, "第一句")
	assert_eq(overlay._btn_cta.text, I18n.t("story_overlay.cta_next"), "非末句按钮走 cta_next")
	assert_eq(overlay._hint_label.text, I18n.t("story_overlay.hint_next"), "非末句提示走 hint_next")
	assert_eq(overlay._dots_box.get_child_count(), 3, "三句三枚进度点")
	var dots := overlay._dots_box.get_children()
	for i in 3:
		assert_eq(dots[i].name, "StoryDot%d" % i, "进度点命名序号稳定")
		assert_eq(dots[i].mouse_filter, Control.MOUSE_FILTER_IGNORE, "进度点不吃输入")
		assert_eq(dots[i].custom_minimum_size.y, 12.0, "进度点高 12")
		assert_eq(
			_box_style(dots[i]).bg_color,
			accent if i == 0 else UiArt.COL_PAPER_DEEP,
			"第 1 枚高亮 accent，其余纸深色"
		)
		assert_eq(dots[i].custom_minimum_size.x, 28.0 if i == 0 else 12.0, "当前点拉宽 28")
		assert_eq(_box_style(dots[i]).corner_radius_top_left, UiThemeConfig.radius("pill"))

	overlay.advance()
	assert_eq(overlay._line_label.text, "第二句")
	assert_eq(overlay._btn_cta.text, I18n.t("story_overlay.cta_next"))
	dots = overlay._dots_box.get_children()
	assert_eq(_box_style(dots[1]).bg_color, accent, "第 2 句高亮第 2 枚")
	assert_eq(dots[1].custom_minimum_size.x, 28.0)
	assert_eq(dots[0].custom_minimum_size.x, 12.0, "第 1 枚回落 12")
	assert_eq(_box_style(dots[0]).bg_color, UiArt.COL_PAPER_DEEP)

	overlay.advance()
	assert_eq(overlay._line_label.text, "第三句")
	assert_eq(overlay._btn_cta.text, "出发吧", "末句按钮走自定义 cta")
	assert_eq(overlay._hint_label.text, I18n.t("story_overlay.hint_last"), "末句提示走 hint_last")
	assert_eq(overlay._dots_box.get_child_count(), 3)

	## 重开新段：说话人为空则整行收起，单句即末句。
	assert_true(overlay.open({"speaker": "", "lines": ["唯一句"]}))
	assert_false(overlay._speaker_row.visible, "无说话人收起整行")
	assert_eq(overlay._line_label.text, "唯一句")
	assert_eq(overlay._btn_cta.text, I18n.t("story_overlay.cta_last"), "未传 cta 末句回落 cta_last")
	assert_eq(overlay._dots_box.get_child_count(), 1, "重开后进度点重建为 1 枚")


func test_dots_rebuild_frees_old_nodes() -> void:
	var host := _host()
	var overlay := _overlay(host)
	assert_true(overlay.open({"speaker": "旁白", "lines": ["一", "二"]}))
	var first_ids: Array = []
	for c in overlay._dots_box.get_children():
		first_ids.append(c.get_instance_id())
	overlay._render_dots()
	await get_tree().process_frame
	var second_ids: Array = []
	for c in overlay._dots_box.get_children():
		second_ids.append(c.get_instance_id())
	assert_eq(second_ids.size(), 2, "重渲仍是 2 枚")
	for i in 2:
		assert_ne(second_ids[i], first_ids[i], "旧圆点被摘除重建，不留复用节点")
	assert_eq(overlay._dots_box.get_child_count(), 2)


func test_host_thin_delegates_and_source_contract() -> void:
	var host := _host()
	var overlay := _overlay(host)
	assert_true(overlay.open({"speaker": "老板娘", "lines": ["一", "二"], "art_unit_id": "otter_towel"}))
	for kept in [
		"_ensure_built",
		"_build_skip_bar",
		"_build_card",
		"_build_art_window",
		"_apply_art",
		"_render",
		"_render_dots",
	]:
		assert_true(overlay.has_method(kept), "StoryOverlay.%s 保留薄委托" % kept)

	## 薄委托同源：直接调 helper 与宿主委托结果一致。
	var live_sprite: TextureRect = overlay._art_sprite
	var fresh_art := StoryOverlayView.build_art_window(overlay)
	assert_not_null(fresh_art)
	assert_eq(fresh_art.name, "StoryOverlayArt")
	assert_not_null(fresh_art.get_node_or_null("StoryOverlaySprite"), "helper 直调同样建立体节点")
	fresh_art.free()
	overlay._art_sprite = live_sprite
	overlay._apply_art()
	var via_delegate := _box_style(overlay._art_window).bg_color
	StoryOverlayView.apply_art(overlay)
	assert_eq(_box_style(overlay._art_window).bg_color, via_delegate, "_apply_art 委托与 helper 同源")
	overlay._render()
	var texts_a: Array = []
	for c in overlay._dots_box.get_children():
		texts_a.append([c.name, c.custom_minimum_size])
	StoryOverlayView.render(overlay)
	var texts_b: Array = []
	for c in overlay._dots_box.get_children():
		texts_b.append([c.name, c.custom_minimum_size])
	assert_eq(texts_a, texts_b, "_render 委托与 helper 同源")

	for method_name in [
		"ensure_built",
		"build_skip_bar",
		"build_card",
		"build_art_window",
		"apply_art",
		"render",
		"render_dots",
	]:
		assert_true(_has_method(VIEW_SCRIPT, method_name), "StoryOverlayView.%s 迁出实现" % method_name)

	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/story_overlay.gd")
	)
	assert_ne(src, "", "读到 view/story_overlay.gd 源码")
	var line_count: int = src.split("\n").size()
	assert_true(line_count <= 240, "story_overlay.gd 应 ≤240 行（现 %d）" % line_count)
	for gone in [
		"StoryCanvas",
		"StoryDim",
		"StoryTopBar",
		"StoryOverlaySkip",
		"StoryOverlayCard",
		"StoryOverlayArt",
		"StoryOverlaySun",
		"StoryOverlayCloud",
		"StoryOverlayHillBack",
		"StoryOverlaySprite",
		"StoryOverlayDots",
		"StoryOverlayCta",
		"StoryOverlayHint",
		"StoryDot%d",
		"paper_style",
		"soft_panel_style",
		"soft_shadow",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 story_overlay.gd：%s" % gone)
	for delegate in [
		"StoryOverlayView.ensure_built(self)",
		"StoryOverlayView.build_skip_bar(self)",
		"StoryOverlayView.build_card(self)",
		"StoryOverlayView.build_art_window(self)",
		"StoryOverlayView.apply_art(self)",
		"StoryOverlayView.render(self)",
		"StoryOverlayView.render_dots(self)",
	]:
		assert_true(src.contains(delegate), "story_overlay.gd 应委托：%s" % delegate)
	for public_kept in [
		"func open(",
		"func open_lines(",
		"func is_open(",
		"func line_count(",
		"func current_index(",
		"func current_line(",
		"func speaker_name(",
		"func advance(",
		"func skip(",
		"func _finish(",
		"func _apply_safe_insets(",
		"func _gui_input(",
		"func _input(",
	]:
		assert_true(src.contains(public_kept), "story_overlay.gd 保留入口：%s" % public_kept)

	var view_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/story_overlay_view.gd")
	)
	assert_ne(view_src, "", "读到 view/story_overlay_view.gd 源码")
	assert_false(view_src.contains("StoryOverlay."), "story_overlay_view.gd 不反向引用 StoryOverlay")
	assert_true(view_src.contains("class_name StoryOverlayView"), "helper 自带 class_name")
	assert_true(view_src.contains("extends RefCounted"), "helper 全 static（RefCounted，不入树）")
