class_name TitleScreenBar
extends RefCounted

## 首页顶栏 / 标题木牌 / 老板娘 / 气泡 构建与静态样式 helper（从 view/title_screen_parts.gd 原样迁出）。
## 节点名 / 文案 key / 坐标 / 配色 / 字号 / 无描边样式 / 信号接线逐字不变。
## 全 static：host 为首页宿主实例，动态写 host._level_label / _coins_label / _stage_tag_label /
## _streak_badge / _streak_label / _bubble_label / _bubble_anim / _coins_roller / _boss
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
	place(bar, host._level_label, Vector2(78, 14), Vector2(240, 32))

	## 金币胶囊：coin 图标 + 数字（数字为真实存档值，缺省 0）。
	var coin_pill := Panel.new()
	coin_pill.name = "HomeCoinPill"
	coin_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_pill.add_theme_stylebox_override(
		"panel",
		flat(Color(UiArt.COL_PAPER_HI, 0.92), 24, Color(UiArt.COL_SHADOW, 0.12), 8, Vector2(0, 3))
	)
	place(bar, coin_pill, Vector2(392, 12), Vector2(156, 48))
	host._coin_pill = coin_pill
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
	## 当前佩戴称号纸胶囊（未佩戴隐藏不占位）：标题木牌之上、昵称行右侧或下方第二行。
	TitleScreenBadge.build(host, bar)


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
