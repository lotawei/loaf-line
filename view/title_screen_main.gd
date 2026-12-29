class_name TitleScreenMain
extends RefCounted

## 首页主 CTA / 次按钮行 / 三格数据条 构建 helper（从 view/title_screen_parts.gd 原样迁出）。
## 节点名 / 文案 key / 坐标 / 配色 / 字号 / 无描边样式 / 信号接线逐字不变。
## 全 static：host 为首页宿主实例，动态写 host._stage_tag_label / _streak_badge / _streak_label /
## _wins_label / _codex_label / _deepest_label / _wins_roller / _codex_roller / _deepest_roller
## 并调 host.hooks_callback；单向复用 TitleScreenBar.flat / transparent_button_style / place 与
## CTA_POS / CTA_SIZE；本文件不反向引用宿主类（避免 class_name 双向引用）。


static func build_cta(host, content: Control) -> void:
	var cta := Control.new()
	cta.name = "HomeCta"
	cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TitleScreenBar.place(content, cta, TitleScreenBar.CTA_POS, TitleScreenBar.CTA_SIZE)

	var bg := UiGradientRect.new()
	bg.name = "HomeCtaGradient"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.setup(
		UiArt.COL_ACCENT_LT,
		UiArt.COL_ACCENT,
		40,
		Color(UiArt.COL_ACCENT_DK, 0.33),
		Vector2(0, 12),
		28
	)
	cta.add_child(bg)

	var start := Button.new()
	start.name = "BtnStartAdventure"
	start.text = I18n.t("title.start")
	start.focus_mode = Control.FOCUS_NONE
	start.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		start.add_theme_stylebox_override(state, TitleScreenBar.transparent_button_style(40))
	start.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	start.add_theme_color_override("font_hover_color", UiArt.COL_PAPER_HI)
	start.add_theme_color_override("font_pressed_color", Color(UiArt.COL_PAPER_HI, 0.86))
	start.add_theme_color_override("font_focus_color", UiArt.COL_PAPER_HI)
	start.add_theme_font_size_override("font_size", 40)
	start.icon = UiIcons.texture("swords", UiArt.COL_PAPER_HI)
	start.add_theme_constant_override("icon_max_width", 40)
	start.add_theme_constant_override("h_separation", 16)
	start.pressed.connect(host.hooks_callback("on_start"))
	cta.add_child(start)

	var tag := Panel.new()
	tag.name = "HomeStageTag"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override(
		"panel", TitleScreenBar.flat(Color(UiArt.COL_PAPER_HI, 0.24), 20)
	)
	TitleScreenBar.place(cta, tag, Vector2(500, 46), Vector2(104, 40))
	host._stage_tag_label = Label.new()
	host._stage_tag_label.name = "HomeStageTagLabel"
	host._stage_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host._stage_tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._stage_tag_label.add_theme_font_size_override("font_size", 20)
	host._stage_tag_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	host._stage_tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._stage_tag_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tag.add_child(host._stage_tag_label)


static func secondary_visual(
	btn: Button, icon_name: String, icon_color: Color, label_text: String
) -> void:
	## 次按钮可见内容用子节点图画：Button.text 保留完整契约文案（供测试/无障碍）但颜色透明，
	## 避免中文摘要 / 英文长句撑破 300 宽的按钮。
	for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(color_key, Color(0, 0, 0, 0))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = UiIcons.texture(icon_name, icon_color)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = label_text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", UiArt.COL_INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)


static func build_secondary(host, content: Control) -> void:
	var cont := Button.new()
	cont.name = "BtnContinueRun"
	cont.text = I18n.t("title.continue")
	cont.visible = false
	cont.focus_mode = Control.FOCUS_NONE
	cont.add_theme_stylebox_override(
		"normal", TitleScreenBar.flat(Color(UiArt.COL_PAPER_HI, 0.9), 40)
	)
	cont.add_theme_stylebox_override("hover", TitleScreenBar.flat(UiArt.COL_PAPER_HI, 40))
	cont.add_theme_stylebox_override("pressed", TitleScreenBar.flat(UiArt.COL_PAPER, 40))
	cont.add_theme_stylebox_override("focus", TitleScreenBar.transparent_button_style(40))
	cont.pressed.connect(host.hooks_callback("on_continue"))
	TitleScreenBar.place(content, cont, Vector2(48, 1158), Vector2(316, 80))
	secondary_visual(cont, "rotate_ccw", UiArt.COL_WOOD_DK, I18n.t("title.continue"))

	var daily := Button.new()
	daily.name = "BtnDailyChallenge"
	daily.text = DailyChallenge.title()
	daily.focus_mode = Control.FOCUS_NONE
	daily.add_theme_stylebox_override("normal", TitleScreenBar.flat(Color("FFE3CC"), 40))
	daily.add_theme_stylebox_override("hover", TitleScreenBar.flat(UiArt.COL_PAPER_HI, 40))
	daily.add_theme_stylebox_override(
		"pressed", TitleScreenBar.flat(Color(UiArt.COL_ACCENT_LT, 0.7), 40)
	)
	daily.add_theme_stylebox_override("focus", TitleScreenBar.transparent_button_style(40))
	daily.pressed.connect(host.hooks_callback("on_daily"))
	TitleScreenBar.place(content, daily, Vector2(372, 1158), Vector2(300, 80))
	secondary_visual(daily, "flame", UiArt.COL_ACCENT, DailyChallenge.title())

	host._streak_badge = Panel.new()
	host._streak_badge.name = "HomeStreakBadge"
	host._streak_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._streak_badge.add_theme_stylebox_override(
		"panel", TitleScreenBar.flat(UiArt.COL_ACCENT, 16)
	)
	host._streak_badge.visible = false
	TitleScreenBar.place(content, host._streak_badge, Vector2(590, 1148), Vector2(76, 32))
	host._streak_label = Label.new()
	host._streak_label.name = "HomeStreakLabel"
	host._streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host._streak_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._streak_label.add_theme_font_size_override("font_size", 18)
	host._streak_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	host._streak_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._streak_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._streak_badge.add_child(host._streak_label)


static func build_stats(host, content: Control) -> void:
	## 首页 v2 统计条（ux-refresh.md §1.2）：HomeStats (32,1274) 656×100，三张等宽纸卡
	## 上排「标签 19 号 + 32 圆底 18 图标」、下排 32 号数值；数据仍由 _home_data() 真实值驱动。
	var stats := Control.new()
	stats.name = "HomeStats"
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TitleScreenBar.place(content, stats, Vector2(32, 1274), Vector2(656, 100))
	var defs := [
		{
			"id": "wins",
			"caption_key": "home.stat.wins",
			"icon": "trophy",
			"color": UiArt.COL_ACCENT,
			"tint": Color("FFE3CC"),
			"hook": "on_profile",
		},
		{
			"id": "codex",
			"caption_key": "home.stat.codex",
			"icon": "book_open",
			"color": UiArt.COL_TEAL,
			"tint": Color("DCEBE8"),
			"hook": "on_collection",
		},
		{
			"id": "deepest",
			"caption_key": "home.stat.deepest",
			"icon": "flag",
			"color": UiArt.COL_WOOD,
			"tint": Color(UiArt.COL_PAPER_HI, 0.8),
			"hook": "on_stage_select",
		},
	]
	var card_w := (656.0 - 12.0 * 2.0) / 3.0
	var inner_w := card_w - 24.0
	for i in defs.size():
		var def: Dictionary = defs[i]
		var id := str(def["id"])
		var card := Panel.new()
		card.name = "HomeStatCard_%s" % id
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.gui_input.connect(TitleScreenMain.on_card_gui_input.bind(host, str(def["hook"])))
		card.add_theme_stylebox_override(
			"panel",
			TitleScreenBar.flat(
				Color(UiArt.COL_PAPER_HI, 0.92),
				26,
				Color(UiArt.COL_SHADOW, 0.10),
				14,
				Vector2(0, 6)
			)
		)
		TitleScreenBar.place(
			stats, card, Vector2(float(i) * (card_w + 12.0), 0), Vector2(card_w, 100)
		)
		var top := Control.new()
		top.name = "HomeStatTop_%s" % id
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TitleScreenBar.place(card, top, Vector2(12, 10), Vector2(inner_w, 32))

		var caption := Label.new()
		caption.name = "HomeStatCaption_%s" % id
		caption.text = I18n.t(str(def["caption_key"]))
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.clip_text = true
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.add_theme_font_override("font", HomeTabBar.bold_font())
		caption.add_theme_font_size_override("font_size", 19)
		caption.add_theme_color_override("font_color", Color(UiArt.COL_WOOD_DK, 0.95))
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TitleScreenBar.place(top, caption, Vector2(0, 0), Vector2(inner_w - 40.0, 32))

		var icon_bg := Panel.new()
		icon_bg.name = "HomeStatIconBg_%s" % id
		icon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_bg.add_theme_stylebox_override("panel", TitleScreenBar.flat(def["tint"] as Color, 16))
		TitleScreenBar.place(top, icon_bg, Vector2(inner_w - 32.0, 0), Vector2(32, 32))
		var icon := TextureRect.new()
		icon.name = "HomeStatIcon_%s" % id
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.texture = UiIcons.texture(str(def["icon"]), def["color"] as Color)
		TitleScreenBar.place(icon_bg, icon, Vector2(7, 7), Vector2(18, 18))

		var value := Label.new()
		value.name = "HomeStatValue_%s" % id
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		value.add_theme_font_override("font", HomeTabBar.bold_font())
		value.add_theme_font_size_override("font_size", 32)
		value.add_theme_color_override("font_color", UiArt.COL_INK)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TitleScreenBar.place(card, value, Vector2(12, 46), Vector2(inner_w, 42))
		match id:
			"wins":
				host._wins_label = value
				host._wins_roller = HomeValueRoller.attach(
					value, func(n: int) -> String: return str(n)
				)
			"codex":
				host._codex_label = value
				host._codex_roller = HomeValueRoller.attach(
					value, func(n: int) -> String: return "%d / %d" % [n, host._codex_total]
				)
			"deepest":
				host._deepest_label = value
				host._deepest_roller = HomeValueRoller.attach(
					value,
					func(n: int) -> String: return I18n.t("home.stat.deepest_value", {"n": n})
				)


static func on_card_gui_input(event: InputEvent, host, hook_key: String) -> void:
	## 统计卡点击跳转：左键 / 触摸松开才触发（按下不拦事件、右键无效），走 host.hooks_callback(key)。
	if not is_tap_release(event):
		return
	host.hooks_callback(hook_key).call()


static func is_tap_release(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed
	if event is InputEventScreenTouch:
		return not (event as InputEventScreenTouch).pressed
	return false
