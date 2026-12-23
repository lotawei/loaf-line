class_name StoryOverlayView
extends RefCounted

## 叙事浮层的 UI 构建 / 绘制块：原样从 view/story_overlay.gd 迁出（行为零变化）。
## 全 static，`host` 为 StoryOverlay 实例：动态读写 `_canvas` / `_dim` / `_card` /
## `_art_window` / `_art_sprite` / `_speaker_row` / `_speaker_dot` / `_speaker_label` /
## `_line_label` / `_dots_box` / `_hint_label` / `_btn_cta` / `_btn_skip` / `_built` /
## `_lines` / `_index` / `_speaker` / `_cta` / `_art_unit_id` / `_accent` 并调 host
## 既有方法/信号（不写具体类型、不反向引用 StoryOverlay 以避免 class_name 循环引用，
## 同 view/tutorial_overlay_view.gd / view/skill_info_panel_view.gd）。
## 宿主保留同名薄委托，调用路径不变。


static func ensure_built(host) -> void:
	if host._built:
		return
	host._built = true
	host._canvas = LogicalCanvas.new()
	host._canvas.name = "StoryCanvas"
	host.add_child(host._canvas)

	host._dim = ColorRect.new()
	host._dim.name = "StoryDim"
	host._dim.color = Color(UiArt.COL_SHADOW, 0.62)
	host._dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._canvas.add_child(host._dim)
	host._canvas.register_host_bleed(host._dim)

	build_skip_bar(host)
	build_card(host)


static func build_skip_bar(host) -> void:
	var bar := HBoxContainer.new()
	bar.name = "StoryTopBar"
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_top = 0.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 0.0
	bar.offset_left = float(UiThemeConfig.spacing("xl"))
	bar.offset_top = float(UiThemeConfig.spacing("sm"))
	bar.offset_right = float(-UiThemeConfig.spacing("sm"))
	bar.offset_bottom = float(UiThemeConfig.spacing("sm") + 80)
	host._canvas.add_child(bar)

	host._btn_skip = Button.new()
	host._btn_skip.name = "StoryOverlaySkip"
	host._btn_skip.text = I18n.t("story_overlay.skip")
	host._btn_skip.focus_mode = Control.FOCUS_NONE
	## 尺寸对齐 run_demo 顶栏右上圆形菜单槽（80×80）：整块压住底层圆钮，避免「跳过」与暗化残影粘连。
	host._btn_skip.custom_minimum_size = Vector2(112, 80)
	## 亮纸胶囊：压在暗遮罩上与底层顶栏圆钮明确区分（文字按钮会和底层圆钮糊在一起）。
	UiArt.style_button(host._btn_skip, "paper")
	host._btn_skip.pressed.connect(host.skip)
	bar.add_child(host._btn_skip)


static func build_card(host) -> void:
	var center := CenterContainer.new()
	center.name = "StoryCenter"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._canvas.add_child(center)

	host._card = PanelContainer.new()
	host._card.name = "StoryOverlayCard"
	host._card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._card.custom_minimum_size = Vector2(600, 0)
	host._card.add_theme_stylebox_override(
		"panel", UiArt.paper_style(UiThemeConfig.spacing("xl"), 0.98)
	)
	center.add_child(host._card)

	var col := VBoxContainer.new()
	col.name = "StoryOverlayColumn"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", UiThemeConfig.spacing("lg"))
	host._card.add_child(col)

	host._art_window = build_art_window(host)
	col.add_child(host._art_window)

	host._speaker_row = HBoxContainer.new()
	host._speaker_row.name = "StoryOverlayHeader"
	host._speaker_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._speaker_row.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	col.add_child(host._speaker_row)

	host._speaker_dot = Panel.new()
	host._speaker_dot.name = "StoryOverlaySpeakerDot"
	host._speaker_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._speaker_dot.custom_minimum_size = Vector2(14, 14)
	host._speaker_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host._speaker_row.add_child(host._speaker_dot)

	host._speaker_label = Label.new()
	host._speaker_label.name = "StoryOverlaySpeaker"
	host._speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	host._speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._speaker_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h2"))
	host._speaker_label.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
	host._speaker_row.add_child(host._speaker_label)

	host._line_label = Label.new()
	host._line_label.name = "StoryOverlayLine"
	host._line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	host._line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host._line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## 固定两行高度：翻页时卡片不因句长抖动，中文行间留白；单句时上下均分空白。
	host._line_label.custom_minimum_size = Vector2(0, 116)
	host._line_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._line_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("h1"))
	host._line_label.add_theme_color_override("font_color", UiArt.COL_INK)
	host._line_label.add_theme_constant_override("line_spacing", UiThemeConfig.spacing("sm"))
	col.add_child(host._line_label)

	var foot := HBoxContainer.new()
	foot.name = "StoryOverlayFooter"
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", UiThemeConfig.spacing("md"))
	col.add_child(foot)

	host._dots_box = HBoxContainer.new()
	host._dots_box.name = "StoryOverlayDots"
	host._dots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._dots_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host._dots_box.add_theme_constant_override("separation", UiThemeConfig.spacing("xs"))
	foot.add_child(host._dots_box)

	var spacer := Control.new()
	spacer.name = "StoryOverlaySpacer"
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)

	host._btn_cta = Button.new()
	host._btn_cta.name = "StoryOverlayCta"
	host._btn_cta.text = I18n.t("story_overlay.cta_next")
	host._btn_cta.focus_mode = Control.FOCUS_NONE
	host._btn_cta.custom_minimum_size = Vector2(156, 54)
	UiArt.set_button_icon(host._btn_cta, "go")
	UiArt.style_button(host._btn_cta, "primary")
	host._btn_cta.pressed.connect(host.advance)
	foot.add_child(host._btn_cta)

	host._hint_label = Label.new()
	host._hint_label.name = "StoryOverlayHint"
	host._hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host._hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._hint_label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	host._hint_label.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.82))
	col.add_child(host._hint_label)


static func build_art_window(host) -> Panel:
	## 静态氛围小景：天光色块 + 太阳 + 云 + 两团草坡 + 领队起始棋子立绘（全部复用现有色板与立绘）。
	var win := Panel.new()
	win.name = "StoryOverlayArt"
	win.custom_minimum_size = Vector2(0, 244)
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.clip_contents = true
	win.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(UiArt.COL_PAPER_HI, UiThemeConfig.radius("xl"), 0)
	)

	var sun := Panel.new()
	sun.name = "StoryOverlaySun"
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	sun.offset_left = -140.0
	sun.offset_top = 30.0
	sun.offset_right = -72.0
	sun.offset_bottom = 98.0
	sun.add_theme_stylebox_override(
		"panel",
		UiArt.soft_panel_style(Color(UiArt.COL_YELLOW, 0.88), UiThemeConfig.radius("pill"), 0)
	)
	win.add_child(sun)

	var cloud := Panel.new()
	cloud.name = "StoryOverlayCloud"
	cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cloud.offset_left = 44.0
	cloud.offset_top = 46.0
	cloud.offset_right = 168.0
	cloud.offset_bottom = 76.0
	cloud.add_theme_stylebox_override(
		"panel",
		UiArt.soft_panel_style(Color(UiArt.COL_PAPER_HI, 0.92), UiThemeConfig.radius("pill"), 0)
	)
	win.add_child(cloud)

	var cloud_puff := Panel.new()
	cloud_puff.name = "StoryOverlayCloudPuff"
	cloud_puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud_puff.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cloud_puff.offset_left = 72.0
	cloud_puff.offset_top = 30.0
	cloud_puff.offset_right = 134.0
	cloud_puff.offset_bottom = 56.0
	cloud_puff.add_theme_stylebox_override(
		"panel",
		UiArt.soft_panel_style(Color(UiArt.COL_PAPER_HI, 0.92), UiThemeConfig.radius("pill"), 0)
	)
	win.add_child(cloud_puff)

	var hill_back := Panel.new()
	hill_back.name = "StoryOverlayHillBack"
	hill_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hill_back.anchor_left = 0.0
	hill_back.anchor_top = 1.0
	hill_back.anchor_right = 1.0
	hill_back.anchor_bottom = 1.0
	hill_back.offset_left = 0.0
	hill_back.offset_top = -104.0
	hill_back.offset_right = 0.0
	hill_back.offset_bottom = 0.0
	hill_back.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_LEAF, 0.32), UiThemeConfig.radius("xl"), 0)
	)
	win.add_child(hill_back)

	var hill_front := Panel.new()
	hill_front.name = "StoryOverlayHillFront"
	hill_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hill_front.anchor_left = 0.0
	hill_front.anchor_top = 1.0
	hill_front.anchor_right = 1.0
	hill_front.anchor_bottom = 1.0
	hill_front.offset_left = 220.0
	hill_front.offset_top = -66.0
	hill_front.offset_right = -56.0
	hill_front.offset_bottom = 0.0
	hill_front.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(Color(UiArt.COL_LEAF, 0.52), UiThemeConfig.radius("xl"), 0)
	)
	win.add_child(hill_front)

	var shadow := TextureRect.new()
	shadow.name = "StoryOverlayShadow"
	shadow.texture = UiArt.soft_shadow()
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.set_anchors_preset(Control.PRESET_CENTER)
	shadow.offset_left = -72.0
	shadow.offset_top = 82.0
	shadow.offset_right = 72.0
	shadow.offset_bottom = 112.0
	win.add_child(shadow)

	host._art_sprite = TextureRect.new()
	host._art_sprite.name = "StoryOverlaySprite"
	host._art_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host._art_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	host._art_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._art_sprite.set_anchors_preset(Control.PRESET_CENTER)
	host._art_sprite.offset_left = -94.0
	host._art_sprite.offset_top = -102.0
	host._art_sprite.offset_right = 94.0
	host._art_sprite.offset_bottom = 98.0
	win.add_child(host._art_sprite)
	return win


static func apply_art(host) -> void:
	var accent: Color = host._accent
	var sky := UiArt.COL_PAPER_HI.lerp(accent, 0.24)
	host._art_window.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(sky, UiThemeConfig.radius("xl"), 0)
	)
	host._speaker_dot.add_theme_stylebox_override(
		"panel", UiArt.soft_panel_style(accent, UiThemeConfig.radius("pill"), 0)
	)
	var tex: Texture2D = null
	var unit_id: String = str(host._art_unit_id)
	if unit_id != "":
		tex = UnitSprites.load_idle_texture(unit_id)
	host._art_sprite.texture = tex
	host._art_sprite.texture_filter = UnitArtFlat.filter_for(tex)
	host._art_sprite.visible = tex != null


static func render(host) -> void:
	if host._line_label == null:
		return
	host._speaker_label.text = host._speaker
	host._speaker_row.visible = str(host._speaker) != ""
	host._line_label.text = host.current_line()
	var last: bool = int(host._index) >= int(host._lines.size()) - 1
	host._btn_cta.text = host._cta if last else I18n.t("story_overlay.cta_next")
	host._hint_label.text = (
		I18n.t("story_overlay.hint_last") if last else I18n.t("story_overlay.hint_next")
	)
	render_dots(host)


static func render_dots(host) -> void:
	for child in host._dots_box.get_children():
		host._dots_box.remove_child(child)
		## 摘下的只是无信号的小圆点，立刻释放：翻页/重开不留孤儿节点。
		child.free()
	var accent: Color = host._accent
	for i in host._lines.size():
		var dot := Panel.new()
		dot.name = "StoryDot%d" % i
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var active: bool = i == int(host._index)
		dot.custom_minimum_size = Vector2(28 if active else 12, 12)
		dot.add_theme_stylebox_override(
			"panel",
			UiArt.soft_panel_style(
				accent if active else UiArt.COL_PAPER_DEEP, UiThemeConfig.radius("pill"), 0
			)
		)
		host._dots_box.add_child(dot)
