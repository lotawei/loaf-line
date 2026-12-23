class_name TitleScreenParts
extends RefCounted

## 首页块构建与静态样式 helper（从 view/title_screen.gd 原样迁出）。
## 节点名 / 文案 key / 坐标 / 配色 / 字号 / 无描边样式 / 信号接线逐字不变。
## 全 static：host 为首页宿主实例，动态写 host._level_label / _coins_label / _stage_tag_label /
## _wins_label / _codex_label / _deepest_label / _streak_badge / _streak_label / _bubble_label /
## _bubble_anim / _coins_roller / _wins_roller / _codex_roller / _deepest_roller / _codex_total / _boss
## 并调 host.hooks_callback / host._on_boss_tapped；本文件不反向引用宿主类（避免 class_name 双向引用）。

const DESIGN_SIZE := Vector2(720, 1560)
const CTA_POS := Vector2(48, 1004)
const CTA_SIZE := Vector2(624, 132)


static func flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	sb.anti_aliasing = true
	if shadow_size > 0 and shadow_color.a > 0.001:
		sb.shadow_color = shadow_color
		sb.shadow_size = shadow_size
		sb.shadow_offset = shadow_offset
	return sb


static func transparent_button_style(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	return sb


static func place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	node.position = pos
	node.size = node_size
	parent.add_child(node)


static func build_top_bar(host, content: Control) -> void:
	var bar := Control.new()
	bar.name = "HomeTopBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(content, bar, Vector2(28, 44), Vector2(664, 72))

	## 头像：66 圆纸底 + 矢量猫脸。
	var avatar := Panel.new()
	avatar.name = "HomeAvatar"
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.add_theme_stylebox_override(
		"panel", flat(UiArt.COL_PAPER_HI, 33, Color(UiArt.COL_SHADOW, 0.12), 8, Vector2(0, 3))
	)
	place(bar, avatar, Vector2(0, 3), Vector2(66, 66))
	var cat := TextureRect.new()
	cat.name = "HomeAvatarIcon"
	cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cat.texture = UiIcons.texture("cat", UiArt.COL_WOOD_DK)
	place(avatar, cat, Vector2(16, 16), Vector2(34, 34))

	host._level_label = Label.new()
	host._level_label.name = "HomeLevelLabel"
	host._level_label.add_theme_font_size_override("font_size", 24)
	host._level_label.add_theme_color_override("font_color", UiArt.COL_INK)
	host._level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(bar, host._level_label, Vector2(78, 14), Vector2(240, 42))

	## 金币胶囊：coin 图标 + 数字（数字为真实存档值，缺省 0）。
	var coin_pill := Panel.new()
	coin_pill.name = "HomeCoinPill"
	coin_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_pill.add_theme_stylebox_override(
		"panel",
		flat(Color(UiArt.COL_PAPER_HI, 0.92), 24, Color(UiArt.COL_SHADOW, 0.12), 8, Vector2(0, 3))
	)
	place(bar, coin_pill, Vector2(392, 12), Vector2(156, 48))
	var coin_icon := TextureRect.new()
	coin_icon.name = "HomeCoinIcon"
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	coin_icon.texture = UiIcons.texture("coin", Color("D99A1E"))
	place(coin_pill, coin_icon, Vector2(14, 10), Vector2(28, 28))
	## 金币弹起 + 旋转 360°（motion.json → coin_pop）：绕图标自身中心转，只动 position/rotation。
	coin_icon.pivot_offset = coin_icon.size * 0.5
	UiMotionAnimator.attach_coin(coin_icon)
	host._coins_label = Label.new()
	host._coins_label.name = "HomeCoinsLabel"
	host._coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	host._coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._coins_label.add_theme_font_size_override("font_size", 24)
	host._coins_label.add_theme_color_override("font_color", UiArt.COL_INK)
	host._coins_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(coin_pill, host._coins_label, Vector2(46, 4), Vector2(96, 40))
	host._coins_roller = HomeValueRoller.attach(
		host._coins_label, func(n: int) -> String: return HomeValueRoller.format_count(n)
	)

	var settings := Button.new()
	settings.name = "BtnSettings"
	settings.text = I18n.t("title.settings")
	settings.focus_mode = Control.FOCUS_NONE
	settings.add_theme_font_size_override("font_size", 16)
	UiArt.set_button_icon(settings, "settings")
	UiArt.style_button(settings, "paper")
	settings.pressed.connect(host.hooks_callback("on_settings"))
	place(bar, settings, Vector2(560, 12), Vector2(104, 48))
	fit_settings_row(bar, coin_pill, settings)


static func fit_settings_row(bar: Control, coin_pill: Control, settings: Control) -> void:
	## 设置钮只有 104 宽，「设置」放得下但英文「Settings」最小宽被撑到 137 → 右缘出屏。
	## 仅当按钮右缘越出屏幕 4px 安全边时才把设置钮 + 金币胶囊整组左移，zh_CN 坐标不变（首页 golden 零差异）。
	var content_right := bar.position.x + settings.position.x + settings.size.x
	if content_right <= DESIGN_SIZE.x - 4.0:
		return
	var shift := settings.position.x + settings.size.x - bar.size.x
	settings.position.x -= shift
	coin_pill.position.x -= shift


static func build_title_plaque(content: Control) -> void:
	## 木牌标题（沿用旧标题牌契约：TitlePlaque + wood_frame_style / radius lg / 无描边）。
	var plaque := PanelContainer.new()
	plaque.name = "TitlePlaque"
	plaque.add_theme_stylebox_override("panel", UiArt.wood_frame_style(10, 1.0))
	place(content, plaque, Vector2(222, 120), Vector2(276, 88))

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	plaque.add_child(col)

	var title_l := Label.new()
	title_l.name = "TitleMain"
	title_l.text = I18n.t("title.main")
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.add_theme_font_size_override("font_size", UiThemeConfig.font_size("title"))
	title_l.add_theme_color_override("font_color", UiArt.COL_INK)
	col.add_child(title_l)

	var sub := Label.new()
	sub.name = "TitleSub"
	sub.text = I18n.t("title.sub")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.72))
	col.add_child(sub)


static func build_boss(host, content: Control) -> void:
	host._boss = BossLady.new()
	host._boss.name = "BossLady"
	place(content, host._boss, Vector2(158, 214), BossLady.DESIGN_SIZE)
	host._boss.tapped.connect(host._on_boss_tapped)

	var plate := Panel.new()
	plate.name = "BossNamePlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", flat(Color(UiArt.COL_INK, 0.85), 20))
	place(content, plate, Vector2(210, 688), Vector2(196, 40))
	var name_label := Label.new()
	name_label.name = "BossNameLabel"
	name_label.text = I18n.t("home.boss_name")
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", UiArt.COL_PAPER_HI)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.add_child(name_label)


static func build_bubble(host, content: Control) -> void:
	var bubble := Panel.new()
	bubble.name = "BossBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_theme_stylebox_override(
		"panel",
		flat(Color(UiArt.COL_PAPER_HI, 0.96), 32, Color(UiArt.COL_SHADOW, 0.12), 10, Vector2(0, 4))
	)
	place(content, bubble, Vector2(404, 212), Vector2(280, 128))
	host._bubble_label = Label.new()
	host._bubble_label.name = "BossBubbleLabel"
	host._bubble_label.text = I18n.t("home.bubble")
	host._bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host._bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host._bubble_label.add_theme_font_size_override("font_size", 28)
	host._bubble_label.add_theme_color_override("font_color", UiArt.COL_INK)
	host._bubble_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._bubble_label.add_theme_font_override("font", HomeTabBar.bold_font())
	place(bubble, host._bubble_label, Vector2(16, 12), Vector2(248, 104))
	host._bubble_anim = UiMotionAnimator.attach_pop(bubble)
	## 3 句轮流（motion.json → bubble_rotate.period_ms，6s）：切句并复用上面的 pop 重弹。
	HomeBubbleRotator.attach(host._bubble_label, host._bubble_anim)


static func build_cta(host, content: Control) -> void:
	var cta := Control.new()
	cta.name = "HomeCta"
	cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(content, cta, CTA_POS, CTA_SIZE)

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
		start.add_theme_stylebox_override(state, transparent_button_style(40))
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
	tag.add_theme_stylebox_override("panel", flat(Color(UiArt.COL_PAPER_HI, 0.24), 20))
	place(cta, tag, Vector2(500, 46), Vector2(104, 40))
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
	cont.add_theme_stylebox_override("normal", flat(Color(UiArt.COL_PAPER_HI, 0.9), 40))
	cont.add_theme_stylebox_override("hover", flat(UiArt.COL_PAPER_HI, 40))
	cont.add_theme_stylebox_override("pressed", flat(UiArt.COL_PAPER, 40))
	cont.add_theme_stylebox_override("focus", transparent_button_style(40))
	cont.pressed.connect(host.hooks_callback("on_continue"))
	place(content, cont, Vector2(48, 1158), Vector2(316, 80))
	secondary_visual(cont, "rotate_ccw", UiArt.COL_WOOD_DK, I18n.t("title.continue"))

	var daily := Button.new()
	daily.name = "BtnDailyChallenge"
	daily.text = DailyChallenge.title()
	daily.focus_mode = Control.FOCUS_NONE
	daily.add_theme_stylebox_override("normal", flat(Color("FFE3CC"), 40))
	daily.add_theme_stylebox_override("hover", flat(UiArt.COL_PAPER_HI, 40))
	daily.add_theme_stylebox_override("pressed", flat(Color(UiArt.COL_ACCENT_LT, 0.7), 40))
	daily.add_theme_stylebox_override("focus", transparent_button_style(40))
	daily.pressed.connect(host.hooks_callback("on_daily"))
	place(content, daily, Vector2(372, 1158), Vector2(300, 80))
	secondary_visual(daily, "flame", UiArt.COL_ACCENT, DailyChallenge.title())

	host._streak_badge = Panel.new()
	host._streak_badge.name = "HomeStreakBadge"
	host._streak_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._streak_badge.add_theme_stylebox_override("panel", flat(UiArt.COL_ACCENT, 16))
	host._streak_badge.visible = false
	place(content, host._streak_badge, Vector2(590, 1148), Vector2(76, 32))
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
	var defs := [
		{"id": "wins", "caption_key": "home.stat.wins"},
		{"id": "codex", "caption_key": "home.stat.codex"},
		{"id": "deepest", "caption_key": "home.stat.deepest"},
	]
	for i in defs.size():
		var def: Dictionary = defs[i]
		var card := Panel.new()
		card.name = "HomeStatCard_%s" % str(def["id"])
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override(
			"panel",
			flat(
				Color(UiArt.COL_PAPER_HI, 0.86), 22, Color(UiArt.COL_SHADOW, 0.10), 8, Vector2(0, 4)
			)
		)
		place(content, card, Vector2(32.0 + 228.0 * float(i), 1282), Vector2(200, 92))
		var caption := Label.new()
		caption.name = "HomeStatCaption_%s" % str(def["id"])
		caption.text = I18n.t(str(def["caption_key"]))
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", 19)
		caption.add_theme_color_override("font_color", UiArt.COL_WOOD_DK)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(card, caption, Vector2(0, 8), Vector2(200, 28))
		var value := Label.new()
		value.name = "HomeStatValue_%s" % str(def["id"])
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.add_theme_font_size_override("font_size", 28)
		value.add_theme_color_override("font_color", UiArt.COL_INK)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(card, value, Vector2(0, 40), Vector2(200, 40))
		match str(def["id"]):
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
